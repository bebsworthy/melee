## The visual character: the UAL mannequin (the body the clips were authored on),
## with the sword on the right hand. Animation mixers (AnimationPlayer /
## AnimationTree) live outside and point their root_node at `Body`.
class_name CharacterModel
extends Node3D

const LIB_UAL1 := preload("res://assets/animations/UAL1_RM.glb")
const LIB_UAL2 := preload("res://assets/animations/UAL2_RM.glb")
## Root-motion bone track, relative to `Body` (the mixers' root_node).
## Our edited clips (tools/blender/soften_jog.py, CC0), one GLB per clip, merged
## into the "custom" library: "custom/Jog_Fwd_Soft", ...
const CUSTOM_CLIPS: Array[AnimationLibrary] = [
	preload("res://assets/animations/UAL1_Jog_Soft_RM.glb"),
	preload("res://assets/animations/UAL1_Jog_LeanL_Soft_RM.glb"),
	preload("res://assets/animations/UAL1_Jog_LeanR_Soft_RM.glb"),
]
static var _custom_lib: AnimationLibrary

const ROOT_MOTION_TRACK := ^"Armature/Skeleton3D:root"

@onready var body: Node3D = $Body
@onready var skeleton: Skeleton3D = $Body/Armature/Skeleton3D
@onready var sword: Node3D = $Body/Armature/Skeleton3D/RightHand/Sword
@onready var hand_grip: HandGripModifier = $Body/Armature/Skeleton3D/HandGrip


## Adds the UAL libraries to a mixer and wires it to this model.
## Clips are addressed as "ual1/Roll", "ual2/Sword_Regular_A", "custom/Jog_Fwd_Soft", ...
func setup_mixer(mixer: AnimationMixer) -> void:
	if not mixer.has_animation_library(&"ual1"):
		mixer.add_animation_library(&"ual1", LIB_UAL1)
	if not mixer.has_animation_library(&"ual2"):
		mixer.add_animation_library(&"ual2", LIB_UAL2)
	if not mixer.has_animation_library(&"custom"):
		mixer.add_animation_library(&"custom", custom_library())
	mixer.root_node = mixer.get_path_to(body)
	mixer.root_motion_track = ROOT_MOTION_TRACK


## The "custom" library: every clip of CUSTOM_CLIPS, built once and shared.
static func custom_library() -> AnimationLibrary:
	if _custom_lib == null:
		_custom_lib = AnimationLibrary.new()
		for lib in CUSTOM_CLIPS:
			for clip in lib.get_animation_list():
				_custom_lib.add_animation(clip, lib.get_animation(clip))
	return _custom_lib


## Ground speed (m/s) a root-motion clip was authored at: root travel / length.
## Used to set playback rates so feet don't slide at our tuned speeds.
static func clip_root_speed(anim: Animation) -> float:
	var t := anim.find_track(ROOT_MOTION_TRACK, Animation.TYPE_POSITION_3D)
	if t < 0 or anim.length <= 0.0:
		return 0.0
	var a: Vector3 = anim.position_track_interpolate(t, 0.0)
	var b: Vector3 = anim.position_track_interpolate(t, anim.length)
	return Vector2(b.x - a.x, b.z - a.z).length() / anim.length


## Hit line of the sword arm in world space, as a polyline: elbow,
## grip, then evenly along the sword to its tip. At point-blank the arms reach
## past a target and the blade passes behind it, so the arm and hilt count too.
func weapon_line(blade_samples := 4) -> PackedVector3Array:
	var out := PackedVector3Array()
	for bone in [&"lowerarm_r"]:
		var i := skeleton.find_bone(bone)
		if i >= 0:
			out.append(skeleton.global_transform * skeleton.get_bone_global_pose(i).origin)
	var s := sword.get_node("mw_arming_sword")
	var grip := (s.get_node("Socket_Grip") as Node3D).global_position
	var tip := (s.get_node("Socket_Tip") as Node3D).global_position
	for k in blade_samples:
		out.append(grip.lerp(tip, float(k) / (blade_samples - 1)))
	return out


## Blade edge line in world space (for hit sweeps and debug drawing).
func blade_segment() -> PackedVector3Array:
	var s := sword.get_node("mw_arming_sword")
	return PackedVector3Array([
		(s.get_node("Socket_Edge_Start") as Node3D).global_position,
		(s.get_node("Socket_Edge_End") as Node3D).global_position,
	])
