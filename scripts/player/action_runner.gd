## Runs one ActionData: its clock, window queries and root motion.
##
## Root motion is read straight from the clips' root tracks (travel at the new
## action time minus the old one), not from the AnimationTree, so blends with
## locomotion or a previous action can't leak into it. It is returned in
## skeleton space; the Player turns it into world velocity.
## An action is one or two segments: `clip` from `clip_start` to its end, then
## `clip_rec` (if any) from 0 to its end, both at the action's `speed`.
class_name ActionRunner
extends RefCounted

const ROOT_TRACK := ^"Armature/Skeleton3D:root"

var action: ActionData
## Action time (s since start).
var t := 0.0
## True on the step the recovery segment starts (the Player plays its clip).
var rec_started := false
## Clip segments: [{anim, track, from, to, dur}] with clip times from → to and
## action-time length dur.
var _segs: Array[Dictionary] = []
var _scale := 1.0
var _travel := Vector3.ZERO


func start(p_action: ActionData, anim: Animation, rec: Animation = null) -> void:
	action = p_action
	t = 0.0
	rec_started = false
	_segs.clear()
	var spd := maxf(action.speed, 0.001)
	if anim != null:
		_add_seg(anim, action.clip_start, anim.length, spd)
	if rec != null:
		_add_seg(rec, 0.0, rec.length, spd)
	_scale = action.root_motion_scale
	if action.distance > 0.0:
		var travel := travel_at(action.duration).length()
		if travel > 0.01:
			_scale = action.distance / travel
	_travel = travel_at(0.0)


## Replaces the running action's data (a charged attack) without touching
## its clock or clips: `a` must use the same clip, start and speed.
func swap(a: ActionData) -> void:
	action = a


func is_running() -> bool:
	return action != null


func stop() -> void:
	action = null
	_segs.clear()


## Advances the clock; returns this step's scaled root motion (skeleton space,
## horizontal only). Zero for BRAKE actions or clips without a root track.
func step(delta: float) -> Vector3:
	var rec_at := rec_start_time()
	rec_started = rec_at >= 0.0 and t < rec_at and t + delta >= rec_at
	t += delta
	var travel := travel_at(t)
	var d := travel - _travel
	_travel = travel
	if action.motion != ActionData.Motion.ROOT_MOTION:
		return Vector3.ZERO
	return d * _scale


func is_open(w: ActionData.Win) -> bool:
	return action != null and action.is_open(w, t)


func finished() -> bool:
	return action != null and t >= action.duration


## Action time the recovery clip starts at, or -1 without one.
func rec_start_time() -> float:
	return _segs[0].dur if _segs.size() > 1 else -1.0


## Clip time of the first segment for an action time, clamped to the clip.
func clip_time_at(action_t: float) -> float:
	if _segs.is_empty():
		return action.clip_start + action_t * action.speed
	var s: Dictionary = _segs[0]
	return clampf(s.from + action_t * action.speed, s.from, s.to)


## Unscaled horizontal root travel (skeleton space) from the action start to
## action time `action_t`, across segments.
func travel_at(action_t: float) -> Vector3:
	var total := Vector3.ZERO
	var left := action_t
	for s in _segs:
		var dt := clampf(left, 0.0, s.dur)
		if s.track >= 0:
			var anim: Animation = s.anim
			var ct: float = s.from + dt * action.speed
			total += _horizontal(anim.position_track_interpolate(s.track, ct)
					- anim.position_track_interpolate(s.track, s.from))
		left -= s.dur
		if left <= 0.0:
			break
	return total


## Root-motion scale in use (distance-fitted or the action's fixed scale).
func motion_scale() -> float:
	return _scale


func _add_seg(anim: Animation, from: float, to: float, spd: float) -> void:
	from = clampf(from, 0.0, to)
	_segs.append({"anim": anim, "track": anim.find_track(ROOT_TRACK, Animation.TYPE_POSITION_3D),
		"from": from, "to": to, "dur": (to - from) / spd})


static func _horizontal(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
