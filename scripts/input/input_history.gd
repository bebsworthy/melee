## Input history (Phase 14b): every press of a combat button and what the
## game did with it, for the top-right input bar (`InputBar`) and
## logs/inputs.log. A press starts from the raw input event (`raw`), before
## the game polls it, so a press the device sent but the game never read shows
## up as UNREAD; scripted runs (input_override) start it when the game reads
## it (`read`). The player then resolves it: fired, expired, replaced,
## cleared by a hit or refused, with a short reason.
class_name InputHistory
extends RefCounted

enum Outcome { PENDING, FIRED, EXPIRED, REPLACED, CLEARED, REFUSED, UNREAD }

const PATH := "res://logs/inputs.log"
## Scripted runs (smoke, hit grid) log here so they never clobber a play log.
const SCRIPTED_PATH := "res://logs/inputs_scripted.log"
const KEEP := 12
## A raw press the game hasn't read this long after it (after the release for
## roll / sprint, which is read on release or at the hold time) is UNREAD.
const UNREAD_MS := 120

## Input Map action → button id the player reads.
const BUTTONS := {
	&"attack_light": &"light", &"attack_heavy": &"heavy", &"roll_sprint": &"roll",
	&"guard": &"guard", &"heal": &"heal", &"swap_left": &"swap_left",
	&"swap_right": &"swap_right", &"lock_on": &"lock", &"skill": &"skill", &"jump": &"jump",
}
## Glyphs when the press didn't come from a device (scripted runs).
const NAMES := {
	&"light": "light", &"heavy": "heavy", &"roll": "roll", &"guard": "guard", &"heal": "heal",
	&"swap_left": "◀", &"swap_right": "▶", &"lock": "lock", &"skill": "skill", &"jump": "jump",
}
const JOY := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "▲", JOY_BUTTON_DPAD_DOWN: "▼", JOY_BUTTON_DPAD_LEFT: "◀",
	JOY_BUTTON_DPAD_RIGHT: "▶",
}

## Oldest first: {n, button, glyph, outcome, detail, ms (press), read,
## released_ms (-1 while down)}.
var entries: Array[Dictionary] = []
var count := 0
var _down := {}
var _f: FileAccess


func _init(log_to_file := true) -> void:
	if not log_to_file:
		return
	var args := OS.get_cmdline_user_args()
	var scripted := "--smoke" in args or "--hitgrid" in args
	var abs_path := ProjectSettings.globalize_path(SCRIPTED_PATH if scripted else PATH)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	_f = FileAccess.open(abs_path, FileAccess.WRITE)
	_write("# input log %s  (ms = since start; outcome after the press)" % Time.get_datetime_string_from_system())


## Feeds a device event (the player's _input). Starts an entry on each press
## edge of a tracked action and notes releases.
func event(e: InputEvent, now_ms: int) -> void:
	if e is InputEventMouseMotion:
		return
	for action: StringName in BUTTONS:
		if not InputMap.has_action(action) or not e.is_action(action, true):
			continue
		var button: StringName = BUTTONS[action]
		if e.is_action_pressed(action, false, true) and not _down.get(action, false):
			_down[action] = true
			var g := glyph(e)
			_add(button, NAMES.get(button, String(button)) if g == "?" else g, now_ms, false)
		elif e.is_action_released(action) and _down.get(action, false):
			_down[action] = false
			for i in range(entries.size() - 1, -1, -1):
				if entries[i].button == button and entries[i].released_ms < 0:
					entries[i].released_ms = now_ms
					break


## The game read a press of `button`: returns its entry (the oldest unread raw
## press of that button), or a new one for a press no device sent (scripted).
func read(button: StringName, now_ms: int) -> Dictionary:
	for e in entries:
		if e.button == button and not e.read and e.outcome == Outcome.PENDING:
			e.read = true
			return e
	return _add(button, NAMES.get(button, String(button)), now_ms, true)


func resolve(e: Dictionary, outcome: Outcome, detail := "", now_ms := -1) -> void:
	if e.is_empty() or e.outcome != Outcome.PENDING:
		return
	e.outcome = outcome
	e.detail = detail
	var at := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	_write("#%d %8d ms  %-6s %-8s %s %s  (+%d ms)" % [e.n, e.ms, e.glyph, e.button,
		Outcome.keys()[outcome], detail, at - e.ms])


## Resolves raw presses the game never read (`why`: the player's state, e.g.
## "input off"); call once per tick.
func tick(now_ms: int, why := "not read") -> void:
	for e in entries:
		if e.read or e.outcome != Outcome.PENDING:
			continue
		var from: int = e.ms
		if e.button == &"roll":
			if e.released_ms < 0:
				continue
			from = e.released_ms
		if now_ms - from > UNREAD_MS:
			resolve(e, Outcome.UNREAD, why, now_ms)


## The newest `n` entries, oldest first.
func last(n: int) -> Array[Dictionary]:
	return entries.slice(maxi(entries.size() - n, 0))


## Counts by outcome name over every entry kept.
func tally() -> Dictionary:
	var out := {}
	for e in entries:
		var k: String = Outcome.keys()[e.outcome]
		out[k] = out.get(k, 0) + 1
	return out


static func glyph(e: InputEvent) -> String:
	if e is InputEventJoypadButton:
		return JOY.get(e.button_index, "B%d" % e.button_index)
	if e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
			JOY_AXIS_TRIGGER_LEFT: return "LT"
		return "axis%d" % e.axis
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT: return ("Shift+" if e.shift_pressed else "") + "LMB"
			MOUSE_BUTTON_RIGHT: return ("Shift+" if e.shift_pressed else "") + "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
		return "M%d" % e.button_index
	if e is InputEventKey:
		var k: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
		return OS.get_keycode_string(k)
	return "?"


func _add(button: StringName, g: String, now_ms: int, is_read: bool) -> Dictionary:
	count += 1
	var e := {"n": count, "button": button, "glyph": g, "outcome": Outcome.PENDING, "detail": "",
		"ms": now_ms, "read": is_read, "released_ms": -1}
	entries.append(e)
	while entries.size() > KEEP:
		var old: Dictionary = entries.pop_front()
		if old.outcome == Outcome.PENDING:  # never resolved: log it as it leaves
			resolve(old, Outcome.UNREAD, "dropped from history", now_ms)
	return e


func _write(line: String) -> void:
	if _f != null:
		_f.store_line(line)
		_f.flush()
