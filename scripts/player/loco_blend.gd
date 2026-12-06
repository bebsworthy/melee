## Phase-synced locomotion blend (a "sync group").
##
## A 2D blend space (x = lean -1 right .. +1 left, y = speed) with idle at the
## origin, walk / run / sprint on x = 0 and the banked jogs at run speed, x = ±1.
## Each moving point is Animation → TimeSeek, and every tick all of them are
## seeked to one shared step phase, offset per clip so that phase 0 is the same
## foot event (left foot passing the right) in every clip. So walk ↔ run ↔
## sprint blends never mix out-of-step legs (no skipping), whatever the timing.
##
## The phase advances at the cycle time interpolated between the neighbouring
## speed points. At a point the cycle time is stride ÷ tuned speed, i.e. the
## clip is time-stretched so its feet match the ground.
class_name LocoBlend
extends RefCounted

## Path of `node` in the AnimationTree's parameters.
var param := "parameters/loco"
var node := AnimationNodeBlendSpace2D.new()
## The stance whose idle sits at the origin (set before build; default
## sword_shield) and that idle point (IdleMix: the Player cross-fades it).
var stance: StanceData
var idle: AnimationNodeBlendTree
## Shared step phase, 0..1.
var phase := 0.0
## Moving points: {name, clip, len, offset, speed}.
var _points: Array[Dictionary] = []
## Tier speeds and their cycle times (walk, run, sprint), for cycle_time().
var _speeds := PackedFloat32Array()
var _cycles := PackedFloat32Array()


## (Re)builds the blend space from the tuning's clips and speeds. `sk` supplies
## the rest pose for the foot-phase analysis.
func build(tuning: PlayerTuning, mixer: AnimationMixer, sk: Skeleton3D) -> void:
	if stance == null:
		stance = StanceData.load_id("sword_shield")
	while node.get_blend_point_count() > 0:
		node.remove_blend_point(0)
	_points.clear()
	_speeds.clear()
	_cycles.clear()
	node.min_space = Vector2(-1.0, 0.0)
	node.max_space = Vector2(1.0, tuning.sprint_speed)
	node.sync = false  # every moving clip is seeked explicitly each tick
	idle = IdleMix.make(stance, mixer)
	node.add_blend_point(idle, Vector2.ZERO, -1, &"idle")
	for p in [[&"walk", tuning.walk_clip, 0.0, tuning.walk_speed],
			[&"run", tuning.run_clip, 0.0, tuning.run_speed],
			[&"run_lean_l", tuning.run_lean_left_clip, 1.0, tuning.run_speed],
			[&"run_lean_r", tuning.run_lean_right_clip, -1.0, tuning.run_speed],
			[&"sprint", tuning.sprint_clip, 0.0, tuning.sprint_speed]]:
		var anim := mixer.get_animation(p[1])
		var bt := AnimationNodeBlendTree.new()
		var a := AnimationNodeAnimation.new()
		a.animation = p[1]
		bt.add_node("anim", a)
		bt.add_node("seek", AnimationNodeTimeSeek.new())
		bt.connect_node("seek", 0, "anim")
		bt.connect_node("output", 0, "seek")
		node.add_blend_point(bt, Vector2(p[2], p[3]), -1, p[0])
		_points.append({"name": p[0], "len": anim.length, "offset": foot_cross_phase(anim, sk)})
		if p[2] == 0.0:
			var native := CharacterModel.clip_root_speed(anim)
			_speeds.append(p[3])
			_cycles.append(anim.length * native / p[3] if native > 0.0 else anim.length)


## Advances the shared phase and drives the blend space.
func update(tree: AnimationTree, lean: float, speed: float, delta: float) -> void:
	phase = fposmod(phase + delta / cycle_time(speed), 1.0)
	tree.set(param + "/blend_position", Vector2(lean, speed))
	for p in _points:
		tree.set("%s/%s/seek/seek_request" % [param, p.name],
				fposmod(phase + p.offset, 1.0) * p.len)


## Step cycle time (s) at a ground speed.
func cycle_time(speed: float) -> float:
	return interp_cycle(_speeds, _cycles, speed)


## Piecewise-linear cycle time over ascending tier speeds, clamped at the ends.
static func interp_cycle(speeds: PackedFloat32Array, cycles: PackedFloat32Array, speed: float) -> float:
	if speeds.is_empty():
		return 1.0
	if speed <= speeds[0]:
		return cycles[0]
	for i in range(1, speeds.size()):
		if speed <= speeds[i]:
			return lerpf(cycles[i - 1], cycles[i], inverse_lerp(speeds[i - 1], speeds[i], speed))
	return cycles[cycles.size() - 1]


## Clip phase (0..1) where the left foot passes the right going backward, from
## forward kinematics of the clip's tracks over the skeleton's rest pose
## (skeleton-space z = forward). The two crossings per cycle are combined so the
## estimate is robust to asymmetric strides. 0 if the feet never cross.
static func foot_cross_phase(anim: Animation, sk: Skeleton3D, samples := 64) -> float:
	var fl := sk.find_bone("foot_l")
	var fr := sk.find_bone("foot_r")
	if fl < 0 or fr < 0 or anim.length <= 0.0:
		return 0.0
	var tracks := bone_tracks(anim, sk)
	var d := PackedFloat32Array()
	for i in samples:
		var t := anim.length * i / samples
		d.append(fk(anim, sk, tracks, fl, t).z - fk(anim, sk, tracks, fr, t).z)
	var down := -1.0
	var up := -1.0
	for i in samples:
		var a := d[i]
		var b := d[(i + 1) % samples]
		var at := (i + a / (a - b)) / samples if a != b else float(i) / samples
		if a > 0.0 and b <= 0.0 and down < 0.0:
			down = at
		elif a < 0.0 and b >= 0.0 and up < 0.0:
			up = at
	if down < 0.0 and up < 0.0:
		return 0.0
	if down < 0.0:
		return fposmod(up - 0.5, 1.0)
	if up < 0.0:
		return down
	# Circular mean of the two estimates of the same event.
	var v := Vector2.from_angle(TAU * down) + Vector2.from_angle(TAU * fposmod(up - 0.5, 1.0))
	return fposmod(v.angle() / TAU, 1.0)


## The clip's position / rotation tracks by bone: {bone: [pos track, rot track]}.
static func bone_tracks(anim: Animation, sk: Skeleton3D) -> Dictionary:
	var tracks := {}
	for k in anim.get_track_count():
		var bone := sk.find_bone(String(anim.track_get_path(k)).get_slice(":", 1))
		if bone < 0:
			continue
		if not tracks.has(bone):
			tracks[bone] = [-1, -1]
		match anim.track_get_type(k):
			Animation.TYPE_POSITION_3D: tracks[bone][0] = k
			Animation.TYPE_ROTATION_3D: tracks[bone][1] = k
	return tracks


## Skeleton-space position of `bone` at clip time `t` (forward kinematics over
## the rest pose; `tracks` from bone_tracks()).
static func fk(anim: Animation, sk: Skeleton3D, tracks: Dictionary, bone: int, t: float) -> Vector3:
	var xf := Transform3D.IDENTITY
	var b := bone
	while b >= 0:
		var rest := sk.get_bone_rest(b)
		var pos := rest.origin
		var rot := rest.basis.get_rotation_quaternion()
		if tracks.has(b):
			if tracks[b][0] >= 0:
				pos = anim.position_track_interpolate(tracks[b][0], t)
			if tracks[b][1] >= 0:
				rot = anim.rotation_track_interpolate(tracks[b][1], t)
		xf = Transform3D(Basis(rot), pos) * xf
		b = sk.get_bone_parent(b)
	return xf.origin
