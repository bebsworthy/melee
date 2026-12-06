## Tilts each foot to the ground after the leg IK (Phase 12): TwoBoneIK3D
## ignores the target's rotation (godot#112964). The tilt (skeleton space,
## set by BodyIK) is added on top of the solved foot, so the animated heel and
## toe roll stay.
class_name FootAlign
extends SkeletonModifier3D

## bone index -> Quaternion tilt in skeleton space.
var tilts := {}


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for bone: int in tilts:
		var q: Quaternion = tilts[bone]
		if q.is_equal_approx(Quaternion.IDENTITY):
			continue
		var g := sk.get_bone_global_pose(bone).basis
		var parent := sk.get_bone_parent(bone)
		var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		var local := pb.inverse() * (Basis(q) * g)
		sk.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
