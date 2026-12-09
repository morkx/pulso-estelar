extends Node
## Reproductor de efectos de sonido con:
##  - pool de voces (muchas explosiones a la vez sin cortarse)
##  - variación aleatoria de tono (nunca suena dos veces igual)
##  - variantes de archivo (explode_small1..3, hit1..2, crackle1..3)
##  - anti-saturación por sonido (tiempo mínimo entre repeticiones)
##  - bus "SFX" con reverb corta + compresor + limitador = explosiones "gordas"
##  - en cámara lenta todo suena más grave (épico)

const SOUNDS := [
	"shoot", "ripple", "laser", "missile", "hit1", "hit2",
	"explode_small1", "explode_small2", "explode_small3", "explode_med",
	"explode_big", "explode_boss", "crackle1", "crackle2", "crackle3",
	"capsule", "powerup", "select", "shield_hit", "player_die", "gem",
	"stage_clear", "alarm", "jump", "land", "warp",
]
const VARIANTS := {"explode_small": 3, "hit": 2, "crackle": 3}
const MIN_GAP_MS := {"shoot": 55, "ripple": 70, "laser": 50, "hit": 30, "gem": 22, "explode_small": 20, "missile": 120}
const POOL := 32

var streams := {}
var players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_bus()
	for s in SOUNDS:
		var path: String = "res://assets/sfx/%s.wav" % s
		if ResourceLoader.exists(path):
			streams[s] = load(path)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		# en la web el modo por defecto ("Sample") ignora los efectos del bus
		# (reverb, compresor, limitador): forzamos "Stream" en todas las plataformas
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		players.append(p)


func _setup_bus() -> void:
	if AudioServer.get_bus_index("SFX") != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "SFX")
	AudioServer.set_bus_send(idx, "Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.3
	rev.damping = 0.65
	rev.spread = 1.0
	rev.wet = 0.1
	rev.dry = 1.0
	AudioServer.add_bus_effect(idx, rev)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -16.0
	comp.ratio = 4.0
	comp.release_ms = 140.0
	comp.gain = 3.0
	AudioServer.add_bus_effect(idx, comp)
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(idx, lim)


## name: nombre base ("explode_small", "hit", "crackle" eligen variante al azar)
func play(sound: String, volume_db := 0.0, pitch := 1.0, variation := 0.06) -> void:
	var now := Time.get_ticks_msec()
	var gap: int = MIN_GAP_MS.get(sound, 0)
	if gap > 0 and now - int(_last.get(sound, -100000)) < gap:
		return
	_last[sound] = now

	var file := sound
	if VARIANTS.has(sound):
		file = "%s%d" % [sound, randi_range(1, VARIANTS[sound])]
	if not streams.has(file):
		return

	var p := _free_player()
	p.stream = streams[file]
	p.volume_db = volume_db
	var slow := 1.0
	if Juice.is_slowmo():
		slow = clampf(0.55 + 0.45 * Engine.time_scale, 0.55, 1.0)
	p.pitch_scale = maxf(0.05, pitch * slow * randf_range(1.0 - variation, 1.0 + variation))
	p.play()


func play_delayed(sound: String, delay: float, volume_db := 0.0, pitch := 1.0) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	play(sound, volume_db, pitch)


func _free_player() -> AudioStreamPlayer:
	for i in POOL:
		var p := players[(_next + i) % POOL]
		if not p.playing:
			_next = (_next + i + 1) % POOL
			return p
	var q := players[_next]
	_next = (_next + 1) % POOL
	return q
