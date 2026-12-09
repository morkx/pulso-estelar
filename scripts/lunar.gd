extends Node2D
## ETAPA LUNAR — homenaje a las patrullas lunares de los arcades de los 80.
## Manejás un vehículo sobre terreno irregular: saltás cráteres y rocas, disparás hacia
## adelante y hacia arriba a la vez, y las bombas de las naves abren cráteres nuevos.
## Todo es procedural (semilla del sector): relieve, cráteres, rocas, tanques, naves.
##
## Coordenadas: world_x = distancia recorrida (lo que está en el borde izquierdo de la pantalla).
## Un objeto en x de mundo X se ve en pantalla en X - world_x.

const GROUND_Y := 198.0
const LENGTH := 6000.0
const CHECKPOINTS := ["A", "B", "C", "D", "E"]
const NO_GROUND := 1.0e9

var game
var active := false
var world_x := 0.0
var t := 0.0
var noise := FastNoiseLite.new()
var pits: Array = []          # [x0, x1] en coordenadas de mundo
var plan: Array = []          # [x, tipo, datos] ordenado por x
var plan_i := 0
var checkpoint := 0
var finished := false
var planet_hue := Color("41a6f6")


func setup(level: Dictionary, seed_v: int) -> void:
	active = true
	visible = true
	world_x = 0.0
	t = 0.0
	plan_i = 0
	checkpoint = 0
	finished = false
	pits.clear()
	plan.clear()
	noise.seed = seed_v
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.01
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 4242
	planet_hue = [Color("41a6f6"), Color("38b764"), Color("ef7d57"), Color("b13e53")][rng.randi() % 4]
	var diff: float = level.get("diff", 0.0)
	var x := 520.0
	var transport_at := rng.randf_range(LENGTH * 0.3, LENGTH * 0.7)
	var transport_done := false
	while x < LENGTH - 300.0:
		if not transport_done and x > transport_at:
			plan.append([x, "transport", {}])
			transport_done = true
		var r := rng.randf()
		if r < 0.26:
			var w := rng.randf_range(16.0, 30.0 + diff * 4.0)
			pits.append([x, x + w])
			x += w + rng.randf_range(80.0, 150.0)
		elif r < 0.48:
			plan.append([x, "rock", {"big": rng.randf() < 0.35}])
			x += rng.randf_range(60.0, 120.0)
		elif r < 0.64:
			plan.append([x, "tank", {"drive": rng.randf_range(10.0, 30.0)}])
			x += rng.randf_range(90.0, 150.0)
		elif r < 0.86:
			plan.append([x, "ufo", {"count": rng.randi_range(1, 2 + int(diff)), "y": rng.randf_range(36.0, 100.0)}])
			x += rng.randf_range(60.0, 110.0)
		else:
			plan.append([x, "squad", {"lat": rng.randf_range(0.15, 0.4)}])
			x += rng.randf_range(80.0, 120.0)
	plan.append([LENGTH, "boss", {}])
	plan.sort_custom(func(a, b): return a[0] < b[0])


func stop() -> void:
	active = false
	visible = false


# ------------------------------------------------------------- consultas del terreno
func _in_pit(wx: float) -> bool:
	for p in pits:
		if wx >= float(p[0]) and wx <= float(p[1]):
			return true
	return false


## Altura del suelo en una x de PANTALLA (NO_GROUND si hay un cráter).
func ground_y(sx: float) -> float:
	var wx := world_x + sx
	if _in_pit(wx):
		return NO_GROUND
	return GROUND_Y + noise.get_noise_1d(wx) * 5.0


## Las bombas abren cráteres nuevos.
func make_crater(sx: float, half_w := 9.0) -> void:
	var wx := world_x + sx
	if _in_pit(wx):
		return
	pits.append([wx - half_w, wx + half_w])


## Al reaparecer, se cierran los cráteres bajo y frente al vehículo (para no morir enseguida).
func clear_zone(sx0: float, sx1: float) -> void:
	var a := world_x + sx0
	var b := world_x + sx1
	pits = pits.filter(func(p): return float(p[1]) < a or float(p[0]) > b)


func progress() -> float:
	return clampf(world_x / LENGTH, 0.0, 1.0)


# ------------------------------------------------------------- avance y apariciones
func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	world_x += game.scroll_speed * delta
	var cp := mini(int(world_x / (LENGTH / CHECKPOINTS.size())), CHECKPOINTS.size() - 1)
	if cp > checkpoint:
		checkpoint = cp
		game.on_checkpoint(CHECKPOINTS[cp])
	while plan_i < plan.size() and float(plan[plan_i][0]) <= world_x + 340.0:
		_spawn(plan[plan_i])
		plan_i += 1
	# los cráteres que ya quedaron atrás se olvidan
	if pits.size() > 0 and float(pits[0][1]) < world_x - 50.0:
		pits = pits.filter(func(p): return float(p[1]) >= world_x - 50.0)
	queue_redraw()


func _spawn(item: Array) -> void:
	var sx: float = float(item[0]) - world_x
	var d: Dictionary = item[2]
	var hp: float = 1.0 + float(game.loop) * 0.5
	match item[1]:
		"rock":
			game.spawn_enemy("rock", "lunar_ground", Vector2(sx, GROUND_Y), {"big": d.get("big", false), "hp_mul": hp}, -1, false)
		"tank":
			game.spawn_enemy("tank", "lunar_ground", Vector2(sx, GROUND_Y), {"drive": d.get("drive", 20.0), "hp_mul": hp}, -1, false)
		"ufo":
			var n: int = d.get("count", 1)
			for k in n:
				var y: float = float(d.get("y", 60.0)) + k * 18.0
				game.spawn_enemy("ufo", "ufo", Vector2(340.0 + k * 26.0, y), {"y": y, "stop_x": 220.0 - k * 40.0, "hp_mul": hp}, -1, false)
		"squad":
			game.spawn_lunar_squad(float(d.get("lat", 0.3)))
		"transport":
			game.spawn_enemy("transport", "sine", Vector2(350.0, 70.0), {"amp": 10.0, "freq": 1.2, "hp_mul": hp}, -1, false)
		"boss":
			if not finished:
				finished = true
				game.lunar_finished()


# ------------------------------------------------------------- dibujo
func _draw() -> void:
	if not active:
		return
	# planeta en el cielo
	var pc := Vector2(252, 46)
	draw_circle(pc, 22.0, planet_hue.darkened(0.55))
	draw_circle(pc + Vector2(-4, -3), 19.0, planet_hue.darkened(0.25))
	for k in 3:
		draw_rect(Rect2(pc.x - 18 + k * 3, pc.y - 8 + k * 7, 30 - k * 6, 2), planet_hue.lightened(0.15))
	draw_circle(pc + Vector2(-9, -9), 4.0, planet_hue.lightened(0.4))
	# cordillera lejana y colinas (paralaje)
	_ridge(0.15, 150.0, 46.0, Color("29366f"), 0.5)
	_ridge(0.45, 178.0, 22.0, Color("333c57"), 1.3)
	# suelo
	var x := 0.0
	while x < 320.0:
		var gy := ground_y(x + 1.0)
		if gy >= NO_GROUND:
			# cráter: fondo negro con bordes
			draw_rect(Rect2(x, GROUND_Y + 2.0, 2.0, 222.0 - GROUND_Y), Color("1a1c2c"))
		else:
			draw_rect(Rect2(x, gy, 2.0, 222.0 - gy), Color("566c86"))
			draw_rect(Rect2(x, gy, 2.0, 1.0), Color("94b0c2"))
			var wx := int(world_x + x)
			if posmod(wx * 7, 23) == 0:
				draw_rect(Rect2(x, gy + 6.0 + float(posmod(wx, 9)), 2.0, 1.0), Color("333c57"))
			if posmod(wx * 13, 31) == 0:
				draw_rect(Rect2(x, gy + 3.0, 1.0, 1.0), Color("f4f4f4"))
			# borde del cráter
			if ground_y(x + 3.0) >= NO_GROUND or ground_y(x - 1.0) >= NO_GROUND:
				draw_rect(Rect2(x, gy, 2.0, 222.0 - gy), Color("333c57"))
		x += 2.0


func _ridge(par: float, base: float, amp: float, col: Color, freq: float) -> void:
	var x := 0.0
	while x < 320.0:
		var wx := world_x * par + x
		var h := (noise.get_noise_2d(wx * freq, 999.0 * par) * 0.5 + 0.5) * amp
		h += sin(wx * 0.02 * freq) * amp * 0.15
		draw_rect(Rect2(x, base - h, 2.0, GROUND_Y + 6.0 - (base - h)), col)
		x += 2.0
