## Lock-on target choice (pure, unit-tested). Positions are world space;
## angles are horizontal, as seen along the camera's view direction.
##
## Acquire: the candidate closest to the centre of the view, within
## `max_range` of the player and `max_angle` of the view direction; distance
## breaks near-ties (each full range counts as `range_weight` rad).
## Switch: the nearest candidate to the right (side +1) or left (-1) of the
## current target on screen; no wrap-around.
class_name TargetLock
extends RefCounted


## Index of the target to acquire in `candidates`, or -1.
static func pick(origin: Vector3, eye: Vector3, view_dir: Vector3, candidates: Array[Vector3],
		max_range: float, max_angle_deg: float, range_weight := 0.5) -> int:
	var best := -1
	var best_score := INF
	for i in candidates.size():
		var c := candidates[i]
		var dist := _flat(c - origin).length()
		if dist > max_range:
			continue
		var ang := absf(screen_angle(eye, view_dir, c))
		if ang > deg_to_rad(max_angle_deg):
			continue
		var score := ang + range_weight * dist / maxf(max_range, 0.001)
		if score < best_score:
			best_score = score
			best = i
	return best


## Index of the next target to the `side` (+1 right, -1 left) of `current`, or -1.
static func switch_to(origin: Vector3, eye: Vector3, view_dir: Vector3, current: int,
		candidates: Array[Vector3], side: int, max_range: float) -> int:
	if current < 0 or current >= candidates.size() or side == 0:
		return -1
	var cur := screen_angle(eye, view_dir, candidates[current])
	var best := -1
	var best_gap := INF
	for i in candidates.size():
		if i == current or _flat(candidates[i] - origin).length() > max_range:
			continue
		var gap := (screen_angle(eye, view_dir, candidates[i]) - cur) * signf(side)
		if gap > 0.0 and gap < best_gap:
			best_gap = gap
			best = i
	return best


## Horizontal angle (rad) of `point` from the view direction: + right, - left.
static func screen_angle(eye: Vector3, view_dir: Vector3, point: Vector3) -> float:
	var f := _flat(view_dir).normalized()
	var right := f.cross(Vector3.UP)
	var to := _flat(point - eye)
	return atan2(to.dot(right), to.dot(f))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
