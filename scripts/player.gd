extends Node2D
## Nave del jugador. Se mueve en coordenadas de pantalla; `fwd` indica hacia
## dónde dispara (ARRIBA en niveles verticales, DERECHA en horizontales).
##
## Power-ups con 4 niveles cada uno (se activan desde la barra):
##   SPEED   1-4 : más velocidad
##   MISSILE 1   : 2 misiles teledirigidos · 2: recarga rápida · 3: 4 misiles · 4: explotan en área
##   RIPPLE  1   : 3 vías · 2: 5 vías · 3: anillos más grandes y rápidos · 4: 7 vías perforantes
##   LASER   1   : haz fino · 2: haz grueso · 3: doble haz · 4: triple haz largo
##   FORCE   1   : escudo 3 golpes · 2: 5 golpes · 3: se recarga solo · 4: onda que borra balas
## RIPPLE y LASER son excluyentes (cada uno guarda su nivel).
## Los OPTIONS no están en la barra: se rescatan de naves transporte.

const SpriteGen := preload("res://scripts/sprite_gen.gd")
const SPEEDS := [85.0, 105.0, 125.0, 145.0, 165.0, 185.0]
const MAX_LV := 4
const MAX_OPTIONS := 3
const MAX_X := 320.0
const MAX_Y := 222.0
const OPTION_LAG := 12
const SHIELD_HITS := [0, 3, 5, 5, 6]
const REGEN_TIME := 9.0

var game
var model: Dictionary = {}
var fmods: Dictionary = {}   # ventajas/carencias de la facción + tipo de nave
var fwd := Vector2.UP
var side := Vector2.RIGHT
var levels := {"SPEED": 0, "MISSILE": 0, "RIPPLE": 0, "LASER": 0, "FORCE": 0}
var weapon := "normal"       # normal | ripple | laser
var options := 0
var shield := 0
var shield_regen := 0.0
var radius := 2.5            # hitbox chiquita, como en los clásicos
var invuln := 0.0
var fire_cd := 0.0
var missile_cd := 0.0
var alive := false
var history: Array[Vector2] = []
var option_nodes: Array[Sprite2D] = []
var sprite: Sprite2D
var muzzle := 0.0
var bank := 0.0
var t := 0.0
var scrape_cd := 0.0
var autofire := false   # sólo para la prueba automática

# cooperativo
var pid := 1              # 1 o 2
var prefix := ""          # "" = un jugador (todas las teclas); "p1_" / "p2_" en cooperativo
var lives := 3
var power_cursor := -1
var out := false          # sin vidas: ya no juega en esta partida
var nova := 0.0           # SUPERNOVA: segundos que quedan (tres power-ups al máximo)
const NOVA_TIME := 10.0
const NOVA_AURA := 26.0
var warping := false      # salto a la velocidad de la luz
var warp_t := 0.0

# vehículo lunar
var buggy := false
var vy := 0.0
var on_ground := true
var throttle := 0.0
const BUGGY_GROUND_OFF := 8.0     # el centro del vehículo va 8 px sobre el suelo
const WHEELS := [-8.0, 0.0, 8.0]


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/player.png")
	add_child(sprite)
	set_forward(fwd)
	visible = false


## Aplica uno de los 3 modelos elegibles (textura, rasgo y power-ups de regalo).
func set_model(m: Dictionary) -> void:
	model = m
	sprite.texture = m["tex"]
	_apply_view()
	var base: Dictionary = SpriteGen.FACTIONS[m["faction_key"]]["player"]["mods"]
	fmods = base.duplicate(true)
	var sm: Dictionary = m.get("ship_mods", {})
	for k in sm.keys():
		fmods[k] = float(fmods.get(k, 0.0)) + float(sm[k])
	radius = float(fmods.get("radius", 2.5))
	reset_powers()


func _m(key: String, default_value: Variant) -> Variant:
	return fmods.get(key, default_value)


func slot_banned(slot: String) -> bool:
	var banned: Array = _m("banned", [])
	return banned.has(slot)


func slot_cap(slot: String) -> int:
	var caps: Dictionary = _m("max_lv", {})
	return int(caps.get(slot, MAX_LV))


func reset_powers() -> void:
	for k in levels.keys():
		levels[k] = 0
	weapon = "normal"
	for p in model.get("perks", []):
		var slot: String = p[0]
		levels[slot] = int(p[1])
		if slot == "RIPPLE" or slot == "LASER":
			weapon = slot.to_lower()
	options = 0
	_sync_options()
	shield = shield_max()
	shield_regen = 0.0


func set_forward(f: Vector2) -> void:
	fwd = f
	side = Vector2(-f.y, f.x)
	_apply_view()
	history.clear()


## Sectores horizontales: nave y options de PERFIL. Verticales: vista cenital.
func is_side() -> bool:
	return fwd.x != 0.0


func _apply_view() -> void:
	if sprite == null:
		return
	if is_side():
		if model.has("tex_side"):
			sprite.texture = model["tex_side"]
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE
	else:
		if model.has("tex"):
			sprite.texture = model["tex"]
		sprite.rotation = fwd.angle() + PI / 2.0
	for o in option_nodes:
		_style_option(o)


func _style_option(o: Sprite2D) -> void:
	if is_side():
		o.texture = model.get("option_tex_side", null)
		o.rotation = 0.0
	else:
		o.texture = model.get("option_tex", null)
		o.rotation = fwd.angle() + PI / 2.0


func shield_max() -> int:
	return SHIELD_HITS[levels["FORCE"]] + int(_m("shield_bonus", 0))


func speed() -> float:
	var lv: int = levels["SPEED"] + int(_m("speed", 0))
	return SPEEDS[clampi(lv, 0, SPEEDS.size() - 1)]


func _process(delta: float) -> void:
	t += delta
	if not alive:
		return
	if nova > 0.0:
		_nova_update(delta)
	if warping:
		_warp(delta)
		queue_redraw()
		return
	if buggy:
		_buggy(delta)
		queue_redraw()
		return
	var inp := _move_input()
	position += inp * speed() * delta
	position.x = clampf(position.x, 8.0, MAX_X - 8.0)
	position.y = clampf(position.y, 8.0, MAX_Y - 8.0)

	# etapa lunar (cooperativo): la nave que vuela choca contra el suelo
	if game.is_lunar() and game.lunar.active:
		var gy: float = game.lunar.ground_y(position.x)
		var floor_y := (gy if gy < 1.0e8 else 222.0) - 6.0
		if position.y > floor_y:
			position.y = floor_y
			game.spawn_explosion(position + Vector2(0, 6), 0.4, "sparks")
			if invuln <= 0.0:
				_wall_crash()
				if not alive:
					return

	# paredes sólidas: no se pueden atravesar y chocarlas es explotar
	# (el escudo absorbe el choque; tras reaparecer, unos instantes de gracia; en SUPERNOVA las atraviesa)
	if game.bg.has_walls and nova <= 0.0:
		var lim: Vector2 = game.bg.lateral_limits(position)
		var before := position
		if fwd.x != 0.0:
			position.y = clampf(position.y, lim.x + 5.0, lim.y - 5.0)
		else:
			position.x = clampf(position.x, lim.x + 5.0, lim.y - 5.0)
		if before != position:
			game.spawn_explosion(position + (before - position).normalized() * 6.0, 0.4, "sparks")
			if invuln <= 0.0:
				_wall_crash()
				if not alive:
					return

	# "alabeo": la nave se angosta al moverse de costado (falso roll en pixel art)
	bank = lerpf(bank, inp.dot(side), 12.0 * delta)
	if is_side():
		sprite.rotation = bank * 0.22          # cabeceo al subir/bajar
	else:
		sprite.scale.x = 1.0 - absf(bank) * 0.3

	# rastro para las options
	if history.is_empty() or history[-1].distance_to(position) > 0.5:
		history.append(position)
		if history.size() > OPTION_LAG * MAX_OPTIONS + 4:
			history.pop_front()
	for i in option_nodes.size():
		var idx := maxi(0, history.size() - 1 - OPTION_LAG * (i + 1))
		var o := option_nodes[i]
		o.position = history[idx]
		if is_side():
			o.rotation = bank * 0.22
		else:
			o.scale.x = 1.0 - absf(bank) * 0.25

	# escudo que se recarga (FORCE 3+ o nave BLINDADA)
	var rt: float = float(_m("regen_time", 0.0))
	if shield < shield_max() and (levels["FORCE"] >= 3 or rt > 0.0):
		shield_regen += delta
		if shield_regen >= (rt if rt > 0.0 else REGEN_TIME):
			shield_regen = 0.0
			shield += 1
			Sfx.play("capsule", -10.0, 1.4, 0.0)

	fire_cd -= delta
	missile_cd -= delta
	muzzle -= delta
	invuln -= delta
	if Input.is_action_pressed(act("fire")) or autofire or _touch_autofire():
		if fire_cd <= 0.0:
			_fire()
		if levels["MISSILE"] > 0 and missile_cd <= 0.0:
			_missiles()

	modulate.a = 0.3 if (invuln > 0.0 and nova <= 0.0 and int(t * 20.0) % 2 == 0) else 1.0
	queue_redraw()


## Movimiento: teclado/joystick, o el joystick táctil (analógico) si se está usando.
func _move_input() -> Vector2:
	var v := Input.get_vector(act("move_left"), act("move_right"), act("move_up"), act("move_down"))
	if game.touch != null and prefix == "":
		var ts: Vector2 = game.touch.stick
		if ts.length() > 0.01:
			return ts.limit_length(1.0)
	return v


func _touch_autofire() -> bool:
	return prefix == "" and game.touch != null and game.touch.autofire_active()


## Nombre de la acción de este jugador ("fire" → "p2_fire" en cooperativo).
func act(action: String) -> String:
	return prefix + action


func _sources() -> Array[Vector2]:
	var srcs: Array[Vector2] = [position]
	for o in option_nodes:
		srcs.append(o.position)
	return srcs


func _fire() -> void:
	var rate: float = float(_m("rate", 1.0))
	var dmg: float = float(_m("dmg", 1.0)) * (3.0 if nova > 0.0 else 1.0)
	var sspd: float = float(_m("shot_speed", 1.0))
	var jit: float = float(_m("jitter", 0.0))
	var pierce: bool = _m("pierce", false) or nova > 0.0
	match weapon:
		"normal":
			fire_cd = 0.08 * rate
			var smods := {"dmg": dmg, "pierce": pierce}
			for s in _sources():
				for o in [-3.0, 3.0]:
					var d := fwd.rotated(randf_range(-jit, jit))
					game.spawn_player_bullet("shot", s + fwd * 8.0 + side * o, d * 380.0 * sspd, smods)
				if _m("quad", false):
					for a in [-0.16, 0.16]:
						game.spawn_player_bullet("shot", s + fwd * 6.0, fwd.rotated(a) * 360.0 * sspd, smods)
			Sfx.play("shoot", -13.0, 1.0, 0.1)
		"ripple":
			var lv: int = levels["RIPPLE"]
			fire_cd = (0.11 if lv < 3 else 0.085) * rate
			var angles := [-0.22, 0.0, 0.22]
			if lv >= 2:
				angles = [-0.36, -0.18, 0.0, 0.18, 0.36]
			if lv >= 4:
				angles = [-0.45, -0.3, -0.15, 0.0, 0.15, 0.3, 0.45]
			var mods := {"dmg": dmg, "grow": 1.0 if lv < 3 else 1.4, "pierce": lv >= 4 or pierce}
			for s in _sources():
				for a in angles:
					game.spawn_player_bullet("ripple", s + fwd * 8.0, fwd.rotated(a + randf_range(-jit, jit)) * 330.0 * sspd, mods)
			Sfx.play("ripple", -12.0, 1.0 + lv * 0.05, 0.08)
		"laser":
			var lv2: int = levels["LASER"]
			fire_cd = 0.06 * rate
			var mods2 := {
				"dmg": [0.6, 0.6, 0.9, 0.9, 1.2][lv2] * dmg,
				"thick": [1.0, 1.0, 1.7, 1.7, 2.3][lv2],
				"len_mul": 1.4 if lv2 >= 4 else 1.0,
			}
			var offs := [0.0]
			if lv2 >= 3:
				offs = [-4.0, 4.0]
			if lv2 >= 4:
				offs = [-6.0, 0.0, 6.0]
			for s in _sources():
				for o in offs:
					game.spawn_player_bullet("laser", s + fwd * 16.0 + side * o, fwd.rotated(randf_range(-jit, jit) * 0.5) * 560.0, mods2)
			Sfx.play("laser", -15.0, 1.0 - lv2 * 0.05, 0.05)
	if nova > 0.0:
		# SUPERNOVA: el doble de rápido, abanico extra perforante y daño triple
		fire_cd *= 0.5
		var nmods := {"dmg": dmg * 3.0, "pierce": true, "tint": Color("ffcd75"), "bscale": 1.4}
		for a in [-0.5, -0.25, 0.25, 0.5]:
			game.spawn_player_bullet("shot", position + fwd * 6.0, fwd.rotated(a) * 400.0, nmods)
	muzzle = 0.04


func _missiles() -> void:
	var lv: int = levels["MISSILE"]
	missile_cd = (0.6 if lv < 2 else 0.4) * float(_m("missile_rate", 1.0)) * (0.5 if nova > 0.0 else 1.0)
	var mods := {"splash": 24.0 if lv >= 4 else 0.0}
	for sgn in [-1.0, 1.0]:
		game.spawn_player_bullet("missile", position + side * 6.0 * sgn, side * 70.0 * sgn + fwd * 60.0, mods)
		if lv >= 3:
			game.spawn_player_bullet("missile", position + side * 10.0 * sgn - fwd * 4.0, side * 110.0 * sgn + fwd * 20.0, mods)
	Sfx.play("missile", -14.0, 1.0, 0.1)


## Activa un power-up de la barra. Devuelve false si ya está al máximo.
## Si con esto quedan tres power-ups al máximo, la nave entra en SUPERNOVA.
func apply_power(slot: String) -> bool:
	var ok := _apply_power(slot)
	if ok and nova <= 0.0 and maxed_count() >= 3:
		start_nova()
	return ok


## Cuántos power-ups (de los que la facción puede usar) están al máximo.
func maxed_count() -> int:
	var n := 0
	for sl in ["SPEED", "MISSILE", "FORCE"]:
		if not slot_banned(sl) and levels[sl] >= slot_cap(sl):
			n += 1
	if weapon == "ripple" or weapon == "laser":
		var ws := weapon.to_upper()
		if not slot_banned(ws) and levels[ws] >= slot_cap(ws):
			n += 1
	return n


func start_nova() -> void:
	nova = NOVA_TIME
	game.hud.banner("¡SUPERNOVA!", 2.0)
	game.spawn_popup(position + fwd * 14.0, "¡SUPERNOVA!", Color("ffcd75"), 16)
	Sfx.play("powerup", 0.0, 0.7, 0.0)
	Sfx.play("explode_big", -6.0, 1.4, 0.0)
	Juice.flash(Color(1.0, 0.85, 0.45, 0.8), 0.3)
	Juice.shake(0.5)
	Juice.rumble(0.8, 0.8, 0.4)
	game.shockwave(position, 90.0)


func _nova_update(delta: float) -> void:
	nova -= delta
	# la nave crece, cambia de color y su aura destruye lo que toca (también las balas enemigas)
	var pulse := 1.35 + 0.06 * sin(t * 18.0)
	sprite.scale = Vector2(pulse, pulse)
	sprite.self_modulate = Color.from_hsv(fmod(t * 0.9, 1.0), 0.45, 1.3)
	if nova < 2.0 and int(t * 12.0) % 2 == 0:
		sprite.self_modulate = Color.WHITE        # aviso: se está por terminar
	for e in game.enemies:
		if is_instance_valid(e) and not e.dead and e.active and e.position.distance_to(position) < NOVA_AURA + e.radius:
			e.take_hit((400.0 if e.pattern == "boss" else 1200.0) * delta, position)
	for b in game.ebullets:
		if is_instance_valid(b) and not b.dead and b.position.distance_to(position) < NOVA_AURA:
			game.spawn_explosion(b.position, 0.2, "sparks")
			b.kill()
	if int(t * 30.0) % 2 == 0:
		game.spawn_explosion(position - fwd * 10.0 + side * randf_range(-6.0, 6.0), 0.35, "trail")
	if nova <= 0.0:
		end_nova()


## Fin de la SUPERNOVA: la nave vuelve a la normalidad y pierde un nivel de un power-up al azar.
func end_nova() -> void:
	nova = 0.0
	sprite.scale = Vector2.ONE
	sprite.self_modulate = Color.WHITE
	invuln = maxf(invuln, 1.0)
	lose_random_level()


## Quita un nivel de un power-up al azar (fin de la SUPERNOVA o cápsula de powerdown).
## Devuelve el nombre del power-up que bajó, o "" si no había nada que quitar.
func lose_random_level() -> String:
	var cands: Array = []
	for sl in ["SPEED", "MISSILE", "FORCE"]:
		if levels[sl] > 0:
			cands.append(sl)
	if weapon == "ripple" or weapon == "laser":
		cands.append(weapon.to_upper())
	if cands.is_empty():
		return ""
	var lost: String = cands[randi() % cands.size()]
	levels[lost] -= 1
	if (lost == "RIPPLE" or lost == "LASER") and levels[lost] <= 0:
		levels[lost] = 0
		weapon = "normal"
	if lost == "FORCE":
		shield = mini(shield, shield_max())
	game.spawn_popup(position + fwd * 12.0, "-1 " + lost, Color("c287f5"), 8)
	Sfx.play("shield_hit", -4.0, 0.6, 0.0)
	game.spawn_explosion(position, 1.0, "sparks")
	return lost


func _apply_power(slot: String) -> bool:
	if slot_banned(slot):
		return false
	if slot == "RIPPLE" or slot == "LASER":
		var w := slot.to_lower()
		if weapon != w:
			weapon = w
			levels[slot] = maxi(1, levels[slot])
			return true
	if levels[slot] >= slot_cap(slot):
		return false
	levels[slot] += 1
	if slot == "FORCE":
		shield = shield_max()
	return true


func slot_level(slot: String) -> int:
	return levels[slot]


func slot_maxed(slot: String) -> bool:
	if slot_banned(slot):
		return true
	if slot == "RIPPLE" or slot == "LASER":
		return weapon == slot.to_lower() and levels[slot] >= slot_cap(slot)
	return levels[slot] >= slot_cap(slot)


## Option rescatado de un transporte. false si ya tenés el máximo.
func add_option() -> bool:
	if options >= MAX_OPTIONS:
		return false
	options += 1
	_sync_options()
	return true


func _sync_options() -> void:
	while option_nodes.size() < options:
		var o := Sprite2D.new()
		o.position = position
		_style_option(o)
		game.layer_player.add_child(o)
		option_nodes.append(o)
	while option_nodes.size() > options:
		var o2: Sprite2D = option_nodes.pop_back()
		o2.queue_free()


func _wall_crash() -> void:
	if nova > 0.0:
		return
	if shield > 0:
		hit()   # el escudo absorbe el golpe (y te da un instante de invulnerabilidad)
		Sfx.play("explode_small", -8.0, 0.7, 0.1)
		return
	Sfx.play("explode_med", -2.0, 0.8, 0.0)
	hit()


# ===================================================================== vehículo lunar
## Activa/desactiva el modo vehículo (la etapa lunar).
func set_buggy(on: bool) -> void:
	buggy = on
	vy = 0.0
	on_ground = false
	throttle = 0.0
	if on:
		sprite.texture = model.get("buggy_tex", sprite.texture)
		sprite.rotation = 0.0
		sprite.scale = Vector2.ONE
		for o in option_nodes:
			_style_option(o)
	else:
		_apply_view()
		for o in option_nodes:
			o.visible = alive
	history.clear()


func _buggy(delta: float) -> void:
	var lun = game.lunar
	# acelerar / frenar: cambia la velocidad del scroll y la posición en pantalla
	var ix := _move_input().x
	throttle = move_toward(throttle, ix, 2.5 * delta)
	# SPEED: más velocidad máxima y mejor respuesta
	var sp: int = levels["SPEED"] + int(_m("speed", 0))
	game.scroll_speed = 55.0 + throttle * (35.0 + sp * 7.0)
	position.x = lerpf(position.x, 92.0 + throttle * (50.0 + sp * 6.0), (2.5 + sp * 0.4) * delta)

	var gy: float = lun.ground_y(position.x)
	var jump := Input.is_action_just_pressed(act("jump")) or Input.is_action_just_pressed(act("move_up"))
	if on_ground:
		if jump:
			vy = -215.0
			on_ground = false
			Sfx.play("jump", -6.0, 1.0, 0.05)
		elif gy > 1.0e8:
			on_ground = false   # se terminó el suelo: cae
			vy = 10.0
		else:
			position.y = gy - BUGGY_GROUND_OFF
			# inclinación según la pendiente
			var g1: float = lun.ground_y(position.x - 6.0)
			var g2: float = lun.ground_y(position.x + 6.0)
			if g1 < 1.0e8 and g2 < 1.0e8:
				sprite.rotation = lerpf(sprite.rotation, atan2(g2 - g1, 12.0), 10.0 * delta)
	if not on_ground:
		vy += 520.0 * delta
		position.y += vy * delta
		sprite.rotation = lerpf(sprite.rotation, clampf(vy * 0.0012, -0.25, 0.25), 6.0 * delta)
		if vy > 0.0 and gy < 1.0e8 and position.y >= gy - BUGGY_GROUND_OFF:
			position.y = gy - BUGGY_GROUND_OFF
			on_ground = true
			Sfx.play("land", -8.0, 1.0, 0.1)
			Juice.shake(0.06)
			game.spawn_explosion(position + Vector2(0, 7), 0.25, "smoke")
		elif position.y > 232.0:
			_fall_in_pit()
			return

	fire_cd -= delta
	missile_cd -= delta
	muzzle -= delta
	invuln -= delta
	_buggy_options(delta)
	if shield < shield_max() and float(_m("regen_time", 0.0)) > 0.0:
		shield_regen += delta
		if shield_regen >= float(_m("regen_time", 9.0)):
			shield_regen = 0.0
			shield += 1
	if Input.is_action_pressed(act("fire")) or autofire or _touch_autofire():
		if fire_cd <= 0.0:
			_buggy_fire()
		if levels["MISSILE"] > 0 and missile_cd <= 0.0:
			_buggy_missiles()
	modulate.a = 0.3 if (invuln > 0.0 and int(t * 20.0) % 2 == 0) else 1.0


## Dispara a la vez hacia adelante (alcance corto) y hacia arriba. Cada arma cambia ambos tiros:
##   normal : bala adelante + bala arriba
##   RIPPLE : abanico de anillos hacia arriba (3/5/7 vías según nivel; nivel 4 perfora)
##   LASER  : haz frontal (más grueso y largo con el nivel) + haz hacia arriba desde nivel 3
## Los options escoltan al vehículo volando y disparan también.
func _buggy_fire() -> void:
	var rate: float = float(_m("rate", 1.0))
	var dmg: float = float(_m("dmg", 1.0))
	var pierce: bool = _m("pierce", false)
	fire_cd = 0.16 * rate
	var reach := 2.0 if game.boss != null else 0.5      # contra el jefe, alcance largo
	var gun := position + Vector2(12, -1).rotated(sprite.rotation)
	var up := position + Vector2(-3, -10)
	match weapon:
		"laser":
			var lv: int = levels["LASER"]
			var mods := {"dmg": [0.6, 0.6, 0.9, 0.9, 1.2][lv] * dmg, "thick": [1.0, 1.0, 1.7, 1.7, 2.3][lv],
				"len_mul": 1.4 if lv >= 4 else 1.0, "life": reach * 0.7}
			game.spawn_player_bullet("laser", gun + Vector2(10, 0), Vector2(520, 0), mods)
			if lv >= 3:
				var umods := mods.duplicate()
				umods.erase("life")
				game.spawn_player_bullet("laser", up + Vector2(0, -10), Vector2(0, -520), umods)
			else:
				game.spawn_player_bullet("shot", up, Vector2(0, -320), {"dmg": dmg, "pierce": pierce})
			Sfx.play("laser", -15.0, 1.0, 0.05)
		"ripple":
			var lv2: int = levels["RIPPLE"]
			fire_cd = (0.2 if lv2 < 3 else 0.15) * rate
			game.spawn_player_bullet("shot", gun, Vector2(340, 0), {"dmg": dmg, "life": reach, "pierce": pierce})
			var angles := [-0.25, 0.0, 0.25]
			if lv2 >= 2:
				angles = [-0.4, -0.2, 0.0, 0.2, 0.4]
			if lv2 >= 4:
				angles = [-0.5, -0.33, -0.16, 0.0, 0.16, 0.33, 0.5]
			var rmods := {"dmg": dmg, "grow": 1.0 if lv2 < 3 else 1.4, "pierce": lv2 >= 4 or pierce}
			for a in angles:
				game.spawn_player_bullet("ripple", up, Vector2(0, -300).rotated(a), rmods)
			Sfx.play("ripple", -12.0, 1.0, 0.08)
		_:
			game.spawn_player_bullet("shot", gun, Vector2(340, 0), {"dmg": dmg, "life": reach, "pierce": pierce})
			game.spawn_player_bullet("shot", up, Vector2(0, -320), {"dmg": dmg, "pierce": pierce})
			if _m("quad", false):
				for a2 in [-0.22, 0.22]:
					game.spawn_player_bullet("shot", up, Vector2(0, -300).rotated(a2), {"dmg": dmg})
			Sfx.play("shoot", -13.0, 0.9, 0.1)
	# los options escoltan y disparan hacia arriba y adelante
	for o in option_nodes:
		game.spawn_player_bullet("shot", o.position + Vector2(0, -5), Vector2(0, -320), {"dmg": dmg * 0.8})
		game.spawn_player_bullet("shot", o.position + Vector2(6, 0), Vector2(340, 0), {"dmg": dmg * 0.8, "life": reach})
	muzzle = 0.04


## MISSILE en el vehículo: misiles teledirigidos que salen hacia arriba.
func _buggy_missiles() -> void:
	var lv: int = levels["MISSILE"]
	missile_cd = (0.7 if lv < 2 else 0.5) * float(_m("missile_rate", 1.0))
	var mods := {"splash": 24.0 if lv >= 4 else 0.0}
	game.spawn_player_bullet("missile", position + Vector2(-6, -8), Vector2(-40, -120), mods)
	game.spawn_player_bullet("missile", position + Vector2(6, -8), Vector2(60, -110), mods)
	if lv >= 3:
		game.spawn_player_bullet("missile", position + Vector2(0, -10), Vector2(10, -150), mods)
		game.spawn_player_bullet("missile", position + Vector2(10, -6), Vector2(120, -40), mods)
	Sfx.play("missile", -14.0, 1.0, 0.1)


## Los options rescatados vuelan escoltando al vehículo, en escalera hacia atrás y arriba.
func _buggy_options(_delta: float) -> void:
	for i in option_nodes.size():
		var o := option_nodes[i]
		o.visible = true
		var target := position + Vector2(-16.0 - i * 14.0, -22.0 - i * 10.0 + sin(t * 3.0 + i) * 3.0)
		o.position = o.position.lerp(target, 0.25)
		o.rotation = 0.0


func _fall_in_pit() -> void:
	if shield > 0 or invuln > 0.0:
		# el escudo (o la gracia al reaparecer) te rescata con un salto
		if invuln <= 0.0:
			shield -= 1
			Sfx.play("shield_hit", -3.0)
			invuln = 0.8
		vy = -320.0
		position.y = 228.0
		Juice.shake(0.3)
		return
	Sfx.play("explode_med", -2.0, 0.7, 0.0)
	_die()


func hit() -> void:
	if not alive or invuln > 0.0 or nova > 0.0:
		return
	if shield > 0:
		shield -= 1
		shield_regen = 0.0
		invuln = 0.8
		Sfx.play("shield_hit", -3.0)
		Juice.shake(0.35)
		Juice.rumble(0.4, 0.2, 0.15)
		game.spawn_explosion(position, 0.8, "sparks")
		if levels["FORCE"] >= 4:
			game.shockwave(position, 85.0)
		return
	_die()


# ===================================================================== hiperespacio
func start_warp() -> void:
	if nova > 0.0:       # el salto termina la supernova sin penalidad
		nova = 0.0
		sprite.self_modulate = Color.WHITE
	warping = true
	warp_t = 0.0
	invuln = 99.0
	modulate.a = 1.0


func end_warp() -> void:
	warping = false
	invuln = 0.0
	sprite.scale = Vector2.ONE
	sprite.position = Vector2.ZERO


func _warp(delta: float) -> void:
	warp_t += delta
	if warp_t < 0.75:
		# carga: retrocede un poco y vibra
		position -= fwd * 22.0 * delta
		sprite.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).round()
	else:
		# salto: acelera muchísimo y se estira hacia adelante
		var k := warp_t - 0.75
		position += fwd * (160.0 + k * 1600.0) * delta
		sprite.position = Vector2.ZERO
		var stretch := 1.0 + minf(k * 12.0, 6.0)
		var thin := 1.0 / sqrt(stretch)
		sprite.scale = Vector2(stretch, thin) if is_side() else Vector2(thin, stretch)
	for i in option_nodes.size():
		var o := option_nodes[i]
		o.position = o.position.lerp(position - fwd * 14.0 * (i + 1), 0.35)


func _die() -> void:
	alive = false
	visible = false
	for o in option_nodes:
		o.visible = false
	game.on_player_killed(self)


func respawn(pos: Vector2) -> void:
	position = pos
	alive = true
	visible = true
	invuln = 2.5
	nova = 0.0
	sprite.scale = Vector2.ONE
	sprite.self_modulate = Color.WHITE
	reset_powers()
	history.clear()
	if buggy:
		set_buggy(true)


func _draw() -> void:
	if not alive:
		return
	if buggy:
		_draw_buggy()
		return
	if warping:
		_draw_warp()
		return
	if nova > 0.0:
		var hue := fmod(t * 0.9, 1.0)
		var a := 0.35 + 0.15 * sin(t * 25.0)
		draw_circle(Vector2.ZERO, NOVA_AURA * (0.85 + 0.08 * sin(t * 14.0)), Color.from_hsv(hue, 0.6, 1.0, a * 0.35))
		draw_arc(Vector2.ZERO, NOVA_AURA, 0.0, TAU, 28, Color.from_hsv(hue, 0.5, 1.0, a + 0.2), 1.5)
		for i in 6:
			var ang := t * 5.0 + TAU * i / 6.0
			draw_circle(Vector2.from_angle(ang) * NOVA_AURA, 2.0, Color("fff4c2"))
	# llama del motor: parpadea con largo aleatorio cada frame
	var back := -fwd
	var base := back * 7.0
	var flick := 3.0 + randf() * 4.0 + absf(bank) * 2.0
	draw_line(base, base + back * flick, Color("ef7d57"), 3.0)
	draw_line(base, base + back * flick * 0.6, Color("ffcd75"), 2.0)
	draw_line(base, base + back * 1.5, Color("f4f4f4"), 1.0)
	if muzzle > 0.0:
		draw_circle(fwd * 10.0, 3.0, Color("f4f4f4"))
		draw_circle(fwd * 10.0, 1.5, Color("ffcd75"))
	if shield > 0:
		var r := 12.0 + sin(t * 12.0) * 0.8
		var col := Color(0.45, 0.94, 0.97, 0.45 + 0.2 * sin(t * 20.0))
		if levels["FORCE"] >= 4:
			col = Color(1.0, 0.8, 0.46, 0.55 + 0.2 * sin(t * 20.0))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, col, 1.0)
		for i in shield:
			var a := t * 3.0 + TAU * i / maxf(1.0, shield)
			draw_rect(Rect2((Vector2.from_angle(a) * r).round() - Vector2.ONE, Vector2(2, 2)), Color("73eff7"))


## Ruedas con suspensión: cada una se apoya en el suelo que tiene debajo y gira según el avance.
func _draw_buggy() -> void:
	var lun = game.lunar
	var spin: float = float(lun.world_x) * 0.25
	for wx in WHEELS:
		var off: float = wx
		var wy := 6.0
		if on_ground:
			var gy: float = lun.ground_y(position.x + off)
			if gy < 1.0e8:
				wy = clampf(gy - position.y - 3.0, 3.0, 8.0)
		var c := Vector2(off, wy)
		draw_circle(c, 3.5, Color("1a1c2c"))
		draw_circle(c, 2.5, Color("566c86"))
		draw_line(c, c + Vector2.from_angle(spin + off) * 2.5, Color("94b0c2"), 1.0)
	if muzzle > 0.0:
		draw_circle(Vector2(13, -1), 2.5, Color("f4f4f4"))
		draw_circle(Vector2(-3, -11), 2.0, Color("ffcd75"))
	if shield > 0:
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 20, Color(0.45, 0.94, 0.97, 0.45 + 0.2 * sin(t * 20.0)), 1.0)


## Estela del salto: brillo de carga y luego líneas de luz detrás de la nave.
func _draw_warp() -> void:
	if warp_t < 0.75:
		var r := 4.0 + warp_t * 12.0
		draw_circle(-fwd * 6.0, r, Color(0.45, 0.94, 0.97, 0.25 + warp_t * 0.4))
		draw_circle(-fwd * 6.0, r * 0.5, Color(1, 1, 1, 0.6))
	else:
		var k := warp_t - 0.75
		var length := 20.0 + k * 260.0
		draw_line(-fwd * 4.0, -fwd * length, Color(0.45, 0.94, 0.97, 0.7), 5.0)
		draw_line(-fwd * 4.0, -fwd * length * 0.8, Color(1, 1, 1, 0.9), 2.0)
		for s2 in [-1.0, 1.0]:
			draw_line(side * s2 * 4.0, side * s2 * 4.0 - fwd * length * 0.6, Color(0.25, 0.65, 0.95, 0.5), 1.0)
