## Phase 1 spike: does the two-slot AnimationTree cross-fade chained attacks
## cleanly while root motion moves the character?
##
## Interactive: RB / left mouse = light attack (A → B → C chain, ends in recovery),
##              B / Space = roll, right stick / mouse drag = orbit.
## Headless check: godot --headless --path . res://scenes/debug/crossfade_spike.tscn -- --smoke
##   simulates idle → A → B → C → idle and roll → roll at 60 Hz and reports root-motion
##   continuity (largest single-tick step) and total travel.
extends Node3D

const DT := 1.0 / 60.0
const IDLE := &"ual2/Idle_Shield"
const CHAIN := [&"ual2/Sword_Regular_A", &"ual2/Sword_Regular_B", &"ual2/Sword_Regular_C"]
const RECOVERY := {
	&"ual2/Sword_Regular_A": &"ual2/Sword_Regular_A_Rec",
	&"ual2/Sword_Regular_B": &"ual2/Sword_Regular_B_Rec",
}
const ROLL := &"ual1/Roll"
## Largest plausible root-motion step in one 60 Hz tick (9 m/s). Above this = teleport.
const MAX_STEP := 0.15

var _model: CharacterModel
var _tree: AnimationTree
var _slots: AnimSlots
var _camera: Camera3D
var _label: Label
var _chain_index := -1
var _queued := false
var _yaw := 30.0
var _pitch := -12.0
var _dragging := false
var _log: PackedStringArray = []


func _ready() -> void:
	_model = preload("res://scenes/player/character_model.tscn").instantiate()
	add_child(_model)
	_tree = AnimationTree.new()
	add_child(_tree)
	_model.setup_mixer(_tree)
	_slots = AnimSlots.new(_tree)
	_slots.set_locomotion(IDLE, 0.0)

	if "--smoke" in OS.get_cmdline_user_args():
		set_process(false)
		_run_checks()
		return
	_build_world()


# --- interactive ---------------------------------------------------------

func _process(delta: float) -> void:
	_step(delta)
	_update_chain()
	var rot := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0))
	var target := _model.position + Vector3(0, 1.0, 0)
	_camera.global_position = target + rot * Vector3(0, 0, 4.0)
	_camera.look_at(target)
	_label.text = "%s  t=%.2f/%.2f  queued=%s\nRB/LMB: light attack chain   B/Space: roll   (crossfade spike)\n%s" % [
		_slots.current_clip(), _slots.action_time(), _slots.action_length(), _queued, "\n".join(_log)]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack_light"):
		_on_attack()
	elif event.is_action_pressed(&"roll_sprint"):
		_chain_index = -1
		_queued = false
		_slots.play_action(ROLL, 0.05)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.3
		_pitch = clampf(_pitch - event.relative.y * 0.3, -60, 20)
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.2:
		_yaw -= look.x * 3.0


func _on_attack() -> void:
	if _chain_index < 0 or not _slots.is_in_action():
		_start_chain(0)
	else:
		_queued = true


func _start_chain(i: int) -> void:
	_chain_index = i
	_queued = false
	_slots.play_action(CHAIN[i], 0.06)


## Minimal chain logic (the real version is data-driven in Phase 3):
## a queued press fires the next hit when the current clip ends; otherwise play recovery.
func _update_chain() -> void:
	if not _slots.is_in_action():
		return
	var clip := StringName(_slots.current_clip())
	var t := _slots.action_time()
	var length := _slots.action_length()
	if length <= 0.0 or t < length - DT:
		return
	if clip in CHAIN:
		var i := CHAIN.find(clip)
		if _queued and i + 1 < CHAIN.size():
			_start_chain(i + 1)
		elif RECOVERY.has(clip):
			_slots.play_action(RECOVERY[clip], 0.05)
		else:
			_end_action()
	else:
		_end_action()


func _end_action() -> void:
	_chain_index = -1
	_queued = false
	_slots.set_locomotion(IDLE, 0.2)


## Advances the tree one step and applies root motion to the model.
func _step(delta: float) -> float:
	_tree.advance(delta)
	var d := _model.quaternion * _tree.get_root_motion_position()
	_model.quaternion *= _tree.get_root_motion_rotation()
	_model.position += d
	return d.length()


# --- headless checks --------------------------------------------------------

func _run_checks() -> void:
	var ok := true
	# Presses timed like a player: during A's swing, then during B's swing.
	ok = _check_sequence("light chain", [[0.0, _on_attack], [0.2, _on_attack], [0.7, _on_attack]], 4.5) and ok
	ok = _check_sequence("roll→roll", [[0.0, _roll], [0.6, _roll]], 1.8) and ok
	var has_pos: bool = _tree.get("parameters/slot_a/current_position") != null
	print("  slot current_position parameter available: %s" % has_pos)
	ok = ok and has_pos
	if ok:
		print("SMOKE_OK crossfade_spike")
	else:
		push_error("crossfade_spike: checks failed")
	get_tree().quit(0)


func _roll() -> void:
	_chain_index = -1
	_queued = false
	_slots.play_action(ROLL, 0.05)


## Simulates `seconds` at 60 Hz, firing each [time, callable] in `schedule`,
## and reports the clip sequence, travel and the largest per-tick root-motion step.
func _check_sequence(label: String, schedule: Array, seconds: float) -> bool:
	_end_action()
	for i in 15:
		_step(DT)
	_model.position = Vector3.ZERO
	_model.quaternion = Quaternion.IDENTITY
	var max_step := 0.0
	var max_at := ""
	var clips := PackedStringArray()
	var last_t := -1.0
	var pending := schedule.duplicate()
	for i in int(seconds / DT):
		var now := i * DT
		while not pending.is_empty() and pending[0][0] <= now + 0.0001:
			(pending.pop_front()[1] as Callable).call()
		var s := _step(DT)
		_update_chain()
		if s > max_step:
			max_step = s
			max_at = "%s t=%.2f" % [_slots.current_clip(), _slots.action_time()]
		var c := _slots.current_clip()
		var t := _slots.action_time()
		if clips.is_empty() or clips[clips.size() - 1] != c.get_file() or t < last_t - 0.1:
			clips.append(c.get_file())
		last_t = t
	var pass_step := max_step <= MAX_STEP
	print("  [%s] %s: %s | travel %.2fm | max step %.3fm (%s)" % [
		"ok" if pass_step else "FAIL", label, " → ".join(clips), _model.position.length(), max_step, max_at])
	return pass_step


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.5, 0.52))
	for i in 64:
		img.set_pixel(i, 0, Color(0.3, 0.3, 0.32))
		img.set_pixel(0, i, Color(0.3, 0.3, 0.32))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.uv1_triplanar = true
	ground.material_override = mat
	add_child(ground)
	_camera = Camera3D.new()
	add_child(_camera)
	var ui := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	ui.add_child(_label)
	add_child(ui)
