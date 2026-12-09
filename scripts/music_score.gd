extends RefCounted
## Partituras de la música interactiva (estilo iMUSE). Cada compás se arma en el momento a partir
## de la armonía de la facción; scripts/music.gd lo toca con el banco de instrumentos.
##
## Evento: [tiempo (en negras, 0..4), canal, instrumento, nota MIDI, intensidad 0..1, duración (negras, 0 = suelta), capa]
## Capas: 0 siempre · 1..3 entran con el daño al jefe · 5 ritmo (se calla mientras no hay jugador vivo)

const FACTIONS := {
	"resistencia": {
		"key": 38, "bpm": 136, "mode": "minor", "boss_mode": "phrygian",
		"drums": "rock", "gtr": "eighths", "arp": "up", "lead": "lead",
		"prog": [[0, "m"], [-4, "M"], [3, "M"], [-2, "M"]],                  # Dm Bb F C
		"boss_prog": [[0, "m"], [1, "M"], [0, "m"], [-2, "M"],
				[0, "m"], [1, "M"], [-4, "M"], [-5, "M"]],                       # Dm Eb Dm C Dm Eb Bb A
		# melodía: por compás, [tiempo, duración, semitonos sobre la tónica]
		"melody": [
			[[0, 2, 31], [2, 1, 27], [3, 1, 26]],
			[[0, 3, 36], [3, 1, 34]],
			[[0, 2, 34], [2, 2, 31]],
			[[0, 2, 29], [2, 1, 26], [3, 1, 29]],
		],
		"boss_melody": [
			[[0, 2, 36], [2, 1, 37], [3, 1, 36]],
			[[0, 3, 34], [3, 1, 32]],
			[[0, 2, 31], [2, 2, 27]],
			[[0, 2, 29], [2, 2, 26]],
			[[0, 2, 36], [2, 1, 38], [3, 1, 39]],
			[[0, 2, 41], [2, 2, 39]],
			[[0, 2, 36], [2, 2, 32]],
			[[0, 2, 35], [2, 2, 31]],
		],
	},
	# Alianza: heroica y luminosa (mayor); el jefe la oscurece al menor. Melodía en cuerdas.
	"alianza": {
		"key": 40, "bpm": 128, "mode": "major", "boss_mode": "harmonic",
		"drums": "rock", "gtr": "eighths", "arp": "up", "lead": "pad",
		"prog": [[0, "M"], [-5, "M"], [-3, "m"], [-7, "M"]],                 # E B C#m A
		"boss_prog": [[0, "m"], [-4, "M"], [-2, "M"], [-5, "M"],
				[0, "m"], [-4, "M"], [-7, "m"], [-5, "M"]],                      # Em C D B Em C Am B
	},
	# Dominio: marcha imperial, caja militar y guitarras al galope.
	"dominio": {
		"key": 36, "bpm": 120, "mode": "minor", "boss_mode": "harmonic",
		"drums": "march", "gtr": "gallop", "arp": "up", "lead": "lead",
		"prog": [[0, "m"], [-4, "M"], [-7, "m"], [-5, "M"]],                 # Cm Ab Fm G
		"boss_prog": [[0, "m"], [1, "M"], [0, "m"], [1, "M"],
				[-4, "M"], [-7, "m"], [-5, "M"], [-5, "M"]],                     # Cm Db Cm Db Ab Fm G G
	},
	# Clanes: guerreros, rápidos, tambores tribales.
	"clanes": {
		"key": 40, "bpm": 152, "mode": "minor", "boss_mode": "phrygian",
		"drums": "tribal", "gtr": "gallop", "arp": "up", "lead": "lead",
		"prog": [[0, "m"], [-2, "M"], [-4, "M"], [-2, "M"]],                 # Em D C D
		"boss_prog": [[0, "m"], [1, "M"], [0, "m"], [-2, "M"],
				[0, "m"], [1, "M"], [-4, "M"], [-2, "M"]],                       # Em F Em D Em F C D
	},
	# Colectivo: frío y mecánico, bombo constante y arpegio de máquina.
	"colectivo": {
		"key": 35, "bpm": 124, "mode": "phrygian", "boss_mode": "phrygian",
		"drums": "four", "gtr": "chug16", "arp": "machine", "lead": "pad",
		"prog": [[0, "m"], [0, "m"], [1, "M"], [0, "m"]],                    # Bm Bm C Bm
		"boss_prog": [[0, "m"], [0, "m"], [1, "M"], [1, "M"],
				[0, "m"], [0, "m"], [-2, "M"], [1, "M"]],                        # Bm Bm C C Bm Bm A C
	},
	# Legión: implacable, guitarras en semicorcheas.
	"legion": {
		"key": 43, "bpm": 140, "mode": "minor", "boss_mode": "harmonic",
		"drums": "rock", "gtr": "chug16", "arp": "machine", "lead": "lead",
		"prog": [[0, "m"], [-7, "m"], [0, "m"], [-4, "M"]],                  # Gm Cm Gm Eb
		"boss_prog": [[0, "m"], [-7, "m"], [-4, "M"], [-2, "M"],
				[0, "m"], [-7, "m"], [1, "M"], [-5, "M"]],                       # Gm Cm Eb F Gm Cm Ab D
	},
	# Corsarios: con swing y cadencia andaluza.
	"corsarios": {
		"key": 45, "bpm": 144, "mode": "harmonic", "boss_mode": "harmonic", "swing": 0.16,
		"drums": "shuffle", "gtr": "eighths", "arp": "up", "lead": "lead",
		"prog": [[0, "m"], [-2, "M"], [-4, "M"], [-5, "M"]],                 # Am G F E
		"boss_prog": [[0, "m"], [-2, "M"], [-4, "M"], [-5, "M"],
				[0, "m"], [-7, "m"], [-5, "M"], [-5, "M"]],                      # Am G F E Am Dm E E
	},
	# Enjambre: orgánico e inquietante, cromático y tribal.
	"enjambre": {
		"key": 37, "bpm": 132, "mode": "phrygian", "boss_mode": "phrygian",
		"drums": "tribal", "gtr": "eighths", "arp": "chromatic", "lead": "lead",
		"prog": [[0, "m"], [1, "M"], [0, "m"], [-1, "M"]],                   # C#m D C#m C
		"boss_prog": [[0, "m"], [1, "M"], [0, "m"], [-1, "M"],
				[0, "m"], [1, "M"], [4, "M"], [-1, "M"]],                        # C#m D C#m C C#m D F C
	},
}

const SCALES := {
	"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10],
	"phrygian": [0, 1, 3, 5, 7, 8, 10], "harmonic": [0, 2, 3, 5, 7, 8, 11],
}
const RHYTHMS := [[2.0, 1.0, 1.0], [3.0, 1.0], [2.0, 2.0], [1.0, 1.0, 2.0], [1.5, 1.5, 1.0], [1.0, 1.0, 1.0, 1.0]]


## Facción lista para tocar: completa las melodías que no están escritas a mano.
static func prepare(fk: String) -> Dictionary:
	var f: Dictionary = FACTIONS[fk].duplicate(true)
	if not f.has("melody"):
		f["melody"] = gen_melody(f, "prog", str(f.get("mode", "minor")), fk + ":sector")
	if not f.has("boss_melody"):
		f["boss_melody"] = gen_melody(f, "boss_prog", str(f.get("boss_mode", "minor")), fk + ":jefe")
	return f


## Melodía generada: sobre cada acorde, un ritmo y notas que arrancan en una nota del acorde
## (la más cercana a la anterior) y siguen por grados conjuntos de la escala. Siempre igual por facción.
static func gen_melody(f: Dictionary, prog_key: String, mode: String, seed_txt: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_txt)
	var key: int = int(f["key"])
	var sc: Array = SCALES.get(mode, SCALES["minor"])
	var pitches: Array = []
	for m in range(key + 22, key + 44):
		if sc.has(posmod(m - key, 12)):
			pitches.append(m)
	var prev: int = key + 31
	var out: Array = []
	var bars: int = (f[prog_key] as Array).size()
	for i in bars:
		var c := chord(f, prog_key, i)
		var rh: Array = RHYTHMS[rng.randi_range(0, RHYTHMS.size() - 1)]
		var notes: Array = []
		var t := 0.0
		# primera nota: la nota del acorde más cercana a la anterior
		var best := prev
		var best_d := 99
		for o in [24, 36]:
			for ct in c:
				var cand: int = int(ct) + o
				if absi(cand - prev) < best_d and cand >= key + 22 and cand <= key + 43:
					best_d = absi(cand - prev)
					best = cand
		var cur: int = best
		for k in rh.size():
			if k > 0:
				var idx: int = pitches.find(cur)
				if idx == -1:
					idx = pitches.size() / 2
				var step: int = rng.randi_range(1, 2) * (1 if rng.randf() < (0.65 if cur < key + 31 else 0.35) else -1)
				cur = int(pitches[clampi(idx + step, 0, pitches.size() - 1)])
			notes.append([t, float(rh[k]), cur - key])
			t += float(rh[k])
		prev = cur
		out.append(notes)
	return out


## Secciones y su largo en compases (los cambios ocurren al terminar un compás o una sección).
const SECTION_LEN := {
	"intro": 8, "a": 8, "b": 16, "c": 8,     # sector: se avanza en orden y "c" se repite
	"fill": 1, "boss": 8,                    # puente hacia el jefe y su tema (en capas)
	"stinger": 1, "after": 4,                # acorde final al destruirlo y calma posterior
	"fall": 2,                               # game over
}
const LEVEL_PLAN := ["intro", "a", "b", "c"]
const ARP := [0, 2, 4, 2, 5, 4, 2, 1]
const SWELL_S := 1.8


static func chord(f: Dictionary, prog_key: String, i: int) -> Array:
	var prog: Array = f[prog_key]
	var p: Array = prog[posmod(i, prog.size())]
	var r: int = int(f["key"]) + int(p[0])
	var third: int = 3 if p[1] == "m" else 4
	return [r, r + third, r + 7]


static func bar(f: Dictionary, sec: String, i: int, beat_len: float) -> Array:
	var ev: Array = []
	var key: int = int(f["key"])
	var mel: Array = f["melody"]
	var bmel: Array = f["boss_melody"]
	match sec:
		"intro":
			var c := chord(f, "prog", i)
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.45)
			_arp(ev, f, c, 0.5, 0.18 + 0.02 * i)
			if i % 2 == 0:
				ev.append([0.0, "clean", "harm", c[2] + 24, 0.3, 0, 0])
			if i % 4 == 3:
				ev.append([maxf(0.0, 4.0 - SWELL_S / beat_len), "fx", "swell", 57, 0.45, 0, 0])
		"a":
			var c := chord(f, "prog", i)
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.45)
			_arp(ev, f, c, 0.5, 0.26)
			_bass8(ev, f, c[0], 0.55, 0)
			for b in [0.0, 2.0]:
				ev.append([b, "kick", "kick", 60, 0.45, 0, 5])
			for k in 8:
				ev.append([_sw(f, k * 0.5), "hat", "hat", 60, 0.16 if k % 2 == 0 else 0.24, 0, 5])
		"b":
			var c := chord(f, "prog", i)
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.4)
			_arp(ev, f, c, 0.25, 0.15)
			_bass8(ev, f, c[0], 0.6, 0)
			_beat(ev, f, 0.55, false, 5)
			_pads(ev, c, 0.3)
			if i >= 8:
				for n in mel[i % mel.size()]:
					ev.append([float(n[0]), "pad", "pad", key + int(n[2]), 0.32, float(n[1]), 0])
			if i == 15:
				_tom_fill(ev, 3.0, 0.45)
		"c":
			var c := chord(f, "prog", i)
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.4)
			_arp(ev, f, c, 0.25, 0.11)
			_bass8(ev, f, c[0], 0.65, 0)
			_beat(ev, f, 0.7, true, 5)
			_pads(ev, c, 0.26)
			if i % 4 == 0:
				ev.append([0.0, "crash", "crash", 60, 0.55, 0, 5])
			_guitars(ev, f, c[0], i >= 6, 0.42, 5)
			_melody(ev, f, key, mel[i % mel.size()], 0.3, 5)
			if i == 7:
				_tom_fill(ev, 2.0, 0.55)
		"fill":
			# puente al jefe: redoble que crece, subida de ruido y un golpe de guitarra
			var c := chord(f, "prog", 3)
			ev.append([0.0, "gtrL", "crunch_sus", c[0], 0.4, 0, 0])
			ev.append([0.0, "gtrR", "crunch_sus", c[0], 0.4, 0, 0])
			ev.append([0.0, "fx", "riser", 60, 0.5, 0, 0])
			ev.append([0.0, "kick", "kick", 60, 0.6, 0, 0])
			for k in 16:
				ev.append([k * 0.25, "snare", "snare", 60, 0.12 + 0.55 * k / 15.0, 0, 0])
			_tom_fill(ev, 2.0, 0.5)
		"boss":
			var c := chord(f, "boss_prog", i)
			# capa 0: drone, bajo pulsante, cuerdas graves y un latido de toms
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.5)
			_bass8(ev, f, c[0], 0.6, 0)
			ev.append([0.0, "pad", "pad", c[0], 0.28, 4.0, 0])
			ev.append([0.0, "pad", "pad", c[2], 0.22, 4.0, 0])
			for b in [0.0, 0.5, 2.0, 2.5]:
				ev.append([b, "tom", "tom", 45, 0.42 if int(b) == b else 0.3, 0, 0])
			# capa 1: hi-hat en semicorcheas, caja, guitarra limpia en trémolo
			for k in 16:
				ev.append([k * 0.25, "hat", "hat", 60, 0.2 if k % 2 == 0 else 0.13, 0, 1])
				ev.append([k * 0.25, "trem", "pluck", c[2] + 24, 0.17 if k % 4 == 0 else 0.12, 0, 1])
			for b in [1.0, 3.0]:
				ev.append([b, "snare", "snare", 60, 0.5, 0, 1])
			# capa 2: guitarras sucias con el patrón de la facción, su batería, cuerdas medias
			_guitars(ev, f, c[0], false, 0.42, 2)
			_beat(ev, f, 0.62, false, 2)
			ev.append([0.0, "pad", "pad", c[1] + 12, 0.22, 4.0, 2])
			ev.append([0.0, "pad", "pad", c[2] + 12, 0.2, 4.0, 2])
			# capa 3: guitarras a semicorcheas, melodía, platillos, doble bombo
			for k in 8:
				ev.append([k * 0.5 + 0.25, "gtrL", "crunch", c[0], 0.3, 0, 3])
				ev.append([k * 0.5 + 0.25, "gtrR", "crunch", c[0], 0.28, 0, 3])
			_melody(ev, f, key, bmel[i % bmel.size()], 0.34, 3)
			if i % 2 == 0:
				ev.append([0.0, "crash", "crash", 60, 0.5, 0, 3])
			if i % 2 == 1:
				for k in 4:
					ev.append([3.0 + k * 0.25, "kick", "kick", 60, 0.5, 0, 3])
		"stinger":
			# golpe final: platillo, bombo, explosión grave y acorde que queda sonando
			var tonic: Array = chord(f, "boss_prog", 0)
			ev.append([0.0, "crash", "crash", 60, 0.75, 0, 0])
			ev.append([0.0, "kick", "kick", 60, 0.8, 0, 0])
			ev.append([0.0, "fx", "boom", 60, 0.7, 0, 0])
			ev.append([0.0, "gtrL", "crunch_sus", key, 0.5, 0, 0])
			ev.append([0.0, "gtrR", "crunch_sus", key, 0.48, 0, 0])
			for m in [tonic[0], tonic[1] + 12, tonic[2] + 12]:
				ev.append([0.0, "pad", "pad", m, 0.3, 7.0, 0])
		"after":
			if i == 0:
				_drone(ev, key, SECTION_LEN[sec], 0.35)
			if i % 2 == 0:
				ev.append([0.0, "clean", "harm", key + 31, 0.22, 0, 0])
				ev.append([2.5, "clean", "harm", key + 36, 0.16, 0, 0])
		"fall":
			if i == 0:
				var tonic: Array = chord(f, "boss_prog", 0)
				ev.append([0.0, "fx", "boom", 60, 0.6, 0, 0])
				for m in [tonic[0] - 12, tonic[2] - 12, tonic[1]]:
					ev.append([0.0, "pad", "pad", m, 0.28, 6.0, 0])
				ev.append([0.0, "clean", "harm", tonic[1] + 24, 0.25, 0, 0])
	return ev


## Swing: atrasa las corcheas a contratiempo (Corsarios).
static func _sw(f: Dictionary, b: float) -> float:
	var swing: float = float(f.get("swing", 0.0))
	if swing > 0.0 and is_equal_approx(fposmod(b, 1.0), 0.5):
		return b + swing
	return b


static func _drone(ev: Array, key: int, bars: int, vel: float) -> void:
	ev.append([0.0, "drone", "drone", key, vel, bars * 4.0 + 0.5, 0])


static func _arp(ev: Array, f: Dictionary, c: Array, step: float, vel: float) -> void:
	var style: String = f.get("arp", "up")
	var ladder: Array = [c[0] + 12, c[1] + 12, c[2] + 12, c[0] + 24, c[1] + 24, c[2] + 24]
	var shape: Array = ARP
	if style == "machine":
		shape = [0, 1, 2, 3, 0, 1, 2, 3]           # siempre igual, como una máquina
		step = 0.25
		vel *= 0.8
	elif style == "chromatic":
		ladder = [c[0] + 12, c[0] + 13, c[1] + 12, c[2] + 12, c[2] + 13, c[0] + 24]
		shape = [0, 1, 0, 2, 3, 4, 3, 5]
	var n := int(4.0 / step)
	for k in n:
		ev.append([_sw(f, k * step), "clean", "pluck", ladder[shape[k % 8]], vel if k % 2 == 0 else vel * 0.75, 0, 0])


static func _bass8(ev: Array, f: Dictionary, root: int, vel: float, layer: int) -> void:
	for k in 8:
		var acc := 1.0 if k in [0, 3, 6] else 0.75
		ev.append([_sw(f, k * 0.5), "bass", "bass", root if k != 7 else root + 12, vel * acc, 0, layer])


## Batería según la facción.
static func _beat(ev: Array, f: Dictionary, vel: float, busy: bool, layer: int) -> void:
	match str(f.get("drums", "rock")):
		"march":
			for b in [0.0, 2.0]:
				ev.append([b, "kick", "kick", 60, vel, 0, layer])
			# redoble militar: golpes y semicorcheas
			for st in [[1.0, 1.0], [2.5, 0.5], [2.75, 0.55], [3.0, 1.0], [3.5, 0.5], [3.75, 0.6]]:
				ev.append([st[0], "snare", "snare", 60, vel * 0.8 * st[1], 0, layer])
			if busy:
				for k in 4:
					ev.append([0.25 + k * 0.25, "snare", "snare", 60, vel * 0.3, 0, layer])
			for k in 4:
				ev.append([float(k), "hat", "hat", 60, vel * 0.3, 0, layer])
		"tribal":
			for b in [0.0, 2.0]:
				ev.append([b, "kick", "kick", 60, vel, 0, layer])
			ev.append([3.0, "snare", "snare", 60, vel * 0.85, 0, layer])
			var toms: Array = [[0.0, 47], [0.75, 52], [1.5, 47], [2.0, 43], [2.75, 52], [3.5, 43]]
			if busy:
				toms += [[1.0, 55], [3.25, 55]]
			for tm in toms:
				ev.append([tm[0], "tom", "tom", tm[1], vel * 0.75, 0, layer])
		"four":
			for b in 4:
				ev.append([float(b), "kick", "kick", 60, vel, 0, layer])
			for b in [1.0, 3.0]:
				ev.append([b, "snare", "snare", 60, vel * 0.8, 0, layer])
			for k in 16:
				var inst := "ohat" if k % 4 == 2 else "hat"
				ev.append([k * 0.25, "hat", inst, 60, vel * (0.35 if k % 4 == 2 else 0.22), 0, layer])
		"shuffle":
			for b in [0.0, 2.0 + float(f.get("swing", 0.16)) + 0.5]:
				ev.append([b, "kick", "kick", 60, vel, 0, layer])
			for b in [1.0, 3.0]:
				ev.append([b, "snare", "snare", 60, vel * 0.85, 0, layer])
			for k in 8:
				var inst := "ohat" if busy and k == 7 else "hat"
				ev.append([_sw(f, k * 0.5), "hat", inst, 60, vel * (0.32 if k % 2 == 0 else 0.4), 0, layer])
		_:
			var kicks: Array = [0.0, 1.5, 2.0] if not busy else [0.0, 1.5, 2.0, 2.75]
			for b in kicks:
				ev.append([b, "kick", "kick", 60, vel, 0, layer])
			for b in [1.0, 3.0]:
				ev.append([b, "snare", "snare", 60, vel * 0.85, 0, layer])
			for k in 8:
				var inst := "ohat" if busy and k == 7 else "hat"
				ev.append([k * 0.5, "hat", inst, 60, vel * (0.3 if k % 2 == 0 else 0.42), 0, layer])


## Guitarras sucias (izquierda y derecha) con el patrón de la facción.
static func _guitars(ev: Array, f: Dictionary, root: int, dense: bool, vel: float, layer: int) -> void:
	var hits: Array = []
	match str(f.get("gtr", "eighths")):
		"gallop":                                  # ta-taca ta-taca
			for b in 4:
				hits += [[float(b), 1.0], [b + 0.5, 0.8], [b + 0.75, 0.8]]
		"chug16":
			for k in 16:
				hits.append([k * 0.25, 1.0 if k % 4 == 0 or k % 4 == 3 else 0.7])
		_:
			var step := 0.25 if dense else 0.5
			for k in int(4.0 / step):
				hits.append([_sw(f, k * step), 1.0 if k % 2 == 0 else 0.8])
	for h in hits:
		ev.append([h[0], "gtrL", "crunch", root, vel * float(h[1]), 0, layer])
		ev.append([h[0], "gtrR", "crunch", root, vel * 0.95 * float(h[1]), 0, layer])


## Melodía: en trémolo con la guitarra solista, o ligada con las cuerdas (Alianza, Colectivo).
static func _melody(ev: Array, f: Dictionary, key: int, notes: Array, vel: float, layer: int) -> void:
	for n in notes:
		var m: int = key + int(n[2])
		if str(f.get("lead", "lead")) == "pad":
			ev.append([float(n[0]), "pad", "pad", m, vel * 1.25, float(n[1]), layer])
			ev.append([float(n[0]), "pad", "pad", m + 12, vel * 0.7, float(n[1]), layer])
		else:
			_tremolo(ev, "lead", "lead", m, float(n[0]), float(n[1]), vel, layer)


static func _pads(ev: Array, c: Array, vel: float) -> void:
	ev.append([0.0, "pad", "pad", c[0], vel, 4.0, 0])
	ev.append([0.0, "pad", "pad", c[2], vel * 0.85, 4.0, 0])
	ev.append([0.0, "pad", "pad", c[1] + 12, vel * 0.75, 4.0, 0])


static func _tremolo(ev: Array, ch: String, inst: String, m: int, start: float, dur: float, vel: float, layer: int) -> void:
	var n := int(dur * 4.0)
	for k in n:
		ev.append([start + k * 0.25, ch, inst, m, vel * (1.0 if k == 0 else 0.8), 0, layer])


static func _tom_fill(ev: Array, from_beat: float, vel: float) -> void:
	var n := int((4.0 - from_beat) * 4.0)
	for k in n:
		var pitch: int = [52, 52, 47, 47, 43, 43, 40, 40][k % 8]
		ev.append([from_beat + k * 0.25, "tom", "tom", pitch, vel * (0.7 + 0.3 * k / maxf(1.0, n - 1.0)), 0, 5])
