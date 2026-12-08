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
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	position += inp * speed() * delta
	position.x = clampf(position.x, 8.0, MAX_X - 8.0)
	position.y = clampf(position.y, 8.0, MAX_Y - 8.0)

	# paredes sólidas: no se pueden atravesar y chocarlas es explotar
	# (el escudo absorbe el choque; tras reaparecer, unos instantes de gracia)
	if game.bg.has_walls:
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
	if Input.is_action_pressed("fire"):
		if fire_cd <= 0.0:
			_fire()
		if levels["MISSILE"] > 0 and missile_cd <= 0.0:
			_missiles()

	modulate.a = 0.3 if (invuln > 0.0 and int(t * 20.0) % 2 == 0) else 1.0
	queue_redraw()


func _sources() -> Array[Vector2]:
	var srcs: Array[Vector2] = [position]
	for o in option_nodes:
		srcs.append(o.position)
	return srcs


func _fire() -> void:
	var rate: float = float(_m("rate", 1.0))
	var dmg: float = float(_m("dmg", 1.0))
	var sspd: float = float(_m("shot_speed", 1.0))
	var jit: float = float(_m("jitter", 0.0))
	var pierce: bool = _m("pierce", false)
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
	muzzle = 0.04


func _missiles() -> void:
	var lv: int = levels["MISSILE"]
	missile_cd = (0.6 if lv < 2 else 0.4) * float(_m("missile_rate", 1.0))
	var mods := {"splash": 24.0 if lv >= 4 else 0.0}
	for sgn in [-1.0, 1.0]:
		game.spawn_player_bullet("missile", position + side * 6.0 * sgn, side * 70.0 * sgn + fwd * 60.0, mods)
		if lv >= 3:
			game.spawn_player_bullet("missile", position + side * 10.0 * sgn - fwd * 4.0, side * 110.0 * sgn + fwd * 20.0, mods)
	Sfx.play("missile", -14.0, 1.0, 0.1)


## Activa un power-up de la barra. Devuelve false si ya está al máximo.
func apply_power(slot: String) -> bool:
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
	if shield > 0:
		hit()   # el escudo absorbe el golpe (y te da un instante de invulnerabilidad)
		Sfx.play("explode_small", -8.0, 0.7, 0.1)
		return
	Sfx.play("explode_med", -2.0, 0.8, 0.0)
	hit()


func hit() -> void:
	if not alive or invuln > 0.0:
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
	alive = false
	visible = false
	for o in option_nodes:
		o.visible = false
	game.on_player_killed()


func respawn(pos: Vector2) -> void:
	position = pos
	alive = true
	visible = true
	invuln = 2.5
	reset_powers()
	history.clear()


func _draw() -> void:
	if not alive:
		return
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
