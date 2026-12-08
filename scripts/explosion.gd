extends Node2D
## Explosión 100% procedural, en capas (de atrás hacia adelante):
##   humo → escombros → bolas de fuego → chispas → brasas que titilan
## más un destello blanco inicial y una onda expansiva.
## `power` escala todo: 0.3 = chispazo, 1 = enemigo chico, 2.5 = grande, 5 = jefe.
## modos: "full", "sparks" (impactos), "trail" (estela de misil), "smoke" (enemigo dañado)

const C_WHITE := Color("f4f4f4")
const C_YELLOW := Color("ffcd75")
const C_ORANGE := Color("ef7d57")
const C_RED := Color("b13e53")
const C_PURPLE := Color("5d275d")
const C_SMOKE := Color("333c57")
const C_DEBRIS := Color("566c86")

enum { SPARK, FIRE, EMBER, DEBRIS, SMOKE }

var power := 1.0
var mode := "full"
var drift := Vector2.ZERO   # el scroll arrastra los restos
var t := 0.0
var duration := 0.5
var parts: Array = []       # [pos, vel, life, max_life, size, type, seed]


func setup(pos: Vector2, p_power: float, p_drift: Vector2, p_mode := "full") -> void:
	position = pos
	power = p_power
	drift = p_drift
	mode = p_mode
	var sp := sqrt(power)
	match mode:
		"trail":
			_add(Vector2.ZERO, Vector2.ZERO, 0.18, 2.0, FIRE)
			_add(Vector2.ZERO, Vector2.ZERO, 0.35, 2.5, SMOKE)
		"smoke":
			_add(Vector2.ZERO, Vector2(randf_range(-8, 8), randf_range(-8, 8)), 0.6, 3.0, SMOKE)
			if randf() < 0.5:
				_add(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * 40.0, 0.3, 1.0, EMBER)
		"sparks":
			for i in int(5 + 6 * power):
				_add(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(60, 170) * sp, randf_range(0.08, 0.22), 1.0, SPARK)
		_:
			for i in int(10 + 10 * power):
				_add(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(80, 240) * sp, randf_range(0.12, 0.35), 1.0, SPARK)
			for i in int(3 + 3 * power):
				var off := Vector2.from_angle(randf() * TAU) * randf_range(0, 5) * power
				_add(off, off * 3.0, randf_range(0.25, 0.5) * sp, randf_range(4, 8) * sp, FIRE)
			for i in int(6 + 8 * power):
				_add(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(20, 90) * sp, randf_range(0.6, 1.5), 1.0, EMBER)
			if power >= 1.5:
				for i in int(3 * power):
					_add(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(40, 120), randf_range(0.5, 1.0), randf_range(2, 3), DEBRIS)
			for i in int(1 + 2 * power):
				_add(Vector2.from_angle(randf() * TAU) * 3.0 * power, Vector2.ZERO, randf_range(0.6, 1.1) * sp, 4.0 * sp, SMOKE)
	for p in parts:
		duration = maxf(duration, p[3])
	duration += 0.05


func _add(pos: Vector2, vel: Vector2, life: float, size: float, type: int) -> void:
	parts.append([pos, vel, life, life, size, type, randf() * 10.0])


func _process(delta: float) -> void:
	t += delta
	for p in parts:
		if p[2] <= 0.0:
			continue
		p[2] -= delta
		match p[5]:
			SPARK:
				p[1] *= pow(0.015, delta)
			FIRE:
				p[1] *= pow(0.05, delta)
			EMBER:
				p[1] *= pow(0.35, delta)
			DEBRIS:
				p[1] *= pow(0.4, delta)
			SMOKE:
				p[4] += 7.0 * delta * sqrt(power)
		p[0] += (p[1] + drift) * delta
	if t > duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if mode == "full":
		# destello inicial (2-3 frames)
		if t < 0.05:
			draw_circle(Vector2.ZERO, (5.0 + t * 220.0) * power, C_WHITE)
		# onda expansiva
		if t < 0.32:
			var k := t / 0.32
			var e := 1.0 - pow(1.0 - k, 3.0)
			var r := lerpf(4.0, 30.0, e) * sqrt(power)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(C_WHITE, 1.0 - k), maxf(1.0, 3.0 * (1.0 - k) * sqrt(power)))
	for layer in [SMOKE, DEBRIS, FIRE, SPARK, EMBER]:
		for p in parts:
			if p[5] != layer or p[2] <= 0.0:
				continue
			var r: float = p[2] / p[3]   # 1 = recién nacida, 0 = muerta
			var pos: Vector2 = p[0]
			match layer:
				SMOKE:
					draw_circle(pos, p[4], Color(C_SMOKE, 0.55 * r))
				DEBRIS:
					var c := C_DEBRIS if r < 0.5 else C_ORANGE
					draw_rect(Rect2(pos.round(), Vector2(p[4], p[4])), c)
				FIRE:
					var s: float = p[4] * (0.35 + 0.65 * r)
					draw_circle(pos, s, _fire_color(r))
					draw_circle(pos - Vector2(s, s) * 0.25, s * 0.55, _fire_color(minf(1.0, r + 0.25)))
				SPARK:
					var v: Vector2 = p[1]
					var tail := v * 0.035
					var c2 := C_WHITE if r > 0.6 else (C_YELLOW if r > 0.3 else C_ORANGE)
					draw_line(pos, pos - tail, c2, 1.0)
				EMBER:
					# titilan: el "brillito" que acompaña al chisporroteo del sonido
					if fmod(t * 22.0 + p[6], 1.0) > 0.35:
						var c3 := C_YELLOW if r > 0.5 else (C_ORANGE if r > 0.2 else C_RED)
						draw_rect(Rect2(pos.round(), Vector2.ONE), c3)


func _fire_color(r: float) -> Color:
	if r > 0.85:
		return C_WHITE
	if r > 0.62:
		return C_YELLOW
	if r > 0.38:
		return C_ORANGE
	if r > 0.18:
		return C_RED
	return C_PURPLE
