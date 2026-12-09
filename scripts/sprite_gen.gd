extends RefCounted
## GENERADOR PROCEDURAL DE NAVES — 8 FACCIONES (pixel art, diseños originales)
## Homenaje a la ciencia ficción televisiva clásica. Cada nave se arma por PIEZAS
## sobre la mitad izquierda de una grilla, se espeja (los Corsarios además reciben
## agregados asimétricos), se pinta con la piel de su facción y se contornea.
##
##  1 ALIANZA DE EXPLORACIÓN ESTELAR  cuerpos elípticos, módulos de propulsión externos, blanco y azul
##  2 DOMINIO IMPERIAL                flechas angulares grises; acorazados piramidales con hangares
##  3 RESISTENCIA DE LOS MUNDOS LIBRES alas articuladas, motores expuestos, desgaste, pintura propia
##  4 CLANES GUERREROS                halcones en picada: garras, alas inclinadas, verde oscuro
##  5 COLECTIVO SINTÉTICO             poliedros modulares, circuitos expuestos, luz verde
##  6 LEGIÓN DE INTERCEPTORES         cabina compacta, paneles angulares en V, propulsión doble
##  7 CORSARIOS DEL VACÍO             cargueros asimétricos, chatarra, motores enormes, parches
##  8 ENJAMBRE BIOMECÁNICO            caparazones, tentáculos, membranas, hueso, plasma
##
## Las naves se generan con la nariz hacia ARRIBA; facing_down=true las da vuelta.

const OUTLINE := Color("1a1c2c")
const WHITE := Color("f4f4f4")
const METAL := [Color("1a1c2c"), Color("333c57"), Color("566c86"), Color("94b0c2")]
const BONE_C := [Color("94b0c2"), Color("f4f4f4")]

enum { E, HULL, WING, ENGINE, COCKPIT, GUN, GLOW, TRIM, MEMBRANE, BONE, HANGAR, PATCH }

const SLOTS := ["SPEED", "MISSILE", "RIPPLE", "LASER", "FORCE"]
const TRIMS_ANY := ["b13e53", "ef7d57", "ffcd75", "a7f070", "73eff7", "41a6f6", "f4f4f4"]
const BIRDS := ["HALCÓN", "CÓNDOR", "ZORZAL", "TERO", "CARANCHO", "BIGUÁ", "CHAJÁ", "HORNERO",
	"CARDENAL", "MIRLO", "CHIMANGO", "GAVIOTA", "ÁGUILA", "BENTEVEO"]
const SYL := ["KRA", "VOR", "ZEL", "THU", "MAG", "NOX", "RAX", "DRA", "GOR", "SKA", "VEK", "ULM"]
const CORSAIR_NAMES := ["OXIDADA", "REMIENDO", "CHATARRA", "BUENA SUERTE", "SEGUNDA MANO", "CANGREJA", "SIN NOMBRE"]

## flags de comportamiento (los usa enemy.gd):
##   shield: escudo energético · hangar: lanza interceptores · multi: dispara doble
##   disruptor: balas grandes que pulsan · regen: se regenera · swarm: escuadrones más numerosos
##   scrap: torretas imprecisas · breath: "respira" · plasma: balas grandes y lentas · precise: balas rápidas
const FACTIONS := {
	"alianza": {
		"short": "ALIANZA",
		"name": "ALIANZA DE EXPLORACIÓN", "light": "a_pod", "heavy": "a_pod_heavy", "capital": "a_cap", "station": "station",
		"skins": [["566c86", "94b0c2", "f4f4f4", "f4f4f4"], ["3b5dc9", "94b0c2", "f4f4f4", "f4f4f4"]],
		"trims": ["41a6f6", "3b5dc9"], "glows": ["73eff7", "41a6f6"], "patch": "94b0c2", "patterns": [0, 1],
		"grime": 0.0, "asym": false, "bullet": "73eff7", "flags": ["shield", "precise"],
		"player": {
			"pros": ["Escudo energético de 1 golpe que se recarga", "Balas rápidas y precisas"],
			"cons": ["Daño -20%", "Protocolo de exploración: no usa MISSILE"],
			"mods": {"shield_bonus": 1, "regen_time": 9.0, "shot_speed": 1.25, "dmg": 0.8, "banned": ["MISSILE"]},
		},
	},
	"dominio": {
		"short": "DOMINIO",
		"name": "DOMINIO IMPERIAL", "light": "d_arrow", "heavy": "d_wedge", "capital": "d_ziggurat", "station": "station",
		"skins": [["333c57", "566c86", "94b0c2", "f4f4f4"]],
		"trims": ["566c86", "b13e53"], "glows": ["ef7d57", "b13e53"], "patch": "566c86", "patterns": [0, 5],
		"grime": 0.02, "asym": false, "bullet": "ef7d57", "flags": ["hangar"],
		"player": {
			"pros": ["Artillería: daño +50%", "+1 vida"],
			"cons": ["Acorazado pesado: no usa SPEED", "Cadencia -15%"],
			"mods": {"dmg": 1.5, "lives": 1, "rate": 1.15, "banned": ["SPEED"]},
		},
	},
	"resistencia": {
		"short": "RESISTENCIA",
		"name": "RESISTENCIA LIBRE", "light": "r_crank", "heavy": "r_heavy", "capital": "cruiser", "station": "station",
		"skins": [["333c57", "566c86", "94b0c2", "f4f4f4"], ["29366f", "566c86", "94b0c2", "f4f4f4"]],
		"trims": ["ef7d57", "b13e53", "ffcd75", "a7f070", "41a6f6"], "glows": ["ef7d57", "ffcd75"], "patch": "b13e53",
		"patterns": [1, 2, 3, 4], "grime": 0.1, "asym": false, "bullet": "ffcd75", "flags": ["multi"],
		"player": {
			"pros": ["Armamento múltiple: disparo cuádruple", "Misiles recargan 30% más rápido"],
			"cons": ["Sin tecnología LASER"],
			"mods": {"quad": true, "missile_rate": 0.7, "banned": ["LASER"]},
		},
	},
	"clanes": {
		"short": "CLANES",
		"name": "CLANES GUERREROS", "light": "c_falcon", "heavy": "c_heavy", "capital": "c_cap", "station": "station",
		"skins": [["1a1c2c", "257179", "38b764", "a7f070"]],
		"trims": ["ef7d57", "b13e53"], "glows": ["a7f070"], "patch": "257179", "patterns": [0, 5],
		"grime": 0.05, "asym": false, "bullet": "a7f070", "flags": ["disruptor"],
		"player": {
			"pros": ["Cadencia +25%", "Daño +20%"],
			"cons": ["Código de honor: no usan MISSILE"],
			"mods": {"rate": 0.75, "dmg": 1.2, "banned": ["MISSILE"]},
		},
	},
	"colectivo": {
		"short": "COLECTIVO",
		"name": "COLECTIVO SINTÉTICO", "light": "s_octa", "heavy": "s_cluster", "capital": "s_poly", "station": "s_octa",
		"skins": [["1a1c2c", "333c57", "566c86", "94b0c2"]],
		"trims": ["38b764"], "glows": ["a7f070"], "patch": "333c57", "patterns": [6],
		"grime": 0.0, "asym": false, "bullet": "38b764", "flags": ["regen"],
		"player": {
			"pros": ["Escudo de 1 golpe que se regenera cada 5 s", "+1 power-up de regalo"],
			"cons": ["Lenta: -1 velocidad", "No asimila RIPPLE"],
			"mods": {"shield_bonus": 1, "regen_time": 5.0, "perks": 3, "speed": -1, "banned": ["RIPPLE"]},
		},
	},
	"legion": {
		"short": "LEGIÓN",
		"name": "LEGIÓN DE INTERCEPTORES", "light": "l_chevron", "heavy": "l_heavy", "capital": "l_hub", "station": "station",
		"skins": [["1a1c2c", "5d275d", "566c86", "94b0c2"]],
		"trims": ["ef7d57"], "glows": ["b13e53", "ef7d57"], "patch": "5d275d", "patterns": [0],
		"grime": 0.0, "asym": false, "bullet": "b13e53", "flags": ["swarm"],
		"player": {
			"pros": ["Gran maniobrabilidad: +1 velocidad", "Blanco más chico (hitbox menor)"],
			"cons": ["Una vida menos", "Cazas ligeros sin blindaje: no usa FORCE"],
			"mods": {"speed": 1, "radius": 1.6, "lives": -1, "banned": ["FORCE"]},
		},
	},
	"corsarios": {
		"short": "CORSARIOS",
		"name": "CORSARIOS DEL VACÍO", "light": "k_scrap", "heavy": "k_scrap_heavy", "capital": "k_freighter", "station": "station",
		"skins": [["333c57", "566c86", "94b0c2", "f4f4f4"], ["5d275d", "b13e53", "ef7d57", "ffcd75"]],
		"trims": ["ffcd75"], "glows": ["ef7d57", "ffcd75"], "patch": "ef7d57", "patterns": [4, 5],
		"grime": 0.15, "asym": true, "bullet": "ef7d57", "flags": ["scrap"],
		"player": {
			"pros": ["3 power-ups de regalo", "Botín: gemas y cápsulas valen el doble"],
			"cons": ["Disparos imprecisos", "Tecnología de chatarra: no usa LASER"],
			"mods": {"perks": 3, "loot": 2, "jitter": 0.12, "banned": ["LASER"]},
		},
	},
	"enjambre": {
		"short": "ENJAMBRE",
		"name": "ENJAMBRE BIOMECÁNICO", "light": "b_bug", "heavy": "b_heavy", "capital": "b_hive", "station": "b_bug",
		"skins": [["1a1c2c", "5d275d", "b13e53", "ef7d57"]],
		"trims": ["5d275d"], "glows": ["a7f070", "ffcd75"], "patch": "b13e53", "patterns": [0],
		"grime": 0.0, "asym": false, "bullet": "a7f070", "flags": ["breath", "plasma"],
		"player": {
			"pros": ["Disparos de plasma perforantes"],
			"cons": ["Daño -20%", "Sin escudos: no puede usar FORCE"],
			"mods": {"pierce": true, "dmg": 0.8, "banned": ["FORCE"]},
		},
	},
}
## Dentro de cada facción la nave puede ser ligera o pesada (se suma a los rasgos de la facción).
const SHIP_TYPES := {
	"light": {"name": "CAZA LIGERO", "trait": "ágil: +1 velocidad", "mods": {"speed": 1}},
	"heavy": {"name": "CAZA PESADO", "trait": "robusta: +1 golpe de escudo", "mods": {"shield_bonus": 1}},
}
const CAPITALS := ["a_cap", "d_ziggurat", "c_cap", "s_poly", "l_hub", "k_freighter", "b_hive", "cruiser"]


# ============================================================ grilla de piezas
class Grid:
	var w: int
	var h: int
	var c: PackedInt32Array

	func _init(p_w: int, p_h: int) -> void:
		w = p_w
		h = p_h
		c = PackedInt32Array()
		c.resize(w * h)
		c.fill(0)

	func hw() -> int:
		return w / 2

	## dx = distancia al eje central (0 = columna central izquierda)
	func setd(dx: int, y: int, v: int, only_empty := false) -> void:
		if dx < 0 or dx >= w / 2 or y < 0 or y >= h:
			return
		var i := y * w + (w / 2 - 1 - dx)
		if only_empty and c[i] != 0:
			return
		c[i] = v

	## coordenada absoluta (perfiles y agregados asimétricos)
	func setx(x: int, y: int, v: int) -> void:
		if x >= 0 and y >= 0 and x < w and y < h:
			c[y * w + x] = v

	func trix(a: Vector2, b: Vector2, d: Vector2, v: int) -> void:
		var x0 := int(floor(minf(a.x, minf(b.x, d.x))))
		var x1 := int(ceil(maxf(a.x, maxf(b.x, d.x))))
		var y0 := int(floor(minf(a.y, minf(b.y, d.y))))
		var y1 := int(ceil(maxf(a.y, maxf(b.y, d.y))))
		for x in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				if _inside(Vector2(x + 0.5, y + 0.5), a, b, d):
					setx(x, y, v)

	func ellx(cx: float, cy: float, rx: float, ry: float, v: int) -> void:
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
				var nx := (x + 0.5 - cx) / rx
				var ny := (y + 0.5 - cy) / ry
				if nx * nx + ny * ny <= 1.0:
					setx(x, y, v)

	func linex(x0: float, y0: float, x1: float, y1: float, v: int) -> void:
		var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
		for k in n + 1:
			var t := float(k) / maxf(1.0, n)
			setx(int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), v)

	func get_at(x: int, y: int) -> int:
		if x < 0 or y < 0 or x >= w or y >= h:
			return 0
		return c[y * w + x]

	func rect(dx0: int, dx1: int, y0: int, y1: int, v: int, only_empty := false) -> void:
		for dx in range(mini(dx0, dx1), maxi(dx0, dx1) + 1):
			for y in range(mini(y0, y1), maxi(y0, y1) + 1):
				setd(dx, y, v, only_empty)

	func rectx(x0: int, x1: int, y0: int, y1: int, v: int) -> void:
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			for y in range(mini(y0, y1), maxi(y0, y1) + 1):
				setx(x, y, v)

	func tri(a: Vector2, b: Vector2, d: Vector2, v: int, only_empty := false) -> void:
		var x0 := int(floor(minf(a.x, minf(b.x, d.x))))
		var x1 := int(ceil(maxf(a.x, maxf(b.x, d.x))))
		var y0 := int(floor(minf(a.y, minf(b.y, d.y))))
		var y1 := int(ceil(maxf(a.y, maxf(b.y, d.y))))
		for dx in range(x0, x1 + 1):
			for y in range(y0, y1 + 1):
				if _inside(Vector2(dx + 0.5, y + 0.5), a, b, d):
					setd(dx, y, v, only_empty)

	func ellipse(cdx: float, cy: float, rx: float, ry: float, v: int, only_empty := false) -> void:
		for dx in range(int(cdx - rx) - 1, int(cdx + rx) + 2):
			for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
				var nx := (dx + 0.5 - cdx) / rx
				var ny := (y + 0.5 - cy) / ry
				if nx * nx + ny * ny <= 1.0:
					setd(dx, y, v, only_empty)

	func line(dx0: float, y0: float, dx1: float, y1: float, v: int) -> void:
		var n := int(maxf(absf(dx1 - dx0), absf(y1 - y0))) + 1
		for k in n + 1:
			var t := float(k) / maxf(1.0, n)
			setd(int(round(dx0 + (dx1 - dx0) * t)), int(round(y0 + (y1 - y0) * t)), v)

	func diamond(cdx: float, cy: float, r: float, v: int) -> void:
		tri(Vector2(cdx, cy - r), Vector2(cdx + r, cy), Vector2(cdx - r, cy), v)
		tri(Vector2(cdx - r, cy), Vector2(cdx + r, cy), Vector2(cdx, cy + r), v)

	func mirror() -> void:
		for y in h:
			for x in w / 2:
				c[y * w + (w - 1 - x)] = c[y * w + x]

	func flip_v() -> void:
		var n := PackedInt32Array()
		n.resize(w * h)
		for y in h:
			for x in w:
				n[(h - 1 - y) * w + x] = c[y * w + x]
		c = n

	func _inside(p: Vector2, a: Vector2, b: Vector2, d: Vector2) -> bool:
		var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
		var d2 := (p.x - d.x) * (b.y - d.y) - (b.x - d.x) * (p.y - d.y)
		var d3 := (p.x - a.x) * (d.y - a.y) - (d.x - a.x) * (p.y - a.y)
		var neg := d1 < 0.0 or d2 < 0.0 or d3 < 0.0
		var pos := d1 > 0.0 or d2 > 0.0 or d3 > 0.0
		return not (neg and pos)


# ============================================================ API pública
static func make_ship(rng: RandomNumberGenerator, w: int, h: int, arch: String, pal: Array,
		trim: Color, glow: Color, patch: Color, pattern: int, grime: float,
		asym := false, facing_down := false) -> ImageTexture:
	var g := Grid.new(w - 2, h - 2)
	var big := arch.ends_with("_big")
	var base := arch.trim_suffix("_big")
	_build(g, rng, base, big)
	g.mirror()
	if asym:
		_asym(g, rng, 2 if big else (1 if w >= 24 else 0))
	if facing_down:
		g.flip_v()
	return _render(g, pal, trim, glow, patch, pattern, grime, rng)


## role: "light" | "heavy" | "capital" | "capital_big" | "station" | "transport"
static func faction_ship(rng: RandomNumberGenerator, fkey: String, role: String, w: int, h: int,
		facing_down: bool) -> ImageTexture:
	var f: Dictionary = FACTIONS[fkey]
	var arch := "transport"
	match role:
		"light", "heavy", "capital", "station":
			arch = f[role]
		"capital_big":
			arch = str(f["capital"]) + "_big"
		"groundtank":
			arch = "groundtank"
	var skins: Array = f["skins"]
	var trims: Array = f["trims"]
	var glows: Array = f["glows"]
	var pats: Array = f["patterns"]
	return make_ship(rng, w, h, arch, _cols(skins[rng.randi() % skins.size()]),
		Color(trims[rng.randi() % trims.size()]), Color(glows[rng.randi() % glows.size()]),
		Color(f["patch"]), pats[rng.randi() % pats.size()], f["grime"], f["asym"], facing_down)


## Elige las facciones enemigas de una vuelta (todas distintas).
static func run_factions(seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 13 + 5
	var keys: Array = FACTIONS.keys()
	_shuffle(keys, rng)
	return keys


## Las 3 naves elegibles de la facción fk: tipos y pieles procedurales, con power-ups de regalo
## (respetando lo que la facción no puede usar).
static func player_models(seed_v: int, fk: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7 + 3 + fk.hash() % 1000
	var f: Dictionary = FACTIONS[fk]
	var pm: Dictionary = f["player"]["mods"]
	var banned: Array = pm.get("banned", [])
	var max_lv: Dictionary = pm.get("max_lv", {})
	var n_perks: int = int(pm.get("perks", 2))
	var roles := ["light", "heavy", "light" if rng.randf() < 0.5 else "heavy"]
	var out := []
	for i in 3:
		var role: String = roles[i]
		var arch: String = f[role]
		var skins: Array = f["skins"]
		var pal := _cols(skins[rng.randi() % skins.size()])
		var trims: Array = f["trims"]
		var glows: Array = f["glows"]
		var pats: Array = f["patterns"]
		var trim := Color(trims[rng.randi() % trims.size()])
		var glow := Color(glows[rng.randi() % glows.size()])
		if rng.randf() < 0.4:
			trim = Color(TRIMS_ANY[rng.randi() % TRIMS_ANY.size()])   # pintura personalizada
		var pattern: int = pats[rng.randi() % pats.size()]
		if rng.randf() < 0.5:
			pattern = rng.randi_range(0, 5)
		var patch := Color(f["patch"])
		var grime: float = f["grime"]
		var asym: bool = f["asym"]
		var tex := make_ship(rng, 16, 16, arch, pal, trim, glow, patch, pattern, grime, asym)
		var otex := make_ship(rng, 10, 10, str(f["light"]), pal, trim, glow, patch, pattern, grime, asym)
		var stex := make_side(rng, 18, 12, fk, role, pal, trim, glow, patch, pattern, grime)
		var sotex := make_side(rng, 12, 8, fk, "light", pal, trim, glow, patch, pattern, grime)
		var btex := make_side(rng, 22, 12, fk, "buggy", pal, trim, glow, patch, pattern, grime)
		var pool: Array = []
		for sl in SLOTS:
			if not banned.has(sl):
				pool.append(sl)
		var perks := []
		while perks.size() < n_perks and not pool.is_empty():
			var sl2: String = pool[rng.randi() % pool.size()]
			pool.erase(sl2)
			if sl2 == "RIPPLE":
				pool.erase("LASER")
			elif sl2 == "LASER":
				pool.erase("RIPPLE")
			var lv := mini(rng.randi_range(1, 2), int(max_lv.get(sl2, 4)))
			perks.append([sl2, lv])
		var st: Dictionary = SHIP_TYPES[role]
		out.append({
			"name": _ship_name(rng, fk), "faction": f["name"], "faction_key": fk,
			"arch_name": st["name"], "ship_trait": st["trait"], "ship_mods": st["mods"],
			"tex": tex, "option_tex": otex, "tex_side": stex, "option_tex_side": sotex, "buggy_tex": btex, "perks": perks,
		})
	return out


## Nave de muestra para la pantalla de facciones.
static func faction_icon(seed_v: int, fk: String) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + fk.hash() % 1000
	return faction_ship(rng, fk, "heavy", 16, 16, false)


static func _ship_name(rng: RandomNumberGenerator, fk: String) -> String:
	var bird: String = BIRDS[rng.randi() % BIRDS.size()]
	match fk:
		"alianza":
			return "A.E.E. %s" % bird
		"dominio":
			return "DI-%04d" % rng.randi_range(100, 9999)
		"resistencia":
			return "%s-%d" % [bird, rng.randi_range(1, 9)]
		"clanes":
			return "GARRA %s%s" % [SYL[rng.randi() % SYL.size()], SYL[rng.randi() % SYL.size()]]
		"colectivo":
			return "UNIDAD %d/%d" % [rng.randi_range(1, 9), rng.randi_range(10, 99)]
		"legion":
			return "LX-%03d" % rng.randi_range(1, 999)
		"corsarios":
			return "LA %s" % CORSAIR_NAMES[rng.randi() % CORSAIR_NAMES.size()]
		"enjambre":
			return "ESPÉCIMEN %s" % SYL[rng.randi() % SYL.size()]
	return bird


## Naves enemigas de un sector. fk = facción, o "mixta" (cada tipo de una facción al azar).
## Devuelve texturas por tipo + "factions": {tipo: facción} para los comportamientos.
static func make_set(level: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(level["seed"]) * 31 + 7
	var fk: String = level.get("faction", "dominio")
	var side: bool = level.get("dir", "v") == "h"
	var out := {}
	var fac := {}
	var specs := []
	if side:
		specs = [["drone", "light", 18, 12], ["fighter", "heavy", 20, 14], ["turret", "station", 16, 16],
			["carrier", "capital", 40, 24], ["transport", "transport", 34, 18], ["boss", "capital_big", 68, 42]]
	else:
		specs = [["drone", "light", 14, 14], ["fighter", "heavy", 16, 16], ["turret", "station", 16, 16],
			["carrier", "capital", 32, 30], ["transport", "transport", 30, 24], ["boss", "capital_big", 60, 52]]
	for sp in specs:
		var kind: String = sp[0]
		var f := _pick_faction(rng, fk)
		fac[kind] = f
		if side and kind != "turret":
			out[kind] = faction_side(rng, f, sp[1], sp[2], sp[3])
		else:
			out[kind] = faction_ship(rng, f, sp[1], sp[2], sp[3], true)
	# unidades de superficie (torretas y tanques)
	for u in [["wallgun", "wallgun", 14, 12], ["tank", "tank", 18, 12]]:
		var f2 := _pick_faction(rng, fk)
		fac[u[0]] = f2
		out[u[0]] = faction_side(rng, f2, u[1], u[2], u[3])
	if side:
		var f4 := _pick_faction(rng, fk)
		fac["ufo"] = f4
		out["ufo"] = faction_side(rng, f4, "light", 18, 12)
		var rock_pal := _cols(["333c57", "566c86", "94b0c2", "f4f4f4"])
		out["rock"] = make_side(rng, 12, 10, "", "rock", rock_pal, Color("333c57"), Color.WHITE, Color.WHITE, 0, 0.2)
		out["rock_big"] = make_side(rng, 18, 15, "", "rock_big", rock_pal, Color("333c57"), Color.WHITE, Color.WHITE, 0, 0.2)
	if level.get("bg", "") == "station":
		# nivel final: el jefe es el reactor de la estación, y hay muros de bloques
		var fs := _pick_faction(rng, fk)
		var fd: Dictionary = FACTIONS[fs]
		var skins: Array = fd["skins"]
		var glows: Array = fd["glows"]
		var trims: Array = fd["trims"]
		var spal := _cols(skins[0])
		out["boss"] = make_side(rng, 60, 60, fs, "core", spal, Color(trims[0]), Color(glows[0]), Color(fd["patch"]), 0, 0.0)
		out["block"] = make_side(rng, 12, 12, fs, "block", spal, Color(trims[0]), Color(glows[0]), Color(fd["patch"]), 0, float(fd["grime"]))
		fac["boss"] = fs
		fac["block"] = fs
	var f3 := _pick_faction(rng, fk)
	fac["groundtank"] = f3
	out["groundtank"] = faction_ship(rng, f3, "groundtank", 14, 16, true)
	out["factions"] = fac
	out["side_view"] = side
	return out


static func _pick_faction(rng: RandomNumberGenerator, fk: String) -> String:
	if fk == "mixta":
		var keys: Array = FACTIONS.keys()
		return keys[rng.randi() % keys.size()]
	return fk


# ============================================================ arquetipos
static func _build(g: Grid, rng: RandomNumberGenerator, a: String, big: bool) -> void:
	match a:
		"a_pod":
			_a_pod(g)
		"a_pod_heavy":
			_a_pod_heavy(g)
		"a_cap":
			_a_cap(g, big)
		"d_arrow":
			_d_arrow(g)
		"d_wedge":
			_d_wedge(g)
		"d_ziggurat":
			_d_ziggurat(g, big)
		"r_crank":
			_r_crank(g, rng)
		"r_heavy":
			_r_heavy(g)
		"cruiser":
			_cruiser(g, rng, big)
		"c_falcon":
			_c_falcon(g)
		"c_heavy":
			_c_heavy(g)
		"c_cap":
			_c_cap(g, big)
		"s_octa":
			_s_octa(g)
		"s_cluster":
			_s_cluster(g)
		"s_poly":
			_s_poly(g, rng, big)
		"l_chevron":
			_l_chevron(g)
		"l_heavy":
			_l_heavy(g)
		"l_hub":
			_l_hub(g, big)
		"k_scrap":
			_k_scrap(g)
		"k_scrap_heavy":
			_k_scrap_heavy(g)
		"k_freighter":
			_k_freighter(g, rng, big)
		"b_bug":
			_b_bug(g, rng)
		"b_heavy":
			_b_heavy(g, rng)
		"b_hive":
			_b_hive(g, rng, big)
		"station":
			_station(g)
		"groundtank":
			_unit_groundtank(g)
		_:
			_transport(g, rng)


static func _reactor(g: Grid, cy: float) -> void:
	g.ellipse(0.0, cy, 4.0, 4.0, TRIM)
	g.ellipse(0.0, cy, 2.6, 2.6, COCKPIT)


# ---- 1 ALIANZA
static func _a_pod(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.42, hw * 0.38, hh * 0.4, HULL)
	g.rect(int(hw * 0.35), hw - 3, int(hh * 0.58), int(hh * 0.62), WING)
	g.rect(hw - 2, hw - 1, int(hh * 0.28), hh - 2, ENGINE)
	g.rect(hw - 2, hw - 2, int(hh * 0.32), hh - 3, TRIM)
	g.rect(hw - 2, hw - 1, hh - 1, hh - 1, GLOW)
	g.ellipse(0.0, hh * 0.26, 1.2, 1.6, COCKPIT)
	g.rect(0, 1, int(hh * 0.78), int(hh * 0.8), GLOW)


static func _a_pod_heavy(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.45, hw * 0.5, hh * 0.42, HULL)
	for seg in [[int(hh * 0.1), int(hh * 0.42)], [int(hh * 0.55), hh - 2]]:
		var y0: int = seg[0]
		var y1: int = seg[1]
		g.rect(hw - 2, hw - 1, y0, y1, ENGINE)
		g.rect(hw - 2, hw - 2, y0 + 1, y1 - 1, TRIM)
		g.rect(hw - 2, hw - 1, y1 + 1, y1 + 1, GLOW)
	g.rect(int(hw * 0.45), hw - 3, int(hh * 0.28), int(hh * 0.3), WING)
	g.rect(int(hw * 0.45), hw - 3, int(hh * 0.72), int(hh * 0.74), WING)
	g.ellipse(0.0, hh * 0.3, 1.6, 1.8, COCKPIT)
	g.rect(1, 1, int(hh * 0.45), int(hh * 0.6), GUN)


static func _a_cap(g: Grid, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.46, hw * 0.36, hh * 0.46, HULL)
	g.ellipse(0.0, hh * 0.2, hw * 0.18, hh * 0.12, TRIM if big else COCKPIT)
	if big:
		g.ellipse(0.0, hh * 0.2, hw * 0.12, hh * 0.08, COCKPIT)
	for k in (2 if big else 1):
		var px := hw - 2 - k * 4
		var y0 := int(hh * (0.18 + k * 0.1))
		var y1 := int(hh * (0.8 - k * 0.05))
		var py := int(hh * (0.45 + k * 0.12))
		g.rect(int(hw * 0.3), px - 1, py, py + 1, WING)
		g.rect(px - 1, px, y0, y1, ENGINE)
		g.rect(px - 1, px - 1, y0 + 1, y1 - 1, TRIM)
		g.rect(px - 1, px, y1 + 1, y1 + 1, GLOW)
	for y in range(int(hh * 0.3), int(hh * 0.85), 3):
		g.setd(int(hw * 0.3), y, GUN)      # armamento de precisión
	g.rect(0, int(hw * 0.2), int(hh * 0.9), int(hh * 0.91), GLOW)
	g.rect(0, 0, int(hh * 0.35), int(hh * 0.85), TRIM)
	if big:
		_reactor(g, hh * 0.55)


# ---- 2 DOMINIO
static func _d_arrow(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(hw * 0.7, hh - 3), Vector2(0, hh - 3), HULL)
	g.tri(Vector2(hw * 0.45, hh * 0.55), Vector2(hw, hh - 1), Vector2(hw * 0.45, hh - 2), WING)
	g.rect(0, 0, int(hh * 0.25), int(hh * 0.7), TRIM)
	g.rect(1, 2, hh - 3, hh - 3, ENGINE)
	g.rect(1, 2, hh - 2, hh - 2, GLOW)
	g.rect(0, 0, int(hh * 0.3), int(hh * 0.4), COCKPIT)


static func _d_wedge(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(hw * 0.45, hh - 3), Vector2(0, hh - 3), HULL)
	g.tri(Vector2(2, hh * 0.45), Vector2(hw, hh * 0.88), Vector2(2, hh * 0.75), WING)
	g.rect(hw - 1, hw - 1, int(hh * 0.8) - 3, int(hh * 0.8), GUN)
	g.rect(0, 0, hh - 3, hh - 3, ENGINE)
	g.rect(0, 0, hh - 2, hh - 2, GLOW)
	g.rect(0, 0, int(hh * 0.35), int(hh * 0.45), COCKPIT)
	g.rect(1, 1, int(hh * 0.5), int(hh * 0.68), TRIM)


static func _d_ziggurat(g: Grid, big: bool) -> void:
	# pirámide escalonada vista desde arriba, con baterías de cañones y hangares
	var hh := g.h
	var hw := g.hw()
	var steps := 4 if big else 3
	var cy := hh * 0.48
	for k in steps:
		var f := 1.0 - k / (steps + 0.6)
		var rx := hw * 0.98 * f
		var ry := hh * 0.5 * f
		var v := HULL if k % 2 == 0 else WING
		g.tri(Vector2(0, cy - ry), Vector2(rx, cy + ry * 0.35), Vector2(0, cy + ry * 0.35), v)
		g.tri(Vector2(0, cy + ry * 0.35), Vector2(rx, cy + ry * 0.35), Vector2(0, cy + ry * 0.9), v)
		for t in [0.25, 0.5, 0.75]:
			g.setd(int(rx * t), int(cy - ry + (ry * 1.35) * t), GUN)
	g.rect(int(hw * 0.35), int(hw * 0.5), int(cy + hh * 0.12), int(cy + hh * 0.18), HANGAR)
	if big:
		g.rect(int(hw * 0.55), int(hw * 0.7), int(cy + hh * 0.05), int(cy + hh * 0.1), HANGAR)
	g.rect(0, 1, int(cy - 2), int(cy + 1), COCKPIT)
	for k in (3 if big else 2):
		var ex := k * 3
		g.rect(ex, ex + 1, int(cy + hh * 0.42), int(cy + hh * 0.44), ENGINE)
		g.rect(ex, ex + 1, int(cy + hh * 0.45), int(cy + hh * 0.45), GLOW)


# ---- 3 RESISTENCIA
static func _r_crank(g: Grid, rng: RandomNumberGenerator) -> void:
	# alas articuladas (acodadas) + motores expuestos
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(1, 3), Vector2(0, 3), HULL)
	g.rect(0, 0, 2, hh - 3, HULL)
	var j := int(hw * 0.5)
	var ry := int(hh * 0.5)
	g.tri(Vector2(0, ry - 1), Vector2(j, ry + 2), Vector2(0, ry + 3), WING)
	g.tri(Vector2(j - 1, ry + 1), Vector2(hw, ry - 2 + rng.randi_range(-1, 1)), Vector2(j - 1, ry + 4), WING)
	g.setd(j - 1, ry + 2, GUN)               # bisagra
	g.rect(hw - 1, hw - 1, ry - 4, ry - 1, GUN)
	g.rect(1, 2, hh - 6, hh - 2, ENGINE)
	g.setd(2, hh - 4, GLOW)
	g.rect(1, 2, hh - 1, hh - 1, GLOW)
	g.rect(0, 0, 3, 5, COCKPIT)
	g.setd(1, int(hh * 0.25), GUN)


static func _r_heavy(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.rect(0, 1, 1, hh - 3, HULL)
	g.tri(Vector2(0, 0), Vector2(2, 2), Vector2(0, 2), HULL)
	var j := int(hw * 0.55)
	var ry := int(hh * 0.45)
	g.tri(Vector2(1, ry - 2), Vector2(j, ry + 2), Vector2(1, ry + 4), WING)
	g.tri(Vector2(j - 1, ry), Vector2(hw, ry - 3), Vector2(j - 1, ry + 4), WING)
	g.setd(j - 1, ry + 2, GUN)
	g.rect(hw - 1, hw - 1, ry - 5, ry - 2, GUN)
	g.rect(j, j, ry - 3, ry - 1, GUN)
	for ex in [2, j + 1]:
		g.rect(ex, ex + 1, ry + 4, hh - 2, ENGINE)
		g.rect(ex, ex + 1, hh - 1, hh - 1, GLOW)
	g.rect(0, 0, 2, 4, COCKPIT)


static func _cruiser(g: Grid, rng: RandomNumberGenerator, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	var core := maxi(2, int(hw * (0.28 if big else 0.3)))
	var nh := 6 + (4 if big else 0)
	g.tri(Vector2(0, 0), Vector2(core, nh), Vector2(0, nh), HULL)
	g.rect(0, core - 1, nh, hh - 4, HULL)
	var y := nh + rng.randi_range(0, 2)
	while y < hh - 7:
		var sh := rng.randi_range(3, 5) + (2 if big else 0)
		var sw := rng.randi_range(core + 1, int(hw * (0.62 if big else 0.58)))
		var y1 := mini(y + sh - 1, hh - 6)
		g.rect(0, sw - 1, y, y1, HULL)
		if rng.randf() < 0.4:
			g.rect(sw - 1, sw - 1, y1, y1, TRIM)
		if rng.randf() < (0.85 if big else 0.5):
			g.rect(sw - 1, sw - 1 + (1 if big else 0), y, y + (1 if big else 0), GUN)
		if rng.randf() < 0.6:
			var gx := rng.randi_range(1, maxi(1, sw - 3))
			g.rect(gx, gx + (1 if big else 0), y + 1, y + 1 + (1 if big else 0), ENGINE)
		y = y1 + rng.randi_range(2, 4)
	var wy := int(hh * rng.randf_range(0.5, 0.62))
	g.tri(Vector2(core - 1, wy), Vector2(hw, wy + int(hh * 0.28)), Vector2(core - 1, wy + int(hh * 0.2)), WING, true)
	var nx := hw - 3 if big else hw - 2
	var nw := 2 if big else 1
	var ny0 := int(hh * 0.42)
	var ny1 := int(hh * 0.82)
	g.rect(nx, nx + nw, ny0, ny1, ENGINE)
	g.rect(nx, nx + nw, ny0 - 1, ny0 - 1, GUN)
	g.rect(nx, nx + nw, ny1 + 1, ny1 + 1, GLOW)
	g.rect(core, nx - 1, (ny0 + ny1) / 2, (ny0 + ny1) / 2, WING)
	for k in (2 if big else 1):
		var ex := k * 2
		g.rect(ex, ex + 1, hh - 4, hh - 2, ENGINE)
		g.rect(ex, ex + 1, hh - 1, hh - 1, GLOW)
	g.rect(0, 1 if big else 0, nh - 3, nh - 1, COCKPIT)
	if big:
		_reactor(g, hh * 0.45)


# ---- 4 CLANES GUERREROS
static func _c_falcon(g: Grid) -> void:
	# halcón en picada: garras al frente, alas inclinadas hacia atrás, cola en abanico
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(1.5, 3), Vector2(0, 4), HULL)
	g.ellipse(0.0, hh * 0.42, 2.2, hh * 0.32, HULL)
	g.tri(Vector2(1, hh * 0.3), Vector2(hw, hh * 0.72), Vector2(2, hh * 0.62), WING)
	g.tri(Vector2(hw * 0.55, hh * 0.52), Vector2(hw, hh * 0.85), Vector2(hw * 0.75, hh * 0.62), WING)
	for k in 3:
		g.setd(hw - 2 - k * 2, int(hh * 0.7) + k - 1, E)    # plumas aserradas
	g.line(2, int(hh * 0.28), 3, 1, GUN)                   # garras
	g.tri(Vector2(0, hh * 0.72), Vector2(2.5, hh - 1), Vector2(0, hh - 1), TRIM)
	g.setd(hw - 1, int(hh * 0.72), GLOW)                   # disruptor
	g.setd(0, int(hh * 0.25), COCKPIT)


static func _c_heavy(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(2, 4), Vector2(0, 5), HULL)
	g.ellipse(0.0, hh * 0.45, 3.0, hh * 0.35, HULL)
	g.tri(Vector2(2, hh * 0.25), Vector2(hw, hh * 0.62), Vector2(2, hh * 0.55), WING)
	g.tri(Vector2(2, hh * 0.5), Vector2(hw, hh * 0.9), Vector2(3, hh * 0.72), WING)
	for k in 3:
		g.setd(hw - 1 - k * 2, int(hh * 0.6) + k, E)
	g.line(3, int(hh * 0.3), 4, 0, GUN)
	g.setd(hw - 1, int(hh * 0.6) - 1, GLOW)
	g.setd(hw - 2, int(hh * 0.88), GLOW)
	g.tri(Vector2(0, hh * 0.75), Vector2(3, hh - 1), Vector2(0, hh - 1), TRIM)
	g.rect(0, 0, int(hh * 0.22), int(hh * 0.3), COCKPIT)


static func _c_cap(g: Grid, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(hw * 0.18, hh * 0.18), Vector2(0, hh * 0.22), HULL)
	g.ellipse(0.0, hh * 0.45, hw * 0.25, hh * 0.35, HULL)
	g.tri(Vector2(hw * 0.15, hh * 0.22), Vector2(hw, hh * 0.62), Vector2(hw * 0.2, hh * 0.58), WING)
	g.tri(Vector2(hw * 0.2, hh * 0.5), Vector2(hw * 0.95, hh * 0.95), Vector2(hw * 0.3, hh * 0.75), WING)
	for k in 5:
		g.setd(hw - 1 - k * 3, int(hh * 0.62) + k, E)
	g.line(int(hw * 0.22), int(hh * 0.25), int(hw * 0.32), 1, GUN)
	g.line(int(hw * 0.22) + 1, int(hh * 0.25), int(hw * 0.32) + 1, 1, GUN)
	g.tri(Vector2(0, hh * 0.72), Vector2(hw * 0.2, hh - 1), Vector2(0, hh - 1), TRIM)
	g.setd(hw - 1, int(hh * 0.62) - 1, GLOW)
	g.setd(int(hw * 0.9), int(hh * 0.93), GLOW)
	g.ellipse(0.0, hh * 0.3, 2.0, 2.5, COCKPIT)
	if big:
		_reactor(g, hh * 0.5)


# ---- 5 COLECTIVO SINTÉTICO
static func _s_octa(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	var cy := (hh - 1) / 2.0
	g.tri(Vector2(0, 0), Vector2(hw - 0.5, cy + 0.5), Vector2(0, cy + 0.5), HULL)
	g.tri(Vector2(0, cy + 0.5), Vector2(hw - 0.5, cy + 0.5), Vector2(0, hh), HULL)
	g.tri(Vector2(0, cy - hh * 0.25), Vector2(hw * 0.5, cy + 0.5), Vector2(0, cy + 0.5), WING)
	g.tri(Vector2(0, cy + 0.5), Vector2(hw * 0.5, cy + 0.5), Vector2(0, cy + hh * 0.3), WING)
	g.setd(0, int(cy), COCKPIT)
	g.setd(hw - 1, int(cy), GLOW)


static func _s_cluster(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.diamond(0.0, hh * 0.5, hw * 0.55, HULL)
	g.diamond(hw * 0.75, hh * 0.3, hw * 0.25, WING)
	g.diamond(hw * 0.75, hh * 0.72, hw * 0.25, WING)
	g.line(0, int(hh * 0.5), int(hw * 0.75), int(hh * 0.3), TRIM)
	g.line(0, int(hh * 0.5), int(hw * 0.75), int(hh * 0.72), TRIM)
	g.setd(0, int(hh * 0.5), COCKPIT)
	g.setd(int(hw * 0.75), int(hh * 0.3), GLOW)
	g.setd(int(hw * 0.75), int(hh * 0.72), GLOW)


static func _s_poly(g: Grid, rng: RandomNumberGenerator, big: bool) -> void:
	# estructura modular de poliedros unidos por circuitos
	var hh := g.h
	var hw := g.hw()
	var cell := 7 if big else 5
	var mods := []
	for row in range(1, hh / cell):
		for col in range(0, hw / cell + 1):
			var cdx := col * cell + (cell / 2 if row % 2 == 1 else 0)
			var cy := row * cell
			if cdx >= hw - 1:
				continue
			var d := pow(float(cdx) / hw, 2.0) + pow((cy - hh / 2.0) / (hh / 2.0), 2.0)
			if d < 0.85 and (rng.randf() < 0.82 or col == 0):
				mods.append(Vector2(cdx, cy))
	var rr := cell * 0.62
	for m in mods:
		var mv: Vector2 = m
		g.diamond(mv.x, mv.y, rr, HULL)
	for m in mods:
		var mv: Vector2 = m
		g.setd(int(mv.x), int(mv.y), GLOW if rng.randf() < 0.35 else TRIM)
		g.line(mv.x, mv.y, mv.x + cell / 2.0, mv.y + cell / 2.0, TRIM)
	if big:
		_reactor(g, hh * 0.5)
	else:
		g.setd(0, hh / 2, COCKPIT)


# ---- 6 LEGIÓN DE INTERCEPTORES
static func _l_chevron(g: Grid) -> void:
	# cabina central compacta + paneles angulares en V + propulsión doble
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.38, 1.8, 2.4, HULL)
	g.setd(0, int(hh * 0.36), COCKPIT)
	g.tri(Vector2(1, hh * 0.28), Vector2(hw, hh * 0.72), Vector2(hw - 2.5, hh * 0.85), WING)
	g.tri(Vector2(1, hh * 0.28), Vector2(hw - 2.5, hh * 0.85), Vector2(1, hh * 0.55), WING)
	g.line(2, int(hh * 0.4), hw - 2, int(hh * 0.74), TRIM)
	g.rect(hw - 3, hw - 2, int(hh * 0.84), int(hh * 0.86), ENGINE)
	g.rect(hw - 3, hw - 2, int(hh * 0.87), int(hh * 0.87), GLOW)
	g.setd(0, int(hh * 0.1), GUN)


static func _l_heavy(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.35, 2.2, 3.0, HULL)
	g.setd(0, int(hh * 0.32), COCKPIT)
	for off in [0.0, 3.0]:
		var o: float = off
		g.tri(Vector2(1, hh * 0.22 + o), Vector2(hw - o * 0.5, hh * 0.62 + o), Vector2(hw - 3 - o * 0.5, hh * 0.78 + o), WING)
	g.line(2, int(hh * 0.35), hw - 2, int(hh * 0.66), TRIM)
	g.rect(hw - 4, hw - 3, int(hh * 0.92), int(hh * 0.94), GLOW)
	g.rect(1, 1, 0, int(hh * 0.18), GUN)


static func _l_hub(g: Grid, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.45, hw * 0.28, hh * 0.28, HULL)
	g.ellipse(0.0, hh * 0.45, hw * 0.18, hh * 0.18, WING)
	g.ellipse(0.0, hh * 0.45, hw * 0.1, hh * 0.1, COCKPIT)
	for k in (3 if big else 2):
		var y := hh * (0.2 + k * 0.25)
		g.tri(Vector2(hw * 0.2, y), Vector2(hw, y + hh * 0.18), Vector2(hw * 0.85, y + hh * 0.28), WING, true)
		g.line(int(hw * 0.3), int(y + hh * 0.06), int(hw * 0.9), int(y + hh * 0.2), HANGAR)
		g.setd(int(hw * 0.92), int(y + hh * 0.24), GLOW)
	g.rect(0, 1, int(hh * 0.85), int(hh * 0.95), ENGINE)
	g.rect(0, 1, int(hh * 0.96), int(hh * 0.96), GLOW)


# ---- 7 CORSARIOS (base simétrica; luego _asym agrega lo improvisado)
static func _k_scrap(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.rect(0, 2, 3, hh - 4, HULL)
	g.tri(Vector2(0, 0), Vector2(2.5, 3), Vector2(0, 3), HULL)
	g.rect(0, 0, 2, 3, COCKPIT)
	g.rect(3, hw - 2, int(hh * 0.5), int(hh * 0.62), WING)


static func _k_scrap_heavy(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	g.rect(0, 3, 2, hh - 4, HULL)
	g.rect(0, 1, 0, 1, HULL)
	g.rect(0, 0, 2, 3, COCKPIT)
	g.rect(4, hw - 2, 4, int(hh * 0.6), WING)
	g.rect(4, hw - 2, int(hh * 0.35), int(hh * 0.35), TRIM)


static func _k_freighter(g: Grid, rng: RandomNumberGenerator, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	var core := int(hw * 0.4)
	g.rect(0, core, 4, hh - 6, HULL)
	g.tri(Vector2(0, 0), Vector2(core, 4), Vector2(0, 4), HULL)
	g.rect(0, 1, 4, 6, COCKPIT)
	var y := 8
	while y < hh - 12:
		var rw := rng.randi_range(2, maxi(2, int(hw * 0.35)))
		g.rect(core + 1, core + rw, y, y + 2, WING)      # bastidores de carga
		if rng.randf() < 0.3:
			g.rect(core + 1, core + rw, y + 3, y + 3, TRIM)
		y += 4 + rng.randi_range(0, 2)
	if big:
		_reactor(g, hh * 0.5)


static func _asym(g: Grid, rng: RandomNumberGenerator, scale: int) -> void:
	var w := g.w
	var h := g.h
	var cx := w / 2
	var right := rng.randf() < 0.5
	# módulos de carga pegados de un solo lado
	for k in 1 + scale:
		var y0 := rng.randi_range(2, maxi(2, h - 8))
		var hgt := rng.randi_range(2, 3 + scale * 2)
		var d0 := rng.randi_range(1, 2 + scale)
		var d1 := mini(d0 + rng.randi_range(1, 2 + scale), w / 2 - 1)
		g.rectx(_sx(cx, d0, right), _sx(cx, d1, right), y0, mini(h - 3, y0 + hgt), WING)
	# motor sobredimensionado de un lado, motor chico del otro
	var ew := mini(w / 2 - 1, 2 + scale * 4)
	var ey := h - 6 - scale * 4
	g.rectx(_sx(cx, 0, right), _sx(cx, ew, right), ey, h - 2, ENGINE)
	g.rectx(_sx(cx, 1, right), _sx(cx, ew - 1, right), h - 1, h - 1, GLOW)
	g.rectx(_sx(cx, 1, right), _sx(cx, ew - 1, right), ey + 1, ey + 1, TRIM)
	g.rectx(_sx(cx, 0, not right), _sx(cx, 1, not right), h - 4, h - 2, ENGINE)
	g.setx(_sx(cx, 0, not right), h - 1, GLOW)
	# torretas improvisadas sobre el casco
	var placed := 0
	for tries in 200:
		if placed >= 1 + scale * 2:
			break
		var x := rng.randi_range(1, w - 2)
		var y := rng.randi_range(2, h - 6)
		var p := g.get_at(x, y)
		if (p == HULL or p == WING) and g.get_at(x, y - 1) == E:
			g.setx(x, y - 1, GUN)
			g.setx(x, y, GUN)
			placed += 1
	# parches de chapa
	for k in 1 + scale * 2:
		var x2 := rng.randi_range(1, w - 3)
		var y2 := rng.randi_range(2, h - 4)
		for xx in [x2, x2 + 1]:
			var q := g.get_at(xx, y2)
			if q == HULL or q == WING:
				g.setx(xx, y2, PATCH)


static func _sx(cx: int, d: int, right: bool) -> int:
	return cx + d if right else cx - 1 - d


# ---- 8 ENJAMBRE BIOMECÁNICO
static func _b_bug(g: Grid, rng: RandomNumberGenerator) -> void:
	var hh := g.h
	var hw := g.hw()
	g.ellipse(0.0, hh * 0.4, hw * 0.55, hh * 0.34, HULL)
	for y in range(int(hh * 0.2), int(hh * 0.7), 3):
		g.rect(0, int(hw * 0.4), y, y, TRIM)              # placas del caparazón
	g.line(1, int(hh * 0.08), 2, 0, BONE)                  # mandíbulas
	for k in 2:
		var x0 := k * 2
		g.line(x0, int(hh * 0.7), x0 + rng.randi_range(0, 1), hh - 1, WING)   # tentáculos
	g.setd(1, int(hh * 0.32), COCKPIT)


static func _b_heavy(g: Grid, rng: RandomNumberGenerator) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(1, hh * 0.25), Vector2(hw, hh * 0.45), Vector2(1, hh * 0.75), MEMBRANE)
	g.line(1, int(hh * 0.3), hw - 1, int(hh * 0.45), BONE)
	g.line(1, int(hh * 0.55), hw - 1, int(hh * 0.48), BONE)
	g.ellipse(0.0, hh * 0.42, hw * 0.42, hh * 0.36, HULL)
	for y in range(int(hh * 0.18), int(hh * 0.72), 3):
		g.rect(0, int(hw * 0.3), y, y, TRIM)
	g.line(1, 1, 2, 0, BONE)
	for k in 3:
		g.line(k, int(hh * 0.72), k + rng.randi_range(-1, 1), hh - 1, WING)
	g.setd(1, int(hh * 0.3), COCKPIT)
	g.setd(int(hw * 0.35), int(hh * 0.5), GLOW)


static func _b_hive(g: Grid, rng: RandomNumberGenerator, big: bool) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(hw * 0.2, hh * 0.2), Vector2(hw, hh * 0.4), Vector2(hw * 0.25, hh * 0.7), MEMBRANE)
	for k in 3:
		g.line(int(hw * 0.25), int(hh * (0.25 + k * 0.15)), hw - 1, int(hh * (0.38 + k * 0.06)), BONE)
	var segs := 4 if big else 3
	for k in segs:
		var cy := hh * (0.18 + k * 0.6 / segs)
		var rx := hw * (0.42 - k * 0.05)
		var ry := hh * 0.16
		g.ellipse(0.0, cy, rx, ry, HULL)
		g.rect(0, int(rx * 0.8), int(cy + ry * 0.6), int(cy + ry * 0.6), TRIM)
		g.tri(Vector2(rx * 0.8, cy - ry * 0.3), Vector2(rx + 2, cy + ry * 0.2), Vector2(rx * 0.8, cy + ry * 0.5), BONE)
	for k in (3 if big else 2):
		var x0 := 1 + k * 3
		g.line(x0, int(hh * 0.78), x0 + rng.randi_range(-1, 2), hh - 1, WING)
	for k in 3:
		g.ellipse(hw * 0.2, hh * (0.3 + k * 0.18), 1.5, 1.2, GLOW)     # sacos de plasma
	g.ellipse(0.0, hh * 0.12, 2.0, 1.6, COCKPIT)
	if big:
		_reactor(g, hh * 0.5)


# ---- genéricos
static func _station(g: Grid) -> void:
	var hh := g.h
	var hw := g.hw()
	var r := hw - 1.0
	var cy := hh * 0.55
	g.rect(hw - 2, hw - 1, hh - 3, hh - 1, ENGINE)
	g.rect(hw - 2, hw - 1, int(hh * 0.2), int(hh * 0.2) + 2, ENGINE)
	g.ellipse(0.0, cy, r, r, HULL)
	g.ellipse(0.0, cy, r - 1.5, r - 1.5, TRIM)
	g.ellipse(0.0, cy, r - 2.5, r - 2.5, HULL)
	g.rect(0, 0, 0, int(cy), GUN)
	g.rect(0, 0, int(cy) - 1, int(cy) + 1, COCKPIT)


static func _transport(g: Grid, rng: RandomNumberGenerator) -> void:
	var hh := g.h
	var hw := g.hw()
	g.tri(Vector2(0, 0), Vector2(3, 4), Vector2(0, 4), HULL)
	g.rect(0, hw - 3, 4, hh - 5, HULL)
	for k in rng.randi_range(2, 3):
		var x0 := 1 + k * 4
		if x0 + 2 < hw - 2:
			g.rect(x0, x0 + 2, 6, hh - 7, WING)
	g.rect(0, 1, 2, 4, COCKPIT)
	g.rect(hw - 2, hw - 1, 6, 9, ENGINE)
	g.rect(1, 2, hh - 4, hh - 2, ENGINE)
	g.rect(1, 2, hh - 1, hh - 1, GLOW)
	g.rect(hw - 5, hw - 4, hh - 4, hh - 2, ENGINE)
	g.rect(hw - 5, hw - 4, hh - 1, hh - 1, GLOW)


# ============================================================ VISTA LATERAL (sectores horizontales)
## En los sectores horizontales las naves se ven DE PERFIL (nariz a la derecha), como en los
## shmups clásicos de scroll lateral. No se espejan: cada perfil se dibuja completo.

static func make_side(rng: RandomNumberGenerator, w: int, h: int, fk: String, role: String,
		pal: Array, trim: Color, glow: Color, patch: Color, pattern: int, grime: float) -> ImageTexture:
	var g := Grid.new(w - 2, h - 2)
	match role:
		"light":
			_side_ship(g, rng, fk, false)
		"heavy":
			_side_ship(g, rng, fk, true)
		"capital":
			_side_capital(g, rng, fk, false)
		"capital_big":
			_side_capital(g, rng, fk, true)
		"transport":
			_side_transport(g)
		"wallgun":
			_unit_wallgun(g)
		"tank":
			_unit_tank(g)
		"buggy":
			_side_buggy(g)
		"rock", "rock_big":
			_rock(g, rng)
		"core":
			_station_core(g, rng)
		"block":
			_station_block(g)
	return _render(g, pal, trim, glow, patch, pattern, grime, rng, true)


static func faction_side(rng: RandomNumberGenerator, fkey: String, role: String, w: int, h: int) -> ImageTexture:
	var f: Dictionary = FACTIONS[fkey]
	var skins: Array = f["skins"]
	var trims: Array = f["trims"]
	var glows: Array = f["glows"]
	var pats: Array = f["patterns"]
	return make_side(rng, w, h, fkey, role, _cols(skins[rng.randi() % skins.size()]),
		Color(trims[rng.randi() % trims.size()]), Color(glows[rng.randi() % glows.size()]),
		Color(f["patch"]), pats[rng.randi() % pats.size()], f["grime"])


static func _r(g: Grid, x0: float, x1: float, y0: float, y1: float, v: int) -> void:
	g.rectx(int(x0), int(x1), int(y0), int(y1), v)


static func _side_ship(g: Grid, rng: RandomNumberGenerator, fk: String, heavy: bool) -> void:
	var W := float(g.w)
	var H := float(g.h)
	match fk:
		"alianza":
			g.ellx(W * 0.5, H * 0.38, W * 0.4, H * 0.26, HULL)
			g.ellx(W * 0.66, H * 0.24, W * 0.13, H * 0.13, COCKPIT)
			_r(g, W * 0.38, W * 0.44, H * 0.55, H * 0.7, WING)
			_r(g, W * 0.08, W * 0.78, H * 0.7, H * 0.88, ENGINE)      # módulo de propulsión externo
			_r(g, W * 0.12, W * 0.72, H * 0.78, H * 0.78, TRIM)
			_r(g, 0, 1, H * 0.7, H * 0.88, GLOW)
			g.trix(Vector2(W * 0.06, H * 0.36), Vector2(W * 0.18, H * 0.02), Vector2(W * 0.32, H * 0.36), WING)
			if heavy:
				_r(g, W * 0.85, W - 1, H * 0.42, H * 0.46, GUN)
				_r(g, W * 0.2, W * 0.6, H * 0.36, H * 0.36, TRIM)
		"dominio":
			g.trix(Vector2(W - 1, H * 0.6), Vector2(0, H * 0.2), Vector2(0, H * 0.95), HULL)
			_r(g, W * 0.1, W * 0.45, H * 0.22, H * 0.32, WING)
			_r(g, W * 0.15, W * 0.25, H * 0.08, H * 0.22, COCKPIT)
			_r(g, 0, 0, H * 0.35, H * 0.85, GLOW)
			g.linex(W * 0.1, H * 0.55, W * 0.85, H * 0.6, TRIM)
			if heavy:
				g.trix(Vector2(W * 0.25, H * 0.6), Vector2(W * 0.05, H - 1), Vector2(W * 0.5, H * 0.7), WING)
				_r(g, W * 0.55, W * 0.75, H * 0.68, H * 0.7, GUN)
		"resistencia":
			_r(g, W * 0.12, W * 0.82, H * 0.38, H * 0.6, HULL)
			g.trix(Vector2(W * 0.82, H * 0.38), Vector2(W - 1, H * 0.5), Vector2(W * 0.82, H * 0.6), HULL)
			g.ellx(W * 0.6, H * 0.32, W * 0.1, H * 0.12, COCKPIT)
			g.trix(Vector2(W * 0.35, H * 0.55), Vector2(W * 0.55, H * 0.6), Vector2(W * 0.42, H * 0.78), WING)   # ala articulada
			g.trix(Vector2(W * 0.42, H * 0.75), Vector2(W * 0.2, H - 1), Vector2(W * 0.5, H * 0.8), WING)
			g.setx(int(W * 0.44), int(H * 0.76), GUN)                                                           # bisagra
			_r(g, 0, W * 0.3, H * 0.12, H * 0.34, ENGINE)                                                        # motor expuesto
			_r(g, 0, 0, H * 0.15, H * 0.31, GLOW)
			_r(g, W * 0.75, W - 2, H * 0.62, H * 0.66, GUN)
			if heavy:
				_r(g, 0, W * 0.25, H * 0.62, H * 0.8, ENGINE)
				_r(g, 0, 0, H * 0.64, H * 0.78, GLOW)
		"clanes":
			g.ellx(W * 0.5, H * 0.42, W * 0.3, H * 0.22, HULL)
			g.trix(Vector2(W - 1, H * 0.48), Vector2(W * 0.72, H * 0.28), Vector2(W * 0.72, H * 0.6), HULL)   # pico
			g.trix(Vector2(W * 0.62, H * 0.45), Vector2(W * 0.04, H * 0.98), Vector2(W * 0.36, H * 0.55), WING) # ala inclinada
			for k in 3:
				g.setx(int(W * (0.14 + k * 0.09)), int(H * (0.9 - k * 0.1)), E)                                 # plumas
			g.trix(Vector2(W * 0.24, H * 0.4), Vector2(0, H * 0.12), Vector2(0, H * 0.6), TRIM)                # cola
			g.linex(W * 0.7, H * 0.62, W * 0.85, H * 0.82, GUN)                                                 # garra
			g.setx(int(W * 0.78), int(H * 0.36), COCKPIT)
			g.setx(int(W * 0.06), int(H * 0.94), GLOW)
			if heavy:
				g.linex(W * 0.62, H * 0.64, W * 0.74, H * 0.86, GUN)
				g.trix(Vector2(W * 0.5, H * 0.35), Vector2(W * 0.25, 0), Vector2(W * 0.6, H * 0.25), WING)
		"colectivo":
			g.trix(Vector2(W * 0.5, 0), Vector2(W * 0.95, H * 0.5), Vector2(W * 0.05, H * 0.5), HULL)
			g.trix(Vector2(W * 0.05, H * 0.5), Vector2(W * 0.95, H * 0.5), Vector2(W * 0.5, H - 1), HULL)
			g.trix(Vector2(W * 0.5, H * 0.2), Vector2(W * 0.75, H * 0.5), Vector2(W * 0.25, H * 0.5), WING)
			g.trix(Vector2(W * 0.25, H * 0.5), Vector2(W * 0.75, H * 0.5), Vector2(W * 0.5, H * 0.8), WING)
			g.linex(W * 0.1, H * 0.5, W * 0.9, H * 0.5, TRIM)
			g.setx(int(W * 0.5), int(H * 0.5), COCKPIT)
			g.setx(int(W * 0.05) + 1, int(H * 0.5), GLOW)
			g.setx(int(W * 0.93), int(H * 0.5), GLOW)
			if heavy:
				g.linex(W * 0.5, H * 0.05, W * 0.5, H * 0.95, TRIM)
		"legion":
			g.ellx(W * 0.6, H * 0.5, W * 0.14, H * 0.22, HULL)
			g.setx(int(W * 0.66), int(H * 0.45), COCKPIT)
			g.trix(Vector2(W * 0.55, H * 0.4), Vector2(W * 0.08, 0), Vector2(W * 0.28, 0), WING)
			g.trix(Vector2(W * 0.55, H * 0.6), Vector2(W * 0.08, H - 1), Vector2(W * 0.28, H - 1), WING)
			g.linex(W * 0.5, H * 0.35, W * 0.15, H * 0.04, TRIM)
			g.linex(W * 0.5, H * 0.65, W * 0.15, H * 0.96, TRIM)
			_r(g, W * 0.06, W * 0.14, 0, 0, GLOW)
			_r(g, W * 0.06, W * 0.14, H - 1, H - 1, GLOW)
			_r(g, W * 0.74, W * 0.9, H * 0.5, H * 0.5, GUN)
			if heavy:
				_r(g, W * 0.74, W * 0.9, H * 0.4, H * 0.4, GUN)
				_r(g, W * 0.74, W * 0.9, H * 0.6, H * 0.6, GUN)
		"corsarios":
			_r(g, W * 0.12, W * 0.88, H * 0.3, H * 0.78, HULL)
			_r(g, W * 0.6, W * 0.8, H * 0.15, H * 0.3, COCKPIT)
			_r(g, W * 0.25, W * 0.5, H * 0.12, H * 0.3, WING)            # contenedor
			_r(g, 0, W * 0.28, H * 0.2, H - 1, ENGINE)                    # motor sobredimensionado
			_r(g, 0, 0, H * 0.25, H - 2, GLOW)
			g.setx(int(W * 0.4), int(H * 0.04), GUN)                      # torreta improvisada
			g.setx(int(W * 0.4), int(H * 0.1), GUN)
			for k in 3:
				var x := rng.randi_range(int(W * 0.3), int(W * 0.85))
				var y := rng.randi_range(int(H * 0.35), int(H * 0.72))
				if g.get_at(x, y) == HULL:
					g.setx(x, y, PATCH)
			if heavy:
				_r(g, W * 0.45, W * 0.7, H * 0.78, H * 0.92, WING)
				g.setx(int(W * 0.86), int(H * 0.86), GUN)
		"enjambre":
			g.ellx(W * 0.5, H * 0.6, W * 0.4, H * 0.5, HULL)
			_r(g, 0, g.w - 1, H * 0.68, H - 1, E)                          # caparazón: sólo la cúpula
			for y in g.h:
				for x in g.w:
					if g.get_at(x, y) == HULL and x % 3 == 0 and y > H * 0.25:
						g.setx(x, y, TRIM)                                  # placas
			g.linex(W * 0.86, H * 0.5, W - 1, H * 0.68, BONE)             # mandíbula
			for k in 3:
				g.linex(W * (0.3 + k * 0.13), H * 0.66, W * (0.12 + k * 0.13) + rng.randi_range(-1, 1), H - 1, WING)   # tentáculos
			g.setx(int(W * 0.76), int(H * 0.42), COCKPIT)
			if heavy:
				g.trix(Vector2(W * 0.35, H * 0.25), Vector2(W * 0.15, 0), Vector2(W * 0.65, H * 0.15), MEMBRANE)
				g.linex(W * 0.35, H * 0.24, W * 0.2, H * 0.02, BONE)


static func _side_capital(g: Grid, rng: RandomNumberGenerator, fk: String, big: bool) -> void:
	var W := float(g.w)
	var H := float(g.h)
	if fk == "dominio":
		# acorazado piramidal de perfil: escalones con baterías, quilla y hangares
		var steps := 4 if big else 3
		for k in steps:
			var y1 := H * (0.55 - k * 0.12)
			var y0 := H * (0.55 - (k + 1) * 0.12)
			var x0 := W * (0.04 + k * 0.09)
			_r(g, x0, W * (0.96 - k * 0.13), y0, y1, HULL if k % 2 == 0 else WING)
			for t in [0.3, 0.55, 0.8]:
				g.setx(int(x0 + W * (0.92 - k * 0.22) * t), int(y0) - 1, GUN)
		g.trix(Vector2(W * 0.96, H * 0.55), Vector2(W * 0.04, H * 0.55), Vector2(W * 0.2, H * 0.92), HULL)
		_r(g, W * 0.3, W * 0.42, H * 0.62, H * 0.72, HANGAR)
		_r(g, W * 0.5, W * 0.62, H * 0.62, H * 0.7, HANGAR)
		var top := H * (0.55 - steps * 0.12)
		_r(g, W * 0.3, W * 0.36, top - 2, top, COCKPIT)
		_r(g, 0, 0, H * 0.3, H * 0.7, GLOW)
	elif fk == "resistencia":
		_side_ship(g, rng, fk, true)
		_r(g, W * 0.45, W * 0.55, H * 0.2, H * 0.38, HULL)            # torre de mando
		_r(g, W * 0.47, W * 0.53, H * 0.22, H * 0.26, COCKPIT)
	else:
		_side_ship(g, rng, fk, true)
	# torretas sobre el borde superior del casco
	var placed := 0
	for tries in 300:
		if placed >= (5 if big else 2):
			break
		var x := rng.randi_range(2, g.w - 3)
		var y := rng.randi_range(1, g.h - 2)
		var p := g.get_at(x, y)
		if (p == HULL or p == WING) and g.get_at(x, y - 1) == E:
			g.setx(x, y - 1, GUN)
			g.setx(x + 1, y - 1, GUN)
			placed += 1
	if big:
		g.ellx(W * 0.55, H * 0.5, 4.0, 4.0, TRIM)
		g.ellx(W * 0.55, H * 0.5, 2.6, 2.6, COCKPIT)


static func _side_transport(g: Grid) -> void:
	var W := float(g.w)
	var H := float(g.h)
	_r(g, W * 0.12, W * 0.85, H * 0.25, H * 0.8, HULL)
	g.trix(Vector2(W * 0.85, H * 0.25), Vector2(W - 1, H * 0.55), Vector2(W * 0.85, H * 0.8), HULL)
	_r(g, W * 0.82, W * 0.9, H * 0.3, H * 0.42, COCKPIT)
	for k in 4:
		_r(g, W * (0.18 + k * 0.16), W * (0.18 + k * 0.16) + 3, H * 0.35, H * 0.7, WING)
	_r(g, 0, W * 0.14, H * 0.3, H * 0.75, ENGINE)
	_r(g, 0, 0, H * 0.35, H * 0.7, GLOW)


# ---- unidades de superficie (la base queda ABAJO; el juego las rota según la pared)
static func _unit_wallgun(g: Grid) -> void:
	var W := float(g.w)
	var H := float(g.h)
	_r(g, 1, W - 2, H - 3, H - 1, ENGINE)
	g.ellx(W * 0.5, H - 3, W * 0.34, H * 0.55, HULL)
	g.setx(int(W / 2), int(H * 0.5), COCKPIT)


static func _unit_tank(g: Grid) -> void:
	var W := float(g.w)
	var H := float(g.h)
	_r(g, 0, W - 1, H - 4, H - 1, ENGINE)                  # orugas
	for x in range(1, g.w - 1, 3):
		g.setx(x, g.h - 2, GUN)                           # ruedas
	g.trix(Vector2(1, H - 4), Vector2(W * 0.2, H - 8), Vector2(W * 0.2, H - 4), HULL)
	_r(g, W * 0.2, W - 2, H - 8, H - 5, HULL)
	g.ellx(W * 0.55, H - 8, W * 0.2, H * 0.28, HULL)
	g.setx(int(W * 0.55), int(H - 10), COCKPIT)


## Vehículo lunar del jugador (de perfil; las ruedas las dibuja el juego para que sigan el terreno).
static func _side_buggy(g: Grid) -> void:
	var W := float(g.w)
	var H := float(g.h)
	_r(g, W * 0.06, W * 0.94, H * 0.5, H * 0.78, HULL)                                   # chasis
	g.trix(Vector2(W * 0.94, H * 0.5), Vector2(W - 1, H * 0.78), Vector2(W * 0.94, H * 0.78), HULL)
	g.ellx(W * 0.56, H * 0.46, W * 0.2, H * 0.32, HULL)                                  # cabina
	g.ellx(W * 0.62, H * 0.4, W * 0.09, H * 0.14, COCKPIT)
	_r(g, W * 0.24, W * 0.3, 0, H * 0.5, GUN)                                             # cañón antiaéreo
	_r(g, W * 0.86, W - 1, H * 0.56, H * 0.62, GUN)                                       # cañón frontal
	_r(g, W * 0.1, W * 0.9, H * 0.66, H * 0.66, TRIM)
	_r(g, 0, W * 0.06, H * 0.55, H * 0.72, ENGINE)
	g.setx(0, int(H * 0.62), GLOW)
	g.linex(W * 0.4, H * 0.3, W * 0.36, 0, GUN)                                           # antena


## Reactor de la estación (jefe final): anillos concéntricos, placas de blindaje y emisores.
static func _station_core(g: Grid, rng: RandomNumberGenerator) -> void:
	var W := float(g.w)
	var H := float(g.h)
	var c := Vector2(W / 2.0, H / 2.0)
	var r := minf(W, H) / 2.0 - 1.0
	g.ellx(c.x, c.y, r, r, HULL)
	g.ellx(c.x, c.y, r * 0.82, r * 0.82, ENGINE)
	g.ellx(c.x, c.y, r * 0.7, r * 0.7, WING)
	g.ellx(c.x, c.y, r * 0.48, r * 0.48, TRIM)
	g.ellx(c.x, c.y, r * 0.34, r * 0.34, COCKPIT)
	g.ellx(c.x, c.y, r * 0.16, r * 0.16, GLOW)
	# emisores alrededor
	var n := rng.randi_range(6, 10)
	for k in n:
		var a := TAU * k / n
		var p1 := c + Vector2.from_angle(a) * r * 0.72
		var p2 := c + Vector2.from_angle(a) * r
		g.linex(p1.x, p1.y, p2.x, p2.y, GUN)
	# rendijas de las placas de blindaje
	for k in 4:
		var a2 := TAU * k / 4.0 + PI / 4.0
		var q1 := c + Vector2.from_angle(a2) * r * 0.5
		var q2 := c + Vector2.from_angle(a2) * r * 0.8
		g.linex(q1.x, q1.y, q2.x, q2.y, E)


## Bloque de muro de la estación (se rompe a tiros).
static func _station_block(g: Grid) -> void:
	g.rectx(0, g.w - 1, 0, g.h - 1, HULL)
	g.rectx(1, g.w - 2, 1, g.h - 2, WING)
	g.rectx(2, g.w - 3, 2, g.h - 3, HULL)
	g.setx(g.w / 2, g.h / 2, GLOW)
	g.setx(g.w / 2 - 1, g.h / 2, GLOW)


## Roca lunar irregular.
static func _rock(g: Grid, rng: RandomNumberGenerator) -> void:
	var W := float(g.w)
	var H := float(g.h)
	g.ellx(W * 0.5, H * 0.66, W * 0.5, H * 0.62, HULL)
	for k in 3:
		g.ellx(rng.randf_range(0.0, W), rng.randf_range(-H * 0.1, H * 0.25), rng.randf_range(1.5, W * 0.25), 2.0, E)
	for k in 3:
		var x := rng.randi_range(1, g.w - 2)
		var y := rng.randi_range(int(H * 0.4), g.h - 2)
		if g.get_at(x, y) == HULL:
			g.setx(x, y, TRIM)


static func _unit_groundtank(g: Grid) -> void:
	# tanque terrestre visto desde arriba (sectores de fortaleza)
	var hh := g.h
	var hw := g.hw()
	g.rect(hw - 2, hw - 1, 0, hh - 1, ENGINE)
	for y in range(0, hh, 2):
		g.setd(hw - 1, y, GUN)
	g.rect(0, hw - 3, 2, hh - 3, HULL)
	g.ellipse(0.0, hh * 0.5, hw * 0.45, hw * 0.45, WING)
	g.setd(0, hh / 2, COCKPIT)


# ============================================================ pintura
static func _render(g: Grid, pal: Array, trim: Color, glow: Color, patch: Color, pattern: int,
		grime: float, rng: RandomNumberGenerator, side_view := false) -> ImageTexture:
	var img := Image.create(g.w + 2, g.h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := g.w / 2
	for y in g.h:
		for x in g.w:
			var p := g.get_at(x, y)
			if p == E:
				continue
			var up := g.get_at(x, y - 1) != E
			var dn := g.get_at(x, y + 1) != E
			var dx := x - half if x >= half else half - 1 - x
			var c := Color.WHITE
			match p:
				HULL:
					c = _shade(pal, up, dn, dx < 2 and not side_view)
					if not side_view and up and (g.get_at(x - 1, y) == E or g.get_at(x + 1, y) == E):
						c = pal[0]      # bordes en sombra: volumen
				WING:
					c = _shade(pal, up, dn, false).darkened(0.15)
				ENGINE:
					c = _shade(METAL, up, dn, false)
				GUN:
					c = METAL[3] if not up else METAL[2]
				COCKPIT:
					c = WHITE if not up else glow.lightened(0.15)
				GLOW:
					c = glow
				TRIM:
					c = trim if dn else trim.darkened(0.3)
				MEMBRANE:
					var m1: Color = pal[2]
					var m2: Color = pal[1]
					c = Color(m1.lightened(0.2), 0.67) if (x + y) % 2 == 1 else Color(m2.lightened(0.1), 0.8)
				BONE:
					c = BONE_C[1] if not up else BONE_C[0]
				HANGAR:
					c = OUTLINE if (x + y) % 2 == 1 else glow.darkened(0.4)
				PATCH:
					c = patch if up else patch.darkened(0.25)
			if (p == HULL or p == WING) and side_view:
				# patrones de pintura para perfiles
				if pattern == 1 and p == HULL and y == g.h / 2:
					c = trim
				elif pattern == 2 and p == WING and x < g.w * 0.3:
					c = trim
				elif pattern == 3 and p == WING and (x + y) % 4 == 0:
					c = trim
				elif pattern == 4 and y > g.h * 0.6:
					c = c.darkened(0.25)
				elif pattern == 6 and (x * 3 + y * 5) % 11 == 0:
					c = trim
				if grime > 0.0 and rng.randf() < grime:
					c = c.darkened(0.3)
			elif p == HULL or p == WING:
				match pattern:
					1:
						if dx == 0 and p == HULL:
							c = trim
					2:
						if p == WING and dx >= half - 2:
							c = trim
					3:
						if p == WING and (y + dx) % 4 == 0:
							c = trim
					4:
						if y > g.h * 0.6:
							c = c.darkened(0.25)
					5:
						if y % 4 == 0 and up and dn:
							c = pal[0]
					6:
						if (x * 3 + y * 5) % 11 == 0:
							c = trim      # circuitos expuestos
				if grime > 0.0 and rng.randf() < grime:
					c = c.darkened(0.3)  # desgaste de batalla
			img.set_pixel(x + 1, y + 1, c)
	for y in g.h + 2:
		for x in g.w + 2:
			var gx := x - 1
			var gy := y - 1
			if g.get_at(gx, gy) != E:
				continue
			if g.get_at(gx - 1, gy) != E or g.get_at(gx + 1, gy) != E \
					or g.get_at(gx, gy - 1) != E or g.get_at(gx, gy + 1) != E:
				img.set_pixel(x, y, OUTLINE)
	return ImageTexture.create_from_image(img)


static func _shade(p4: Array, up: bool, dn: bool, center: bool) -> Color:
	if not up:
		return p4[3] if center else p4[2]
	if not dn:
		return p4[0]
	return p4[1]


static func _cols(hexes: Array) -> Array:
	var r := []
	for h in hexes:
		r.append(Color(h))
	return r


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp
