extends RefCounted
## Partituras de la música en MIDI estándar (SMF tipo 1): se pueden abrir y editar en MuseScore,
## LMMS, Rosegarden o cualquier editor, y el juego las toca con su banco de instrumentos.
##
## Convenciones (las genera tools/export_midi.gd):
##  - Marcadores con el nombre de cada sección: intro, a, b, c, fill, boss, stinger, after, fall.
##    Si un editor los pierde, se usa la estructura por defecto (DEFAULT_LAYOUT).
##  - Una pista por instrumento y capa, con nombre "canal:instrumento:capa", por ejemplo
##    "gtrL:crunch:5" o "lead:lead:3". La batería va en el canal 10 con notas General MIDI y nombre
##    "drums:capa". Capas: 0 siempre, 1-3 jefe (entran con el daño), 5 ritmo (se calla sin jugadores).
##  - Si una pista no tiene nombre reconocible, se adivina el instrumento por el canal MIDI.

const PPQ := 480
const DEFAULT_LAYOUT := [["intro", 8], ["a", 8], ["b", 16], ["c", 8], ["fill", 1], ["boss", 8],
		["stinger", 1], ["after", 4], ["fall", 2]]
const SUSTAINED := ["pad", "drone"]

## instrumento -> canal MIDI y programa General MIDI (para que suene parecido en un editor)
const INST_CH := {
	"pluck": [0, 27], "harm": [1, 27], "pad": [2, 48], "drone": [3, 94], "bass": [4, 33],
	"crunch": [5, 29], "crunch_sus": [7, 29], "lead": [8, 30],
	"riser": [10, 102], "swell": [10, 102], "boom": [10, 102],
}
## canal MIDI -> [canal del juego, instrumento] para pistas sin nombre
const CH_FALLBACK := {
	0: ["clean", "pluck"], 1: ["clean", "harm"], 2: ["pad", "pad"], 3: ["drone", "drone"],
	4: ["bass", "bass"], 5: ["gtrL", "crunch"], 6: ["gtrR", "crunch"], 7: ["gtrL", "crunch_sus"],
	8: ["lead", "lead"], 10: ["fx", "riser"],
}
## batería: instrumento del juego <-> nota General MIDI
const DRUM_TO_GM := {"kick": 36, "snare": 38, "hat": 42, "ohat": 46, "crash": 49}
const GM_TO_DRUM := {35: "kick", 36: "kick", 37: "snare", 38: "snare", 40: "snare", 42: "hat", 44: "hat",
		46: "ohat", 49: "crash", 51: "crash", 52: "crash", 55: "crash", 57: "crash"}
## toms: altura de la muestra en el juego <-> nota General MIDI
const TOM_TO_GM := {40: 41, 43: 43, 45: 45, 47: 47, 52: 48, 55: 50}
const GM_TO_TOM := {41: 40, 43: 43, 45: 45, 47: 47, 48: 52, 50: 55}


# ===================================================================== escribir
## sections: Array de [nombre, Array de compases]; cada compás es un Array de eventos del juego.
static func write(path: String, title: String, bpm: float, sections: Array) -> Error:
	var tracks := {}            # nombre de pista -> [canal MIDI, programa, eventos [tick, on/off, nota, vel]]
	var markers: Array = []
	var bar0 := 0
	for sec in sections:
		markers.append([bar0 * 4 * PPQ, str(sec[0])])
		var bars: Array = sec[1]
		for bi in bars.size():
			for e in bars[bi]:
				var tick := int(round(((bar0 + bi) * 4.0 + float(e[0])) * PPQ))
				var inst: String = e[2]
				var layer: int = int(e[6])
				var vel := clampi(int(round(float(e[4]) * 127.0)), 1, 127)
				var name: String
				var ch: int
				var prog := 0
				var note: int = int(e[3])
				if inst in ["kick", "snare", "hat", "ohat", "crash", "tom"]:
					name = "drums:%d" % layer
					ch = 9
					note = TOM_TO_GM.get(note, 45) if inst == "tom" else DRUM_TO_GM[inst]
				else:
					name = "%s:%s:%d" % [e[1], inst, layer]
					var spec: Array = INST_CH.get(inst, [0, 0])
					ch = spec[0]
					if e[1] == "gtrR" and inst == "crunch":
						ch = 6
					prog = spec[1]
				var len_beats: float = float(e[5]) if float(e[5]) > 0.0 else 0.25
				if not tracks.has(name):
					tracks[name] = [ch, prog, []]
				tracks[name][2].append([tick, 1, note, vel])
				tracks[name][2].append([tick + int(round(len_beats * PPQ)) - 1, 0, note, 0])
		bar0 += bars.size()

	var out := PackedByteArray()
	out.append_array("MThd".to_ascii_buffer())
	out.append_array(_be32(6))
	out.append_array(_be16(1))
	out.append_array(_be16(tracks.size() + 1))
	out.append_array(_be16(PPQ))
	# pista 0: nombre, tempo, compás 4/4 y marcadores de sección
	var t0 := PackedByteArray()
	t0.append_array(_meta(0, 0x03, title.to_utf8_buffer()))
	var us := int(round(60000000.0 / bpm))
	t0.append_array(_meta(0, 0x51, PackedByteArray([(us >> 16) & 255, (us >> 8) & 255, us & 255])))
	t0.append_array(_meta(0, 0x58, PackedByteArray([4, 2, 24, 8])))
	var last := 0
	for m in markers:
		t0.append_array(_meta(int(m[0]) - last, 0x06, str(m[1]).to_utf8_buffer()))
		last = int(m[0])
	t0.append_array(_meta(bar0 * 4 * PPQ - last, 0x2F, PackedByteArray()))
	_chunk(out, t0)
	var names: Array = tracks.keys()
	names.sort()
	for name in names:
		var tr: Array = tracks[name]
		var ch: int = tr[0]
		var evs: Array = tr[2]
		evs.sort_custom(func(a: Array, b: Array) -> bool:
			return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))   # a igual tiempo: primero los "off"
		var d := PackedByteArray()
		d.append_array(_meta(0, 0x03, str(name).to_utf8_buffer()))
		if ch != 9:
			d.append_array(_vlq(0))
			d.append(0xC0 | ch)
			d.append(int(tr[1]))
		var now := 0
		for ev in evs:
			d.append_array(_vlq(int(ev[0]) - now))
			now = int(ev[0])
			d.append((0x90 if ev[1] == 1 else 0x80) | ch)
			d.append(int(ev[2]) & 127)
			d.append(int(ev[3]) if ev[1] == 1 else 64)
		d.append_array(_meta(0, 0x2F, PackedByteArray()))
		_chunk(out, d)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK


static func _be32(v: int) -> PackedByteArray:
	return PackedByteArray([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255])


static func _be16(v: int) -> PackedByteArray:
	return PackedByteArray([(v >> 8) & 255, v & 255])


static func _vlq(v: int) -> PackedByteArray:
	var bytes: Array = [v & 0x7F]
	v >>= 7
	while v > 0:
		bytes.push_front((v & 0x7F) | 0x80)
		v >>= 7
	return PackedByteArray(bytes)


static func _meta(delta: int, kind: int, data: PackedByteArray) -> PackedByteArray:
	var b := _vlq(delta)
	b.append(0xFF)
	b.append(kind)
	b.append_array(_vlq(data.size()))
	b.append_array(data)
	return b


static func _chunk(out: PackedByteArray, data: PackedByteArray) -> void:
	out.append_array("MTrk".to_ascii_buffer())
	out.append_array(_be32(data.size()))
	out.append_array(data)


# ===================================================================== leer
## Devuelve {"bpm": float, "sections": {nombre: Array de compases de eventos}} o {} si falla.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var buf := FileAccess.get_file_as_bytes(path)
	if buf.size() < 14 or buf.slice(0, 4).get_string_from_ascii() != "MThd":
		return {}
	var ppq := (buf[12] << 8) | buf[13]
	if ppq <= 0 or ppq >= 0x8000:
		return {}
	var bpm := 120.0
	var markers: Array = []
	var notes: Array = []          # [tick, dur_ticks, canal MIDI, nota, vel, nombre de pista]
	var pos := 8 + ((buf[4] << 24) | (buf[5] << 16) | (buf[6] << 8) | buf[7])
	var end_tick := 0
	while pos + 8 <= buf.size():
		var id := buf.slice(pos, pos + 4).get_string_from_ascii()
		var size := (buf[pos + 4] << 24) | (buf[pos + 5] << 16) | (buf[pos + 6] << 8) | buf[pos + 7]
		pos += 8
		var stop := mini(pos + size, buf.size())
		if id != "MTrk":
			pos = stop
			continue
		var tick := 0
		var status := 0
		var name := ""
		var open := {}             # canal*128+nota -> Array de [tick, vel] (FIFO)
		var raw: Array = []
		while pos < stop:
			var dv := 0
			while pos < stop:
				var c := buf[pos]
				pos += 1
				dv = (dv << 7) | (c & 0x7F)
				if c < 0x80:
					break
			tick += dv
			if pos >= stop:
				break
			var b := buf[pos]
			if b == 0xFF:
				var kind := buf[pos + 1]
				pos += 2
				var ln := 0
				while pos < stop:
					var c2 := buf[pos]
					pos += 1
					ln = (ln << 7) | (c2 & 0x7F)
					if c2 < 0x80:
						break
				var data := buf.slice(pos, pos + ln)
				pos += ln
				match kind:
					0x03:
						name = data.get_string_from_utf8()
					0x06:
						markers.append([tick, data.get_string_from_utf8().strip_edges().to_lower()])
					0x51:
						if data.size() == 3:
							var us := (data[0] << 16) | (data[1] << 8) | data[2]
							if us > 0:
								bpm = 60000000.0 / us
				continue
			if b == 0xF0 or b == 0xF7:
				pos += 1
				var ln2 := 0
				while pos < stop:
					var c3 := buf[pos]
					pos += 1
					ln2 = (ln2 << 7) | (c3 & 0x7F)
					if c3 < 0x80:
						break
				pos += ln2
				continue
			if b >= 0x80:
				status = b
				pos += 1
			var hi := status & 0xF0
			var ch := status & 0x0F
			var n_data := 1 if hi in [0xC0, 0xD0] else 2
			var d1 := buf[pos] if pos < stop else 0
			var d2 := buf[pos + 1] if n_data == 2 and pos + 1 < stop else 0
			pos += n_data
			var k := ch * 128 + d1
			if hi == 0x90 and d2 > 0:
				if not open.has(k):
					open[k] = []
				open[k].append([tick, d2])
			elif hi == 0x80 or (hi == 0x90 and d2 == 0):
				if open.has(k) and not (open[k] as Array).is_empty():
					var st: Array = open[k].pop_front()
					raw.append([int(st[0]), tick - int(st[0]), ch, d1, int(st[1])])
		end_tick = maxi(end_tick, tick)
		for r in raw:
			r.append(name)
			notes.append(r)
		pos = stop

	# secciones: por marcadores o por la estructura por defecto
	var bar_ticks := 4 * ppq
	var starts: Array = []
	var known := {}
	for l in DEFAULT_LAYOUT:
		known[l[0]] = true
	for m in markers:
		if known.has(m[1]):
			starts.append([int(m[0]) / bar_ticks, m[1]])
	if starts.is_empty():
		var b0 := 0
		for l in DEFAULT_LAYOUT:
			starts.append([b0, l[0]])
			b0 += int(l[1])
	starts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var total_bars := maxi(int(ceil(float(end_tick) / bar_ticks)), int(starts[-1][0]) + 1)
	var sections := {}
	for i in starts.size():
		var first: int = starts[i][0]
		var last: int = starts[i + 1][0] if i + 1 < starts.size() else total_bars
		var bars: Array = []
		for _b in maxi(1, last - first):
			bars.append([])
		sections[starts[i][1]] = [first, bars]
	for n in notes:
		var ev := _to_event(n, ppq)
		if ev.is_empty():
			continue
		var abs_bar := int(n[0]) / bar_ticks
		for s in sections.values():
			var first2: int = s[0]
			var bars2: Array = s[1]
			if abs_bar >= first2 and abs_bar < first2 + bars2.size():
				ev[0] = float(int(n[0]) - abs_bar * bar_ticks) / ppq
				bars2[abs_bar - first2].append(ev)
				break
	var out := {}
	for key in sections.keys():
		out[key] = sections[key][1]
	return {"bpm": bpm, "sections": out}


## Nota MIDI -> evento del juego [tiempo, canal, instrumento, nota, intensidad, duración, capa].
static func _to_event(n: Array, ppq: int) -> Array:
	var ch: int = n[2]
	var note: int = n[3]
	var vel: float = float(n[4]) / 127.0
	var parts: PackedStringArray = str(n[5]).split(":")
	var layer := 0
	if ch == 9 or (parts.size() >= 1 and parts[0] == "drums"):
		if parts.size() >= 2 and parts[1].is_valid_int():
			layer = int(parts[1])
		if GM_TO_TOM.has(note):
			return [0.0, "tom", "tom", GM_TO_TOM[note], vel, 0.0, layer]
		if GM_TO_DRUM.has(note):
			var inst: String = GM_TO_DRUM[note]
			return [0.0, "hat" if inst == "ohat" else inst, inst, 60, vel, 0.0, layer]
		return []
	var game_ch: String
	var inst2: String
	if parts.size() >= 2 and INST_CH.has(parts[1]):
		game_ch = parts[0]
		inst2 = parts[1]
		if parts.size() >= 3 and parts[2].is_valid_int():
			layer = int(parts[2])
	elif CH_FALLBACK.has(ch):
		game_ch = CH_FALLBACK[ch][0]
		inst2 = CH_FALLBACK[ch][1]
	else:
		return []
	var dur := float(n[1] + 1) / ppq if inst2 in SUSTAINED else 0.0
	return [0.0, game_ch, inst2, note, vel, dur, layer]
