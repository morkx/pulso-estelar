extends Node2D
## Enemigo genérico. `kind` define stats y gráfico; `pattern` define el movimiento.
## Todo se calcula relativo a `fwd` (dirección de avance hacia el jugador), así el
## mismo enemigo funciona en niveles horizontales y verticales.

const FLASH_SHADER := preload("res://shaders/flash.gdshader")
const SpriteGen := preload("res://scripts/sprite_gen.gd")
const SHIELD_BY_SIZE := [0.0, 1.0, 3.0, 10.0, 60.0]

const KINDS := {
	"drone": {"tex": "drone", "hp": 1.0, "r": 6.0, "score": 100, "speed": 70.0, "size": 1, "fire": 0.0},
	"fighter": {"tex": "fighter", "hp": 3.0, "r": 7.0, "score": 200, "speed": 90.0, "size": 1, "fire": 2.4},
	"turret": {"tex": "turret", "hp": 10.0, "r": 8.0, "score": 500, "speed": 30.0, "size": 2, "fire": 1.5},
	"carrier": {"tex": "carrier", "hp": 45.0, "r": 14.0, "score": 3000, "speed": 24.0, "size": 3, "fire": 1.0},
	"block": {"tex": "turret", "hp": 3.0, "r": 6.0, "score": 50, "speed": 0.0, "size": 1, "fire": 0.0},
	"rock": {"tex": "turret", "hp": 1.0, "r": 6.0, "score": 150, "speed": 0.0, "size": 1, "fire": 0.0},
	"ufo": {"tex": "turret", "hp": 3.0, "r": 7.0, "score": 300, "speed": 45.0, "size": 1, "fire": 1.5},
	"wallgun": {"tex": "turret", "hp": 6.0, "r": 6.0, "score": 400, "speed": 0.0, "size": 2, "fire": 1.7},
	"tank": {"tex": "turret", "hp": 9.0, "r": 7.0, "score": 600, "speed": 0.0, "size": 2, "fire": 2.1},
	"groundtank": {"tex": "turret", "hp": 9.0, "r": 7.0, "score": 600, "speed": 0.0, "size": 2, "fire": 2.0},
	"transport": {"tex": "carrier", "hp": 24.0, "r": 12.0, "score": 1500, "speed": 26.0, "size": 3, "fire": 0.0},
	"boss": {"tex": "boss", "hp": 700.0, "r": 26.0, "score": 30000, "speed": 35.0, "size": 4, "fire": 0.0},
}

var game
var kind := "drone"
var pattern := "straight"
var params := {}
var hp := 1.0
var max_hp := 1.0
var radius := 6.0
var score_value := 100
var speed := 60.0
var size_class := 1         # 1 chico, 2 mediano, 3 grande, 4 jefe
var fire_rate := 0.0
var fwd := Vector2.DOWN     # hacia dónde avanza
var side := Vector2.RIGHT
var vel := Vector2.ZERO
var t := 0.0
var squad_id := -1
var drops_capsule := false
var dead := false
var active := false         # invulnerable hasta entrar en pantalla
var fire_timer := 1.0
var sprite: Sprite2D
var mat: ShaderMaterial
var flash := 0.0
var wobble := 0.0
var smoke_cd := 0.0
var last_hit_ms := 0

# jefe
var phase := 0
var spin := 0.0
var spin2 := 0.0
var stream_left := 0
var curtain_flip := false
var atk_timers := {}
var hover_state := 0
var captive: Sprite2D      # el option prisionero que lleva un transporte

# facción y sus rasgos
var faction := ""
var flags: Array = []
var bullet_mods := {}
var bullet_speed := 1.0
var shield_hp := 0.0
var shield_flash := 0.0
var hangar_cd := 2.5
var launched := 0
var since_hit := 9.0
var breath_phase := 0.0

# unidades de superficie
var up_vec := Vector2.UP      # hacia dónde "mira" la base (fuera de la pared)
var barrel_kick := 0.0
var side_view := false
var patrol_dir := 1.0
var lunar_bomb_cd := 2.0

# ataque especial del jefe (uno por facción)
const SPECIALS := {
	"alianza": "¡LANZA FÁSICA!", "dominio": "¡ESCUADRA DE INTERCEPTORES!", "resistencia": "¡SALVA DE MISILES!",
	"clanes": "¡EMBESTIDA DEL CLAN!", "colectivo": "¡RAYO DE ASIMILACIÓN!", "legion": "¡ENJAMBRE!",
	"corsarios": "¡ANDANADA DE CHATARRA!", "enjambre": "¡ECLOSIÓN!",
}
var special_cd := 5.0
var special_state := ""
var special_t := 0.0
var special_step := 0
var special_tick := 0.0
var beam_dir := Vector2.LEFT
var dash_from := Vector2.ZERO
var dash_target := Vector2.ZERO


func setup(p_game, p_kind: String, p_pattern: String, pos: Vector2, level_fwd: Vector2, p_params := {}) -> void:
	game = p_game
	kind = p_kind
	pattern = p_pattern
	params = p_params
	var k: Dictionary = KINDS[kind]
	hp = float(k["hp"]) * float(params.get("hp_mul", 1.0))
	max_hp = hp
	radius = k["r"]
	score_value = k["score"]
	speed = float(k["speed"]) * float(params.get("speed_mul", 1.0))
	size_class = k["size"]
	fire_rate = float(params.get("fire", k["fire"]))
	position = pos
	fwd = -level_fwd
	side = Vector2(-fwd.y, fwd.x)
	vel = fwd * speed
	sprite = Sprite2D.new()
	var tex_key := kind
	if kind == "rock" and params.get("big", false):
		tex_key = "rock_big"
		hp *= 4.0
		max_hp = hp
		radius = 9.0
		score_value = 400
		size_class = 2
	var tex: Texture2D = game.enemy_textures.get(tex_key, null)
	if tex == null:
		tex = load("res://assets/sprites/%s.png" % k["tex"])
	sprite.texture = tex
	mat = ShaderMaterial.new()
	mat.shader = FLASH_SHADER
	sprite.material = mat
	side_view = game.side_view()
	_face(fwd)
	add_child(sprite)
	fire_timer = randf_range(0.5, 1.2) * maxf(fire_rate, 0.6)
	if kind == "transport":
		_make_captive()
	_setup_faction()


func _setup_faction() -> void:
	var fmap: Dictionary = game.enemy_textures.get("factions", {})
	faction = fmap.get(kind, "")
	if faction == "" or not SpriteGen.FACTIONS.has(faction):
		return
	var f: Dictionary = SpriteGen.FACTIONS[faction]
	flags = f["flags"]
	bullet_mods = {"tint": Color(f["bullet"]), "bscale": 1.0}
	if flags.has("disruptor"):
		bullet_mods["bscale"] = 1.3
	if flags.has("plasma"):
		bullet_mods["bscale"] = 1.6
		bullet_speed = 0.75
	if flags.has("precise"):
		bullet_speed = 1.35
	if flags.has("shield"):
		shield_hp = SHIELD_BY_SIZE[size_class] * float(params.get("hp_mul", 1.0))
	breath_phase = randf() * TAU
	patrol_dir = 1.0 if randf() < 0.5 else -1.0


## Dispara una bala con el estilo de la facción (color, tamaño, velocidad, puntería).
func _bullet(pos: Vector2, vel: Vector2, extra := {}) -> void:
	var v := vel * bullet_speed
	if flags.has("scrap"):
		v = v.rotated(randf_range(-0.25, 0.25))   # torretas improvisadas: imprecisas
	var mods := bullet_mods
	if not extra.is_empty():
		mods = bullet_mods.duplicate()
		mods.merge(extra, true)
	game.spawn_enemy_bullet(pos, v, mods)
	if flags.has("multi") and size_class <= 2:
		var off := v.normalized().orthogonal() * 4.0
		game.spawn_enemy_bullet(pos + off, v, bullet_mods)
		game.spawn_enemy_bullet(pos - off, v, bullet_mods)

## El prisionero va remolcado detrás del transporte, encerrado en una jaula de energía.
func _make_captive() -> void:
	captive = Sprite2D.new()
	captive.position = -fwd * 20.0
	if game.side_view():
		captive.texture = game.player.model.get("option_tex_side", null)
		captive.flip_h = fwd.x < 0.0                # mira hacia el jugador: "¡rescatame!"
	else:
		captive.texture = game.player.model.get("option_tex", null)
		captive.rotation = (-fwd).angle() + PI / 2.0
	captive.modulate = Color(0.75, 0.75, 0.85)
	add_child(captive)
	var cage := Line2D.new()
	cage.width = 1.0
	cage.default_color = Color("73eff7")
	var c := captive.position
	for v in [Vector2(-7, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7), Vector2(-7, -7)]:
		cage.add_point(c + v)
	add_child(cage)
	for bx in [-3.0, 3.0]:
		var bar := Line2D.new()
		bar.width = 1.0
		bar.default_color = Color("73eff7")
		bar.add_point(c + Vector2(bx, -7))
		bar.add_point(c + Vector2(bx, 7))
		add_child(bar)


func captive_position() -> Vector2:
	return position + (captive.position if captive else Vector2.ZERO)


func _draw() -> void:
	# aviso de la lanza fásica y rayo de asimilación
	if special_state == "alianza" and special_t < 0.9:
		if int(special_t * 16.0) % 2 == 0:
			var k := 0.0
			while k < 400.0:
				draw_line(beam_dir * k, beam_dir * (k + 6.0), Color(1, 0.3, 0.3, 0.8), 1.0)
				k += 12.0
	if special_state == "colectivo":
		for p in game.players():
			if p.alive and not p.buggy:
				var to_p: Vector2 = p.position - position
				var a := 0.35 + 0.25 * sin(special_t * 30.0)
				draw_line(Vector2.ZERO, to_p, Color(0.65, 0.94, 0.44, a), 3.0)
				draw_line(Vector2.ZERO, to_p, Color(0.9, 1.0, 0.8, a), 1.0)
	# cañón de torretas y tanques: gira apuntando a la nave y retrocede al disparar
	if kind == "wallgun" or kind == "tank" or kind == "groundtank":
		var bd := _barrel_dir()
		var pivot := up_vec * 3.0 if pattern == "wall" or pattern == "lunar_ground" else Vector2.ZERO
		var tip := pivot + bd * (9.0 - barrel_kick * 3.0)
		draw_line(pivot, tip, Color("333c57"), 3.0)
		draw_line(pivot, tip, Color("94b0c2"), 1.0)
		if barrel_kick > 0.6:
			draw_circle(tip, 2.0, Color("ffcd75"))
	# escudo energético (Alianza): polígono tenue que se ilumina al recibir impactos
	if shield_hp > 0.0 or shield_flash > 0.0:
		var a := 0.15 + shield_flash * 0.6
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 10, Color(0.45, 0.94, 0.97, a), 1.0)
	if captive == null:
		return
	# rayo tractor que parpadea entre el transporte y la jaula
	if int(t * 20.0) % 2 == 0:
		var a := fwd * -6.0
		var b := captive.position + fwd * 7.0
		draw_line(a + side * 3.0, b + side * 5.0, Color(0.45, 0.94, 0.97, 0.6), 1.0)
		draw_line(a - side * 3.0, b - side * 5.0, Color(0.45, 0.94, 0.97, 0.6), 1.0)


func _process(delta: float) -> void:
	if captive or shield_hp > 0.0 or shield_flash > 0.0 or pattern == "wall" or pattern == "lunar_ground" or kind == "groundtank" or special_state != "":
		queue_redraw()
	shield_flash = maxf(0.0, shield_flash - delta * 5.0)
	barrel_kick = maxf(0.0, barrel_kick - delta * 6.0)
	if dead:
		if size_class == 4:   # el jefe tiembla y parpadea mientras explota
			sprite.position = Vector2(randf_range(-2, 2), randf_range(-2, 2)).round()
			mat.set_shader_parameter("flash", 1.0 if int(Time.get_ticks_msec() / 50) % 2 == 0 else 0.0)
		return
	t += delta
	_move(delta)
	_faction_update(delta)

	if not active and pattern != "boss" and game.on_screen(position, -4.0):
		active = true

	if fire_rate > 0.0 and active and pattern != "boss":
		fire_timer -= delta
		if fire_timer <= 0.0:
			fire_timer = fire_rate * randf_range(0.8, 1.25)
			_shoot()

	# feedback de daño: destello blanco + sacudida del sprite
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 14.0)
		mat.set_shader_parameter("flash", flash)
	if wobble > 0.0:
		wobble = maxf(0.0, wobble - delta * 20.0)
		sprite.position = (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * wobble).round()
	elif sprite.position != Vector2.ZERO:
		sprite.position = Vector2.ZERO

	# humo cuando está muy dañado
	if size_class >= 2 and hp < max_hp * 0.35:
		smoke_cd -= delta
		if smoke_cd <= 0.0:
			smoke_cd = 0.08
			game.spawn_explosion(position + Vector2(randf_range(-radius, radius), randf_range(-radius, radius)) * 0.6, 1.0, "smoke")

	if _wall_check(delta):
		return

	if t > 2.0 and pattern != "boss" and not game.on_screen(position, 40.0):
		game.on_enemy_escaped(self)
		dead = true
		queue_free()


## Paredes sólidas: las naves chicas que chocan explotan; las grandes no pueden atravesarlas.
## Devuelve true si la nave se estrelló.
func _wall_check(delta: float) -> bool:
	if pattern == "wall" or kind == "block" or not game.bg.has_walls:
		return false
	var lim: Vector2 = game.bg.lateral_limits(position)
	var lat: float = game.lat_of(position)
	if size_class >= 3:
		var cl := clampf(lat, lim.x + radius, lim.y - radius)
		if cl != lat:
			position = game.with_lat(position, cl)
		return false
	var r := radius * 0.7
	# Sin salida: el túnel se cerró más que la nave. Solo ahí chocan y explotan.
	if lim.y - lim.x < r * 2.0 + 2.0:
		if active:
			dead = true
			game.on_enemy_crashed(self)
			queue_free()
			return true
		return false
	# Pilotean: cerca de una pared se desvían con firmeza (más rápido que cualquier patrón de vuelo)...
	var margin := 10.0
	var safe := clampf(lat, lim.x + r + margin, lim.y - r - margin) if lim.y - lim.x > (r + margin) * 2.0 \
			else (lim.x + lim.y) * 0.5
	if not is_equal_approx(safe, lat):
		lat = move_toward(lat, safe, 180.0 * delta)
	# ...y nunca quedan metidas en la pared: se deslizan a lo largo de ella (casi sin solaparse con el dibujo).
	var rv := minf(radius * 0.9, (lim.y - lim.x) * 0.5 - 1.0)
	lat = clampf(lat, lim.x + rv, lim.y - rv)
	position = game.with_lat(position, lat)
	return false


func _faction_update(delta: float) -> void:
	since_hit += delta
	if flags.has("breath"):
		var s := 1.0 + 0.07 * sin(t * 5.0 + breath_phase)
		sprite.scale = Vector2(s, s)
	if flags.has("regen") and since_hit > 1.2 and hp < max_hp:
		# Colectivo: se regenera; parpadea en verde mientras lo hace
		hp = minf(max_hp, hp + max_hp * 0.05 * delta)
		sprite.self_modulate = Color(0.8, 1.0 + 0.3 * sin(t * 12.0), 0.8)
	elif flags.has("regen"):
		sprite.self_modulate = Color.WHITE
	if flags.has("hangar") and size_class >= 3 and active and launched < 8 and kind != "transport":
		# Dominio: los acorazados lanzan interceptores desde sus hangares
		hangar_cd -= delta
		if hangar_cd <= 0.0:
			hangar_cd = 2.5 if size_class == 4 else 3.5
			launched += 1
			var lp := position + fwd * radius * 0.6 + side * randf_range(-radius, radius) * 0.5
			game.spawn_enemy("drone", "dive", lp, {"hp_mul": float(params.get("hp_mul", 1.0))}, -1, false)
			game.spawn_explosion(lp, 0.4, "sparks")
			Sfx.play("missile", -12.0, 0.7, 0.1)


func _move(delta: float) -> void:
	match pattern:
		"straight":
			position += fwd * speed * delta
		"sine":
			var amp: float = params.get("amp", 30.0)
			var freq: float = params.get("freq", 3.0)
			position += fwd * speed * delta + side * cos(t * freq) * amp * freq * delta
		"dive":
			if t < 0.7 or not game.target_player(position).alive:
				position += vel * delta
			else:
				var pp: Vector2 = game.target_player(position).position
				var to_p := pp - position
				# sólo persigue mientras el jugador está adelante
				if to_p.dot(fwd) > 10.0:
					vel = vel.lerp(to_p.normalized() * speed * 1.9, 1.6 * delta)
				position += vel * delta
				_face(vel)
		"swoop":
			var turn: float = params.get("turn", 1.0)
			if t > 0.55 and t < 0.55 + (PI / 2.0) / 2.6:
				vel = vel.rotated(turn * 2.6 * delta)
			position += vel * delta
			_face(vel)
		"hover":
			var depth: float = game.depth_of(position)
			var stay: float = params.get("stay", 6.0)
			var target_depth: float = params.get("depth", 70.0)
			if hover_state == 0:
				position += fwd * maxf(speed, 40.0) * delta
				if depth >= target_depth:
					hover_state = 1
					t = 0.0
			elif hover_state == 1:
				position += side * sin(t * 1.4) * 14.0 * delta
				if t > stay:
					hover_state = 2
			else:
				position -= fwd * 60.0 * delta   # se retira por donde vino
		"ground":
			position += fwd * game.scroll_speed * delta
			if kind == "groundtank":
				# patrulla sobre piso firme: da la vuelta antes de caer a un hueco al vacío
				var step := side * patrol_dir * 22.0 * delta
				var probe := position + step + side * patrol_dir * 7.0
				if game.bg.is_solid(probe) and game.bg.is_solid(probe + fwd * 6.0) and game.bg.is_solid(probe - fwd * 6.0):
					position += step
				else:
					patrol_dir = -patrol_dir
		"wall":
			_wall_move(delta)
		"lunar_ground":
			_lunar_ground(delta)
		"ufo":
			_ufo(delta)
		"boss":
			_boss(delta)


## Orienta el sprite según la dirección de avance.
## Vista cenital: rotación completa. Perfil (sectores horizontales): espejado + leve cabeceo.
func _face(v: Vector2) -> void:
	if pattern == "wall" or pattern == "lunar_ground" or kind == "groundtank" or kind == "block":
		return
	if side_view:
		var going_left := v.x <= 0.0
		sprite.flip_h = going_left
		var ref := PI if going_left else 0.0
		sprite.rotation = clampf(wrapf(v.angle() - ref, -PI, PI), -0.6, 0.6)
	else:
		sprite.rotation = v.angle() - PI / 2.0


## Torretas y tanques: pegados a la superficie de la pared, siguen el relieve.
func _wall_move(delta: float) -> void:
	position += fwd * game.scroll_speed * delta
	position += fwd * float(params.get("drive", 0.0)) * delta    # los tanques se arrastran
	var lim: Vector2 = game.bg.lateral_limits(position)
	var e: int = params.get("edge", 1)
	var half := sprite.texture.get_height() * 0.5 - 2.0 if sprite.texture else 4.0
	var lat := lim.x + half if e == 0 else lim.y - half
	var prev_lat: float = game.lat_of(position)
	if active and absf(lat - prev_lat) > 14.0:
		# la superficie donde estaba montada se terminó (fin de una bifurcación): se desprende
		dead = true
		game.on_enemy_crashed(self)
		queue_free()
		return
	position = game.with_lat(position, lat)
	up_vec = game.side if e == 0 else -game.side
	sprite.rotation = up_vec.angle() + PI / 2.0
	if kind == "tank":
		var drive: float = params.get("drive", 0.0)
		var moving_dir: Vector2 = fwd * (float(game.scroll_speed) + drive)
		# las orugas miran hacia donde se arrastra el tanque
		sprite.flip_h = moving_dir.dot(up_vec.orthogonal()) < 0.0


## Rocas y tanques de la etapa lunar: apoyados en el terreno, avanzan con el scroll.
func _lunar_ground(delta: float) -> void:
	position.x -= (float(game.scroll_speed) + float(params.get("drive", 0.0))) * delta
	var gy: float = game.lunar.ground_y(position.x)
	if gy > 1.0e8:   # NO_GROUND: no hay suelo
		position.y += 140.0 * delta        # se cae al cráter
		sprite.rotation += 2.0 * delta
		return
	var half := sprite.texture.get_height() * 0.5 - 1.0 if sprite.texture else 4.0
	position.y = gy - half
	up_vec = Vector2.UP


## Naves de la etapa lunar: entran, se ponen sobre el vehículo y sueltan bombas.
func _ufo(delta: float) -> void:
	var target_y: float = params.get("y", 60.0)
	var stop_x: float = params.get("stop_x", 220.0)
	if hover_state == 0:
		position.x -= speed * 1.6 * delta
		position.y = lerpf(position.y, target_y, 2.0 * delta)
		if position.x < stop_x:
			hover_state = 1
			t = 0.0
	elif hover_state == 1:
		var px: float = float(game.target_player(position).position.x) + sin(t * 1.1 + breath_phase) * 70.0
		position.x = lerpf(position.x, clampf(px, 30.0, 300.0), 1.1 * delta)
		position.y = target_y + sin(t * 2.0 + breath_phase) * 10.0
		if t > 9.0:
			hover_state = 2
	else:
		position += Vector2(-70.0, -45.0) * delta


func _barrel_dir() -> Vector2:
	var pp: Vector2 = game.target_player(position).position
	var d := (pp - position).normalized()
	if (pattern == "wall" or pattern == "lunar_ground") and d.dot(up_vec) < 0.15:
		# no apunta "hacia adentro" de la pared: limita el ángulo
		d = (d - up_vec * (d.dot(up_vec) - 0.15)).normalized()
	return d


func _shoot() -> void:
	var p = game.target_player(position)
	if not p.alive:
		return
	var pp: Vector2 = p.position
	if position.distance_to(pp) < 48.0:
		return   # nunca disparar a quemarropa: injusto
	var dir := (pp - position).normalized()
	var spd: float = 85.0 + game.loop * 15.0
	match kind:
		"ufo":
			# bomba: cae, y al tocar el suelo abre un cráter
			_bullet(position + Vector2(0, 6), Vector2(randf_range(-12.0, 12.0), 75.0), {"bomb": true, "bscale": 1.3})
			return
		"wallgun", "tank", "groundtank":
			var bd := _barrel_dir()
			var pivot := up_vec * 3.0 if pattern == "wall" or pattern == "lunar_ground" else Vector2.ZERO
			_bullet(position + pivot + bd * 9.0, bd * spd)
			barrel_kick = 1.0
			game.spawn_explosion(position + pivot + bd * 9.0, 0.3, "sparks")
			return
		"fighter", "drone":
			_bullet(position, dir * spd)
		"turret":
			for a in [-0.25, 0.0, 0.25]:
				_bullet(position, dir.rotated(a) * spd)
		"carrier":
			for i in 12:
				_bullet(position, Vector2.from_angle(TAU * i / 12.0 + t) * 65.0)
			_bullet(position, dir * spd * 1.2)
	game.spawn_explosion(position + dir * 6.0, 0.25, "sparks")


func _boss(delta: float) -> void:
	var depth: float = game.depth_of(position)
	if phase == 0:
		position += fwd * 30.0 * delta
		if depth >= 62.0:
			phase = 1
			active = true
		return
	var ratio := hp / max_hp
	var new_phase := 1 if ratio > 0.66 else (2 if ratio > 0.33 else 3)
	if new_phase != phase:
		phase = new_phase
		game.on_boss_phase(self)

	# ataque especial de la facción: cada tantos segundos, con aviso
	special_cd -= delta
	if special_state == "" and special_cd <= 0.0:
		_start_special()
		special_cd = 7.5 if phase < 3 else 5.5
	var hold := false
	if special_state != "":
		hold = _update_special(delta)
	if hold:
		return   # durante la lanza fásica o la embestida, el jefe no hace nada más

	var lat := 0.5 + sin(t * 0.6) * 0.28
	var target: Vector2 = game.lane_point(lat, 62.0 + sin(t * 1.3) * 8.0)
	if game.is_lunar():
		# nave nodriza: sobrevuela al vehículo (así se le puede pegar desde abajo) y bombardea
		var px: float = float(game.target_player(position).position.x)
		target = Vector2(clampf(px + 30.0 + sin(t * 0.55) * 80.0, 50.0, 280.0), 52.0 + sin(t * 0.9) * 10.0)
		lunar_bomb_cd -= delta
		if lunar_bomb_cd <= 0.0:
			lunar_bomb_cd = 2.4 if phase < 3 else 1.6
			for k in 2:
				_bullet(position + Vector2(-12.0 + k * 24.0, 16.0), Vector2(randf_range(-20.0, 20.0), 80.0),
					{"bomb": true, "bscale": 1.5})
	position = position.lerp(target, 1.5 * delta)

	var pp: Vector2 = game.target_player(position).position
	var aim := (pp - position).normalized()
	var spd: float = 80.0 + game.loop * 15.0

	# ataques sorteados por el generador de niveles (uno, dos o tres según la fase)
	var attacks: Array = params.get("attacks", [["fan"], ["fan", "spiral"], ["spiral", "ring", "fan"]])
	var list: Array = attacks[clampi(phase - 1, 0, attacks.size() - 1)]
	for atk in list:
		var tm: float = float(atk_timers.get(atk, 0.8)) - delta
		if tm <= 0.0:
			tm = _boss_attack(atk, aim, spd)
		atk_timers[atk] = tm


# ===================================================================== ataques especiales
func _start_special() -> void:
	special_state = faction if SPECIALS.has(faction) else "alianza"
	special_t = 0.0
	special_step = 0
	special_tick = 0.0
	flash = 1.0
	game.spawn_popup(position + Vector2(0, -34), SPECIALS[special_state], Color("ef7d57"), 16)
	Sfx.play("alarm", -10.0, 1.7, 0.0)
	var pp: Vector2 = game.target_player(position).position
	beam_dir = (pp - position).normalized()
	dash_from = position
	dash_target = pp


## Avanza el ataque especial. Devuelve true si el jefe debe quedarse quieto mientras tanto.
func _update_special(delta: float) -> bool:
	special_t += delta
	special_tick -= delta
	var pp: Vector2 = game.target_player(position).position
	var hp_mul: float = float(params.get("hp_mul", 1.0))
	match special_state:
		"alianza":
			# lanza fásica: apunta (línea de aviso) y descarga un rayo de precisión
			if special_t < 0.9:
				beam_dir = beam_dir.slerp((pp - position).normalized(), 2.0 * delta)
				return true
			if special_t < 1.7:
				if special_tick <= 0.0:
					special_tick = 0.022
					_bullet(position + beam_dir * 20.0, beam_dir * 300.0, {"bscale": 1.2})
				return true
		"dominio":
			# escuadra de interceptores en formación + andanada lateral
			if special_step == 0:
				special_step = 1
				for k in 6:
					var off := side * (k - 2.5) * 14.0
					game.spawn_enemy("drone", "dive", position + off + fwd * 10.0, {"hp_mul": hp_mul, "speed_mul": 1.3}, -1, false)
				for k2 in 9:
					_bullet(position + side * (k2 - 4) * 10.0, fwd * 70.0, {})
				Sfx.play("missile", -6.0, 0.6, 0.0)
			if special_t < 1.0:
				return false
		"resistencia":
			# salva de misiles teledirigidos
			if special_tick <= 0.0 and special_step < 8:
				special_tick = 0.18
				special_step += 1
				var dir := (pp - position).normalized().rotated(randf_range(-1.2, 1.2))
				_bullet(position + dir * 18.0, dir * 95.0, {"seek": true, "bscale": 1.3})
				Sfx.play("missile", -10.0, 1.2, 0.1)
			if special_t < 2.0:
				return false
		"clanes":
			# embestida: se prepara, carga contra vos y explota en un anillo disruptor
			if special_t < 0.5:
				sprite.position = Vector2(randf_range(-2, 2), randf_range(-2, 2))
				return true
			if special_t < 1.1:
				position = position.move_toward(dash_target, 420.0 * delta)
				game.spawn_explosion(position - (dash_target - dash_from).normalized() * 20.0, 0.4, "trail")
				return true
			if special_step == 0:
				special_step = 1
				for k in 20:
					_bullet(position, Vector2.from_angle(TAU * k / 20.0) * 85.0, {"bscale": 1.3})
				game.spawn_explosion(position, 2.0, "sparks")
				Juice.shake(0.5)
				Sfx.play("explode_med", -4.0, 0.8, 0.0)
			if special_t < 2.2:
				position = position.lerp(dash_from, 3.0 * delta)
				return true
		"colectivo":
			# rayo de asimilación: te atrae y el jefe se repara
			if special_t < 2.6:
				for p in game.players():
					if p.alive and not p.buggy:
						var to_boss: Vector2 = position - p.position
						p.position += to_boss.normalized() * 42.0 * delta
				hp = minf(max_hp, hp + max_hp * 0.025 * delta)
				return false
		"legion":
			# enjambre de interceptores rápidos en dos alas
			if special_step == 0:
				special_step = 1
				for k in 10:
					var wing := -1.0 if k < 5 else 1.0
					var p0 := position + side * wing * (10.0 + (k % 5) * 8.0)
					game.spawn_enemy("drone", "swoop", p0, {"turn": wing, "speed_mul": 1.7, "hp_mul": hp_mul}, -1, false)
				Sfx.play("missile", -6.0, 1.5, 0.0)
			if special_t < 0.6:
				return false
		"corsarios":
			# andanada de chatarra: escopetazo lento + minas que estallan en anillo
			if special_step == 0:
				special_step = 1
				var base_dir := (pp - position).normalized()
				for k in 16:
					_bullet(position, base_dir.rotated(randf_range(-0.7, 0.7)) * randf_range(45.0, 95.0), {"bscale": randf_range(0.8, 1.4)})
				for k2 in 4:
					_bullet(position, base_dir.rotated(randf_range(-0.9, 0.9)) * 90.0, {"mine": true, "bscale": 1.6})
				Juice.shake(0.3)
				Sfx.play("explode_small", -4.0, 0.6, 0.0)
			if special_t < 0.6:
				return false
		"enjambre":
			# eclosión: huevos que se abren en criaturas + rocío de plasma
			if special_step == 0:
				special_step = 1
				for k in 5:
					var d := (pp - position).normalized().rotated((k - 2) * 0.35)
					_bullet(position + d * 16.0, d * 60.0, {"hatch": true, "bscale": 1.9})
				for k2 in 10:
					_bullet(position, Vector2.from_angle(randf() * TAU) * randf_range(40.0, 70.0), {"bscale": 1.4})
				Sfx.play("land", -2.0, 0.5, 0.0)
			if special_t < 0.6:
				return false
	special_state = ""
	sprite.position = Vector2.ZERO
	return false


## Ejecuta un ataque del jefe y devuelve cuánto esperar hasta el próximo.
func _boss_attack(atk: String, aim: Vector2, spd: float) -> float:
	var fast := phase >= 3
	match atk:
		"fan":   # abanico apuntado
			var n := 5 if not fast else 7
			for i in n:
				var a := (i - (n - 1) / 2.0) * 0.18
				_bullet(position + aim * 12.0, aim.rotated(a) * spd)
			game.spawn_explosion(position + aim * 14.0, 0.5, "sparks")
			return 1.3 if phase == 1 else 0.9
		"spiral":   # espiral de 2-3 brazos
			spin += 0.33
			var arms := 2 if not fast else 3
			for a2 in arms:
				_bullet(position, Vector2.from_angle(spin + TAU * a2 / arms) * 72.0)
			return 0.075 if not fast else 0.06
		"ring":   # anillo completo
			var n2 := 16 if not fast else 22
			for i in n2:
				_bullet(position, Vector2.from_angle(TAU * i / n2 + t) * 60.0)
			return 2.0 if not fast else 1.5
		"stream":   # ráfaga rápida directo a la nave
			if stream_left <= 0:
				stream_left = 6 if not fast else 9
			stream_left -= 1
			_bullet(position + aim * 12.0, aim * spd * 1.35)
			return 0.07 if stream_left > 0 else 1.4
		"curtain":   # cortina de balas con huecos que se alternan
			var cols := 9
			for i in cols:
				var lat := (i + (0.75 if curtain_flip else 0.25)) / cols
				var p: Vector2 = game.lane_point(lat, game.depth_of(position))
				_bullet(p, fwd * 55.0)
			curtain_flip = not curtain_flip
			return 1.7 if not fast else 1.2
		"cross":   # cruz giratoria
			spin2 += 0.19
			for k in 4:
				_bullet(position, Vector2.from_angle(spin2 + k * PI / 2.0) * 70.0)
			return 0.13 if not fast else 0.09
	return 1.0


func take_hit(dmg: float, at: Vector2) -> void:
	if not active or dead:
		return
	since_hit = 0.0
	if shield_hp > 0.0:
		shield_hp -= dmg
		shield_flash = 1.0
		game.spawn_explosion(at, 0.2, "sparks")
		Sfx.play("shield_hit", -18.0, 1.7, 0.1)
		return
	hp -= dmg
	flash = 1.0
	wobble = 2.0 if size_class < 4 else 1.2
	game.on_enemy_hit(self, at)
	if hp <= 0.0:
		die()


func die() -> void:
	if dead:
		return
	dead = true
	if size_class == 4:
		game.on_boss_killed(self)   # main.gd hace la secuencia y luego lo libera
	else:
		game.on_enemy_killed(self)
		queue_free()
