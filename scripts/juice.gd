extends Node
## JUICE — todo lo que hace que el juego "se sienta" bien.
##   shake()   : temblor de pantalla por "trauma" (se suma y decae; amplitud = trauma²)
##   hitstop() : congela el juego unos milisegundos al matar (impacto)
##   slowmo()  : cámara lenta (muerte de jefes, muerte del jugador)
##   flash()   : destello de pantalla completa
##   rumble()  : vibración del joystick
## Usa tiempo REAL (no escalado) para que el temblor y el destello sigan
## funcionando durante el hitstop.

var camera: Camera2D
var flash_rect: ColorRect
var trauma := 0.0
var max_shake := 9.0

var _stop_until := 0
var _slow_until := 0
var _slow_scale := 1.0
var _flash_time := 0.0
var _flash_total := 0.1
var _flash_alpha := 0.0
var _last_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_ms = Time.get_ticks_msec()


func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func hitstop(seconds: float) -> void:
	_stop_until = maxi(_stop_until, Time.get_ticks_msec() + int(seconds * 1000.0))


func slowmo(seconds: float, scale: float) -> void:
	_slow_until = maxi(_slow_until, Time.get_ticks_msec() + int(seconds * 1000.0))
	_slow_scale = scale


func is_slowmo() -> bool:
	return Time.get_ticks_msec() < _slow_until


func flash(color: Color, seconds := 0.12) -> void:
	if flash_rect == null:
		return
	flash_rect.color = color
	_flash_alpha = color.a
	_flash_total = maxf(seconds, 0.01)
	_flash_time = _flash_total


func rumble(weak: float, strong: float, seconds: float) -> void:
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, weak, strong, seconds)


func reset() -> void:
	trauma = 0.0
	_stop_until = 0
	_slow_until = 0
	Engine.time_scale = 1.0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := (now - _last_ms) / 1000.0
	_last_ms = now

	if get_tree().paused:
		Engine.time_scale = 1.0
	elif now < _stop_until:
		Engine.time_scale = 0.03
	elif now < _slow_until:
		Engine.time_scale = _slow_scale
	else:
		Engine.time_scale = 1.0

	trauma = maxf(0.0, trauma - 1.8 * dt)
	if camera:
		var s := trauma * trauma
		var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * max_shake * s
		camera.offset = off.round()

	if flash_rect and _flash_time > 0.0:
		_flash_time -= dt
		flash_rect.color.a = _flash_alpha * clampf(_flash_time / _flash_total, 0.0, 1.0)
