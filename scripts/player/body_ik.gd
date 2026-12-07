## Foot IK and head look-at for a character (Phase 12), as a child "IK" of
## the player or the hollow (anything with `model`, `hitstop`,
## `ik_feet_goal()` and `ik_look_target()`).
##
## Modifiers it adds under the Skeleton3D, before the others (HandGrip, HitJolt,
## Ragdoll): PelvisOffset → LegIK (TwoBoneIK3D, both legs) → FootAlign →
## LookSpine → LookNeck → LookHead (LookAtModifier3D).
##
## Each physics tick, after the actor's (children tick after their parent, so
## the AnimationTree has just advanced and the bones hold the pure animated
## pose): rays under each animated foot, foot targets, knee poles and foot
## tilts, the pelvis drop, the look target. Then it advances the skeleton
## itself (modifier callback MANUAL), so the modifiers see hitstop (delta 0),
## slow-mo and pause like the animation does.
class_name BodyIK
extends Node

const TUNING := "res://data/tuning/ik_tuning.tres"
## Foot rays: the world and the "foot_ground" layer (the stairs' visible
## steps, which bodies don't collide with).
const GROUND_MASK := 1 | (1 << 6)
## Walk-only colliders the feet ignore (the hidden ramp over the steps).
const SKIP_GROUP := &"foot_ik_skip"
## Off the floor this long (s), the feet let go (not on a stair's edge).
const AIR_GRACE := 0.15
const LOOK_BONES := [[&"spine_03", &"spine_02"], [&"neck_01", &"spine_03"], [&"Head", &"neck_01"]]

var actor: CharacterBody3D
var model: CharacterModel
var sk: Skeleton3D
var tuning: IkTuning
var feet_enabled := true
var look_enabled := true
## Faded weights (0..1) of the feet and the head look.
var feet_weight := 0.0
var look_weight := 0.0
## The pelvis drop (m, ≤ 0), before the feet weight.
var pelvis := 0.0
## Per foot: bone, thigh, calf, markers, and the last tick's state (anim:
## animated ankle; height: above the body's feet; ground: ray hit height or
## NAN; level: smoothed ground height; delta: level - the body's feet;
## planted; error: final ankle height
## minus where it should be, measured once the skeleton has updated).
var feet: Array[Dictionary] = []
var pelvis_mod: PelvisOffset
var leg_ik: TwoBoneIK3D
var align: FootAlign
var looks: Array[LookAtModifier3D] = []
var look_point: Marker3D
## Head yaw off the look target (deg), measured at full look weight; -1 if not.
var look_error := -1.0
var _air := 0.0
var _out := 0.0
var _look_placed := false
var _skip: Array[RID] = []
var _head := -1


static func attach(a: CharacterBody3D, feet := true, look := true) -> BodyIK:
	var ik := BodyIK.new()
	ik.name = "IK"
	ik.actor = a
	ik.feet_enabled = feet
	ik.look_enabled = look
	a.add_child(ik)
	return ik


func _ready() -> void:
	tuning = load(TUNING)
	model = actor.get(&"model")
	sk = model.skeleton
	sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var at := 0
	pelvis_mod = PelvisOffset.new()
	pelvis_mod.name = "PelvisOffset"
	at = _insert(pelvis_mod, at)
	leg_ik = TwoBoneIK3D.new()
	leg_ik.name = "LegIK"
	leg_ik.influence = 0.0
	at = _insert(leg_ik, at)
	align = FootAlign.new()
	align.name = "FootAlign"
	at = _insert(align, at)
	for spec in LOOK_BONES:
		var m := LookAtModifier3D.new()
		m.name = "Look_%s" % spec[0]
		m.bone_name = spec[0]
		m.origin_from = LookAtModifier3D.ORIGIN_FROM_SPECIFIC_BONE
		m.origin_bone_name = spec[1]
		m.relative = true
		m.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
		m.primary_rotation_axis = Vector3.AXIS_Y
		m.use_angle_limitation = true
		m.symmetry_limitation = true
		m.transition_type = Tween.TRANS_SINE
		m.ease_type = Tween.EASE_IN_OUT
		m.influence = 0.0
		at = _insert(m, at)
		looks.append(m)
	look_point = Marker3D.new()
	look_point.name = "LookPoint"
	add_child(look_point)
	for m in looks:
		m.target_node = m.get_path_to(look_point)
	leg_ik.setting_count = 2
	for i in 2:
		var s: String = ["l", "r"][i]
		var target := Marker3D.new()
		target.name = "Foot_" + s
		add_child(target)
		var pole := Marker3D.new()
		pole.name = "Knee_" + s
		add_child(pole)
		leg_ik.set_root_bone_name(i, "thigh_" + s)
		leg_ik.set_middle_bone_name(i, "calf_" + s)
		leg_ik.set_end_bone_name(i, "foot_" + s)
		leg_ik.set_target_node(i, leg_ik.get_path_to(target))
		leg_ik.set_pole_node(i, leg_ik.get_path_to(pole))
		feet.append({"bone": sk.find_bone("foot_" + s), "thigh": sk.find_bone("thigh_" + s),
			"calf": sk.find_bone("calf_" + s), "ball": sk.find_bone("ball_" + s), "target": target, "pole": pole,
			"anim": Vector3.ZERO, "prev": Vector3.INF, "height": 0.0, "ground": NAN, "level": NAN, "delta": 0.0,
			"normal": Vector3.UP, "planted": false, "share": 0.0, "error": 0.0})
	_head = sk.find_bone(&"Head")
	_apply_tuning()
	tuning.changed.connect(_apply_tuning)
	sk.skeleton_updated.connect(_measure)
	_skip = [actor.get_rid()]
	for n in get_tree().get_nodes_in_group(SKIP_GROUP):
		if n is CollisionObject3D:
			_skip.append((n as CollisionObject3D).get_rid())


func _insert(m: SkeletonModifier3D, at: int) -> int:
	sk.add_child(m)
	sk.move_child(m, at)
	return at + 1


func _apply_tuning() -> void:
	var yaw := [tuning.spine_yaw, tuning.neck_yaw, tuning.head_yaw]
	var pitch := [tuning.spine_pitch, tuning.neck_pitch, tuning.head_pitch]
	for k in looks.size():
		var m := looks[k]
		m.primary_limit_angle = deg_to_rad(yaw[k])
		m.secondary_limit_angle = deg_to_rad(pitch[k])
		m.primary_damp_threshold = tuning.damp
		m.secondary_damp_threshold = tuning.damp
		m.duration = tuning.duration


func _physics_process(delta: float) -> void:
	var frozen: bool = actor.get(&"hitstop") > 0.0
	var dt := 0.0 if frozen else delta
	if dt > 0.0:
		_air = 0.0 if actor.is_on_floor() else _air + dt
		_feet(dt)
		_look(dt)
	sk.advance(dt)


# --- feet ---------------------------------------------------------------------------

func _feet(dt: float) -> void:
	var goal := 0.0
	if feet_enabled and _air < AIR_GRACE:
		goal = clampf(actor.call(&"ik_feet_goal"), 0.0, 1.0)
	feet_weight = move_toward(feet_weight, goal,
		dt / (tuning.feet_fade_in if goal > feet_weight else tuning.feet_fade_out))
	var xf := sk.global_transform
	var base := actor.global_position.y
	var space := actor.get_world_3d().direct_space_state
	var cos_max := cos(deg_to_rad(tuning.max_slope))
	var fwd := (sk.global_basis.z * Vector3(1, 0, 1)).normalized()
	var to_sk := sk.global_basis.orthonormalized().inverse()
	var lowest := 0.0
	for f in feet:
		var p: Vector3 = xf * sk.get_bone_global_pose(f.bone).origin
		var h := p.y - base
		var speed := 0.0 if f.prev == Vector3.INF else Vector2(p.x - f.prev.x, p.z - f.prev.z).length() / dt
		f.prev = p
		f.anim = p
		f.height = h
		# Ground under the animated foot, relative to the body's feet.
		var want := 0.0
		var normal := Vector3.UP
		f.ground = NAN
		# Under the ankle and under the ball of the foot: the higher wins, so
		# a sole across a step's edge stands on the tread, not in the riser.
		var ball: Vector3 = xf * sk.get_bone_global_pose(f.ball).origin
		for at: Vector3 in [p, ball]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, p.y + tuning.ray_up, at.z),
				Vector3(at.x, base - tuning.max_drop - 0.05, at.z), GROUND_MASK, _skip)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < cos_max:
				continue
			if is_nan(f.ground) or hit.position.y > f.ground:
				f.ground = hit.position.y
				normal = hit.normal
		if not is_nan(f.ground):
			want = clampf(f.ground - base, -tuning.max_drop, tuning.max_raise)
		if absf(want) < tuning.dead_zone:
			want = 0.0
		# Planted feet take all of it; swinging feet less the higher they are
		# (so a swing isn't pulled into a riser).
		f.planted = h < tuning.plant_height and speed < tuning.plant_speed
		var share := 1.0 if f.planted else 1.0 - smoothstep(tuning.swing_low, tuning.swing_high, h)
		f.share = share
		want *= share
		# Smoothed as an absolute height: a planted foot on a level tread
		# doesn't lag while the body climbs past it.
		var level := base + want
		f.level = level if is_nan(f.level) else lerpf(f.level, level, 1.0 - exp(-tuning.foot_rate * dt))
		f.delta = f.level - base
		lowest = minf(lowest, want)
		f.target.global_position = p + Vector3.UP * (f.delta * feet_weight)
		# Knee pole: out along the animated knee's bend (turns with the body
		# and the animation, never the camera).
		var hip: Vector3 = xf * sk.get_bone_global_pose(f.thigh).origin
		var knee: Vector3 = xf * sk.get_bone_global_pose(f.calf).origin
		var leg := p - hip
		var bend := knee - (hip + leg * (knee - hip).dot(leg) / maxf(leg.length_squared(), 1e-6))
		f.pole.global_position = knee + (bend + fwd * 0.03).normalized() * tuning.pole_distance
		# Ankle tilt toward the ground's normal, clamped, in skeleton space.
		# (lerp + normalize: Vector3.slerp errors on nearly parallel vectors, and
		# the normals are never more than max_slope apart.)
		var n_goal := Vector3.UP.lerp(normal, share).normalized()
		f.normal = (f.normal as Vector3).lerp(n_goal, 1.0 - exp(-tuning.tilt_rate * dt)).normalized()
		var tilt := Quaternion.IDENTITY
		var angle := Vector3.UP.angle_to(f.normal)
		if angle > 1e-3:
			var axis := Vector3.UP.cross(f.normal).normalized()
			tilt = Quaternion(axis, minf(angle, deg_to_rad(tuning.tilt_max)) * feet_weight)
		align.tilts[f.bone] = Quaternion(to_sk * Basis(tilt) * to_sk.inverse())
	var drop := maxf(lowest, -tuning.pelvis_max)
	pelvis = lerpf(pelvis, drop, 1.0 - exp(-(tuning.pelvis_down if drop < pelvis else tuning.pelvis_up) * dt))
	pelvis_mod.offset = pelvis * feet_weight
	# The solve itself fades in fast (it isn't exactly the animated pose even
	# with no offset), the offsets with the weight.
	leg_ik.influence = clampf(feet_weight * 3.0, 0.0, 1.0)
	align.influence = 1.0 if feet_weight > 0.0 else 0.0
	pelvis_mod.influence = 1.0


# --- head ---------------------------------------------------------------------------

func _look(dt: float) -> void:
	var t: Node3D = actor.call(&"ik_look_target") if look_enabled else null
	if t != null and not is_instance_valid(t):
		t = null
	if t != null:
		var point: Vector3 = t.call(&"lock_point") if t.has_method(&"lock_point") \
				else t.global_position + Vector3.UP * 1.5
		if not _look_placed:
			look_point.global_position = point
			_look_placed = true
		else:
			look_point.global_position = look_point.global_position.lerp(point,
				1.0 - exp(-tuning.target_rate * dt))
	# Out of reach (behind it) for a while: stop looking.
	_out = _out + dt if t != null and not within_reach() else 0.0
	var goal := 1.0 if t != null and _out < tuning.out_of_limits else 0.0
	look_weight = move_toward(look_weight, goal,
		dt / (tuning.look_fade_in if goal > look_weight else tuning.look_fade_out))
	if look_weight <= 0.0 and t == null:
		_look_placed = false
	var shares := [tuning.spine_share, tuning.neck_share, 1.0]
	for k in looks.size():
		looks[k].influence = look_weight * shares[k]


## The look point's yaw off the body's facing is within the three bones'
## combined reach (half of each span, the spine and neck by their shares).
func within_reach() -> bool:
	return absf(rad_to_deg(_yaw_off(look_point.global_position, sk.global_basis.z))) <= reach()


func reach() -> float:
	return (tuning.head_yaw + tuning.neck_yaw * tuning.neck_share + tuning.spine_yaw * tuning.spine_share) * 0.5


func _yaw_off(point: Vector3, forward: Vector3) -> float:
	var to := point - sk.global_position
	return angle_difference(atan2(forward.x, forward.z), atan2(to.x, to.z))


# --- measures (smoke, F1) -----------------------------------------------------------

## After the modifiers: how far each planted ankle is from its ground (height
## above the ground it should keep), and the head's yaw off the look point.
func _measure() -> void:
	if not sk.is_inside_tree():
		return
	var xf := sk.global_transform
	for f in feet:
		if is_nan(f.ground):
			f.error = 0.0
			continue
		var y: float = (xf * sk.get_bone_global_pose(f.bone).origin).y
		f.error = y - (f.ground + f.height)
	look_error = -1.0
	if look_weight >= 1.0 and _head >= 0:
		var fwd := sk.global_basis * sk.get_bone_global_pose(_head).basis.z
		look_error = absf(rad_to_deg(_yaw_off(look_point.global_position, fwd)))


func readout() -> String:
	var s := "IK feet %4.2f  pelvis %+5.2f" % [feet_weight, pelvis * feet_weight]
	for k in feet.size():
		var f: Dictionary = feet[k]
		s += "  %s %s%+5.2f err %+6.3f" % ["L" if k == 0 else "R", "planted " if f.planted else "        ",
			f.delta, f.error]
	s += "   look %4.2f%s" % [look_weight, "  yaw err %5.1f°" % look_error if look_error >= 0.0 else ""]
	return s
