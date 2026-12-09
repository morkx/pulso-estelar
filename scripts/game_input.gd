extends Node
## Define los controles por código (teclado + joystick) para no depender
## del editor. Podés remapearlos después en Proyecto > Configuración > Mapa de entrada.


func _ready() -> void:
	_add("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add("move_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_add("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_add("fire", [KEY_Z, KEY_J, KEY_SPACE], [JOY_BUTTON_A])
	_add("jump", [KEY_C, KEY_L], [JOY_BUTTON_Y])   # etapa lunar (también salta con ARRIBA)
	_add("power", [KEY_X, KEY_K, KEY_SHIFT], [JOY_BUTTON_B, JOY_BUTTON_X])
	_add("pause", [KEY_ENTER, KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])

	# COOPERATIVO: cada jugador con sus teclas y su joystick (dispositivo 0 y 1).
	# Jugador 1: flechas + Z (fuego) / X (power) / C (salto)
	_add("p1_move_left", [KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0, 0)
	_add("p1_move_right", [KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0, 0)
	_add("p1_move_up", [KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0, 0)
	_add("p1_move_down", [KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0, 0)
	_add("p1_fire", [KEY_Z, KEY_SPACE], [JOY_BUTTON_A], -1, 0.0, 0)
	_add("p1_power", [KEY_X], [JOY_BUTTON_B, JOY_BUTTON_X], -1, 0.0, 0)
	_add("p1_jump", [KEY_C], [JOY_BUTTON_Y], -1, 0.0, 0)
	# Jugador 2: WASD + F (fuego) / G (power) / R (salto)
	_add("p2_move_left", [KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0, 1)
	_add("p2_move_right", [KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0, 1)
	_add("p2_move_up", [KEY_W], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0, 1)
	_add("p2_move_down", [KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0, 1)
	_add("p2_fire", [KEY_F], [JOY_BUTTON_A], -1, 0.0, 1)
	_add("p2_power", [KEY_G], [JOY_BUTTON_B, JOY_BUTTON_X], -1, 0.0, 1)
	_add("p2_jump", [KEY_R], [JOY_BUTTON_Y], -1, 0.0, 1)


## device = -1: cualquier joystick; 0/1: joystick del jugador 1/2.
func _add(action: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0, device := -1) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in buttons:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		j.device = device
		InputMap.action_add_event(action, j)
	if axis >= 0:
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = axis
		m.axis_value = axis_value
		InputMap.action_add_event(action, m)
