## Locked-on strafe locomotion: a 2D blend space over the body's local ground
## velocity (x = left, y = forward, m/s), with idle at the origin and two rings
## of 8-way clips: walk at the lock walk speed, jog at the lock run speed. Each
## point sits at its clip's measured root direction × the ring speed, so any
## clip order works.
##
## Like LocoBlend, every clip is seeked to one shared step phase each tick,
## offset per clip so that phase 0 is the same foot event (the left foot
## landing) everywhere, so direction and walk ↔ jog blends never mix
## out-of-step legs. The phase advances at speed ÷ stride, the stride (travel
## per cycle) interpolated between the two clips around the current direction
## and between the rings by speed, so the feet match the ground in any
## direction. The stride comes from the feet, not the root track: in the UAL
## jog strafes the two disagree (Jog_Left steps at 62% of its root speed,
## Jog_Bwd at 156%), so foot_speed() fits the speed at which the planted foot
## stays put.
class_name StrafeBlend
extends RefCounted

## Path of `node` in the AnimationTree's parameters.
var param := "parameters/strafe"
var node := AnimationNodeBlendSpace2D.new()
## The stance whose idle sits at the origin (set before build; default
## sword_shield) and that idle point (IdleMix: the Player cross-fades it).
var stance: StanceData
var idle: AnimationNodeBlendTree
var phase := 0.0
## Moving points: {name, len, offset}.
var _points: Array[Dictionary] = []
## Per ring: {speed, dirs: [{angle, stride}] sorted by angle}.
var _rings: Array[Dictionary] = []


func build(tuning: PlayerTuning, mixer: AnimationMixer, sk: Skeleton3D) -> void:
	if stance == null:
		stance = StanceData.load_id("sword_shield")
	while node.get_blend_point_count() > 0:
		node.remove_blend_point(0)
	_points.clear()
	_rings.clear()
	var r := tuning.lock_run_speed * 1.05
	node.min_space = Vector2(-r, -r)
	node.max_space = Vector2(r, r)
	node.sync = false
	idle = IdleMix.make(stance, mixer)
	node.add_blend_point(idle, Vector2.ZERO, -1, &"idle")
	for ring in [[&"w", tuning.lock_walk_clips, tuning.lock_walk_speed],
			[&"j", tuning.lock_jog_clips, tuning.lock_run_speed]]:
		var dirs: Array[Dictionary] = []
		var k := 0
		for clip: StringName in ring[1]:
			if not mixer.has_animation(clip):
				push_warning("StrafeBlend: missing clip %s" % clip)
				continue
			var anim := mixer.get_animation(clip)
			var v := root_velocity(anim)
			if v.length() < 0.05:
				continue
			var name := StringName("%s%d" % [ring[0], k])
			k += 1
			var bt := AnimationNodeBlendTree.new()
			var a := AnimationNodeAnimation.new()
			a.animation = clip
			bt.add_node("anim", a)
			bt.add_node("seek", AnimationNodeTimeSeek.new())
			bt.connect_node("seek", 0, "anim")
			bt.connect_node("output", 0, "seek")
			node.add_blend_point(bt, v.normalized() * ring[2], -1, name)
			_points.append({"name": name, "len": anim.length, "offset": foot_down_phase(anim, sk)})
			dirs.append({"angle": v.angle(), "stride": foot_speed(anim, sk, v) * anim.length})
		dirs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.angle < b.angle)
		_rings.append({"speed": ring[2], "dirs": dirs})


## `local_vel`: ground velocity in the body's frame (x = left, y = forward).
func update(tree: AnimationTree, local_vel: Vector2, delta: float) -> void:
	phase = fposmod(phase + delta / cycle_time(local_vel), 1.0)
	tree.set(param + "/blend_position", local_vel)
	for p in _points:
		tree.set("%s/%s/seek/seek_request" % [param, p.name], fposmod(phase + p.offset, 1.0) * p.len)


## Step cycle time (s) for a local velocity.
func cycle_time(local_vel: Vector2) -> float:
	if _rings.is_empty():
		return 1.0
	var speed := local_vel.length()
	var ang := local_vel.angle() if speed > 0.01 else PI * 0.5  # standing: forward
	var speeds := PackedFloat32Array()
	var cycles := PackedFloat32Array()
	for ring in _rings:
		speeds.append(ring.speed)
		cycles.append(stride_at(ring.dirs, ang) / maxf(ring.speed, 0.01))
	return LocoBlend.interp_cycle(speeds, cycles, speed)


## Stride at angle `ang`, interpolated between the neighbouring directions
## (`dirs` sorted by angle, wrapping round).
static func stride_at(dirs: Array, ang: float) -> float:
	var n := dirs.size()
	if n == 0:
		return 1.0
	if n == 1:
		return dirs[0].stride
	for i in n:
		var a: Dictionary = dirs[i]
		var b: Dictionary = dirs[(i + 1) % n]
		var span := fposmod(b.angle - a.angle, TAU)
		var off := fposmod(ang - a.angle, TAU)
		if off <= span:
			return lerpf(a.stride, b.stride, off / maxf(span, 1e-4))
	return dirs[0].stride


## Mean horizontal root velocity of a clip in skeleton space, as (x, z).
static func root_velocity(anim: Animation) -> Vector2:
	var t := anim.find_track(CharacterModel.ROOT_MOTION_TRACK, Animation.TYPE_POSITION_3D)
	if t < 0 or anim.length <= 0.0:
		return Vector2.ZERO
	var d: Vector3 = anim.position_track_interpolate(t, anim.length) - anim.position_track_interpolate(t, 0.0)
	return Vector2(d.x, d.z) / anim.length


## Ground speed (m/s, along the root direction `root_v`) at which the clip's
## planted foot stays put: the speed minimising the foot slide (20th
## percentile of the slowest foot / ball point, root track stripped), from a
## coarse-then-fine search over 0.4–1.6 × the root speed.
static func foot_speed(anim: Animation, sk: Skeleton3D, root_v: Vector2, samples := 120) -> float:
	var bones: Array[int] = []
	for b in [&"foot_l", &"foot_r", &"ball_l", &"ball_r"]:
		if sk.find_bone(b) >= 0:
			bones.append(sk.find_bone(b))
	var rt := anim.find_track(CharacterModel.ROOT_MOTION_TRACK, Animation.TYPE_POSITION_3D)
	if bones.is_empty() or rt < 0 or root_v.length() < 0.01:
		return root_v.length()
	var tracks := LocoBlend.bone_tracks(anim, sk)
	var r0: Vector3 = anim.position_track_interpolate(rt, 0.0)
	var dt := anim.length / samples
	# Foot positions relative to the (stripped) root, per sample.
	var pos: Array = []
	for i in samples + 1:
		var t := anim.length * i / samples
		var r: Vector3 = anim.position_track_interpolate(rt, t) - r0
		var row: Array[Vector2] = []
		for b in bones:
			var p := LocoBlend.fk(anim, sk, tracks, b, t) - r
			row.append(Vector2(p.x, p.z))
		pos.append(row)
	var vel: Array = []
	for i in samples:
		var row: Array[Vector2] = []
		for k in bones.size():
			row.append((pos[i + 1][k] - pos[i][k]) / dt)
		vel.append(row)
	var dir := root_v.normalized()
	var best_k := 1.0
	var best := INF
	for pass_i in 2:
		var lo := 0.4 if pass_i == 0 else best_k - 0.04
		var step := 0.04 if pass_i == 0 else 0.01
		for j in (31 if pass_i == 0 else 9):
			var k := lo + step * j
			var v := dir * root_v.length() * k
			var slide := PackedFloat32Array()
			for row: Array[Vector2] in vel:
				var m := INF
				for fv in row:
					m = minf(m, (fv + v).length())
				slide.append(m)
			slide.sort()
			var s20 := slide[samples / 5]
			if s20 < best:
				best = s20
				best_k = k
	return root_v.length() * best_k


## Clip phase (0..1) where the left foot drops below the right (lands), from
## forward kinematics of foot heights. Works for any walking direction,
## unlike LocoBlend.foot_cross_phase (forward crossing). 0 if never.
static func foot_down_phase(anim: Animation, sk: Skeleton3D, samples := 64) -> float:
	var fl := sk.find_bone("foot_l")
	var fr := sk.find_bone("foot_r")
	if fl < 0 or fr < 0 or anim.length <= 0.0:
		return 0.0
	var tracks := LocoBlend.bone_tracks(anim, sk)
	var d := PackedFloat32Array()
	for i in samples:
		var t := anim.length * i / samples
		d.append(LocoBlend.fk(anim, sk, tracks, fl, t).y - LocoBlend.fk(anim, sk, tracks, fr, t).y)
	for i in samples:
		var a := d[i]
		var b := d[(i + 1) % samples]
		if a > 0.0 and b <= 0.0:
			return (i + a / (a - b)) / samples
	return 0.0
