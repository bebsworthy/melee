## Third-person orbit camera: yaw node → pitch node → SpringArm3D (collision)
## → Camera3D. The pivot follows the target with a short lag; look input
## (right stick with dead zone + response curve, or captured mouse) rotates
## immediately. Free-camera only for now; lock-on framing comes in Phase 5.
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

@onready var _pitch_node: Node3D = $Pitch
@onready var arm: SpringArm3D = $Pitch/Arm
@onready var camera: Camera3D = $Pitch/Arm/Camera

var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_t := 0.0
var _shake_freq := 28.0


func _ready() -> void:
	top_level = true
	# Moved in _process from the target's interpolated transform; don't interpolate again.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arm.shape = SphereShape3D.new()
	if target is CollisionObject3D:
		arm.add_excluded_object((target as CollisionObject3D).get_rid())
	_apply_tuning()
	snap()


## Jump straight to the target (no lag), behind it.
func snap() -> void:
	if target != null:
		yaw = target.global_rotation.y + PI
		global_position = _pivot_goal()
	_apply_rotation()


func _process(delta: float) -> void:
	_apply_tuning()
	if input_enabled:
		var raw := Stick.read_actions(&"look_left", &"look_right", &"look_up", &"look_down")
		look_stick = Stick.radial(raw, tuning.look_inner_deadzone, tuning.look_outer_deadzone, tuning.look_exponent)
		_turn(look_stick.x * tuning.stick_yaw_speed * delta, look_stick.y * tuning.stick_pitch_speed * delta)
	else:
		look_stick = Vector2.ZERO
	if target != null:
		var k := 1.0 if tuning.follow_lag <= 0.0 else 1.0 - exp(-delta / tuning.follow_lag)
		global_position = global_position.lerp(_pivot_goal(), k)
	_apply_rotation()
	_apply_shake(delta)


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
	if input_enabled and event is InputEventMouseMotion \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := (event as InputEventMouseMotion).relative * tuning.mouse_sensitivity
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
