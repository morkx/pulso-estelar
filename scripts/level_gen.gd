extends RefCounted
## GENERADOR PROCEDURAL DE NIVELES
## Cada sector se arma a partir de una SEMILLA: misma semilla = mismo nivel.
## El "director" recorre la línea de tiempo eligiendo formaciones según una
## intensidad que crece con el avance del nivel, el número de sector y la vuelta.
##
## Formato de eventos (el que consume main.gd): [segundo, tipo, parámetros]
##   "squad" | "line" | "single" | "boss" | "text"   (ver comentarios en main.gd)

const THEMES := [
	{
		"key": "organic", "dir": "h", "bg": "organic", "scroll": 45.0,
		"bg_color": "1a1c2c", "wall": "5d275d", "wall_light": "b13e53", "accent": "ef7d57",
		"words": ["ENTRAÑAS", "GARGANTA", "MEMBRANA", "VÍSCERA", "COLMENA"],
		"tones_a": ["5d275d", "b13e53", "ef7d57", "ffcd75"], "accent_a": "73eff7",
		"tones_b": ["29366f", "3b5dc9", "41a6f6", "73eff7"], "accent_b": "ffcd75",
		"tones_c": ["333c57", "566c86", "94b0c2", "f4f4f4"], "accent_c": "b13e53",
	},
	{
		"key": "plating", "dir": "v", "bg": "plating", "scroll": 55.0,
		"bg_color": "0e0f1a", "wall": "29366f", "wall_light": "3b5dc9", "accent": "41a6f6",
		"words": ["FORTALEZA", "CIUDADELA", "ASTILLERO", "BASTIÓN", "ARSENAL"],
		"tones_a": ["5d275d", "b13e53", "ef7d57", "ffcd75"], "accent_a": "a7f070",
		"tones_b": ["257179", "38b764", "a7f070", "f4f4f4"], "accent_b": "b13e53",
		"tones_c": ["1a1c2c", "333c57", "566c86", "94b0c2"], "accent_c": "ef7d57",
	},
	{
		# ETAPA LUNAR: vehículo terrestre (la arma lunar.gd según la distancia recorrida)
		"key": "lunar", "dir": "h", "bg": "lunar", "scroll": 55.0, "mode": "buggy",
		"bg_color": "0e0f1a", "wall": "333c57", "wall_light": "94b0c2", "accent": "94b0c2",
		"words": ["MAR", "CRÁTER", "LLANURA", "VALLE", "CORDILLERA"],
		"tones_a": ["29366f", "3b5dc9", "41a6f6", "73eff7"], "accent_a": "ffcd75",
		"tones_b": ["5d275d", "b13e53", "ef7d57", "ffcd75"], "accent_b": "73eff7",
		"tones_c": ["333c57", "566c86", "94b0c2", "f4f4f4"], "accent_c": "ffcd75",
	},
	{
		"key": "space", "dir": "h", "bg": "space", "scroll": 70.0,
		"bg_color": "0e0f1a", "wall": "29366f", "wall_light": "41a6f6", "accent": "94b0c2",
		"words": ["NÚCLEO", "NEBULOSA", "CINTURÓN", "ABISMO", "CÚMULO"],
		"tones_a": ["257179", "38b764", "a7f070", "f4f4f4"], "accent_a": "ef7d57",
		"tones_b": ["5d275d", "b13e53", "ef7d57", "ffcd75"], "accent_b": "73eff7",
		"tones_c": ["29366f", "3b5dc9", "41a6f6", "73eff7"], "accent_c": "ffcd75",
	},
	{
		"key": "magma", "dir": "v", "bg": "magma", "scroll": 60.0,
		"bg_color": "1c0d12", "wall": "333c57", "wall_light": "ef7d57", "accent": "ffcd75",
		"words": ["FORJA", "CALDERA", "VOLCÁN", "CRISOL", "INFIERNO"],
		"tones_a": ["29366f", "3b5dc9", "41a6f6", "73eff7"], "accent_a": "f4f4f4",
		"tones_b": ["333c57", "566c86", "94b0c2", "f4f4f4"], "accent_b": "73eff7",
		"tones_c": ["257179", "38b764", "a7f070", "f4f4f4"], "accent_c": "73eff7",
	},
	{
		# NIVEL FINAL: el interior de una estación espacial gigante (túneles)
		"key": "station", "dir": "h", "bg": "station", "scroll": 50.0, "final": true,
		"bg_color": "07070d", "wall": "333c57", "wall_light": "41a6f6", "accent": "ffcd75",
		"words": ["ESTACIÓN"],
		"tones_a": ["29366f", "3b5dc9", "41a6f6", "73eff7"], "accent_a": "ffcd75",
		"tones_b": ["5d275d", "b13e53", "ef7d57", "ffcd75"], "accent_b": "73eff7",
		"tones_c": ["333c57", "566c86", "94b0c2", "f4f4f4"], "accent_c": "ffcd75",
	},
]

## La estación final toma la estética de la facción que la defiende (diseños originales).
const STATION_NAMES := {
	"alianza": "BASE ESTELAR", "dominio": "FORTALEZA ORBITAL", "resistencia": "BASE ASTEROIDE",
	"clanes": "CIUDADELA DEL CLAN", "colectivo": "NODO CENTRAL", "legion": "COLMENA DE HANGARES",
	"corsarios": "GUARIDA DE CHATARRA", "enjambre": "NIDO MADRE",
}
const STATION_STYLE := {
	"alianza": "clean", "dominio": "panels", "resistencia": "rock", "clanes": "ribs",
	"colectivo": "circuits", "legion": "hangar", "corsarios": "hazard", "enjambre": "organic",
}

const SYLLABLES := ["KRA", "VOR", "ZEL", "THU", "MAG", "NOX", "RAX", "QUA", "DRA", "LUM", "SYL", "OR", "GAN", "TEK", "IX", "ULM"]
const BOSS_ATTACKS := ["fan", "spiral", "ring", "stream", "curtain", "cross"]


static func count() -> int:
	return THEMES.size()


static func generate(index: int, seed_v: int, loop: int, factions: Array = []) -> Dictionary:
	var theme: Dictionary = THEMES[index % THEMES.size()]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var lvl: Dictionary = theme.duplicate(true)
	lvl["seed"] = seed_v
	var words: Array = theme["words"]
	lvl["name"] = "SECTOR %d · %s %s" % [index + 1, words[rng.randi() % words.size()], _alien_name(rng)]

	var diff := float(index) * 0.6 + loop * 2.0
	var length := 48.0 + mini(index, 4) * 4.0
	var walled: bool = theme["bg"] in ["organic", "magma", "station"]
	var lo := 0.24 if walled else 0.12
	if theme["bg"] == "station":
		lo = 0.32   # túneles angostos
		length = 58.0
	var hi := 1.0 - lo
	var events := []
	var t := 0.5
	var wave_n := 0
	var next_big := rng.randf_range(13.0, 18.0)

	while t < length:
		var prog := t / length
		var inten := clampf(0.3 + 0.7 * prog + diff * 0.25, 0.0, 2.5)
		var capsule := wave_n < 3 or rng.randf() < 0.4
		var tpl := _pick(rng, theme, inten)
		_emit(events, tpl, t, rng, inten, capsule, lo, hi, diff)
		wave_n += 1
		if t >= next_big:
			events.append([t + 1.2, "single", {
				"kind": "carrier", "pattern": "hover", "lat": rng.randf_range(0.35, 0.65), "capsule": true,
				"params": {"depth": rng.randf_range(70.0, 110.0), "stay": rng.randf_range(5.0, 7.0),
					"fire": maxf(0.6, 1.0 - diff * 0.1)}}])
			next_big += rng.randf_range(13.0, 18.0)
			t += 2.5
		t += rng.randf_range(2.4, 3.6) / (0.85 + inten * 0.35)

	# UNIDADES DE SUPERFICIE: torretas y tanques en las paredes de los sectores cerrados
	if walled:
		var tw := rng.randf_range(4.0, 7.0)
		while tw < length - 2.0:
			var edge := rng.randi_range(0, 1)
			for k in rng.randi_range(1, 3):
				var ukind := "tank" if rng.randf() < 0.4 else "wallgun"
				var drive := rng.randf_range(-15.0, 20.0) if ukind == "tank" else 0.0
				events.append([tw + k * 0.55, "wallunit", {"kind": ukind, "edge": edge, "drive": drive}])
			tw += rng.randf_range(4.5, 8.0) / (0.9 + diff * 0.15)
	# tanques terrestres patrullando el piso de la fortaleza
	if theme["bg"] == "plating":
		var tg := rng.randf_range(5.0, 8.0)
		while tg < length - 2.0:
			events.append([tg, "line", {"kind": "groundtank", "pattern": "ground", "count": rng.randi_range(2, 3),
				"from": rng.randf_range(0.15, 0.3), "to": rng.randf_range(0.7, 0.85)}])
			tg += rng.randf_range(7.0, 11.0)

	# 1 o 2 TRANSPORTES con un option prisionero, en momentos al azar, con escolta
	var n_tr := 1 + (1 if rng.randf() < 0.35 else 0)
	for k in n_tr:
		var tt := length * rng.randf_range(0.12 + k * 0.42, 0.4 + k * 0.42)
		var tl := rng.randf_range(lo + 0.1, hi - 0.1)
		events.append([tt, "text", {"text": "¡TRANSPORTE CON PRISIONERO!", "time": 1.8, "alert": true}])
		events.append([tt + 0.6, "single", {"kind": "transport", "pattern": "sine", "lat": tl,
			"params": {"amp": 12.0, "freq": 1.2}}])
		var esc_lat := lo + 0.02 if tl > 0.5 else hi - 0.02
		events.append([tt + 1.6, "squad", {"kind": "fighter", "pattern": "swoop", "count": 4 + int(diff),
			"lat": esc_lat, "gap": 0.25}])

	events.append([length + 3.0, "boss", {}])
	events.sort_custom(func(a, b): return a[0] < b[0])
	# muros de bloques que hay que romper a tiros (sólo en la estación)
	if theme["bg"] == "station":
		var tb := rng.randf_range(5.0, 8.0)
		while tb < length - 4.0:
			events.append([tb, "blockwall", {"gap": rng.randf() < 0.4, "layers": rng.randi_range(1, 2)}])
			tb += rng.randf_range(6.0, 9.0)
		events.sort_custom(func(a, b): return a[0] < b[0])

	# facción enemiga de cada sector: el penúltimo = todas las flotas;
	# el último (la estación) = una facción que todavía no enfrentaste
	if not factions.is_empty():
		var last := THEMES.size() - 1
		if index % THEMES.size() == last:
			lvl["faction"] = factions[mini(last - 1, factions.size() - 1)]
		elif index % THEMES.size() == last - 1:
			lvl["faction"] = "mixta"
		else:
			lvl["faction"] = factions[index % factions.size()]
	if theme["bg"] == "station":
		var fk: String = lvl.get("faction", "dominio")
		lvl["name"] = "SECTOR %d · %s %s" % [index + 1, STATION_NAMES.get(fk, "ESTACIÓN"), _alien_name(rng)]
		lvl["station_style"] = STATION_STYLE.get(fk, "panels")
	lvl["diff"] = diff
	if theme.get("mode", "") == "buggy":
		lvl["events"] = []     # en la etapa lunar las apariciones dependen de la distancia
		lvl["boss_attacks"] = _boss_attacks(rng, index)
		lvl["boss_hp"] = 500.0 + index * 120.0
		return lvl
	if lvl.get("faction", "") == "legion":
		# la Legión ataca en enjambres: escuadrones más numerosos y rápidos
		for ev in events:
			var ed: Dictionary = ev[2]
			if (ev[1] == "squad" or ev[1] == "line") and (ed.get("kind", "") == "drone" or ed.get("kind", "") == "fighter"):
				ed["count"] = int(int(ed.get("count", 5)) * 1.5)
				var pr: Dictionary = ed.get("params", {}).duplicate()
				pr["speed_mul"] = 1.25
				ed["params"] = pr
	lvl["events"] = events
	lvl["boss_attacks"] = _boss_attacks(rng, index)
	lvl["boss_hp"] = 600.0 + index * 150.0
	return lvl


static func _alien_name(rng: RandomNumberGenerator) -> String:
	var s := ""
	for i in rng.randi_range(2, 3):
		s += SYLLABLES[rng.randi() % SYLLABLES.size()]
	return s


static func _pick(rng: RandomNumberGenerator, theme: Dictionary, inten: float) -> String:
	var opts := ["sine", "swoop", "dive", "line", "twin", "turrets"]
	var w := [3.0, 2.5, 2.0 + inten, 2.0, 1.0 + inten, 1.0 + inten * 0.5]
	if theme["bg"] == "plating":   # sólo hay piso donde hay fortaleza
		opts.append("ground")
		w.append(2.0)
	if inten > 1.0:
		opts.append("rain")
		w.append(inten)
	var total := 0.0
	for x in w:
		total += x
	var r := rng.randf() * total
	for i in opts.size():
		r -= w[i]
		if r <= 0.0:
			return opts[i]
	return opts[0]


static func _emit(events: Array, tpl: String, t: float, rng: RandomNumberGenerator,
		inten: float, capsule: bool, lo: float, hi: float, diff: float) -> void:
	# en sectores avanzados hasta los drones disparan
	var dp := {"fire": 3.2} if diff >= 1.2 else {}
	match tpl:
		"sine":
			var p := dp.duplicate()
			p["amp"] = rng.randf_range(15.0, 60.0)
			p["freq"] = rng.randf_range(1.8, 3.5)
			events.append([t, "squad", {"kind": "drone", "pattern": "sine",
				"count": 5 + int(inten * 3.0) + rng.randi_range(0, 2),
				"lat": rng.randf_range(lo + 0.08, hi - 0.08), "gap": rng.randf_range(0.16, 0.26),
				"capsule": capsule, "params": p}])
		"swoop":
			var top := rng.randf() < 0.5
			events.append([t, "squad", {"kind": "fighter", "pattern": "swoop",
				"count": 4 + int(inten * 2.0) + rng.randi_range(0, 2),
				"lat": lo + 0.02 if top else hi - 0.02, "gap": 0.25, "capsule": capsule}])
		"dive":
			var k := "fighter" if rng.randf() < 0.4 + inten * 0.2 else "drone"
			events.append([t, "squad", {"kind": k, "pattern": "dive",
				"count": 4 + int(inten * 3.0), "lat": rng.randf_range(lo, hi),
				"gap": rng.randf_range(0.25, 0.4), "capsule": capsule,
				"params": dp.duplicate() if k == "drone" else {}}])
		"line":
			var k2 := "fighter" if rng.randf() < 0.3 + inten * 0.2 else "drone"
			var pat := "sine" if rng.randf() < 0.5 else "straight"
			events.append([t, "line", {"kind": k2, "pattern": pat,
				"count": 4 + int(inten * 3.0) + rng.randi_range(0, 2), "from": lo, "to": hi,
				"params": {"amp": rng.randf_range(10.0, 25.0)}}])
		"twin":   # dos escuadrones espejados: se ve coreografiado
			var lat := rng.randf_range(lo, 0.4)
			var pats := ["sine", "swoop", "dive"]
			var pat2: String = pats[rng.randi() % pats.size()]
			var k3 := "fighter" if pat2 == "swoop" else "drone"
			var c := 4 + int(inten * 2.0)
			for l in [lat, 1.0 - lat]:
				events.append([t, "squad", {"kind": k3, "pattern": pat2, "count": c, "lat": l,
					"gap": 0.22, "capsule": capsule, "params": {"amp": 30.0}}])
		"turrets":
			var n := clampi(1 + int(inten) + rng.randi_range(0, 1), 1, 3)
			for i in n:
				var lt := lerpf(lo + 0.05, hi - 0.05, (i + 0.5) / n) + rng.randf_range(-0.05, 0.05)
				events.append([t + i * 0.3, "single", {"kind": "turret", "pattern": "hover", "lat": lt,
					"params": {"depth": rng.randf_range(45.0, 100.0), "stay": rng.randf_range(4.0, 6.0)}}])
		"ground":
			events.append([t, "line", {"kind": "groundtank", "pattern": "ground",
				"count": 2 + rng.randi_range(0, 2),
				"from": rng.randf_range(lo, 0.35), "to": rng.randf_range(0.65, hi)}])
		"rain":
			for i in 8 + int(inten * 4.0):
				events.append([t + i * 0.18, "single", {"kind": "drone", "pattern": "straight",
					"lat": rng.randf_range(lo, hi), "params": {"speed_mul": 1.6}}])


## Cada jefe saca 4 ataques de un mazo barajado según la semilla.
## Fase 1: uno; fase 2: dos; fase 3: tres (más rápidos).
static func _boss_attacks(rng: RandomNumberGenerator, index: int) -> Array:
	var pool: Array = BOSS_ATTACKS.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var last: String = pool[3] if index >= 2 else pool[0]
	return [[pool[0]], [pool[0], pool[1]], [pool[1], pool[2], last]]
