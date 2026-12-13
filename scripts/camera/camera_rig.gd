## Third-person orbit camera: yaw node → pitch node → SpringArm3D (collision)
## → Camera3D. The pivot follows the target with a short lag; look input
## (right stick with dead zone + response curve, or captured mouse) rotates
## immediately. Locked on (`lock_target`), it turns to frame the target from
## behind the player and ignores look input (the player reads it to switch
## targets). Free, it drifts behind the moving target once the look input has
## rested (`CameraFollow`, the target's `camera_travel()`); a small marker sits on the target's chest.
class_name CameraRig
extends Node3D

@export var tuning: CameraTuning
@export var target: Node3D

## Orbit angles (radians). yaw = PI puts the camera behind a target facing +Z.
var yaw := PI
var pitch := deg_to_rad(-15.0)
var input_enabled := true
## Processed look stick (debug overlay).
var look_stick := Vector2.ZERO
## Lock-on target: any Node3D with lock_point() -> Vector3. null = free camera.
var lock_target: Node3D = null

@onready var _pitch_node: Node3D = $Pitch
@onready var arm: SpringArm3D = $Pitch/Arm
@onready var camera: Camera3D = $Pitch/Arm/Camera

var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_t := 0.0
var _shake_freq := 28.0
var _recenter := false
var _recenter_yaw := 0.0
## Auto-recentre allowed (scripted runs turn it off: they steer by the camera).
var auto_enabled := true
## Seconds since the last look input, and the drift's current rate (rad/s).
var look_idle := INF
var auto_rate := 0.0
var _marker: MeshInstance3D


func _ready() -> void:
	top_level = true
	# Moved in _process from the target's interpolated transform; don't interpolate again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arm.shape = SphereShape3D.new()
	if target is CollisionObject3D:
		arm.add_excluded_object((target as CollisionObject3D).get_rid())
	_apply_tuning()
	_make_marker()
	snap()


## Jump straight to the target (no lag), behind it.
func snap() -> void:
	if target != null:
		yaw = target.global_rotation.y + PI
		global_position = _pivot_goal()
	_apply_rotation()


## Swings the camera behind a body facing `facing_yaw` (lock press with no target).
func recenter(facing_yaw: float) -> void:
	_recenter = true
	_recenter_yaw = wrapf(facing_yaw + PI, -PI, PI)


func is_recentering() -> bool:
	return _recenter


func _process(delta: float) -> void:
	_apply_tuning()
	if lock_target != null and not is_instance_valid(lock_target):
		lock_target = null
	if lock_target != null:
		look_stick = Vector2.ZERO
		_recenter = false
		look_idle = 0.0  # released, it waits before drifting
	elif input_enabled:
		var raw := Stick.read_actions(&"look_left", &"look_right", &"look_up", &"look_down")
		look_stick = Stick.radial(raw, tuning.look_inner_deadzone, tuning.look_outer_deadzone, tuning.look_exponent)
		_turn(look_stick.x * tuning.stick_yaw_speed * delta, look_stick.y * tuning.stick_pitch_speed * delta)
	else:
		look_stick = Vector2.ZERO
	if _recenter and look_stick != Vector2.ZERO:
		_recenter = false  # the player took over
	if look_stick != Vector2.ZERO:
		look_idle = 0.0
	else:
		look_idle += delta
	if target != null:
		var k := 1.0 if tuning.follow_lag <= 0.0 else 1.0 - exp(-delta / tuning.follow_lag)
		global_position = global_position.lerp(_pivot_goal(), k)
	if lock_target != null:
		_track_lock(delta)
	elif _recenter:
		var kr := 1.0 - exp(-delta / maxf(tuning.recenter_time, 0.001))
		var dy := angle_difference(yaw, _recenter_yaw)
		yaw = wrapf(yaw + dy * kr, -PI, PI)
		if absf(dy) < deg_to_rad(1.0):
			_recenter = false
	_auto_recentre(delta)
	_marker.visible = lock_target != null
	if lock_target != null:
		_marker.global_position = (lock_target.call(&"lock_point") as Vector3)
	_apply_rotation()
	_apply_shake(delta)


## Drifts the yaw behind the target's travel; look input stops it at once.
func _auto_recentre(delta: float) -> void:
	if look_idle < tuning.auto_delay or _recenter or lock_target != null or not input_enabled:
		auto_rate = 0.0
		return
	var goal := 0.0
	if tuning.auto_recentre and auto_enabled and target != null and target.has_method(&"camera_travel"):
		var travel: Vector2 = target.call(&"camera_travel")
		if travel.length() > 0.05:
			goal = CameraFollow.rate(CameraFollow.offset(yaw, travel), travel.length(),
				deg_to_rad(tuning.auto_yaw_speed), deg_to_rad(tuning.auto_deadzone),
				deg_to_rad(tuning.auto_back))
	auto_rate = lerpf(auto_rate, goal, 1.0 - exp(-delta / maxf(tuning.auto_ease, 0.001)))
	if absf(auto_rate) < 1e-3 and goal == 0.0:
		auto_rate = 0.0
	yaw = wrapf(yaw + auto_rate * delta, -PI, PI)


## Turns (rate-limited) to look from the pivot at the target's chest.
func _track_lock(delta: float) -> void:
	var d: Vector3 = (lock_target.call(&"lock_point") as Vector3) - global_position
	var flat := Vector2(d.x, d.z).length()
	var k := 1.0 - exp(-delta / maxf(tuning.lock_turn_time, 0.001))
	var max_step := deg_to_rad(tuning.lock_max_turn_rate) * delta
	if flat > 0.3:  # right on top of the target the direction is meaningless
		var dy := angle_difference(yaw, atan2(-d.x, -d.z))
		yaw = wrapf(yaw + clampf(dy * k, -max_step, max_step), -PI, PI)
	var goal := clampf(atan2(d.y, maxf(flat, 0.5)) + deg_to_rad(tuning.lock_pitch_offset),
		deg_to_rad(tuning.lock_pitch_min), deg_to_rad(tuning.lock_pitch_max))
	pitch += clampf((goal - pitch) * k, -max_step, max_step)


func _make_marker() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 10
	mesh.material = mat
	_marker = MeshInstance3D.new()
	_marker.mesh = mesh
	_marker.name = "LockMarker"
	_marker.top_level = true
	_marker.visible = false
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)


## Shakes the view (camera h/v offset, so the boom and collision are untouched):
## `amplitude` m, decaying to 0 over `time` s. A stronger shake replaces a weaker one.
func shake(amplitude: float, time: float, frequency := 28.0) -> void:
	var left := _shake_amp * maxf(1.0 - _shake_t / maxf(_shake_time, 0.001), 0.0)
	if amplitude < left:
		return
	_shake_amp = amplitude
	_shake_time = time
	_shake_freq = frequency
	_shake_t = 0.0


func _apply_shake(delta: float) -> void:
	if _shake_t >= _shake_time:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	_shake_t += delta
	var k := _shake_amp * maxf(1.0 - _shake_t / _shake_time, 0.0)
	var ph := _shake_t * _shake_freq * TAU
	camera.h_offset = k * sin(ph)
	camera.v_offset = k * sin(ph * 1.31 + 1.7)


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and lock_target == null and event is InputEventMouseMotion \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := (event as InputEventMouseMotion).relative * tuning.mouse_sensitivity
		look_idle = 0.0
		_turn(m.x, m.y)


## Turn by degrees: +x looks right, +y looks down (screen convention).
func _turn(dx_deg: float, dy_deg: float) -> void:
	yaw = wrapf(yaw - deg_to_rad(dx_deg), -PI, PI)
	var dy := -dy_deg if tuning.invert_y else dy_deg
	pitch = clampf(pitch - deg_to_rad(dy), deg_to_rad(tuning.pitch_min), deg_to_rad(tuning.pitch_max))


func _pivot_goal() -> Vector3:
	return target.get_global_transform_interpolated().origin + Vector3.UP * tuning.pivot_height


func _apply_rotation() -> void:
	rotation = Vector3(0.0, yaw, 0.0)
	_pitch_node.rotation = Vector3(pitch, 0.0, 0.0)


func _apply_tuning() -> void:
	arm.spring_length = tuning.boom_length
	(arm.shape as SphereShape3D).radius = tuning.probe_radius
	camera.fov = tuning.fov
