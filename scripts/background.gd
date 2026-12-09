extends Node2D
## PAISAJE PROCEDURAL — todo sale de la semilla del nivel (FastNoiseLite + RNG).
##  "organic" : paredes de carne generadas con ruido, que laten, con venas
##  "plating" : fortaleza armada por celdas (placas, bloques, luces y huecos al vacío)
##  "space"   : estrellas en 3 capas, nebulosas y asteroides poligonales que giran
##  "magma"   : ríos de lava animados, brasas y paredes de roca con borde incandescente
## Las paredes tienen COLISIÓN: ver lateral_limits().

const SW := 320.0
const SH := 240.0
const PLAY_H := 222.0
const CELL := 16.0

var fwd := Vector2.UP
var style := "space"
var speed := 40.0
var scroll := 0.0
var t := 0.0
var has_walls := false
var wall_base := 8.0
var wall_amp := 26.0
var wall_color := Color("5d275d")
var wall_light := Color("b13e53")
var accent := Color("41a6f6")
var bg_color := Color("1a1c2c")
var star_colors: Array = [Color("333c57"), Color("566c86"), Color("94b0c2")]

var noise := FastNoiseLite.new()      # paredes
var noise2 := FastNoiseLite.new()     # celdas de la fortaleza / lava
var stars: Array = []                 # [Vector2, capa]
var nebula: Array = []                # [Vector2, radio, Color]
var asteroids: Array = []             # [u_mundo, lateral, radio, PackedVector2Array, giro, vel_giro]
var tile: Texture2D


func setup(level: Dictionary, p_fwd: Vector2) -> void:
	fwd = p_fwd
	style = level["bg"]
	speed = level["scroll"]
	wall_color = Color(level.get("wall", "5d275d"))
	wall_light = Color(level.get("wall_light", "b13e53"))
	accent = Color(level.get("accent", "41a6f6"))
	bg_color = Color(level.get("bg_color", "1a1c2c"))
	scroll = 0.0
	var sd: int = level.get("seed", 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd + 1234

	noise.seed = sd
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = rng.randf_range(0.006, 0.011)
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise2.seed = sd + 77
	noise2.noise_type = FastNoiseLite.TYPE_VALUE if style == "plating" else FastNoiseLite.TYPE_SIMPLEX
	noise2.frequency = 0.18 if style == "plating" else 0.05
	noise2.fractal_type = FastNoiseLite.FRACTAL_NONE if style == "plating" else FastNoiseLite.FRACTAL_FBM

	has_walls = style == "organic" or style == "magma"
	wall_base = 6.0 if style == "organic" else 10.0
	wall_amp = rng.randf_range(22.0, 30.0)

	star_colors = [Color("333c57"), Color("566c86"), Color("94b0c2")]
	if style == "magma":
		star_colors = [Color("b13e53"), Color("ef7d57"), Color("ffcd75")]   # brasas

	stars.clear()
	for i in 90:
		stars.append([Vector2(rng.randf() * SW, rng.randf() * SH), rng.randi() % 3])
	nebula.clear()
	for i in 6:
		var c := Color("5d275d") if i % 2 == 0 else Color("29366f")
		nebula.append([Vector2(rng.randf() * SW, rng.randf() * SH), rng.randf_range(20.0, 55.0), c])

	asteroids.clear()
	if style == "space":
		var u := 200.0
		while u < speed * 150.0:
			var r := rng.randf_range(5.0, 16.0)
			var pts := PackedVector2Array()
			var nv := rng.randi_range(7, 11)
			for k in nv:
				pts.append(Vector2.from_angle(TAU * k / nv) * r * rng.randf_range(0.7, 1.15))
			asteroids.append([u, rng.randf_range(10.0, _lat_total() - 10.0), r, pts,
				rng.randf() * TAU, rng.randf_range(-1.5, 1.5)])
			u += rng.randf_range(40.0, 140.0)

	tile = load("res://assets/sprites/tile_plate.png")
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


# ------------------------------------------------------------- geometría
func _horizontal() -> bool:
	return fwd.x != 0.0


func _along_total() -> float:
	return SW if _horizontal() else PLAY_H


func _lat_total() -> float:
	return PLAY_H if _horizontal() else SW


## coordenada "de mundo" sobre el eje de scroll para una coordenada de pantalla
func _wu(u_screen: float) -> float:
	return u_screen + scroll if _horizontal() else u_screen - scroll


func _thick(wu: float, edge: int) -> float:
	var n := noise.get_noise_2d(wu, edge * 731.0) * 0.5 + 0.5
	var th := wall_base + n * wall_amp
	if style == "organic":
		th += sin(t * 3.0 + wu * 0.05) * 1.0   # late
	return th


## ¿Hay piso firme en p? En la fortaleza, los huecos al vacío no lo son.
func is_solid(p: Vector2) -> bool:
	if style != "plating":
		return false
	var u := p.x if _horizontal() else p.y
	var lat := p.y if _horizontal() else p.x
	if lat < 0.0 or lat >= _lat_total():
		return false
	var i := int(floor(_wu(u) / CELL))
	var j := int(floor(lat / CELL))
	return noise2.get_noise_2d(i, j) >= -0.3


## Límites laterales libres (mín, máx) en la posición p. Sin paredes = toda la pantalla.
func lateral_limits(p: Vector2) -> Vector2:
	if not has_walls:
		return Vector2(0.0, _lat_total())
	var u := p.x if _horizontal() else p.y
	var wu := _wu(u)
	return Vector2(_thick(wu, 0), _lat_total() - _thick(wu, 1))


# ------------------------------------------------------------- animación
func _process(delta: float) -> void:
	t += delta
	scroll += speed * delta
	for s in stars:
		var p: Vector2 = s[0]
		var layer: int = s[1]
		var v := -fwd * speed * (0.35 + layer * 0.55) * 1.4
		if style == "magma":
			v = -fwd * speed * (0.6 + layer * 0.3) + Vector2(sin(t * 2.0 + p.y * 0.1) * 10.0, 0.0)
		p += v * delta
		s[0] = Vector2(fposmod(p.x, SW), fposmod(p.y, SH))
	for n in nebula:
		var q: Vector2 = n[0]
		q -= fwd * speed * 0.15 * delta
		n[0] = Vector2(fposmod(q.x + 60.0, SW + 120.0) - 60.0, fposmod(q.y + 60.0, SH + 120.0) - 60.0)
	queue_redraw()


# ------------------------------------------------------------- dibujo
func _draw() -> void:
	match style:
		"space":
			_draw_nebula()
			_draw_stars()
			_draw_asteroids()
		"organic":
			_draw_stars()
			_draw_walls()
		"plating":
			_draw_stars()
			_draw_fortress()
		"magma":
			_draw_lava()
			_draw_stars()
			_draw_walls()
		"lunar":
			_draw_stars()      # el relieve lunar lo dibuja lunar.gd


func _draw_stars() -> void:
	for s in stars:
		var layer: int = s[1]
		var p: Vector2 = s[0]
		var c: Color = star_colors[layer]
		if style == "magma":
			if fmod(t * 9.0 + p.x, 1.0) < 0.3:
				continue   # brasas que titilan
			draw_rect(Rect2(p.floor(), Vector2.ONE), c)
		elif layer == 2:
			draw_line(p, p + fwd * 3.0, c, 1.0)
		else:
			draw_rect(Rect2(p.floor(), Vector2.ONE), c)


func _draw_nebula() -> void:
	for n in nebula:
		var c: Color = n[2]
		draw_circle(n[0], n[1], Color(c, 0.18))
		draw_circle(n[0], n[1] * 0.6, Color(c, 0.18))


func _draw_asteroids() -> void:
	var h := _horizontal()
	for a in asteroids:
		var su: float = a[0] - scroll   # coordenada de pantalla sobre el eje de avance
		if not h:
			su = PLAY_H - su
		var r: float = a[2]
		if su < -r * 2.0 or su > _along_total() + r * 2.0:
			continue
		var center := Vector2(su, a[1]) if h else Vector2(a[1], su)
		var rot: float = a[4] + t * float(a[5])
		var pts := PackedVector2Array()
		var src: PackedVector2Array = a[3]
		for v in src:
			pts.append(center + v.rotated(rot))
		draw_colored_polygon(pts, Color("333c57"))
		var inner := PackedVector2Array()
		for v in src:
			inner.append(center + (v * 0.65).rotated(rot) + Vector2(-1, -1))
		draw_colored_polygon(inner, Color("566c86"))
		pts.append(pts[0])
		draw_polyline(pts, Color("1a1c2c"), 1.0)


func _draw_walls() -> void:
	var h := _horizontal()
	var length := _along_total()
	var lat := _lat_total()
	var step := 4.0
	var glow := wall_light
	if style == "magma":
		glow = wall_light.lerp(Color("ffcd75"), 0.5 + 0.5 * sin(t * 6.0))
	var u := 0.0
	while u < length + step:
		var wu := _wu(u)
		var th1 := _thick(wu, 0)
		var th2 := _thick(wu, 1)
		var spot := posmod(int(floor(wu / step)), 6) == 0
		if h:
			draw_rect(Rect2(u, 0, step, th1), wall_color)
			draw_rect(Rect2(u, th1 - 2.0, step, 2.0), glow)
			draw_rect(Rect2(u, lat - th2, step, th2), wall_color)
			draw_rect(Rect2(u, lat - th2, step, 2.0), glow)
			if spot:
				draw_rect(Rect2(u + 1, th1 * 0.45, 2, 2), glow)
				draw_rect(Rect2(u + 1, lat - th2 * 0.5, 2, 2), glow)
		else:
			draw_rect(Rect2(0, u, th1, step), wall_color)
			draw_rect(Rect2(th1 - 2.0, u, 2.0, step), glow)
			draw_rect(Rect2(lat - th2, u, th2, step), wall_color)
			draw_rect(Rect2(lat - th2, u, 2.0, step), glow)
			if spot:
				draw_rect(Rect2(th1 * 0.45, u + 1, 2, 2), glow)
				draw_rect(Rect2(lat - th2 * 0.5, u + 1, 2, 2), glow)
		u += step


func _draw_fortress() -> void:
	# celdas de 16 px; tipo según ruido: hueco / placa / bloque elevado / luces
	var h := _horizontal()
	var lat_cells := int(ceil(_lat_total() / CELL))
	var w0 := _wu(0.0)
	var w1 := _wu(_along_total())
	var i0 := int(floor(minf(w0, w1) / CELL)) - 1
	var i1 := int(floor(maxf(w0, w1) / CELL)) + 1
	for i in range(i0, i1 + 1):
		var su := i * CELL - scroll if h else i * CELL + scroll   # pantalla
		for j in lat_cells:
			var v := noise2.get_noise_2d(i, j)
			var pos := Vector2(su, j * CELL) if h else Vector2(j * CELL, su)
			var rect := Rect2(pos, Vector2(CELL, CELL))
			if v < -0.3:
				# hueco al espacio: borde oscuro
				draw_rect(rect, Color(0, 0, 0, 0.35))
				continue
			var region := Rect2(float(posmod(i, 2)) * CELL, float(posmod(j, 2)) * CELL, CELL, CELL)
			draw_texture_rect_region(tile, rect, region)
			if v > 0.25 and v <= 0.5:
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(12, 12)), Color("566c86"))
				draw_rect(Rect2(pos + Vector2(2, 2), Vector2(12, 2)), Color("94b0c2"))
				draw_rect(Rect2(pos + Vector2(2, 14), Vector2(12, 2)), Color("1a1c2c"))
			elif v > 0.5:
				var on := fmod(t * 2.0 + float(i * 7 + j * 3) * 0.37, 1.0) < 0.5
				draw_rect(Rect2(pos + Vector2(6, 6), Vector2(4, 4)), accent if on else Color("29366f"))
	draw_rect(Rect2(0, 0, SW, SH), Color(0, 0, 0, 0.28))   # que resalten las balas


func _draw_lava() -> void:
	# ríos de lava: ruido muestreado en celdas de 8 px, desplazado con el tiempo
	var h := _horizontal()
	var c8 := 8.0
	var na := int(ceil(_along_total() / c8)) + 1
	var nl := int(ceil(_lat_total() / c8))
	var off := fposmod(scroll, c8)
	var cols := [Color("5d275d"), Color("b13e53"), Color("ef7d57"), Color("ffcd75")]
	for a in na:
		var su := a * c8 - off if h else a * c8 + off - c8
		var wu := _wu(su)
		for l in nl:
			var v := noise2.get_noise_2d(wu * 0.9, l * c8 + t * 12.0)
			if v < 0.05:
				continue
			var k := clampi(int((v - 0.05) * 9.0), 0, 3)
			var pos := Vector2(su, l * c8) if h else Vector2(l * c8, su)
			draw_rect(Rect2(pos, Vector2(c8, c8)), cols[k])
