extends RefCounted
## Guardado local: ranking (top 10), récord y último nombre usado.
## En escritorio va a la carpeta de datos del usuario; en la versión web, al almacenamiento
## del navegador (IndexedDB), así que también persiste entre sesiones.

const PATH := "user://pulso_estelar.save"
const MAX_ENTRIES := 10
const NAME_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_ "

## Beneficios que se desbloquean (para siempre) al superar cada récord.
## Se aplican al iniciar las partidas siguientes.
const UNLOCKS := [
	{"score": 20000, "name": "VETERANO", "desc": "+1 vida al empezar"},
	{"score": 50000, "name": "AS", "desc": "+1 golpe de escudo"},
	{"score": 100000, "name": "LEYENDA", "desc": "+1 power-up de regalo"},
	{"score": 200000, "name": "IMÁN", "desc": "imán de cápsulas"},
	{"score": 400000, "name": "ÉLITE", "desc": "combo desde x2"},
]


static func load_data() -> Dictionary:
	var d := {"ranking": [], "best": 0, "last_name": "AAA", "music_vol": 8, "sfx_vol": 8, "lang": ""}
	if not FileAccess.file_exists(PATH):
		return d
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return d
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in d.keys():
			if parsed.has(k):
				d[k] = parsed[k]
	return d


static func save(d: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar el ranking en " + PATH)
		return
	f.store_string(JSON.stringify(d))
	f.close()


static func qualifies(d: Dictionary, score: int) -> bool:
	if score <= 0:
		return false
	var r: Array = d["ranking"]
	return r.size() < MAX_ENTRIES or score > int(r[r.size() - 1]["score"])


static func is_unlocked(d: Dictionary, unlock_name: String) -> bool:
	var best := int(d.get("best", 0))
	for u in UNLOCKS:
		if u["name"] == unlock_name:
			return best >= int(u["score"])
	return false


static func unlocked_count(d: Dictionary) -> int:
	var n := 0
	var best := int(d.get("best", 0))
	for u in UNLOCKS:
		if best >= int(u["score"]):
			n += 1
	return n


## Agrega una entrada, ordena y recorta. Devuelve [posición, desbloqueos nuevos].
static func add_entry(d: Dictionary, entry: Dictionary) -> Array:
	var old_best := int(d.get("best", 0))
	var r: Array = d["ranking"]
	r.append(entry)
	r.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	var pos := -1
	for i in r.size():
		if r[i] == entry:
			pos = i
			break
	while r.size() > MAX_ENTRIES:
		r.pop_back()
	if pos >= MAX_ENTRIES:
		pos = -1
	d["ranking"] = r
	d["best"] = maxi(old_best, int(entry["score"]))
	d["last_name"] = entry["name"]
	var fresh := []
	for u in UNLOCKS:
		var th := int(u["score"])
		if old_best < th and int(d["best"]) >= th:
			fresh.append(u["name"])
	save(d)
	return [pos, fresh]
