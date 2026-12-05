## Death ragdoll for the UAL mannequin: a PhysicalBoneSimulator3D whose
## physical bones (capsules, cone joints) are built in code from the skeleton
## rest pose, so there's no hand-made physical skeleton to keep in sync.
## Idle, the bones follow the animation (kinematic, colliding with nothing);
## start() hands the pose to physics from the current frame.
##
## Bodies are on layer 6 ("ragdoll bones") and collide with the world (layer 1)
## only: not with each other, characters or hurtboxes.
class_name Ragdoll
extends PhysicalBoneSimulator3D

const LAYER := 1 << 5
const WORLD := 1 << 0

## bone: [toward bone (capsule axis; &"" = along the bone's own +Y), length if
## no toward bone, radius, mass, swing limit (deg), twist limit (deg)].
const BODIES := {
	&"pelvis": [&"spine_01", 0.0, 0.13, 6.0, 0.0, 0.0],
	&"spine_01": [&"spine_02", 0.0, 0.12, 4.0, 20.0, 15.0],
	&"spine_02": [&"spine_03", 0.0, 0.12, 4.0, 20.0, 15.0],
	&"spine_03": [&"neck_01", 0.0, 0.13, 5.0, 20.0, 15.0],
	&"Head": [&"", 0.2, 0.1, 2.0, 35.0, 30.0],
	&"upperarm_l": [&"lowerarm_l", 0.0, 0.055, 1.5, 70.0, 40.0],
	&"lowerarm_l": [&"hand_l", 0.0, 0.045, 1.0, 60.0, 20.0],
	&"upperarm_r": [&"lowerarm_r", 0.0, 0.055, 1.5, 70.0, 40.0],
	&"lowerarm_r": [&"hand_r", 0.0, 0.045, 1.0, 60.0, 20.0],
	&"thigh_l": [&"calf_l", 0.0, 0.08, 4.0, 50.0, 20.0],
	&"calf_l": [&"foot_l", 0.0, 0.06, 2.5, 60.0, 10.0],
	&"foot_l": [&"ball_l", 0.0, 0.05, 1.0, 30.0, 10.0],
	&"thigh_r": [&"calf_r", 0.0, 0.08, 4.0, 50.0, 20.0],
	&"calf_r": [&"foot_r", 0.0, 0.06, 2.5, 60.0, 10.0],
	&"foot_r": [&"ball_r", 0.0, 0.05, 1.0, 30.0, 10.0],
}

## Impulse to apply on the first simulated tick (bodies only turn rigid then).
var _push := Vector3.ZERO
var _push_ticks := 0


## Builds the physical bones under `skeleton` (call once, after adding this
## node as the skeleton's last child, so it runs after the other modifiers).
func build() -> void:
	var sk := get_skeleton()
	for bone: StringName in BODIES:
		var spec: Array = BODIES[bone]
		var i := sk.find_bone(bone)
		if i < 0:
			continue
		var dir := Vector3.UP * float(spec[1])
		var toward: StringName = spec[0]
		if toward != &"":
			dir = sk.get_bone_rest(sk.find_bone(toward)).origin
		var length := dir.length()
		var radius: float = spec[2]
		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + bone
		pb.bone_name = bone
		pb.mass = spec[3]
		pb.collision_layer = LAYER
		pb.collision_mask = WORLD
		pb.linear_damp = 0.3
		pb.angular_damp = 3.0
		pb.friction = 0.8
		# Body frame: +Y along the bone toward the child, centred on it.
		var basis := Basis(Quaternion(Vector3.UP, dir.normalized()))
		pb.body_offset = Transform3D(basis, dir * 0.5)
		# Joint at the bone's origin (the body's bottom end).
		pb.joint_offset = Transform3D(Basis(), Vector3(0.0, -length * 0.5, 0.0))
		if spec[4] > 0.0:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set(&"joint_constraints/swing_span", spec[4])
			pb.set(&"joint_constraints/twist_span", spec[5])
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		var shape := CapsuleShape3D.new()
		shape.radius = radius
		shape.height = maxf(length + radius, radius * 2.0 + 0.01)
		var col := CollisionShape3D.new()
		col.shape = shape
		pb.add_child(col)
		add_child(pb)


func is_ragdoll() -> bool:
	return is_simulating_physics()


## Goes limp from the current pose; `push` (m/s) is added to the torso.
func start(push := Vector3.ZERO) -> void:
	physical_bones_start_simulation()
	_push = push
	_push_ticks = 2


func stop() -> void:
	physical_bones_stop_simulation()
	_push_ticks = 0


func _physics_process(_delta: float) -> void:
	if _push_ticks <= 0:
		return
	_push_ticks -= 1
	if _push_ticks > 0:
		return
	for c in get_children():
		var pb := c as PhysicalBone3D
		if pb != null and pb.bone_name in [&"pelvis", &"spine_01", &"spine_02", &"spine_03", &"Head"]:
			pb.linear_velocity += _push
