extends Node2D
## PAISAJE PROCEDURAL — todo sale de la semilla del nivel (FastNoiseLite + RNG).
##  "organic" : paredes de carne generadas con ruido, que laten, con venas
##  "plating" : fortaleza armada por celdas (placas, bloques, luces y huecos al vacío)
##  "space"   : estrellas en 3 capas, nebulosas y asteroides poligonales que giran
##  "magma"   : ríos de lava animados, brasas y paredes de roca con borde incandescente
## Las paredes tienen COLISIÓN: ver lateral_limits().

const SpriteGen := preload("res://scripts/sprite_gen.gd")
const SW := 320.0
const SH := 240.0
const PLAY_H := 222.0
const CELL := 16.0

var fwd := Vector2.UP
var style := "space"
var speed := 40.0
var scroll := 0.0
# Al dibujar se usa el scroll redondeado a píxeles enteros: todo el decorado se mueve como un bloque
# rígido (0 o 1 px por cuadro) en vez de redondear cada rectángulo por separado, que hace "temblar"
# juntas, costillas y bordes. Las colisiones siguen usando el scroll exacto (diferencia < 1 px).
var _draw_sc := 0.0
var _drawing := false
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

# estación final
var station_style := "panels"
var chamber := false        # cámara del reactor: el túnel se abre
var chamber_k := 0.0
var deco := Color("f4f4f4")
var collapse := 0.0          # estación: la huida derrumba el túnel (0..1)
var exit_wu := INF           # estación: donde termina el túnel (boca de salida al espacio), en coordenadas de mundo
var forks := true            # estación: el túnel se bifurca (se cierra durante la huida)
var fork_k := 1.0
var warp := false           # salto a la velocidad de la luz: las estrellas se vuelven líneas
var warp_k := 0.0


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

	has_walls = style == "organic" or style == "magma" or style == "station"
	chamber = false
	chamber_k = 0.0
	if style == "station":
		station_style = level.get("station_style", "panels")
		var fk: String = level.get("faction", "dominio")
		if SpriteGen.FACTIONS.has(fk):
			var f: Dictionary = SpriteGen.FACTIONS[fk]
			var skins: Array = f["skins"]
			var sk: Array = skins[0]
			var glows: Array = f["glows"]
			var trims: Array = f["trims"]
			wall_color = Color(sk[1]).darkened(0.25)
			wall_light = Color(glows[0])
			deco = Color(trims[0])
			if station_style == "clean":
				wall_color = Color(sk[2])
			elif station_style == "organic":
				wall_color = Color("5d275d")
				deco = Color("b13e53")
			elif station_style == "rock":
				wall_color = Color("566c86").darkened(0.35)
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
	var sc := _draw_sc if _drawing else scroll
	return u_screen + sc if _horizontal() else u_screen - sc


func _thick(wu: float, edge: int) -> float:
	var n := noise.get_noise_2d(wu, edge * 731.0) * 0.5 + 0.5
	if style == "station":
		# el túnel serpentea: lo que una pared gana, la otra lo pierde
		var wind := noise.get_noise_1d(wu * 0.35 + 500.0) * 40.0
		var th := maxf(10.0, 44.0 + n * 16.0 + (wind if edge == 0 else -wind))
		th += collapse * (14.0 + 6.0 * noise.get_noise_1d(wu * 1.3 + 77.0 + edge * 31.0))
		th = lerpf(th, 8.0, chamber_k)
		if wu > exit_wu:
			# boca del túnel: las paredes se abren en una rampa corta y después hay espacio abierto
			th *= clampf(1.0 - (wu - exit_wu) / 28.0, 0.0, 1.0)
		return th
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
## En la estación, si el túnel está bifurcado, devuelve los límites del pasaje donde está p.
func lateral_limits(p: Vector2) -> Vector2:
	if not has_walls:
		return Vector2(0.0, _lat_total())
	var u := p.x if _horizontal() else p.y
	var wu := _wu(u)
	var lo := _thick(wu, 0)
	var hi := _lat_total() - _thick(wu, 1)
	var isl := island(wu, lo, hi)
	if isl.y > isl.x:
		var lat := p.y if _horizontal() else p.x
		if lat < (isl.x + isl.y) * 0.5:
			return Vector2(lo, isl.x)
		return Vector2(isl.y, hi)
	return Vector2(lo, hi)


## Estación: "isla" de muros en medio del túnel que lo parte en dos pasajes (vacía si no hay).
## Aparece en tramos, crece desde una punta y se cierra en la cámara del reactor y durante la huida.
func island(wu: float, lo: float, hi: float) -> Vector2:
	if style != "station":
		return Vector2(0.0, -1.0)
	var n := noise.get_noise_1d(wu * 0.12 + 1300.0)
	var k := clampf((n - 0.02) / 0.16, 0.0, 1.0) * (1.0 - chamber_k) * fork_k
	if k <= 0.0:
		return Vector2(0.0, -1.0)
	var room := hi - lo
	var w := minf(46.0, room - 2.0 * 28.0) * k
	if w < 3.0:
		return Vector2(0.0, -1.0)
	var free := maxf(0.0, (room - w) * 0.5 - 28.0)
	var c := (lo + hi) * 0.5 + noise.get_noise_1d(wu * 0.25 + 2100.0) * 1.6 * free
	c = clampf(c, lo + 28.0 + w * 0.5, hi - 28.0 - w * 0.5)
	return Vector2(c - w * 0.5, c + w * 0.5)


# ------------------------------------------------------------- animación
func _process(delta: float) -> void:
	t += delta
	scroll += speed * delta
	chamber_k = move_toward(chamber_k, 1.0 if chamber else 0.0, delta * 0.5)
	fork_k = move_toward(fork_k, 1.0 if forks else 0.0, delta * 0.6)
	warp_k = move_toward(warp_k, 1.0 if warp else 0.0, delta * (0.9 if warp else 2.5))
	for s in stars:
		var p: Vector2 = s[0]
		var layer: int = s[1]
		var v := -fwd * speed * (0.35 + layer * 0.55) * 1.4 * (1.0 + warp_k * warp_k * 30.0)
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
	_draw_sc = floorf(scroll)
	_drawing = true
	_draw_layers()
	_drawing = false


func _draw_layers() -> void:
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
		"station":
			# después de la boca del túnel se ve el espacio abierto
			var mx := SW + 1.0
			if exit_wu < INF:
				mx = exit_wu - _draw_sc
			if mx > 0.0:
				_draw_station_interior(mx)
			if warp_k > 0.05:
				_draw_stars()
			elif mx < SW:
				_draw_stars(mx)
			_draw_station_walls()


func _draw_stars(min_u := -INF) -> void:
	for s in stars:
		var layer: int = s[1]
		var p: Vector2 = s[0]
		if p.x < min_u:
			continue
		var c: Color = star_colors[layer]
		if warp_k > 0.05:
			# hiperespacio: líneas de luz
			var ln := 3.0 + warp_k * warp_k * (30.0 + layer * 30.0)
			draw_line(p, p + fwd * ln, Color(0.75, 0.9, 1.0, 0.4 + 0.2 * layer), 1.0)
			continue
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
		var su: float = a[0] - _draw_sc   # coordenada de pantalla sobre el eje de avance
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
	# columnas ancladas al mundo (no a la pantalla): cada columna es siempre el mismo trozo de pared,
	# así el contorno se desplaza entero en vez de deformarse en cada cuadro
	var u := -fposmod(_wu(0.0), step)
	while u < length + step:
		var wu := _wu(u)
		var th1 := roundf(_thick(wu, 0))
		var th2 := roundf(_thick(wu, 1))
		var spot := posmod(roundi(wu / step), 6) == 0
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
		var su := i * CELL - _draw_sc if h else i * CELL + _draw_sc   # pantalla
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
	var off := fposmod(_draw_sc, c8)
	var cols := [Color("5d275d"), Color("b13e53"), Color("ef7d57"), Color("ffcd75")]
	for a in na:
		var su := a * c8 - off if h else a * c8 + off - c8
		var wu := _wu(su)
		for l in nl:
			var v := noise2.get_noise_2d(wu * 0.9, l * c8 + t * 4.0)     # flujo lento: que corra, no que parpadee
			if v < 0.05:
				continue
			var k := clampi(int((v - 0.05) * 9.0), 0, 3)
			var pos := Vector2(su, l * c8) if h else Vector2(l * c8, su)
			draw_rect(Rect2(pos, Vector2(c8, c8)), cols[k])



# ===================================================================== estación final
## Fondo interior: paneles lejanos en paralaje, vigas y luces.
func _draw_station_interior(limit := SW) -> void:
	var far := wall_color.darkened(0.7)
	var line := wall_color.darkened(0.45)
	var lim := minf(SW, limit)
	var off := floorf(fposmod(_draw_sc * 0.3, 24.0))
	var x := -off
	while x < lim:
		draw_rect(Rect2(x, 0, 1, PLAY_H), line)
		x += 24.0
	var y := 0.0
	while y < PLAY_H:
		draw_rect(Rect2(0, y, lim, 1), far.lightened(0.05))
		y += 24.0
	# luces lejanas que parpadean
	var off2 := floorf(fposmod(_draw_sc * 0.3, 96.0))
	for k in 5:
		var lx := k * 96.0 - off2 + 30.0
		if lx > lim:
			continue
		for j in 4:
			if (k * 7 + j * 3 + int(_draw_sc * 0.3 / 96.0)) % 5 == 0 and fmod(t * 1.5 + k + j, 1.0) < 0.7:
				draw_rect(Rect2(lx, 20.0 + j * 52.0, 3, 2), wall_light.darkened(0.5))


## Paredes de la estación con la estética de su facción (columna por columna).
func _draw_station_walls() -> void:
	var lat := _lat_total()
	var step := 4.0
	var u := -fposmod(_wu(0.0), step)       # columnas ancladas al mundo (ver _draw_walls)
	while u < SW + step:
		var wu := _wu(u)
		var th1 := roundf(_thick(wu, 0))
		var th2 := roundf(_thick(wu, 1))
		_station_column(u, 0.0, th1, wu, true)
		_station_column(u, lat - th2, th2, wu, false)
		# isla de la bifurcación: dos mitades, cada una con su borde hacia su pasaje
		var isl := island(wu, th1, lat - th2)
		if isl.y > isl.x:
			isl = Vector2(roundf(isl.x), roundf(isl.y))
			var mid := roundf((isl.x + isl.y) * 0.5)
			_station_column(u, isl.x, mid - isl.x, wu, false)
			_station_column(u, mid, isl.y - mid, wu, true)
		u += step


func _station_column(x: float, y0: float, h: float, wu: float, top: bool) -> void:
	if h < 1.0:
		return            # sin pared (después de la boca del túnel): no se dibuja ni el borde
	var step := 4.0
	var edge_y := y0 + h - 2.0 if top else y0       # borde que da al túnel
	draw_rect(Rect2(x, y0, step, h), wall_color)
	var iw := roundi(wu / step)          # índice de columna en el mundo (estable entre cuadros)
	match station_style:
		"panels":
			# paneles con juntas y ventanas iluminadas
			if posmod(iw, 6) == 0:
				draw_rect(Rect2(x, y0, 1, h), wall_color.darkened(0.4))
			for dv in [8.0, 16.0, 24.0]:
				var d: float = dv
				if d < h - 4.0 and posmod(iw * 7 + int(d) * 3, 11) == 0:
					var wy: float = y0 + (h - d if top else d)
					draw_rect(Rect2(x, wy, 3, 1), deco.lightened(0.3) if fmod(t + iw * 0.1, 2.0) < 1.7 else wall_color)
		"circuits":
			# circuitos expuestos con nodos que brillan
			for dv2 in [6.0, 14.0]:
				var d2: float = dv2
				if d2 < h - 3.0:
					var cy: float = y0 + (h - d2 if top else d2)
					draw_rect(Rect2(x, cy, step, 1), deco.darkened(0.2))
			if posmod(iw, 8) == 0:
				draw_rect(Rect2(x, y0, 1, h), deco.darkened(0.3))
				if fmod(t * 2.0 + iw * 0.3, 1.0) < 0.5:
					draw_rect(Rect2(x - 1, edge_y - (4.0 if top else -2.0), 3, 3), wall_light)
		"clean":
			# panel claro con franja azul y luces redondas
			var sy := y0 + (h - 6.0 if top else 4.0)
			if h > 8.0:
				draw_rect(Rect2(x, sy, step, 2), deco)
			if posmod(iw, 8) == 0 and h > 12.0:
				draw_circle(Vector2(x + 2, y0 + (h - 11.0 if top else 9.0)), 1.5, wall_light)
		"rock":
			# roca de asteroide con vigas de metal
			if posmod(iw * 13, 7) == 0:
				draw_rect(Rect2(x + 1, y0 + float(posmod(iw * 5, int(maxf(1.0, h)))), 2, 2), wall_color.darkened(0.4))
			if posmod(iw, 12) < 2:
				draw_rect(Rect2(x, y0, step, h), Color("94b0c2").darkened(0.3))
				if posmod(iw, 12) == 0:
					draw_rect(Rect2(x + 1, edge_y - (3.0 if top else -1.0), 1, 1), Color("f4f4f4"))
		"ribs":
			# costillas de bronce
			if posmod(iw, 3) == 0:
				draw_rect(Rect2(x, y0, 2, h), deco.darkened(0.2))
		"hangar":
			# franjas diagonales de hangar
			var k := 0.0
			while k < h:
				if posmod(iw + int(k / 4.0), 4) == 0:
					draw_rect(Rect2(x, y0 + k, step, 2), deco.darkened(0.25))
				k += 4.0
		"hazard":
			# chapa oxidada con franja de peligro en el borde
			if h > 8.0:
				var hy := y0 + (h - 7.0 if top else 3.0)
				draw_rect(Rect2(x, hy, step, 4), Color("ffcd75") if posmod(iw, 4) < 2 else Color("1a1c2c"))
			if posmod(iw * 11, 13) == 0:
				draw_rect(Rect2(x, y0 + h * 0.3, step, 3), Color("b13e53").darkened(0.3))
		"organic":
			# carne con venas que laten
			if posmod(iw, 5) == 0:
				var vy := y0 + h * 0.5 + sin(t * 3.0 + iw) * 2.0
				draw_rect(Rect2(x, vy, step, 2), deco)
	# borde del túnel
	draw_rect(Rect2(x, edge_y, step, 2), wall_light if station_style != "organic" else deco.lightened(0.2))


## Posición en pantalla (sobre el eje de avance) de la boca de salida del túnel.
func exit_u() -> float:
	return exit_wu - scroll if _horizontal() else scroll - exit_wu
