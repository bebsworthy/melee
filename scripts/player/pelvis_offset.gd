## Lowers the pelvis by `offset` m (world down) before the leg IK, so the lower
## foot can reach a step below (Phase 12, BodyIK sets the offset each tick).
## The UAL `root` bone is rotated, so the world offset is converted into the
## pelvis' parent space.
class_name PelvisOffset
extends SkeletonModifier3D

## World-space vertical offset (m, ≤ 0 lowers).
var offset := 0.0
var _pelvis := -1


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or absf(offset) < 1e-5:
		return
	if _pelvis < 0:
		_pelvis = sk.find_bone(&"pelvis")
		if _pelvis < 0:
			return
	var model := sk.global_transform.basis.inverse() * Vector3(0.0, offset, 0.0)
	var parent := sk.get_bone_parent(_pelvis)
	var local := model if parent < 0 else sk.get_bone_global_pose(parent).basis.inverse() * model
	sk.set_bone_pose_position(_pelvis, sk.get_bone_pose_position(_pelvis) + local)
