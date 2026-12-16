## Generates the project's Input Map (source of truth for bindings).
## Run: godot --headless --path . -s res://tools/setup_input_map.gd
## Layout follows docs/design/01-minimum-moveset.md §3 (Elden Ring conventions).
extends SceneTree

# Stick axes use a tiny action dead zone: gameplay reads raw values and applies
# its own scaled radial dead zone (scripts/input/stick.gd).
const STICK_DZ := 0.05
const BUTTON_DZ := 0.5


func _init() -> void:
	# Remove previously generated actions so renamed/deleted ones don't linger.
	for prop in ProjectSettings.get_property_list():
		var n: String = prop.name
		if n.begins_with("input/") and not n.begins_with("input/ui_"):
			ProjectSettings.clear(n)

	# --- Movement (left stick / WASD) ---
	_action("move_left", STICK_DZ, [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", STICK_DZ, [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("move_forward", STICK_DZ, [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", STICK_DZ, [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("walk_toggle", BUTTON_DZ, [_key(KEY_ALT)])

	# --- Camera (right stick; mouse is read as motion events in code) ---
	_action("look_left", STICK_DZ, [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("look_right", STICK_DZ, [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("look_up", STICK_DZ, [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("look_down", STICK_DZ, [_axis(JOY_AXIS_RIGHT_Y, 1.0)])

	# --- Combat ---
	_action("roll_sprint", BUTTON_DZ, [_key(KEY_SPACE), _btn(JOY_BUTTON_B)])
	_action("attack_light", BUTTON_DZ, [_mouse(MOUSE_BUTTON_LEFT), _btn(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("attack_heavy", BUTTON_DZ, [
		_mouse(MOUSE_BUTTON_LEFT, true), _key(KEY_F), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("guard", BUTTON_DZ, [_mouse(MOUSE_BUTTON_RIGHT), _btn(JOY_BUTTON_LEFT_SHOULDER)])
	_action("skill", BUTTON_DZ, [
		_mouse(MOUSE_BUTTON_RIGHT, true), _key(KEY_E), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_action("lock_on", BUTTON_DZ, [_mouse(MOUSE_BUTTON_MIDDLE), _key(KEY_Q), _btn(JOY_BUTTON_RIGHT_STICK)])
	_action("heal", BUTTON_DZ, [_key(KEY_R), _btn(JOY_BUTTON_X)])
	# Jump (MEL-fmgw): Elden Ring's A on the pad; C on the keyboard (F is the heavy).
	_action("jump", BUTTON_DZ, [_key(KEY_C), _btn(JOY_BUTTON_A)])
	# Weapon swaps (Souls: d-pad left / right cycle each hand).
	_action("swap_left", BUTTON_DZ, [_key(KEY_LEFT), _btn(JOY_BUTTON_DPAD_LEFT)])
	_action("swap_right", BUTTON_DZ, [_key(KEY_RIGHT), _btn(JOY_BUTTON_DPAD_RIGHT)])

	# --- Debug / tools ---
	_action("debug_overlay", BUTTON_DZ, [_key(KEY_F1), _btn(JOY_BUTTON_BACK)])
	_action("debug_slowmo", BUTTON_DZ, [_key(KEY_F2)])
	_action("debug_pause", BUTTON_DZ, [_key(KEY_F3)])
	_action("debug_step", BUTTON_DZ, [_key(KEY_PERIOD)])
	_action("tuning_panel", BUTTON_DZ, [_key(KEY_F4), _btn(JOY_BUTTON_START)])
	_action("debug_dummy_attack", BUTTON_DZ, [_key(KEY_F5)])
	_action("debug_hollow_act", BUTTON_DZ, [_key(KEY_F6)])
	_action("debug_inputs", BUTTON_DZ, [_key(KEY_F7)])
	_action("debug_gear", BUTTON_DZ, [_key(KEY_F8)])
	_action("debug_gates", BUTTON_DZ, [_key(KEY_G)])
	_action("debug_help", BUTTON_DZ, [_key(KEY_H)])
	_action("release_mouse", BUTTON_DZ, [_key(KEY_ESCAPE)])

	var err := ProjectSettings.save()
	print("setup_input_map: save -> ", error_string(err))
	quit(0 if err == OK else 1)


func _action(name: String, deadzone: float, events: Array) -> void:
	ProjectSettings.set_setting("input/" + name, {"deadzone": deadzone, "events": events})


func _key(code: Key, shift := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.shift_pressed = shift
	e.device = -1  # all devices
	return e


func _mouse(button: MouseButton, shift := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.shift_pressed = shift
	e.device = -1  # all devices
	return e


func _btn(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = -1
	return e
