extends Node2D
## Proyectil genérico (del jugador o enemigo). Las colisiones las resuelve main.gd.

const DEFS := {
	"shot": {"tex": "shot", "r": 4.0, "len": 0.0, "dmg": 1.0, "pierce": false},
	"ripple": {"tex": "ripple", "r": 5.0, "len": 0.0, "dmg": 1.0, "pierce": false},
	"laser": {"tex": "laser", "r": 3.0, "len": 22.0, "dmg": 0.6, "pierce": true},
	"missile": {"tex": "missile", "r": 4.0, "len": 0.0, "dmg": 2.5, "pierce": false},
	"enemy": {"tex": "ebullet", "r": 2.5, "len": 0.0, "dmg": 1.0, "pierce": false},
}

var game
var kind := "shot"
var vel := Vector2.ZERO
var radius := 3.0
var length := 0.0
var damage := 1.0
var pierce := false
var homing := false
var hostile := false
var dead := false
var life := 4.0
var hit_ids := {}
var sprite: Sprite2D
var t := 0.0
var trail_cd := 0.0
var splash := 0.0     # daño en área al impactar (misiles nivel 4)
var grow := 1.0       # crecimiento del ripple
var base_scale := 1.0 # balas enemigas: tamaño según facción
var bomb := false     # bombas de la etapa lunar: abren cráteres
var seek := false     # misil enemigo teledirigido (Resistencia)
var mine := false     # mina que estalla en anillo (Corsarios)
var hatch := false    # huevo que eclosiona (Enjambre)
var tint := Color.WHITE


func setup(p_game, p_kind: String, pos: Vector2, p_vel: Vector2, mods := {}) -> void:
	game = p_game
	kind = p_kind
	position = pos
	vel = p_vel
	var d: Dictionary = DEFS[kind]
	radius = d["r"]
	length = d["len"]
	damage = d["dmg"]
	pierce = d["pierce"]
	homing = kind == "missile"
	hostile = kind == "enemy"
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % d["tex"])
	sprite.rotation = vel.angle()
	add_child(sprite)
	# modificadores según el nivel del power-up
	damage *= float(mods.get("dmg", 1.0))
	if mods.get("pierce", false):
		pierce = true
	splash = mods.get("splash", 0.0)
	bomb = mods.get("bomb", false)
	seek = mods.get("seek", false)
	mine = mods.get("mine", false)
	hatch = mods.get("hatch", false)
	if mods.has("tint"):
		tint = mods["tint"]
	if seek or mine or hatch:
		life = 6.0
	if mods.has("life"):
		life = mods["life"]
	grow = mods.get("grow", 1.0)
	var thick: float = mods.get("thick", 1.0)
	var len_mul: float = mods.get("len_mul", 1.0)
	if kind == "laser":
		length *= len_mul
		radius *= thick
		sprite.scale = Vector2(len_mul, thick)
	if splash > 0.0:
		sprite.scale = Vector2(1.4, 1.4)
	if kind == "ripple":
		sprite.scale = Vector2(0.6, 0.6)
	if hostile and not mods.has("tint"):
		base_scale = mods.get("bscale", 1.0)
	if hostile and mods.has("tint"):
		sprite.texture = load("res://assets/sprites/ebullet_w.png")
		sprite.modulate = mods["tint"]
		base_scale = mods.get("bscale", 1.0)
		radius *= base_scale


func _process(delta: float) -> void:
	if dead:
		return
	t += delta
	life -= delta
	if homing:
		var target = game.nearest_enemy(position)
		if target != null:
			var tpos: Vector2 = target.position
			var desired: float = (tpos - position).angle()
			var na := rotate_toward(vel.angle(), desired, 5.5 * delta)
			vel = Vector2.from_angle(na) * minf(vel.length() + 420.0 * delta, 320.0)
		else:
			vel = vel.normalized() * minf(vel.length() + 420.0 * delta, 320.0)
		trail_cd -= delta
		if trail_cd <= 0.0:
			trail_cd = 0.03
			game.spawn_explosion(position - vel.normalized() * 4.0, 0.3, "trail")
	if hostile and (seek or mine or hatch):
		_special_bullet(delta)
		if dead:
			return
	position += vel * delta
	sprite.rotation = vel.angle()
	if kind == "ripple":
		var s := minf(1.7 * grow, 0.6 + t * 4.5 * grow)
		sprite.scale = Vector2(s, s)
		radius = 5.0 * s
	elif hostile:
		# pulsan para que siempre se lean contra el fondo
		var s2 := (1.0 + 0.18 * sin(t * 30.0)) * base_scale
		sprite.scale = Vector2(s2, s2)
	if life <= 0.0 or not game.on_screen(position, 24.0):
		kill()


func segment() -> Array:
	var d := vel.normalized() * length * 0.5
	return [position - d, position + d]


func kill() -> void:
	if dead:
		return
	dead = true
	queue_free()



## Balas de los ataques especiales de los jefes.
func _special_bullet(delta: float) -> void:
	if seek and t < 1.8:
		var tgt: Vector2 = game.target_player(position).position
		var na := rotate_toward(vel.angle(), (tgt - position).angle(), 2.4 * delta)
		vel = Vector2.from_angle(na) * vel.length()
		if int(t * 30.0) % 3 == 0:
			game.spawn_explosion(position, 0.2, "trail")
	elif mine:
		vel *= pow(0.25, delta)
		if t > 1.4:
			for k in 8:
				game.spawn_enemy_bullet(position, Vector2.from_angle(TAU * k / 8.0) * 70.0, {"tint": tint})
			game.spawn_explosion(position, 0.8, "sparks")
			Sfx.play("explode_small", -10.0, 1.3, 0.1)
			kill()
	elif hatch:
		vel *= pow(0.4, delta)
		if t > 1.1:
			game.spawn_enemy("drone", "dive", position, {"speed_mul": 1.2}, -1, false)
			game.spawn_explosion(position, 0.6, "smoke")
			Sfx.play("land", -8.0, 1.4, 0.1)
			kill()
