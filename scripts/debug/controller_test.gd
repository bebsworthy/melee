## Phase 0 controller test: shows connected pads, raw vs processed sticks,
## triggers, buttons, Input Map actions, mouse motion, and fires rumble.
## Run the project (F5) or: godot --path . res://scenes/debug/controller_test.tscn
## Headless smoke test: godot --headless --path . res://scenes/debug/controller_test.tscn -- --smoke
extends Control

# Dead zones / curves from docs/design/01-minimum-moveset.md §3.
const MOVE_INNER := 0.15
const LOOK_INNER := 0.12
const OUTER := 0.95
const LOOK_EXPONENT := 1.8
const RUMBLE_TIME := 0.3

var _info: Label
var _log: Label
var _move_view: StickView
var _look_view: StickView
var _events: PackedStringArray = []
var _mouse_motion := Vector2.ZERO
var _mouse_motion_shown := Vector2.ZERO
var _last_rumble := "none yet"


func _ready() -> void:
	if "--smoke" in OS.get_cmdline_user_args():
		set_process(false)
		print("SMOKE_OK controller_test joypads=%d actions=%d" % [
			Input.get_connected_joypads().size(), _game_actions().size()])
		get_tree().quit(0)
		return

	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_build_ui()
	for id in Input.get_connected_joypads():
		_print_pad(id, "present at start")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24
	root.offset_top = 24
	root.offset_right = -24
	root.offset_bottom = -24
	root.add_theme_constant_override("separation", 32)
	add_child(root)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 16)
	root.add_child(left)
	_move_view = StickView.new("Left stick (move)", MOVE_INNER, OUTER)
	_look_view = StickView.new("Right stick (look)", LOOK_INNER, OUTER)
	left.add_child(_move_view)
	left.add_child(_look_view)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 22)
	right.add_child(_info)
	_log = Label.new()
	_log.add_theme_font_size_override("font_size", 19)
	_log.modulate = Color(0.7, 0.8, 1.0)
	right.add_child(_log)


func _process(_delta: float) -> void:
	var pads := Input.get_connected_joypads()
	var pad: int = pads[0] if pads.size() > 0 else -1

	# Raw from the Input Map (keyboard + any pad), then our radial dead zone.
	var move_raw := Stick.read_actions(&"move_left", &"move_right", &"move_forward", &"move_back")
	var look_raw := Stick.read_actions(&"look_left", &"look_right", &"look_up", &"look_down")
	_move_view.set_values(move_raw, Stick.radial(move_raw, MOVE_INNER, OUTER))
	_look_view.set_values(look_raw, Stick.radial(look_raw, LOOK_INNER, OUTER, LOOK_EXPONENT))

	var t := PackedStringArray()
	t.append("CONTROLLER TEST  —  Godot %s  —  %s" % [Engine.get_version_info().string, OS.get_name()])
	t.append("Rumble: pad Y = weak motor, pad A = strong motor  |  keys 1 / 2 / 3 = weak / strong / both")
	t.append("Esc toggles mouse capture (move the mouse to test look input)")
	t.append("")
	if pads.is_empty():
		t.append("No joypad connected. Plug in via USB or pair over Bluetooth.")
	for id in pads:
		t.append("Pad %d: %s" % [id, Input.get_joy_name(id)])
		t.append("    GUID %s   known=%s" % [Input.get_joy_guid(id), Input.is_joy_known(id)])
		t.append("    info %s" % [Input.get_joy_info(id)])
	t.append("")
	if pad >= 0:
		t.append("Raw axes  LX %+.3f  LY %+.3f  RX %+.3f  RY %+.3f" % [
			Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y),
			Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)])
		t.append("Triggers  LT %.3f  RT %.3f" % [
			Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT), Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT)])
		var held := PackedStringArray()
		for b in JOY_BUTTON_SDL_MAX:
			if Input.is_joy_button_pressed(pad, b):
				held.append(_button_name(b))
		t.append("Buttons   %s" % [", ".join(held) if held.size() > 0 else "-"])
		t.append("Vibration strength now  weak %.2f  strong %.2f" % [
			Input.get_joy_vibration_strength(pad).x, Input.get_joy_vibration_strength(pad).y])
	t.append("Last rumble request: %s" % _last_rumble)
	t.append("")
	t.append("Move processed  %s   |%.2f|" % [_v(_move_view.processed), _move_view.processed.length()])
	t.append("Look processed  %s   |%.2f|" % [_v(_look_view.processed), _look_view.processed.length()])
	t.append("Mouse motion/frame  %s   captured=%s" % [_v(_mouse_motion_shown),
		Input.mouse_mode == Input.MOUSE_MODE_CAPTURED])
	t.append("")
	var active := PackedStringArray()
	for a in _game_actions():
		if Input.is_action_pressed(a):
			active.append("%s(%.2f)" % [a, Input.get_action_raw_strength(a)])
	t.append("Actions held: %s" % [" ".join(active) if active.size() > 0 else "-"])
	_info.text = "\n".join(t)
	_log.text = "Recent events:\n" + "\n".join(_events)

	_mouse_motion_shown = _mouse_motion
	_mouse_motion = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_motion += event.relative
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) < 0.5:
		return  # keep the log readable: only log big axis moves
	if event.is_echo():
		return
	if (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) \
			and not event.is_pressed():
		return

	_events.insert(0, "%s  dev=%d  %s" % [event.get_class(), event.device, event.as_text()])
	if _events.size() > 14:
		_events.resize(14)

	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			else Input.MOUSE_MODE_CAPTURED

	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_Y: _rumble(0.6, 0.0, "weak (Y)")
			JOY_BUTTON_A: _rumble(0.0, 0.8, "strong (A)")
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_1: _rumble(0.6, 0.0, "weak (key 1)")
			KEY_2: _rumble(0.0, 0.8, "strong (key 2)")
			KEY_3: _rumble(0.6, 0.8, "both (key 3)")


func _rumble(weak: float, strong: float, label: String) -> void:
	var pads := Input.get_connected_joypads()
	for id in pads:
		Input.start_joy_vibration(id, weak, strong, RUMBLE_TIME)
	_last_rumble = "%s → %d pad(s) at %s" % [label, pads.size(), Time.get_time_string_from_system()]
	print("rumble ", _last_rumble)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	_print_pad(device, "connected" if connected else "disconnected")


func _print_pad(device: int, what: String) -> void:
	var line := "joypad %d %s: %s guid=%s" % [device, what, Input.get_joy_name(device), Input.get_joy_guid(device)]
	print(line)
	_events.insert(0, line)


func _game_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for a in InputMap.get_actions():
		if not String(a).begins_with("ui_"):
			out.append(a)
	return out


static func _v(v: Vector2) -> String:
	return "(%+.3f, %+.3f)" % [v.x, v.y]


static func _button_name(b: int) -> String:
	const NAMES := {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "Up", JOY_BUTTON_DPAD_DOWN: "Down",
		JOY_BUTTON_DPAD_LEFT: "Left", JOY_BUTTON_DPAD_RIGHT: "Right",
		JOY_BUTTON_MISC1: "Share",
	}
	return NAMES.get(b, "btn%d" % b)


## Draws a stick: outer ring, dead-zone ring, raw dot (grey) and processed dot (green).
class StickView extends Control:
	var title: String
	var inner: float
	var outer: float
	var raw := Vector2.ZERO
	var processed := Vector2.ZERO

	func _init(p_title: String, p_inner: float, p_outer: float) -> void:
		title = p_title
		inner = p_inner
		outer = p_outer
		custom_minimum_size = Vector2(260, 290)

	func set_values(p_raw: Vector2, p_processed: Vector2) -> void:
		raw = p_raw
		processed = p_processed
		queue_redraw()

	func _draw() -> void:
		var r := 115.0
		var c := Vector2(130, 160)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(10, 26), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		draw_arc(c, r, 0, TAU, 64, Color(0.5, 0.5, 0.55), 2.0)
		draw_arc(c, r * outer, 0, TAU, 64, Color(0.3, 0.3, 0.35), 1.0)
		draw_circle(c, r * inner, Color(0.6, 0.2, 0.2, 0.35))
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0.25, 0.25, 0.3))
		draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0.25, 0.25, 0.3))
		draw_circle(c + raw.limit_length(1.2) * r, 6.0, Color(0.7, 0.7, 0.7))
		draw_circle(c + processed * r, 8.0, Color(0.3, 0.9, 0.4))
