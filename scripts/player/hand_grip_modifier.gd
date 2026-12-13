## Opens the right hand's finger curl after animation so a sword handle fits.
## UAL clips bake a tight empty fist (≈22 mm hollow); the arming sword grip is
## 32 × 21 mm, tapering to 27 × 18 mm. Each finger joint is slerped from its rest
## (straight) rotation toward the animated (curled) rotation by its factor.
## Defaults and the sword transform in character_model.tscn are fitted together
## with `anim_viewer --grip=ual2/Idle_Shield@0 --curls=base:mid,...` (GripFit).
## Runs as a SkeletonModifier3D child of the Skeleton3D, after the mixers.
@tool
class_name HandGripModifier
extends SkeletonModifier3D

## Middle/tip finger joints (02, 03): 1.0 = animation's fist unchanged,
## 0.0 = straight (rest).
@export_range(0.0, 1.0, 0.01) var curl := 0.8
## Base knuckles (01), set separately from 02/03.
@export_range(0.0, 1.0, 0.01) var curl_base := 0.8
## Thumb usually needs less opening than the fingers.
@export_range(0.0, 1.0, 0.01) var thumb_curl := 0.9
@export var side := "r"
## A wrist bend on top of the animation (hand bone local, euler deg), eased in
## by `wrist_weight` (0 = none): the owner sets both from the weapon's
## `carry_wrist` while it runs or rolls (MEL-mcgf: the blade off the face).
var wrist := Vector3.ZERO
var wrist_weight := 0.0

const FINGERS := ["index", "middle", "ring", "pinky"]
const JOINTS := ["01", "02", "03"]

var _bones: Array[int] = []
var _factors: Array[float] = []


func _ready() -> void:
	_cache()


func _cache() -> void:
	_bones.clear()
	_factors.clear()
	var sk := get_skeleton()
	if sk == null:
		return
	for f in FINGERS:
		for j in JOINTS:
			_add(sk, "%s_%s_%s" % [f, j, side], curl_base if j == "01" else curl)
	for j in ["02", "03"]:
		_add(sk, "thumb_%s_%s" % [j, side], thumb_curl)


func _add(sk: Skeleton3D, bone: String, factor: float) -> void:
	var i := sk.find_bone(bone)
	if i >= 0:
		_bones.append(i)
		_factors.append(factor)


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _bones.is_empty():
		_cache()
	if wrist_weight > 0.0 and wrist != Vector3.ZERO:
		var hand := sk.find_bone("hand_" + side)
		if hand >= 0:
			var bend := Quaternion(Basis.from_euler(wrist * (PI / 180.0)))
			sk.set_bone_pose_rotation(hand, sk.get_bone_pose_rotation(hand) * Quaternion.IDENTITY.slerp(bend, wrist_weight))
	for k in _bones.size():
		var b := _bones[k]
		var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
		var posed := sk.get_bone_pose_rotation(b)
		sk.set_bone_pose_rotation(b, rest.slerp(posed, _factors[k]))
