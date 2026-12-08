## Animation viewer: plays every UAL clip on the character with the sword,
## optionally applying root motion so you can see travel distance.
##
## Pad: D-pad up/down = clip, A = replay, LB/RB = speed -/+, Y = root motion on/off,
##      B = reset position, right stick = orbit, triggers = zoom, Start = pause,
##      D-pad left/right = step 1/30 s (pauses).
## Keys: Up/Down, Enter, [ / ], M, Backspace, Space = pause, Left/Right = step,
##      / = search (type part of a name, e.g. "sword" or "death"; Enter / Esc
##      closes, empty = all clips), 1-4 = camera full / front / side / hand;
##      mouse drag = orbit, wheel = zoom. The list on the right shows the clips
##      around the current one.
##
## Start filtered:  godot --path . res://scenes/debug/anim_viewer.tscn -- --filter=sword
## Headless smoke:  godot --headless --path . res://scenes/debug/anim_viewer.tscn -- --smoke
## Screenshots:     godot --path . res://scenes/debug/anim_viewer.tscn -- \
##                    --shots=ual2/Sword_Regular_A@0.3,ual1/Roll@50%,ual1/Idle@0 --out=/abs/dir [--cam=hand]
## Weapons:  --equip=heater_shield (in its hand), --wear=heater_shield (on its
##   back slot), --shield-grip (refits the shield to the posed left fist and
##   prints the grip for data/weapons/heater_shield.tres); --hold=clip@t:bone+…
##   poses bone subtrees from other clips (the stance layers); --shield-clash
##   prints how far the left arm's skin goes through the board; cameras --cam=back,
##   --cam=lfist_* (the left fist).
## Armor:  --armor=knight (every assets/armor/knight_*.glb) or --armor=knight_helm,...
##   (tools/blender/armor_export.py); an undersuit hides the body.
## Blade sweep table:  godot --headless --path . res://scenes/debug/anim_viewer.tscn -- \
##                    --sweep=ual2/Sword_Light_A,ual2/Sword_Heavy_A
##   prints the blade tip speed (m/s, body space) per 1/30 s, to place hitbox windows.
extends Node3D

## Clips most relevant to the prototype, listed first (docs/design/01-minimum-moveset.md).
const FEATURED := [
	"ual2/Idle_Shield", "ual1/Sword_Idle", "ual1/Idle", "ual1/Walk", "ual1/Jog_Fwd", "ual1/Sprint",
	"ual1/Roll", "ual2/Sword_Regular_A", "ual2/Sword_Regular_A_Rec", "ual2/Sword_Regular_B",
	"ual2/Sword_Regular_B_Rec", "ual2/Sword_Regular_C", "ual2/Sword_Regular_Combo",
	"ual2/Sword_Heavy_Combo", "ual2/Sword_Dash", "ual1/Sword_Attack", "ual2/Sword_Block",
	"ual2/Idle_Shield_Break", "ual1/Hit_Chest", "ual1/Hit_Head", "ual2/Hit_Knockback",
	"ual1/Death01", "ual2/Consume",
]
const CAM_PRESETS := {
	"full": {"yaw": 35.0, "pitch": -8.0, "dist": 3.6, "target": Vector3(0, 1.0, 0)},
	"front": {"yaw": 0.0, "pitch": -5.0, "dist": 3.2, "target": Vector3(0, 1.0, 0)},
	"side": {"yaw": 90.0, "pitch": -5.0, "dist": 3.2, "target": Vector3(0, 1.0, 0)},
	"back": {"yaw": 160.0, "pitch": -20.0, "dist": 1.3, "target": Vector3(0, 1.15, 0.25)},
	"hand": {"yaw": 60.0, "pitch": -15.0, "dist": 1.2, "target": Vector3(-0.4, 1.2, 0.3)},
	"shield": {"yaw": 60.0, "pitch": -15.0, "dist": 1.6, "target": Vector3(0.25, 0.9, 0)},
}

var _model: CharacterModel
var _player: AnimationPlayer
var _camera: Camera3D
var _label: Label
var _clips: PackedStringArray = []
## Every clip; _clips is the filtered view.
var _all_clips: PackedStringArray = []
var _filter := ""
var _search: LineEdit
var _list: Label
var _paused := false
var _index := 0
var _speed := 1.0
var _apply_root_motion := true
var _yaw := 35.0
var _pitch := -8.0
var _dist := 3.6
var _target := Vector3(0, 1.0, 0)
var _follow := true
var _dragging := false


func _ready() -> void:
	_build_world()
	_model = preload("res://scenes/player/character_model.tscn").instantiate()
	add_child(_model)
	_player = AnimationPlayer.new()
	_player.name = "AnimationPlayer"
	add_child(_player)
	_model.setup_mixer(_player)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_collect_clips()

	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--equip="):  # --equip=heater_shield,...: weapons from data/weapons/
			for id in a.trim_prefix("--equip=").split(","):
				var w := load("res://data/weapons/%s.tres" % id) as WeaponData
				_model.equip(w, w.hand)
		if a.begins_with("--wear="):  # --wear=heater_shield: on its back slot
			for id in a.trim_prefix("--wear=").split(","):
				_model.wear(load("res://data/weapons/%s.tres" % id) as WeaponData)
		if a.begins_with("--armor="):  # --armor=knight: assets/armor/knight_*.glb (all its slots)
			for id in a.trim_prefix("--armor=").split(","):
				_dress(id)
	if "--smoke" in args:
		_smoke()
		return
	for a in args:
		if a.begins_with("--shots="):
			_screenshots(args)
			return
		if a.begins_with("--sweep="):
			_sweep(a.trim_prefix("--sweep=").split(","), _arg_value(args, "--sweep-bone=", ""))
			return
		if a.begins_with("--grip="):
			_compute_grip(a.trim_prefix("--grip="))
			return
	_play(0)
	for a in args:
		if a.begins_with("--filter="):
			_apply_filter(a.trim_prefix("--filter="))


func _collect_clips() -> void:
	for c in FEATURED:
		if _player.has_animation(c):
			_clips.append(c)
	for lib in [&"ual1", &"ual2"]:
		for n in _player.get_animation_library(lib).get_animation_list():
			var full := "%s/%s" % [lib, n]
			if not full in _clips:
				_clips.append(full)
	_all_clips = _clips.duplicate()


## Narrows the list to clips whose name contains `text` (case-insensitive),
## keeping the current clip if it still matches.
func _apply_filter(text: String) -> void:
	var current := _clips[_index] if not _clips.is_empty() else ""
	_filter = text.strip_edges()
	var out := PackedStringArray()
	for c in _all_clips:
		if _filter == "" or c.containsn(_filter):
			out.append(c)
	if out.is_empty():
		return  # keep the last non-empty list
	_clips = out
	var i := _clips.find(current)
	_play(i if i >= 0 else 0)


func _play(i: int) -> void:
	_index = wrapi(i, 0, _clips.size())
	_model.position = Vector3.ZERO
	_model.rotation = Vector3.ZERO
	_player.play(_clips[_index])
	_player.seek(0.0, true)


func _process(delta: float) -> void:
	_handle_pad(delta)
	if not _paused:
		_player.advance(delta * _speed)
	if _apply_root_motion and not _paused:
		var d := _player.get_root_motion_position()
		_model.position += _model.quaternion * d
		_model.quaternion *= _player.get_root_motion_rotation()
	# Loop non-looping clips so they can be watched repeatedly.
	var anim := _player.get_animation(_clips[_index])
	if not _paused and (not _player.is_playing() or (anim.loop_mode == Animation.LOOP_NONE
			and _player.current_animation_position >= anim.length)):
		_play(_index)
	if _follow:
		_target = Vector3(_model.position.x, 1.0, _model.position.z)
	_update_camera()
	_update_label(anim)


func _handle_pad(delta: float) -> void:
	var look := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if look.length() > 0.15:
		_yaw -= look.x * 120.0 * delta
		_pitch = clampf(_pitch - look.y * 80.0 * delta, -60.0, 30.0)
	_dist = clampf(_dist + (Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
		- Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)) * 3.0 * delta, 0.6, 12.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_dist = maxf(0.6, _dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_dist = minf(12.0, _dist * 1.1)
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.3
		_pitch = clampf(_pitch - event.relative.y * 0.3, -60.0, 30.0)

	if event is InputEventKey and event.pressed and not event.echo and _search.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var cams := {KEY_1: "full", KEY_2: "front", KEY_3: "side", KEY_4: "hand"}
		if event.physical_keycode in cams:
			var c: Dictionary = CAM_PRESETS[cams[event.physical_keycode]]
			_yaw = c.yaw
			_pitch = c.pitch
			_dist = c.dist
			return
		if event.physical_keycode == KEY_SLASH:
			_search.visible = true
			_search.text = _filter
			_search.grab_focus()
			_search.caret_column = _search.text.length()
			get_viewport().set_input_as_handled()
			return
	var pressed := func(key: Key, btn: JoyButton) -> bool:
		return (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == key) \
			or (event is InputEventJoypadButton and event.pressed and event.button_index == btn)
	if pressed.call(KEY_DOWN, JOY_BUTTON_DPAD_DOWN): _play(_index + 1)
	elif pressed.call(KEY_UP, JOY_BUTTON_DPAD_UP): _play(_index - 1)
	elif pressed.call(KEY_ENTER, JOY_BUTTON_A): _play(_index)
	elif pressed.call(KEY_BRACKETLEFT, JOY_BUTTON_LEFT_SHOULDER): _speed = maxf(0.1, _speed - 0.1)
	elif pressed.call(KEY_BRACKETRIGHT, JOY_BUTTON_RIGHT_SHOULDER): _speed = minf(3.0, _speed + 0.1)
	elif pressed.call(KEY_M, JOY_BUTTON_Y): _apply_root_motion = not _apply_root_motion
	elif pressed.call(KEY_BACKSPACE, JOY_BUTTON_B): _model.position = Vector3.ZERO
	elif pressed.call(KEY_F, JOY_BUTTON_X): _follow = not _follow
	elif pressed.call(KEY_SPACE, JOY_BUTTON_START): _paused = not _paused
	elif pressed.call(KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT): _step(1.0 / 30.0)
	elif pressed.call(KEY_LEFT, JOY_BUTTON_DPAD_LEFT): _step(-1.0 / 30.0)


## Pauses and moves the clip time by `dt` (no root motion).
func _step(dt: float) -> void:
	_paused = true
	var anim := _player.get_animation(_clips[_index])
	_player.seek(clampf(_player.current_animation_position + dt, 0.0, anim.length), true)


func _update_camera() -> void:
	var rot := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
	_camera.global_position = _target + rot * Vector3(0, 0, _dist)
	_camera.look_at(_target)


func _update_label(anim: Animation) -> void:
	_label.text = "%s   (%d/%d%s)\nt %.2f / %.2fs%s   speed %.1fx   loop %s   root motion %s   pos (%.2f, %.2f)\n%s\n%s" % [
		_clips[_index], _index + 1, _clips.size(), "  search \"%s\"" % _filter if _filter != "" else "",
		_player.current_animation_position, anim.length, "  PAUSED" if _paused else "",
		_speed, anim.loop_mode != Animation.LOOP_NONE, "ON" if _apply_root_motion else "off",
		_model.position.x, _model.position.z,
		"Up/Down: clip | /: search | Space: pause | Left/Right: step 1/30 s | Enter: replay | [ ]: speed",
		"1-4: camera full / front / side / hand | M: root motion | Backspace: reset | F: follow | drag: orbit"]
	var lines := PackedStringArray()
	for k in range(-8, 9):
		var i := _index + k
		if i < 0 or i >= _clips.size():
			continue
		lines.append(("▶ " if k == 0 else "   ") + _clips[i])
	_list.text = "\n".join(lines)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# A sky gives metal something to reflect (otherwise the blade renders black).
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.45, 0.47)
	mat.uv1_triplanar = true
	mat.albedo_texture = _grid_texture()
	floor_mesh.material_override = mat
	add_child(floor_mesh)

	_camera = Camera3D.new()
	_camera.fov = 60.0
	add_child(_camera)

	var ui := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	ui.add_child(_label)
	_list = Label.new()
	_list.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_list.position = Vector2(-16, 140)
	_list.add_theme_font_size_override("font_size", 22)
	_list.add_theme_color_override("font_outline_color", Color.BLACK)
	_list.add_theme_constant_override("outline_size", 5)
	ui.add_child(_list)
	_search = LineEdit.new()
	_search.placeholder_text = "search clips (Enter / Esc to close)"
	_search.position = Vector2(16, 150)
	_search.custom_minimum_size = Vector2(460, 0)
	_search.add_theme_font_size_override("font_size", 26)
	_search.visible = false
	_search.text_changed.connect(_apply_filter)
	_search.text_submitted.connect(func(_t: String) -> void: _close_search())
	_search.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
			_close_search())
	ui.add_child(_search)
	add_child(ui)


## 1 m grid so root-motion travel is readable.
func _grid_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.5, 0.52))
	for i in 64:
		img.set_pixel(i, 0, Color(0.3, 0.3, 0.32))
		img.set_pixel(0, i, Color(0.3, 0.3, 0.32))
	return ImageTexture.create_from_image(img)


func _smoke() -> void:
	set_process(false)
	var missing := PackedStringArray()
	for c in FEATURED:
		if not _player.has_animation(c):
			missing.append(c)
	_player.play(_clips[0])
	_player.advance(0.1)
	var blade := _model.blade_segment()
	var blade_len := blade[0].distance_to(blade[1])
	if missing.size() > 0:
		push_error("anim_viewer: missing clips %s" % [missing])
	print("SMOKE_OK anim_viewer clips=%d featured_missing=%d blade_len=%.2f" % [_clips.size(), missing.size(), blade_len])
	get_tree().quit(0)


## Derives the sword's hand-local transform from the (grip-modified) finger bones:
## the handle runs through the centre of each finger's curled loop (pinky → index),
## the edge faces the knuckles. Prints a Transform3D for character_model.tscn
## (sword local: tip -Z, edge +X, flat +Y).
func _compute_grip(spec: String) -> void:
	set_process(false)
	_apply_curl_arg()
	# --curls=a:b,c:d  (curl_base:curl pairs; a bare value sets both)
	var curls: Array[Vector2] = [Vector2(_model.hand_grip.curl_base, _model.hand_grip.curl)]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--curls="):
			curls.clear()
			for c in a.trim_prefix("--curls=").split(","):
				var ab := c.split(":")
				curls.append(Vector2(float(ab[0]), float(ab[ab.size() - 1])))
	var parts := spec.split("@")
	_player.play(parts[0])
	_player.seek(float(parts[1]) if parts.size() > 1 else 0.0, true)
	await get_tree().process_frame
	for c in curls:
		_model.hand_grip.curl_base = c.x
		_model.hand_grip.curl = c.y
		_model.hand_grip._cache()
		var fit := await _fit_grip()
		print("GRIP pose=%s curl_base=%.2f curl=%.2f gap=%.1fmm (limited by %s, %d hand verts)" % [spec, c.x, c.y, fit.gap * 1000.0, fit.label, fit.verts])
		print("  wrap deg (index middle ring pinky) = %s" % str(fit.wraps.map(func(w): return snappedf(w, 1))))
		print("  transform = %s" % var_to_str(fit.xf))  # tscn serialisation (row-major)
	get_tree().quit(0)


## Hand-local finger joint positions and all skeleton-space bone poses after
## HandGripModifier has run. Skeleton modifiers' output only exists inside
## `modification_processed` (Godot restores the animated pose afterwards).
func _hand_snapshot() -> Dictionary:
	var sk := _model.skeleton
	# Modifiers only run when the pose is dirty; touch it so the signal fires.
	sk.set_bone_pose_rotation(0, sk.get_bone_pose_rotation(0))
	await _model.hand_grip.modification_processed
	var inv := sk.get_bone_global_pose(sk.find_bone("hand_r")).affine_inverse()
	var snap := {}
	for f in ["index", "middle", "ring", "pinky"]:
		for j in ["01", "02", "03", "04_leaf"]:
			var b := "%s_%s_r" % [f, j]
			snap[b] = inv * sk.get_bone_global_pose(sk.find_bone(b)).origin
	var poses: Array[Transform3D] = []
	for i in sk.get_bone_count():
		poses.append(sk.get_bone_global_pose(i))
	snap["_poses"] = poses
	return snap


## Sword transform (hand-local) fitted to the skinned fist: the finger-loop
## estimate refined by GripFit to keep every hand vertex out of the handle.
func _fit_grip() -> Dictionary:
	var snap := await _hand_snapshot()
	var labels := PackedStringArray()
	var verts := GripFit.hand_vertices(_model.skeleton, snap["_poses"], labels)
	var chains := []
	for f in ["index", "middle", "ring", "pinky"]:
		var chain := PackedVector3Array()
		for j in ["01", "02", "03", "04_leaf"]:
			chain.append(snap["%s_%s_r" % [f, j]])
		chains.append(chain)
	var res := GripFit.fit(verts, chains, _grip_transform(snap))
	res["label"] = labels[res.at] if res.at >= 0 else ("finger wrap" if res.at == -2 else "-")
	res["verts"] = verts.size()
	return res


func _grip_transform(snap: Dictionary) -> Transform3D:
	var loop := func(f: String) -> Vector3:
		return (snap[f + "_01_r"] + snap[f + "_02_r"] + snap[f + "_03_r"] + snap[f + "_04_leaf_r"]) / 4.0
	var index_c: Vector3 = loop.call("index")
	var pinky_c: Vector3 = loop.call("pinky")
	var tip_dir := (index_c - pinky_c).normalized()
	var centre: Vector3 = (index_c + loop.call("middle") + loop.call("ring") + pinky_c) / 4.0
	var knuckles: Vector3 = (snap["index_01_r"] + snap["middle_01_r"] + snap["ring_01_r"] + snap["pinky_01_r"]) / 4.0
	var edge := knuckles - centre
	edge = (edge - tip_dir * edge.dot(tip_dir)).normalized()
	var z := -tip_dir
	var y := z.cross(edge).normalized()
	var x := y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), centre)


## Shield transform in its bone's space (the left forearm) from the posed
## arm: the forearm along shield +X (the hand toward -X), its axis `clear` m
## behind the board's back at the strap; the wrist `wrist_in` m from the grip
## toward the elbow. Shield +Y follows the fist (pinky → index), so the board
## stands as the fist holds the bar. The face (+Z) follows.
static func shield_grip(sk: Skeleton3D, w: WeaponData, clear := 0.05, wrist_in := 0.07) -> Transform3D:
	var arm := sk.get_bone_global_pose(sk.find_bone(w.hand_bone()))
	var inv := arm.affine_inverse()
	var hand := sk.get_bone_global_pose(sk.find_bone("hand_l"))
	var wrist := inv * hand.origin
	var loop := func(f: String) -> Vector3:
		var c := Vector3.ZERO
		for j in ["01", "02", "03", "04_leaf"]:
			c += inv * sk.get_bone_global_pose(sk.find_bone("%s_%s_l" % [f, j])).origin
		return c / 4.0
	var x := -wrist.normalized()  # the elbow is the bone's origin
	var y: Vector3 = loop.call("index") - loop.call("pinky")
	y = (y - x * y.dot(x)).normalized()
	var b := Basis(x, y, x.cross(y))
	var m := w.scene.instantiate()
	var sock := func(n: String) -> Vector3: return (m.get_node(String(w.node) + "/" + n) as Node3D).position
	var grip: Vector3 = sock.call("Socket_Grip")
	var strap: Vector3 = sock.call("Socket_Arm")
	m.free()
	# Socket_Arm sits 0.045 m behind the board's back.
	var at := Vector3(grip.x + wrist_in, 0.0, strap.z + 0.045 - clear)
	return Transform3D(b, wrist - b * at)


## Dresses the model in assets/armor/<id>.glb, or every <id>_*.glb.
func _dress(id: String) -> void:
	var files: Array[String] = []
	if ResourceLoader.exists("res://assets/armor/%s.glb" % id):
		files.append("%s.glb" % id)
	else:
		for f in DirAccess.get_files_at("res://assets/armor"):
			if f.begins_with(id + "_") and f.ends_with(".glb"):
				files.append(f)
	for f in files:
		var piece := f.get_basename()
		_model.dress(StringName(piece), load("res://assets/armor/" + f) as PackedScene,
			piece.ends_with("_undersuit"))
		print("dressed ", piece)


func _apply_curl_arg() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--curl="):  # --curl=base:mid or --curl=both
			var ab := a.trim_prefix("--curl=").split(":")
			_model.hand_grip.curl_base = float(ab[0])
			_model.hand_grip.curl = float(ab[ab.size() - 1])
			_model.hand_grip._cache()


## Close-up of the right fist, framed in hand space: fist_back (back of hand),
## fist_palm (palm side), fist_end (looking down the handle from the pommel),
## fist_top; "lfist_*" frames the left fist the same way.
func _aim_fist_camera(cam: String) -> void:
	var sk := _model.skeleton
	var left := cam.begins_with("l")
	cam = cam.trim_prefix("l")
	var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_l" if left else "hand_r"))
	var centre := hand * Vector3(-0.03, 0.1, 0.0)
	var offset_local := Vector3(0.22, 0.03, 0.03)  # fist_back: +x side of the hand
	match cam:
		"fist_palm": offset_local = Vector3(-0.22, -0.03, 0.03)
		"fist_end": offset_local = Vector3(-0.02, 0.0, -0.25)
		"fist_top": offset_local = Vector3(-0.03, 0.25, 0.02)
	_camera.fov = 45.0
	_camera.global_position = centre + hand.basis * offset_local
	_camera.look_at(centre, hand.basis * Vector3(0, 1, 0))


## Prints blade tip and mid-blade speed over each clip (root motion not applied).
## `bone` (--sweep-bone=hand_l): that bone's speed relative to the root bone
## instead of the blade tip's (the shield bash).
## `--name=value` from `args`, else `default`.
static func _arg_value(args: PackedStringArray, prefix: String, default: String) -> String:
	for a in args:
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return default


func _sweep(clips: PackedStringArray, bone := "") -> void:
	set_process(false)
	var sk := _model.skeleton
	var bi := sk.find_bone(bone) if bone != "" else -1
	var ri := sk.find_bone(&"root")
	var probe := func() -> Vector3:
		if bi < 0:
			return _model.blade_segment()[1]
		return sk.get_bone_global_pose(bi).origin - (sk.get_bone_global_pose(ri).origin if ri >= 0 else Vector3.ZERO)
	const STEP := 1.0 / 60.0
	for clip in clips:
		if not _player.has_animation(clip):
			print("SWEEP missing ", clip)
			continue
		var anim := _player.get_animation(clip)
		_player.play(clip)
		_player.seek(0.0, true)
		await get_tree().process_frame
		await get_tree().process_frame
		var prev: Vector3 = probe.call()
		var line := PackedStringArray()
		var peak := [0.0, 0.0]
		var t := 0.0
		var i := 0
		while t < anim.length - 1e-4:
			_player.advance(STEP)
			t += STEP
			i += 1
			await get_tree().process_frame
			var seg: Vector3 = probe.call()
			var v := seg.distance_to(prev) / STEP
			if v > peak[0]:
				peak = [v, t]
			if i % 2 == 0:
				# With a bone: also its forward reach (z, m) from the root.
				line.append("%.2f:%.1f" % [t, v] + ("/%.2f" % seg.z if bi >= 0 else ""))
			prev = seg
		print("SWEEP %s len=%.2f peak=%.1f@%.2f | %s" % [clip, anim.length, peak[0], peak[1], " ".join(line)])
	get_tree().quit(0)


## Renders requested clip@time frames to PNGs (needs a window, not --headless).
func _screenshots(args: PackedStringArray) -> void:
	set_process(false)
	var shots: PackedStringArray = []
	var out_dir := "user://shots"
	var cam := "full"
	for a in args:
		if a.begins_with("--shots="): shots = a.trim_prefix("--shots=").split(",")
		elif a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--cam="): cam = a.trim_prefix("--cam=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_apply_curl_arg()
	var autogrip := "--autogrip" in args
	var holds := []
	for a in args:
		if a.begins_with("--hold="):
			holds = Array(a.trim_prefix("--hold=").split("+"))
	var preset: Dictionary = CAM_PRESETS.get(cam, CAM_PRESETS["full"])
	_yaw = preset.yaw
	_pitch = preset.pitch
	_dist = preset.dist
	_target = preset.target
	_update_camera()
	for shot in shots:
		var parts := shot.split("@")
		var clip := parts[0]
		var t := float(parts[1]) if parts.size() > 1 else 0.0
		if parts.size() > 1 and parts[1].ends_with("%"):  # clip@40% = fraction of length
			t = _player.get_animation(clip).length * float(parts[1].trim_suffix("%")) / 100.0
		_player.play(clip)
		_player.seek(t, true)
		if not holds.is_empty():
			_player.pause()  # keep the posed bones: a playing mixer re-applies the clip
			_apply_holds(holds)
		_label.text = "%s @ %.2fs  cam=%s  curl=%.2f:%.2f" % [clip, t, cam, _model.hand_grip.curl_base, _model.hand_grip.curl]
		await get_tree().process_frame
		await get_tree().process_frame
		if autogrip:
			_model.sword.transform = (await _fit_grip()).xf
		if "--shield-grip" in args and _model.shield != null and not _model.shield.has_meta(&"fitted"):
			_model.shield.set_meta(&"fitted", true)  # fitted on the first shot, kept for the rest
			var clear := 0.05
			for a in args:
				if a.begins_with("--clear="):
					clear = float(a.trim_prefix("--clear="))
			_model.shield.transform = shield_grip(_model.skeleton, _model.left_weapon, clear)
			print("SHIELD_GRIP %s = %s" % [shot, var_to_str(_model.shield.transform)])
		if "--shield-clash" in args and _model.shield != null:
			var c := shield_clash(_model.skeleton, _model.shield)
			print("CLASH %s depth=%.1fmm at %s (%d of %d arm verts in the board)" % [shot,
				c.depth * 1000.0, c.bone, c.inside, c.verts])
		if cam.begins_with("fist") or cam.begins_with("lfist"):
			_aim_fist_camera(cam)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%.2f_%s.png" % [out_dir, clip.replace("/", "_"), t, cam]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
	get_tree().quit(0)


## Layers like the player's stance slots: each "clip@t:bone" poses `bone`
## and everything under it as `clip` at `t` (in order, later ones on top).
func _apply_holds(holds: Array) -> void:
	var sk := _model.skeleton
	for h: String in holds:
		var clip := h.get_slice(":", 0)
		var from := sk.find_bone(h.get_slice(":", 1))
		var anim := _player.get_animation(clip.get_slice("@", 0))
		var t := float(clip.get_slice("@", 1))
		for path in Player.upper_body_tracks(sk, sk.get_bone_name(from)):
			var b := sk.find_bone(String(path).get_slice(":", 1))
			var ri := anim.find_track(path, Animation.TYPE_ROTATION_3D)
			var pi := anim.find_track(path, Animation.TYPE_POSITION_3D)
			if ri >= 0:
				sk.set_bone_pose_rotation(b, anim.rotation_track_interpolate(ri, t))
			if pi >= 0:
				sk.set_bone_pose_position(b, anim.position_track_interpolate(pi, t))


## How far the left arm's skin (upperarm_l and below) reaches through the
## shield's board: {depth (m, worst vertex past the back face, inside the
## outline), bone (that vertex's main bone), inside, verts}. Shield space is
## the board's mesh space (flat board: back face at z = -0.012).
static func shield_clash(sk: Skeleton3D, shield: Node3D) -> Dictionary:
	var board: MeshInstance3D = shield.find_children("*", "MeshInstance3D", true, false)[0]
	var back := -0.012  # flat board (tools/make_shield.gd): face at z = 0
	var outline := PackedVector2Array()
	for v in board.mesh.get_faces():
		if v.z > back - 0.008:  # the board and rim, not the strap and grip behind it
			outline.append(Vector2(v.x, v.y))
	outline = Geometry2D.convex_hull(outline)
	var to_board := board.global_transform.affine_inverse() * sk.global_transform
	var root := sk.find_bone("upperarm_l")
	var out := {"depth": 0.0, "bone": "-", "inside": 0, "verts": 0}
	var poses: Array[Transform3D] = []
	for i in sk.get_bone_count():
		poses.append(sk.get_bone_global_pose(i))
	for node in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.mesh == null:
			continue
		var bind_bone: Array[int] = []
		var bind_xf: Array[Transform3D] = []
		for b in mi.skin.get_bind_count():
			var bi := mi.skin.get_bind_bone(b)
			if bi < 0:
				bi = sk.find_bone(mi.skin.get_bind_name(b))
			bind_bone.append(bi)
			bind_xf.append(poses[bi] * mi.skin.get_bind_pose(b))
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty() or bones.is_empty():
				continue
			var n := bones.size() / verts.size()
			for v in verts.size():
				var pos := Vector3.ZERO
				var top_w := 0.0
				var top := -1
				for k in n:
					var w := weights[v * n + k]
					if w <= 0.0:
						continue
					pos += w * (bind_xf[bones[v * n + k]] * verts[v])
					if w > top_w:
						top_w = w
						top = bind_bone[bones[v * n + k]]
				var b := top
				while b >= 0 and b != root:
					b = sk.get_bone_parent(b)
				if b != root:
					continue
				out.verts += 1
				var q := to_board * pos
				if q.z <= back or not Geometry2D.is_point_in_polygon(Vector2(q.x, q.y), outline):
					continue
				out.inside += 1
				if q.z - back > out.depth:
					out.depth = q.z - back
					out.bone = sk.get_bone_name(top)
	return out


func _close_search() -> void:
	_search.release_focus()
	_search.visible = false
