## Runs one ActionData: its clock, window queries and root motion.
##
## Root motion is read straight from the clip's root track (position at the
## new clip time minus the old one), not from the AnimationTree, so blends with
## locomotion or a previous action can't leak into it. It is returned in
## skeleton space; the Player turns it into world velocity.
class_name ActionRunner
extends RefCounted

const ROOT_TRACK := ^"Armature/Skeleton3D:root"

var action: ActionData
## Action time (s since start).
var t := 0.0
var _anim: Animation
var _track := -1
var _scale := 1.0
var _clip_t := 0.0


func start(p_action: ActionData, anim: Animation) -> void:
	action = p_action
	t = 0.0
	_anim = anim
	_track = anim.find_track(ROOT_TRACK, Animation.TYPE_POSITION_3D) if anim != null else -1
	_clip_t = clip_time_at(0.0)
	_scale = action.root_motion_scale
	if action.distance > 0.0 and _track >= 0:
		var travel := _horizontal(_root_at(clip_time_at(action.duration)) - _root_at(_clip_t)).length()
		if travel > 0.01:
			_scale = action.distance / travel


func is_running() -> bool:
	return action != null


func stop() -> void:
	action = null
	_anim = null


## Advances the clock; returns this step's scaled root motion (skeleton space,
## horizontal only). Zero for BRAKE actions or clips without a root track.
func step(delta: float) -> Vector3:
	t += delta
	var ct := clip_time_at(t)
	var d := Vector3.ZERO
	if _track >= 0 and action.motion == ActionData.Motion.ROOT_MOTION:
		d = _horizontal(_root_at(ct) - _root_at(_clip_t)) * _scale
	_clip_t = ct
	return d


func is_open(w: ActionData.Win) -> bool:
	return action != null and action.is_open(w, t)


func finished() -> bool:
	return action != null and t >= action.duration


## Clip time for an action time, clamped to the clip.
func clip_time_at(action_t: float) -> float:
	var ct := action.clip_start + action_t * action.speed
	return clampf(ct, 0.0, _anim.length) if _anim != null else ct


## Root-motion scale in use (distance-fitted or the action's fixed scale).
func motion_scale() -> float:
	return _scale


func _root_at(ct: float) -> Vector3:
	return _anim.position_track_interpolate(_track, ct)


static func _horizontal(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
