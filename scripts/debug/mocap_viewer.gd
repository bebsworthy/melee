## Mocap viewer: plays the raw FBX takes in assets/_private/rokoko/ (or the
## folder given with --dir=) on their own rigs, to pick the segment worth
## retargeting onto the UAL mannequin. Takes without a mesh are drawn as a
## stick skeleton. Takes are long (8-36 s): pause, step, and mark in / out.
##
## Keys: Up/Down = take, Space = pause, Left/Right = step 1/30 s,
##       Shift+Left/Right = step 0.5 s, Home = start, [ ] = speed,
##       I / O = mark segment in / out (printed to stdout too), L = loop the
##       marked segment, 1-3 = camera front / side / back, drag = orbit, wheel = zoom.
##
## Run:    godot --path . res://scenes/debug/mocap_viewer.tscn [-- --dir=res://assets/_private/rokoko]
## Smoke:  godot --headless --path . res://scenes/debug/mocap_viewer.tscn -- --smoke
extends Node3D

const DIR := "res://assets/_private/rokoko"

var _files: PackedStringArray = []
var _index := 0
var _take: Node3D
var _player: AnimationPlayer
var _anim: Animation
var _skeleton: Skeleton3D
var _hips := -1
var _sticks: MeshInstance3D
var _camera: Camera3D
var _label: Label
var _paused := false
var _speed := 1.0
var _mark_in := -1.0
var _mark_out := -1.0
var _loop_marks := false
var _yaw := 0.0
var _pitch := -8.0
var _dist := 4.0
var _dragging := false


func _ready() -> void:
	_build_world()
	var dir := DIR
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.trim_prefix("--dir=")
	var private := dir.begins_with(PrivateAssets.ROOT)
	if PrivateAssets.dir_exists(dir) if private else DirAccess.dir_exists_absolute(dir):
		for f in ResourceLoader.list_directory(dir):
			if f.get_extension().to_lower() in ["fbx", "glb", "gltf"]:
				_files.append(dir.path_join(f))
	if "--smoke" in OS.get_cmdline_user_args():
		var ok := 0
		for i in _files.size():
			_load(i)
			if _player != null and _anim != null and _skeleton != null:
				ok += 1
		print("SMOKE_OK mocap_viewer takes=%d playable=%d" % [_files.size(), ok])
		get_tree().quit(0 if ok == _files.size() else 1)
		return
	if _files.is_empty():
		_label.text = "No takes in %s" % dir
		return
	_load(0)


func _load(i: int) -> void:
	_index = wrapi(i, 0, _files.size())
	if _take != null:
		_take.queue_free()
	_take = (load(_files[_index]) as PackedScene).instantiate()
	add_child(_take)
	_player = _take.find_children("*", "AnimationPlayer", true, false).front()
	var sks := _take.find_children("*", "Skeleton3D", true, false)
	_skeleton = sks.front() if not sks.is_empty() else null
	_hips = -1
	if _skeleton != null:
		for b in _skeleton.get_bone_count():
			if _skeleton.get_bone_name(b).to_lower().ends_with("hips"):
				_hips = b
				break
	_anim = null
	if _player != null and not _player.get_animation_list().is_empty():
		var name: StringName = _player.get_animation_list()[0]
		_anim = _player.get_animation(name)
		_anim.loop_mode = Animation.LOOP_NONE
		_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_player.play(name)
		_player.seek(0.0, true)
	_mark_in = -1.0
	_mark_out = -1.0
	_loop_marks = false
	_sticks.visible = _take.find_children("*", "MeshInstance3D", true, false).is_empty()


func _process(delta: float) -> void:
	if _anim == null:
		return
	var t := _player.current_animation_position
	if not _paused:
		_player.advance(delta * _speed)
		t = _player.current_animation_position
		var end := _mark_out if _loop_marks and _mark_out > _mark_in else _anim.length
		var start := _mark_in if _loop_marks and _mark_in >= 0.0 else 0.0
		if t >= end - 0.001:
			_player.seek(start, true)
			t = start
	_draw_sticks()
	var hips := _hips_pos()
	var rot := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
	var target := Vector3(hips.x, 1.0, hips.z)
	_camera.global_position = target + rot * Vector3(0, 0, _dist)
	_camera.look_at(target)
	var marks := ""
	if _mark_in >= 0.0 or _mark_out >= 0.0:
		marks = "   segment %s – %s%s" % ["%.2f" % _mark_in if _mark_in >= 0.0 else "?",
			"%.2f" % _mark_out if _mark_out >= 0.0 else "?", "  (looping)" if _loop_marks else ""]
	_label.text = "%s   (%d/%d)\nt %.2f / %.2f s%s   speed %.2fx%s\n%s\n%s" % [
		_files[_index].get_file(), _index + 1, _files.size(), t, _anim.length,
		"  PAUSED" if _paused else "", _speed, marks,
		"Up/Down: take | Space: pause | Left/Right: 1/30 s (Shift: 0.5 s) | Home: start | [ ]: speed",
		"I / O: mark in / out | L: loop the marked segment | 1-3: camera front / side / back | drag: orbit | wheel: zoom"]


func _hips_pos() -> Vector3:
	if _skeleton == null or _hips < 0:
		return Vector3.ZERO
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips).origin


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_dist = maxf(0.8, _dist * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_dist = minf(15.0, _dist * 1.1)
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.3
		_pitch = clampf(_pitch - event.relative.y * 0.3, -70.0, 30.0)
	if not (event is InputEventKey and event.pressed) or _files.is_empty():
		return
	var k := event as InputEventKey
	var step := 0.5 if k.shift_pressed else 1.0 / 30.0
	match k.physical_keycode:
		KEY_DOWN: _load(_index + 1)
		KEY_UP: _load(_index - 1)
		KEY_SPACE: _paused = not _paused
		KEY_RIGHT: _step(step)
		KEY_LEFT: _step(-step)
		KEY_HOME: _player.seek(0.0, true)
		KEY_BRACKETLEFT: _speed = maxf(0.1, _speed - 0.1)
		KEY_BRACKETRIGHT: _speed = minf(3.0, _speed + 0.1)
		KEY_I:
			_mark_in = _player.current_animation_position
			print("MARK %s in %.2f" % [_files[_index].get_file(), _mark_in])
		KEY_O:
			_mark_out = _player.current_animation_position
			print("MARK %s out %.2f" % [_files[_index].get_file(), _mark_out])
		KEY_L: _loop_marks = not _loop_marks
		KEY_1: _yaw = 0.0
		KEY_2: _yaw = 90.0
		KEY_3: _yaw = 180.0


func _step(dt: float) -> void:
	if _anim == null:
		return
	_paused = true
	_player.seek(clampf(_player.current_animation_position + dt, 0.0, _anim.length), true)


## Mesh-less takes: a line from each bone to its parent.
func _draw_sticks() -> void:
	if not _sticks.visible or _skeleton == null:
		return
	var im := _sticks.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var xf := _skeleton.global_transform
	for b in _skeleton.get_bone_count():
		var p := _skeleton.get_bone_parent(b)
		if p < 0:
			continue
		im.surface_add_vertex(xf * _skeleton.get_bone_global_pose(p).origin)
		im.surface_add_vertex(xf * _skeleton.get_bone_global_pose(b).origin)
	im.surface_end()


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
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.45, 0.45, 0.47)
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	_sticks = MeshInstance3D.new()
	_sticks.mesh = ImmediateMesh.new()
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.8, 0.2)
	sm.no_depth_test = true
	_sticks.material_override = sm
	add_child(_sticks)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	# Moved in _process (follows the hips), so no physics interpolation.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	var ui := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	ui.add_child(_label)
	add_child(ui)
