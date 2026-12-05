## Procedural hit reaction on top of the animation: on a hit the spine, neck
## and head snap toward a direction (the push of the blow), then spring back
## with a little overshoot. Works in any pose, including lying on the back
## where no hit clip exists. Runs as a SkeletonModifier3D after the mixers.
class_name HitJolt
extends SkeletonModifier3D

## Spring stiffness (1/s²) and damping ratio (< 1 overshoots).
@export_range(10.0, 1000.0, 1.0) var stiffness := 260.0
@export_range(0.05, 1.5, 0.01) var damping_ratio := 0.35
## Share of the bend each bone takes (the sum is the total bend).
const BONES := {&"spine_01": 0.2, &"spine_02": 0.3, &"spine_03": 0.3, &"neck_01": 0.1,
	&"Head": 0.15}

## Frozen (hitstop): the pose holds the impact.
var paused := false
var _angle := 0.0
var _vel := 0.0
var _dir := Vector3.FORWARD
var _ids: Array[int] = []
var _weights: Array[float] = []


## Snaps the upper body by `angle` (rad) toward world direction `dir`.
func kick(dir: Vector3, angle: float) -> void:
	if dir.length_squared() < 1e-6:
		return
	_dir = dir.normalized()
	_angle = angle
	_vel = 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		for b in BONES:
			var i := sk.find_bone(b)
			if i >= 0:
				_ids.append(i)
				_weights.append(BONES[b])
	if not paused:
		var acc := -stiffness * _angle - 2.0 * damping_ratio * sqrt(stiffness) * _vel
		_vel += acc * delta
		_angle += _vel * delta
	if absf(_angle) < 0.002 and absf(_vel) < 0.02:
		return
	# Axis that turns the spine (pelvis → neck) toward the push.
	var to_skel := sk.global_basis.orthonormalized().inverse()
	var dir := to_skel * _dir
	var pelvis := sk.find_bone(&"pelvis")
	var neck := sk.find_bone(&"neck_01")
	var spine := Vector3.UP
	if pelvis >= 0 and neck >= 0:
		spine = (sk.get_bone_global_pose(neck).origin - sk.get_bone_global_pose(pelvis).origin)
	var axis := spine.cross(dir)
	if axis.length_squared() < 1e-6:
		return
	axis = axis.normalized()
	# Axes in each bone's frame from the animated pose, before any change.
	var local_axes: Array[Vector3] = []
	for i in _ids:
		local_axes.append(sk.get_bone_global_pose(i).basis.orthonormalized().inverse() * axis)
	for k in _ids.size():
		var i := _ids[k]
		var q := sk.get_bone_pose_rotation(i) * Quaternion(local_axes[k].normalized(),
				_angle * _weights[k])
		sk.set_bone_pose_rotation(i, q)
