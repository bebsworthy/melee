## The visual character: the UAL mannequin (the body the clips were authored on),
## with its weapons (`WeaponData`, attached to the hand bones by `equip`). Animation mixers (AnimationPlayer /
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
## Clips mirrored left ↔ right at load (ClipMirror), as "mirror/<name>": the
## left hand's weapon swaps reach over the left shoulder.
const MIRRORED := {&"Sword_Exit": &"ual1/Sword_Exit", &"Sword_Enter": &"ual1/Sword_Enter"}
static var _mirror_lib: AnimationLibrary

const ROOT_MOTION_TRACK := ^"Armature/Skeleton3D:root"

@onready var body: Node3D = $Body
@onready var skeleton: Skeleton3D = $Body/Armature/Skeleton3D
## Held at start (null: empty hand).
@export var right_weapon: WeaponData = preload("res://data/weapons/arming_sword.tres")
@export var left_weapon: WeaponData
## The shield's hit line in face space (x across, y up; tools/make_shield.gd:
## 0.56 m wide, top 0.30, point at −0.42).
const SHIELD_LINE: Array[Vector2] = [Vector2(-0.25, 0.25), Vector2(0.25, 0.25), Vector2(0.25, -0.05),
	Vector2(-0.25, -0.05), Vector2(0.0, -0.38)]
## The right-hand weapon's model (null without one) and the left hand's.
var sword: Node3D
var shield: Node3D
## Models worn on the body (not in a hand: the shield on the back), by id.
var worn := {}
@onready var hand_grip: HandGripModifier = $Body/Armature/Skeleton3D/HandGrip
var _bones := {}


func _ready() -> void:
	equip(right_weapon, WeaponData.Hand.RIGHT)
	equip(left_weapon, WeaponData.Hand.LEFT)


## Puts `w` in `hand` (replacing what was there); null empties the hand.
func equip(w: WeaponData, hand: WeaponData.Hand) -> void:
	var right := hand == WeaponData.Hand.RIGHT
	var old: Node3D = sword if right else shield
	if old != null:
		old.queue_free()
	var m: Node3D = null
	if w != null:
		m = w.scene.instantiate()
		m.name = String(w.id)
		m.transform = w.grip
		_attach(w.hand_bone()).add_child(m)
	if right:
		right_weapon = w
		sword = m
	else:
		left_weapon = w
		shield = m


## Wears `w` on the body at its back slot (`back_bone`, `back`), or takes it
## off (`on` false). Null does nothing.
func wear(w: WeaponData, on := true) -> void:
	if w == null:
		return
	if worn.has(w.id):
		(worn[w.id] as Node3D).queue_free()
		worn.erase(w.id)
	if on:
		var m: Node3D = w.scene.instantiate()
		m.name = "%s_worn" % w.id
		m.transform = w.back
		_attach(w.back_bone).add_child(m)
		worn[w.id] = m


## The BoneAttachment3D of a bone (RightHand is in the scene; others are made
## on first use).
func _attach(bone: StringName) -> BoneAttachment3D:
	if _bones.has(bone):
		return _bones[bone]
	var a := skeleton.get_node_or_null(^"RightHand") as BoneAttachment3D if bone == &"hand_r" else null
	if a == null:
		a = BoneAttachment3D.new()
		a.name = "LeftHand" if bone == &"hand_l" else String(bone)
		a.bone_name = bone
		skeleton.add_child(a)
	_bones[bone] = a
	return a


## Adds the UAL libraries to a mixer and wires it to this model.
## Clips are addressed as "ual1/Roll", "ual2/Sword_Regular_A", "custom/Jog_Fwd_Soft", ...
func setup_mixer(mixer: AnimationMixer) -> void:
	if not mixer.has_animation_library(&"ual1"):
		mixer.add_animation_library(&"ual1", LIB_UAL1)
	if not mixer.has_animation_library(&"ual2"):
		mixer.add_animation_library(&"ual2", LIB_UAL2)
	if not mixer.has_animation_library(&"custom"):
		mixer.add_animation_library(&"custom", custom_library())
	if not mixer.has_animation_library(&"mirror"):
		mixer.add_animation_library(&"mirror", mirror_library(mixer))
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


## The "mirror" library: MIRRORED built once on this rig and shared. `mixer`
## supplies the source clips.
func mirror_library(mixer: AnimationMixer) -> AnimationLibrary:
	if _mirror_lib == null:
		_mirror_lib = AnimationLibrary.new()
		for name: StringName in MIRRORED:
			_mirror_lib.add_animation(name, ClipMirror.mirror(mixer.get_animation(MIRRORED[name]), skeleton))
	return _mirror_lib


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
	var s := sword.get_node(right_weapon.node)
	var grip := (s.get_node("Socket_Grip") as Node3D).global_position
	var tip := (s.get_node("Socket_Tip") as Node3D).global_position
	for k in blade_samples:
		out.append(grip.lerp(tip, float(k) / (blade_samples - 1)))
	return out


## Hit line of the shield (the shield bash) in world space: a zigzag over
## its face, 2 cm out, so the sweep covers the whole board.
func shield_line() -> PackedVector3Array:
	var out := PackedVector3Array()
	var f := _shield_socket(&"Socket_Face")
	if f == null:
		return out
	var t := f.global_transform
	for p in SHIELD_LINE:
		out.append(t * Vector3(p.x, p.y, 0.02))
	return out


## The shield face's centre (world), or Vector3.INF without a shield in hand.
func shield_face() -> Vector3:
	var f := _shield_socket(&"Socket_Face")
	return f.global_position if f != null else Vector3.INF


func _shield_socket(socket: StringName) -> Node3D:
	if shield == null or left_weapon == null:
		return null
	var m := shield.get_node_or_null(left_weapon.node)
	return m.get_node_or_null(NodePath(socket)) as Node3D if m != null else null


## Blade edge line in world space (for hit sweeps and debug drawing).
func blade_segment() -> PackedVector3Array:
	var s := sword.get_node(right_weapon.node)
	return PackedVector3Array([
		(s.get_node("Socket_Edge_Start") as Node3D).global_position,
		(s.get_node("Socket_Edge_End") as Node3D).global_position,
	])
