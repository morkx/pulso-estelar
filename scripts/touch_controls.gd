extends CanvasLayer
## CONTROLES TÁCTILES (celulares y tablets, también en la versión web)
##  - Joystick flotante: tocá en cualquier lugar de la mitad izquierda y arrastrá. Es analógico.
##  - FUEGO (mantener), POWER (activa el power-up marcado), SALTO (etapa lunar).
##  - AUTO: disparo automático (encendido por defecto en pantallas táctiles).
##  - Pausa y pantalla completa arriba a la derecha.
## Se activan solos al detectar un toque y se ocultan si usás teclado o joystick físico.
## Los botones "aprietan" las mismas acciones que el teclado, así que también sirven en los menús.

const STICK_R := 26.0
const DEAD := 0.15

var game
var enabled := false
var stick := Vector2.ZERO          # vector analógico (-1..1) que lee la nave
var stick_finger := -1
var stick_base := Vector2(62, 176)
var stick_knob := Vector2(62, 176)
var auto_fire := true
var buttons := {}
var dirs := {"move_left": false, "move_right": false, "move_up": false, "move_down": false}
var canvas: Node2D
var font: Font
var t := 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)
	buttons = {
		"fire": {"pos": Vector2(280, 186), "r": 24.0, "action": "fire", "label": "FUEGO"},
		"power": {"pos": Vector2(236, 212), "r": 15.0, "action": "power", "label": "POWER"},
		"jump": {"pos": Vector2(236, 160), "r": 16.0, "action": "jump", "label": "SALTO"},
		"auto": {"pos": Vector2(300, 140), "r": 11.0, "action": "", "label": "AUTO"},
		"pause": {"pos": Vector2(304, 30), "r": 10.0, "action": "pause", "label": "II"},
		"full": {"pos": Vector2(280, 30), "r": 10.0, "action": "", "label": "[ ]"},
	}
	for k in buttons.keys():
		buttons[k]["finger"] = -1
	canvas.visible = false
	if DisplayServer.is_touchscreen_available():
		_enable()


func _enable() -> void:
	enabled = true
	canvas.visible = true
	# en pantallas táctiles, escalado fraccional: el juego llena la pantalla del celular
	get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL


func _disable() -> void:
	enabled = false
	canvas.visible = false
	_release_all()


## Disparo automático activo (lo consulta la nave).
func autofire_active() -> bool:
	return enabled and auto_fire and _in_game()


func _in_game() -> bool:
	return game != null and game.state in ["play", "boss", "boss_warning", "boss_dead", "clear"]


func _button_visible(k: String) -> bool:
	if game == null:
		return false
	match k:
		"jump":
			return _in_game() and game.is_lunar()
		"auto":
			return _in_game()
		"pause":
			return _in_game()
		"full":
			return OS.has_feature("web") or OS.has_feature("mobile")
		"power":
			return game.state != "name_entry" and game.state != "ranking"
	return true


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not enabled:
			_enable()
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_down(st.index, st.position)
		else:
			_touch_up(st.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == stick_finger:
			_stick_move(sd.position)
		get_viewport().set_input_as_handled()
	elif enabled and (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_disable()   # volvió al teclado o a un joystick físico


func _touch_down(idx: int, p: Vector2) -> void:
	for k in buttons.keys():
		var b: Dictionary = buttons[k]
		if not _button_visible(k):
			continue
		var bp: Vector2 = b["pos"]
		if p.distance_to(bp) <= float(b["r"]) + 6.0:
			b["finger"] = idx
			match k:
				"auto":
					auto_fire = not auto_fire
				"full":
					_toggle_fullscreen()
				_:
					Input.action_press(b["action"])
			return
	if p.x < 200.0 and stick_finger == -1:
		stick_finger = idx
		stick_base = p
		stick_knob = p
		stick = Vector2.ZERO


func _touch_up(idx: int) -> void:
	if idx == stick_finger:
		stick_finger = -1
		stick = Vector2.ZERO
		_update_dirs()
	for k in buttons.keys():
		var b: Dictionary = buttons[k]
		if int(b["finger"]) == idx:
			b["finger"] = -1
			if str(b["action"]) != "":
				Input.action_release(b["action"])


func _stick_move(p: Vector2) -> void:
	var d := p - stick_base
	if d.length() > STICK_R:
		stick_base = p - d.normalized() * STICK_R   # la base sigue al dedo (joystick flotante)
		d = p - stick_base
	stick_knob = p
	var v := d / STICK_R
	stick = v if v.length() > DEAD else Vector2.ZERO
	_update_dirs()


## Direcciones "digitales" del joystick: sirven para los menús (cada inclinación = una pulsación).
func _update_dirs() -> void:
	var want := {
		"move_left": stick.x < -0.5, "move_right": stick.x > 0.5,
		"move_up": stick.y < -0.5, "move_down": stick.y > 0.5,
	}
	for a in want.keys():
		if want[a] != dirs[a]:
			dirs[a] = want[a]
			if want[a]:
				Input.action_press(a)
			else:
				Input.action_release(a)


func _release_all() -> void:
	stick_finger = -1
	stick = Vector2.ZERO
	_update_dirs()
	for k in buttons.keys():
		var b: Dictionary = buttons[k]
		if int(b["finger"]) != -1 and str(b["action"]) != "":
			Input.action_release(b["action"])
		b["finger"] = -1


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _process(delta: float) -> void:
	t += delta
	if enabled:
		canvas.queue_redraw()


func _on_draw() -> void:
	# joystick
	var active := stick_finger != -1
	var base := stick_base if active else Vector2(62, 176)
	var a := 0.35 if active else 0.15
	canvas.draw_circle(base, STICK_R, Color(1, 1, 1, a * 0.35))
	canvas.draw_arc(base, STICK_R, 0.0, TAU, 32, Color(1, 1, 1, a), 1.0)
	var knob := stick_knob if active else base
	canvas.draw_circle(knob, 10.0, Color(0.45, 0.94, 0.97, a + 0.15))
	# botones
	for k in buttons.keys():
		if not _button_visible(k):
			continue
		var b: Dictionary = buttons[k]
		var pos: Vector2 = b["pos"]
		var r: float = b["r"]
		var pressed := int(b["finger"]) != -1
		var col := Color(1, 1, 1, 0.18)
		if k == "fire":
			col = Color(0.94, 0.49, 0.34, 0.25)
		if k == "auto" and auto_fire:
			col = Color(0.65, 0.94, 0.44, 0.35)
		if pressed:
			col.a = 0.55
		canvas.draw_circle(pos, r, col)
		canvas.draw_arc(pos, r, 0.0, TAU, 24, Color(1, 1, 1, 0.45 if pressed else 0.3), 1.0)
		var label: String = Lang.t(b["label"])
		var fs := 8
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		canvas.draw_string_outline(font, pos + Vector2(-w / 2.0, 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color("1a1c2c"))
		canvas.draw_string(font, pos + Vector2(-w / 2.0, 3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.85))
