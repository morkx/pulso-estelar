extends Node2D
## Objetos recogibles:
##  "capsule" : cápsula de poder (avanza el cursor de la barra de power-ups). Imán al acercarse.
##  "gem"     : puntos (salen al cancelar balas enemigas). Vuelan solas hacia la nave.
##  "powerdown": cápsula violeta con un "−": te quita un nivel de power-up. Sin imán: hay que esquivarla.

var game
var kind := "capsule"
var t := 0.0
var dead := false
var vel := Vector2.ZERO
var radius := 7.0
var sprite: Sprite2D


func setup(p_game, p_kind: String, pos: Vector2, p_vel := Vector2.ZERO) -> void:
	game = p_game
	kind = p_kind
	position = pos
	vel = p_vel
	sprite = Sprite2D.new()
	if kind == "option":
		if game.side_view():
			sprite.texture = game.player.model.get("option_tex_side", null)
		else:
			sprite.texture = game.player.model.get("option_tex", null)
			sprite.rotation = game.fwd.angle() + PI / 2.0
	elif kind == "powerdown":
		sprite.texture = load("res://assets/sprites/capsule.png")
		sprite.modulate = Color(0.7, 0.55, 1.5)        # violeta: distinto de la cápsula naranja
	else:
		sprite.texture = load("res://assets/sprites/%s.png" % kind)
	add_child(sprite)
	radius = 5.0 if kind == "gem" else (3.0 if kind == "powerdown" else 8.0)


func _process(delta: float) -> void:
	if dead:
		return
	t += delta
	var p = game.target_player(position)
	if (kind == "capsule" or kind == "powerdown") and game.is_lunar():
		_lunar_capsule(delta)
	elif kind == "powerdown":
		# flota a la deriva con un vaivén (no la atrae el imán)
		vel = vel.lerp(-game.fwd * game.scroll_speed * 0.5 + game.side * sin(t * 2.5) * 22.0, 2.0 * delta)
		var sp := 1.0 + 0.15 * sin(t * 7.0)
		sprite.scale = Vector2(sp, sp)
		sprite.rotation = sin(t * 3.0) * 0.3
		if t > 1.0 and not game.on_screen(position, 20.0):
			kill()
	elif kind == "capsule":
		var drift: Vector2 = -game.fwd * game.scroll_speed * 0.6
		var pp: Vector2 = p.position
		if p.alive and position.distance_to(pp) < float(game.magnet_radius):
			vel = vel.lerp((pp - position).normalized() * 170.0, 5.0 * delta)
		else:
			vel = vel.lerp(drift, 2.0 * delta)
		var s := 1.0 + 0.12 * sin(t * 10.0)
		sprite.scale = Vector2(s, s)
		if t > 1.0 and not game.on_screen(position, 20.0):
			kill()
	elif kind == "option":
		# el prisionero liberado: titubea, gira y vuela a sumarse a tu formación
		if t < 0.6:
			vel *= pow(0.05, delta)
			sprite.rotation += delta * 14.0 * (0.6 - t)
		elif p.alive:
			var tp: Vector2 = p.position
			vel = vel.lerp((tp - position).normalized() * 220.0, 3.0 * delta)
			var target_rot: float = 0.0 if game.side_view() else vel.angle() + PI / 2.0
			sprite.rotation = lerp_angle(sprite.rotation, target_rot, 8.0 * delta)
		if int(t * 30.0) % 3 == 0:
			game.spawn_explosion(position, 0.2, "trail")
		if t > 8.0:
			kill()
	else:
		if t < 0.3:
			vel *= pow(0.04, delta)
		elif p.alive:
			var ppos: Vector2 = p.position
			var dir := (ppos - position).normalized()
			vel = vel.lerp(dir * 400.0, 6.0 * delta)
		sprite.rotation += delta * 9.0
		if t > 5.0:
			kill()
	if not ((kind == "capsule" or kind == "powerdown") and game.is_lunar()):
		position += vel * delta
	queue_redraw()


## Etapa lunar: la cápsula cae con gravedad, rebota en el suelo y viaja con el terreno,
## así el vehículo la junta pasando por encima (o saltando si viene alta). El imán sigue andando.
func _lunar_capsule(delta: float) -> void:
	var p = game.target_player(position)
	var pp: Vector2 = p.position
	if kind == "capsule" and p.alive and position.distance_to(pp) < float(game.magnet_radius):
		vel = vel.lerp((pp - position).normalized() * 190.0, 6.0 * delta)
		position += vel * delta
	else:
		var gy: float = game.lunar.ground_y(position.x)
		vel.y += 260.0 * delta
		vel.x = lerpf(vel.x, 0.0, 2.0 * delta)
		position.x += (vel.x - float(game.scroll_speed)) * delta
		position.y += vel.y * delta
		if gy < 1.0e8 and position.y >= gy - 6.0:
			position.y = gy - 6.0
			vel.y = -vel.y * 0.35 if absf(vel.y) > 40.0 else 0.0   # rebote
	var s := 1.0 + 0.12 * sin(t * 10.0)
	sprite.scale = Vector2(s, s)
	queue_redraw()
	if t > 1.0 and not game.on_screen(position, 20.0):
		kill()


func _draw() -> void:
	if kind == "option":
		draw_arc(Vector2.ZERO, 9.0 + sin(t * 12.0), 0.0, TAU, 16, Color(0.45, 0.94, 0.97, 0.7), 1.0)
	if kind == "powerdown":
		draw_circle(Vector2.ZERO, 8.0 + sin(t * 7.0), Color(0.6, 0.25, 0.85, 0.25))
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, Color(0.75, 0.45, 1.0, 0.5 + 0.3 * sin(t * 9.0)), 1.0)
		var off := Vector2(0, -12) if game.fwd.x != 0.0 else Vector2(-12, 0)
		draw_rect(Rect2(off + Vector2(-3, -1), Vector2(6, 2)), Color("f4f4f4"))   # el "−"
	if kind == "capsule":
		draw_circle(Vector2.ZERO, 8.0 + sin(t * 10.0), Color(0.94, 0.49, 0.34, 0.22))
		if fmod(t, 0.5) < 0.12:
			draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 16, Color(1, 0.8, 0.46, 0.8), 1.0)


func kill() -> void:
	if dead:
		return
	dead = true
	queue_free()
