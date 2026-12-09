extends Node
## Música interactiva al estilo iMUSE (LucasArts): una partitura (scripts/music_score.gd) tocada en vivo
## con un banco de instrumentos cortos (assets/music/inst). Pesa casi nada y reacciona al juego:
##  - el sector avanza por secciones (intro → a → b → c) y los cambios caen en finales de compás
##  - al aparecer el jefe, la música termina el compás, toca un puente (redoble) y entra el tema del jefe
##  - el tema del jefe tiene capas que se activan a tempo según el daño causado
##  - al destruirlo suena un acorde final y queda la calma; si no queda nadie vivo se calla el ritmo
## Los efectos (delay, reverb, paneo) los hace Godot en los buses: no cuestan casi nada.

const Score = preload("res://scripts/music_score.gd")
const Midi = preload("res://scripts/midi.gd")
const MIDI_DIR := "res://assets/music/midi/%s.mid"
const FALLBACK := "resistencia"
const LAYER_AT := [0.0, 0.06, 0.32, 0.64]
const LAYER_FADE := 0.10
const MAX_LATE := 0.25
const MASTER_DB := -9.0          # nivel general: la suma de todas las capas queda con margen (sin aplastar)           # si un evento llega más tarde que esto (pestaña en segundo plano), se saltea

## instrumento: [nota base de la muestra, ganancia dB, bucle, ataque s, relevo s]
## (ganancias calibradas midiendo el volumen de cada muestra: ver tools/gen_instruments.py)
const INST := {
	"pluck": [57, -4.0, false, 0.0, 0.08], "harm": [69, -2.1, false, 0.0, 0.3],
	"pad": [57, -4.5, true, 0.35, 0.6], "drone": [38, -13.0, true, 2.0, 2.5],
	"bass": [33, -5.0, false, 0.0, 0.05], "crunch": [40, 11.0, false, 0.0, 0.05],
	"crunch_sus": [40, 7.0, false, 0.0, 0.3], "lead": [69, 14.0, false, 0.0, 0.04],
	"kick": [60, 2.2, false, 0.0, 0.05], "snare": [60, 12.0, false, 0.0, 0.05],
	"tom": [50, 0.2, false, 0.0, 0.05], "hat": [60, 18.0, false, 0.0, 0.02],
	"ohat": [60, 10.0, false, 0.0, 0.05], "crash": [60, 1.9, false, 0.0, 0.3],
	"riser": [60, 3.1, false, 0.0, 0.2], "swell": [57, -0.5, false, 0.0, 0.2],
	"boom": [60, -3.8, false, 0.0, 0.3],
}
## canal: [bus, voces, corta la nota anterior]
const CHANNELS := {
	"drone": ["MusicPad", 2, false], "pad": ["MusicPad", 12, false], "fx": ["MusicPad", 3, false],
	"clean": ["MusicClean", 6, false], "trem": ["MusicClean", 2, true],
	"bass": ["MusicLow", 2, true],
	"gtrL": ["MusicDistL", 2, true], "gtrR": ["MusicDistR", 2, true], "lead": ["MusicDist", 2, true],
	"kick": ["MusicDrums", 2, false], "snare": ["MusicDrums", 3, false], "tom": ["MusicDrums", 3, false],
	"hat": ["MusicDrums", 2, true], "crash": ["MusicDrums", 2, false],
}

var streams := {}
var voices := {}
var vidx := {}
var _tweens := {}
var _note_id := 0
var sustains: Array = []          # [jugador, id de nota, reloj de relevo, segundos de relevo]

var playing := false
var f: Dictionary = {}
var song: Dictionary = {}         # partitura leída del .mid de la facción (vacía = se genera por código)
var _midi_cache := {}
var faction := ""
var beat_len := 0.44
var clock := 0.0
var bar_start := 0.0
var events: Array = []
var ev_i := 0
var section := ""
var sec_bar := 0
var mode := "off"                 # off | title | level | boss | after
var plan_i := 0
var queue: Array = []             # secciones que siguen (puentes, acordes finales)
var pending_faction := ""
var stop_after := false

var intensity := 0.0              # daño al jefe pedido por el juego
var shown := 0.0
var calm := false                 # no queda nadie vivo: se calla el ritmo
var current := ""
var _last_us := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for k in INST.keys():
		# WAV sin comprimir: no hay que decodificar nada al tocar (clave en la web, sin hilos)
		var path := "res://assets/music/inst/%s.wav" % k
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStreamWAV
			if st != null:
				if bool(INST[k][2]):
					st.loop_mode = AudioStreamWAV.LOOP_FORWARD
					st.loop_begin = 0
					st.loop_end = int(st.get_length() * st.mix_rate)
				streams[k] = st
	for ch in CHANNELS.keys():
		var arr: Array[AudioStreamPlayer] = []
		for i in int(CHANNELS[ch][1]):
			var p := AudioStreamPlayer.new()
			p.bus = CHANNELS[ch][0]
			p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
			add_child(p)
			arr.append(p)
		voices[ch] = arr
		vidx[ch] = 0


# ===================================================================== API para el juego
func play_title() -> void:
	_start(FALLBACK, "title", "intro")


## Música del sector. Si ya suena algo, el cambio entra al terminar el compás.
func play_level(fk: String) -> void:
	calm = false
	if playing and mode != "off":
		pending_faction = _key(fk)
		queue = ["intro"]
		mode = "level"
		plan_i = 0
		stop_after = false
		return
	_start(_key(fk), "level", "intro")


## Aparece el jefe: se termina el compás, suena el puente y entra el tema del jefe.
func boss_start(fk: String) -> void:
	intensity = 0.0
	shown = 0.0
	calm = false
	if not playing:
		_start(_key(fk), "boss", "boss")
		return
	if _key(fk) != faction:
		pending_faction = _key(fk)
	queue = ["fill", "boss"]
	mode = "boss"


## Jefe destruido: acorde final en el próximo compás y después calma.
func boss_end() -> void:
	if not playing:
		return
	queue = ["stinger", "after"]
	mode = "after"


func game_over() -> void:
	if not playing:
		return
	queue = ["fall"]
	mode = "after"
	stop_after = true


func set_intensity(x: float) -> void:
	intensity = clampf(x, 0.0, 1.0)


func set_calm(on: bool) -> void:
	calm = on


func stop(seconds := 2.0) -> void:
	playing = false
	mode = "off"
	current = ""
	queue.clear()
	for ch in voices.keys():
		for p in voices[ch]:
			_fade(p, seconds)
	sustains.clear()


# ===================================================================== secuenciador
func _key(fk: String) -> String:
	return fk if Score.FACTIONS.has(fk) else FALLBACK


func _set_faction(fk: String) -> void:
	faction = fk
	f = Score.prepare(fk)
	beat_len = 60.0 / float(f["bpm"])
	# la partitura viene del archivo MIDI de la facción (editable); si no está, se genera por código
	if not _midi_cache.has(fk):
		_midi_cache[fk] = Midi.read(MIDI_DIR % fk)
	song = _midi_cache[fk]
	if not song.is_empty():
		beat_len = 60.0 / float(song["bpm"])
	# delay de corchea con puntillo, sincronizado con el tempo de la facción
	var bi := AudioServer.get_bus_index("MusicClean")
	var d := AudioServer.get_bus_effect(bi, 0) as AudioEffectDelay
	if d != null:
		d.tap1_delay_ms = beat_len * 750.0
		d.tap2_delay_ms = beat_len * 1500.0
		d.feedback_delay_ms = beat_len * 750.0


func _start(fk: String, m: String, sec: String) -> void:
	stop(0.05)
	_set_faction(fk)
	mode = m
	plan_i = 0
	queue.clear()
	stop_after = false
	pending_faction = ""
	playing = true
	clock = 0.0
	bar_start = 0.05
	_last_us = Time.get_ticks_usec()
	_enter(sec)


func _enter(sec: String) -> void:
	section = sec
	sec_bar = 0
	_load_bar()


func _section_len(sec: String) -> int:
	if not song.is_empty() and song["sections"].has(sec):
		return (song["sections"][sec] as Array).size()
	return int(Score.SECTION_LEN[sec])


func _load_bar() -> void:
	if not song.is_empty() and song["sections"].has(section) and sec_bar < _section_len(section):
		events = (song["sections"][section][sec_bar] as Array).duplicate()
	else:
		events = Score.bar(f, section, sec_bar, beat_len)
	events.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	ev_i = 0
	current = "%s:%s:%s" % [mode, faction, section]


## Punto de enganche: al terminar cada compás se decide qué sigue (como los "hooks" de iMUSE).
func _next_bar() -> void:
	sec_bar += 1
	var finished: bool = sec_bar >= _section_len(section)
	var urgent: bool = not queue.is_empty() and section in ["intro", "a", "b", "c", "boss", "after", "fill"] \
			and queue[0] in ["fill", "stinger", "fall", "intro"]
	if urgent or (finished and not queue.is_empty()):
		if pending_faction != "" and queue[0] in ["intro", "fill", "boss"]:
			_set_faction(pending_faction)
			pending_faction = ""
		var nxt: String = queue.pop_front()
		_enter(nxt)
		return
	if finished:
		if stop_after:
			stop(1.0)
			return
		match mode:
			"level":
				plan_i = mini(plan_i + 1, Score.LEVEL_PLAN.size() - 1)
				_enter(Score.LEVEL_PLAN[plan_i])
			_:
				_enter(section)    # título, jefe y calma se repiten
		return
	_load_bar()


func _process(delta: float) -> void:
	# las capas del jefe siguen el daño (suben rápido; bajan lento si se repara)
	var rate: float = 0.8 if intensity > shown else 0.15
	shown = move_toward(shown, intensity, rate * delta)
	if not playing:
		return
	clock += _real_delta(delta)
	var guard := 0
	while playing and guard < 400:
		guard += 1
		if ev_i < events.size():
			var e: Array = events[ev_i]
			var t_ev: float = bar_start + float(e[0]) * beat_len
			if t_ev <= clock:
				ev_i += 1
				if clock - t_ev <= MAX_LATE:
					_trigger(e, clock - t_ev)
				continue
		var bar_end := bar_start + 4.0 * beat_len
		if clock >= bar_end:
			bar_start = bar_end
			_next_bar()
			continue
		break
	_update_sustains()


## Tiempo real transcurrido: la música no depende del hitstop ni de la cámara lenta del juego.
## (Al grabar con --write-movie el tiempo es simulado, así que ahí se usa el delta del cuadro.)
func _real_delta(delta: float) -> float:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_us) / 1000000.0
	_last_us = now
	if Engine.get_write_movie_path() != "":
		return delta / maxf(Engine.time_scale, 0.01)
	return clampf(dt, 0.0, 0.5)


func _layer_gain(layer: int) -> float:
	if layer == 5:
		return 0.0 if calm else 1.0
	if layer <= 0 or layer > 3:
		return 1.0
	return clampf((shown - float(LAYER_AT[layer])) / LAYER_FADE, 0.0, 1.0)


func _trigger(e: Array, late: float) -> void:
	var inst: String = e[2]
	if not streams.has(inst):
		return
	var g: float = float(e[4]) * _layer_gain(int(e[6]))
	if g <= 0.01:
		return
	var spec: Array = INST[inst]
	var ch: String = e[1]
	var p := _voice(ch)
	p.stream = streams[inst]
	p.pitch_scale = pow(2.0, (float(e[3]) - float(spec[0])) / 12.0)
	var target: float = linear_to_db(g) + float(spec[1]) + MASTER_DB
	var attack: float = float(spec[3])
	_note_id += 1
	p.set_meta("nid", _note_id)
	if attack > 0.0:
		p.volume_db = -40.0
		var tw := create_tween()
		tw.tween_property(p, "volume_db", target, attack)
		_tweens[p.get_instance_id()] = tw
	else:
		p.volume_db = target
	p.play(late * p.pitch_scale if not bool(spec[2]) else 0.0)
	var dur: float = float(e[5])
	if dur > 0.0:
		sustains.append([p, _note_id, bar_start + (float(e[0]) + dur) * beat_len, float(spec[4])])


func _voice(ch: String) -> AudioStreamPlayer:
	var arr: Array = voices[ch]
	var prev: AudioStreamPlayer = arr[vidx[ch]]
	var i: int = (int(vidx[ch]) + 1) % arr.size()
	vidx[ch] = i
	var p: AudioStreamPlayer = arr[i]
	_kill_tween(p)
	if bool(CHANNELS[ch][2]) and prev != p and prev.playing:
		_fade(prev, 0.025)          # canal monofónico: la nueva púa corta la anterior
	if p.playing:
		p.stop()
	return p


func _update_sustains() -> void:
	var i := 0
	while i < sustains.size():
		var s: Array = sustains[i]
		if clock >= float(s[2]):
			var p: AudioStreamPlayer = s[0]
			if p.playing and int(p.get_meta("nid", -1)) == int(s[1]):
				_fade(p, float(s[3]))
			sustains.remove_at(i)
		else:
			i += 1


func _kill_tween(p: AudioStreamPlayer) -> void:
	var id := p.get_instance_id()
	var tw: Tween = _tweens.get(id)
	if tw != null and tw.is_valid():
		tw.kill()
	_tweens.erase(id)


func _fade(p: AudioStreamPlayer, seconds: float) -> void:
	if not p.playing:
		return
	_kill_tween(p)
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, maxf(seconds, 0.01))
	tw.tween_callback(p.stop)
	_tweens[p.get_instance_id()] = tw


# ===================================================================== buses de efectos
func _bus(bus_name: String, send: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		return idx
	AudioServer.add_bus()
	idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send)
	return idx


func _reverb(room: float, wet: float, damp := 0.5) -> AudioEffectReverb:
	var r := AudioEffectReverb.new()
	r.room_size = room
	r.wet = wet
	r.dry = 1.0
	r.damping = damp
	r.spread = 1.0
	r.hipass = 0.15
	return r


func _setup_buses() -> void:
	var m := _bus("Music", "Master")
	if AudioServer.get_bus_effect_count(m) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -16.0
		comp.ratio = 2.0
		comp.attack_us = 8000.0
		comp.release_ms = 250.0
		AudioServer.add_bus_effect(m, comp)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.5
		AudioServer.add_bus_effect(m, lim)
	# solo dos reverbs (una amplia y una corta), compartidas: la mezcla en la web cuesta menos
	var pad := _bus("MusicPad", "Music")
	if AudioServer.get_bus_effect_count(pad) == 0:
		AudioServer.add_bus_effect(pad, _reverb(0.85, 0.38, 0.45))
	var dr := _bus("MusicDrums", "Music")
	if AudioServer.get_bus_effect_count(dr) == 0:
		AudioServer.add_bus_effect(dr, _reverb(0.5, 0.16))
	var c := _bus("MusicClean", "MusicPad")
	if AudioServer.get_bus_effect_count(c) == 0:
		var d := AudioEffectDelay.new()
		d.dry = 1.0
		d.tap1_active = true
		d.tap1_level_db = -7.0
		d.tap1_pan = -0.5
		d.tap2_active = true
		d.tap2_level_db = -11.0
		d.tap2_pan = 0.5
		d.feedback_active = true
		d.feedback_level_db = -12.0
		d.feedback_lowpass = 4000.0
		AudioServer.add_bus_effect(c, d)
	_bus("MusicDist", "MusicDrums")
	for side in [["MusicDistL", -0.7], ["MusicDistR", 0.7]]:
		var sb := _bus(side[0], "MusicDist")
		if AudioServer.get_bus_effect_count(sb) == 0:
			var pn := AudioEffectPanner.new()
			pn.pan = side[1]
			AudioServer.add_bus_effect(sb, pn)
	_bus("MusicLow", "Music")
