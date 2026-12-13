## The hollow's decisions that don't need a scene (unit tested): distance
## bands, act weights and the weighted pick, cooldowns, the no-triple-repeat
## rule, interrupts on the player's state, the sight cone and the leash.
class_name HollowRules
extends RefCounted

enum Band { CLOSE, MID, FAR, OUT }

const BAND_NAMES := ["close", "mid", "far", "out"]


static func band(dist: float, d: HollowAIData) -> Band:
	if dist < d.close_range:
		return Band.CLOSE
	if dist < d.mid_range:
		return Band.MID
	if dist < d.far_range:
		return Band.FAR
	return Band.OUT


## Weight of each act in `band`: its band weight × mods[id] (1 if absent),
## 0 while on cooldown or if the last two picks were this act.
static func weights(acts: Array[HollowAct], b: Band, cooldowns: Dictionary, history: Array,
		mods := {}) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := history.size()
	for a in acts:
		var w := a.weight(b) * float(mods.get(a.id, 1.0))
		if cooldowns.get(a.id, 0.0) > 0.0:
			w = 0.0
		if n >= 2 and history[n - 1] == a.id and history[n - 2] == a.id:
			w = 0.0
		out.append(w)
	return out


## Index picked by `roll` (0..1) over the weights, or -1 if they are all 0.
static func pick(w: PackedFloat32Array, roll: float) -> int:
	var total := 0.0
	for x in w:
		total += x
	if total <= 0.0:
		return -1
	var at := clampf(roll, 0.0, 0.999999) * total
	for i in w.size():
		at -= w[i]
		if at < 0.0:
			return i
	return w.size() - 1


## Counts cooldowns down; finished ones are removed.
static func tick_cooldowns(cd: Dictionary, delta: float) -> void:
	for k in cd.keys():
		cd[k] -= delta
		if cd[k] <= 0.0:
			cd.erase(k)


## What a player event makes the hollow do (`roll` 0..1), or &"" for nothing:
## heal → punish, whiff → counter, attack_start → guard.
static func interrupt(event: StringName, dist: float, d: HollowAIData, roll: float) -> StringName:
	match event:
		&"heal":
			if dist <= d.heal_punish_range and roll < d.heal_punish_chance:
				return &"punish"
		&"whiff":
			if dist <= d.whiff_range and roll < d.whiff_chance:
				return &"counter"
		&"attack_start":
			if dist <= d.guard_range and roll < d.guard_chance:
				return &"guard"
	return &""


## `target` within `range` m and `angle` deg (full cone) of the flat facing.
static func in_cone(from: Vector3, fwd: Vector3, target: Vector3, range_m: float, angle: float) -> bool:
	var to := Vector2(target.x - from.x, target.z - from.z)
	if to.length() > range_m:
		return false
	if to.length() < 0.01 or angle >= 360.0:
		return true
	var f := Vector2(fwd.x, fwd.z).normalized()
	return rad_to_deg(absf(f.angle_to(to))) <= angle * 0.5


## Fighting, does it give up and go home? Always beyond leash_always m from
## home; beyond leash_fight m unless the player is within reengage_range.
static func leash(home_dist: float, player_dist: float, d: HollowAIData) -> bool:
	return home_dist > d.leash_always or (home_dist > d.leash_fight and player_dist > d.reengage_range)


## Ground direction (x, z) along a nav path from `here`: toward the first
## waypoint after the path segment nearest `here` that is further than
## `reach` m, all on the ground plane (zero if none). Nav paths start where
## the last repath found the body, often under or behind it now, and float
## ~0.6 m over the floor: steering at the path's own next waypoint can chase
## a point at its feet, back and forth.
static func steer(here: Vector3, path: PackedVector3Array, reach: float) -> Vector2:
	var h := Vector3(here.x, 0.0, here.z)
	var seg := 0
	var near := INF
	for j in path.size() - 1:
		var a := Vector3(path[j].x, 0.0, path[j].z)
		var b := Vector3(path[j + 1].x, 0.0, path[j + 1].z)
		var dd := Geometry3D.get_closest_point_to_segment(h, a, b).distance_to(h)
		if dd < near - 0.01:
			near = dd
			seg = j
	for j in range(mini(seg + 1, path.size()), path.size()):
		var to := Vector2(path[j].x - h.x, path[j].z - h.z)
		if to.length() > reach:
			return to.normalized()
	return Vector2.ZERO


## Awareness fill per second from sight (0 outside both cones): the sharp
## cone fills in notice_near..notice_far s by distance, side vision
## peripheral_slow× slower. Line of sight is the caller's.
static func sight_rate(origin: Vector3, fwd: Vector3, target: Vector3, d: HollowAIData) -> float:
	var dist := Vector2(target.x - origin.x, target.z - origin.z).length()
	var t := lerpf(d.notice_near, d.notice_far, clampf(dist / maxf(d.sight_range, 0.01), 0.0, 1.0))
	if in_cone(origin, fwd, target, d.sight_range, d.sight_angle):
		return 1.0 / maxf(t, 0.01)
	if in_cone(origin, fwd, target, d.peripheral_range, d.peripheral_angle):
		return 1.0 / maxf(t * d.peripheral_slow, 0.01)
	return 0.0


## Awareness fill per second from the player's noise at `dist` m: &"walk",
## &"jog", &"sprint", &"action" or &"" (silent).
static func hear_rate(noise: StringName, dist: float, d: HollowAIData) -> float:
	var r := 0.0
	match noise:
		&"walk": r = d.hear_walk
		&"jog": r = d.hear_jog
		&"sprint": r = d.hear_sprint
		&"action": r = d.hear_action
	if r <= 0.0 or dist > r:
		return 0.0
	return d.hear_rate_walk if noise == &"walk" else d.hear_rate


## Parry the light landing at `now` (s)? `times`: when the string's earlier
## lights landed, oldest first. True when this is at least the
## d.parry_hits-th light, each of the last d.parry_hits landing within
## d.parry_gap s of the one before, and `roll` (0..1) < d.parry_chance.
## Guarding and facing are the caller's.
static func parry(times: Array, now: float, d: HollowAIData, roll: float) -> bool:
	return _quick(times, now, d.parry_hits, d.parry_gap) and roll < d.parry_chance


## Answer the hit just blocked at `now` (s) with the guard counter? `times`:
## when the earlier ones were blocked, oldest first. As `parry`, with
## d.counter_hits / counter_gap / counter_chance.
static func guard_counter(times: Array, now: float, d: HollowAIData, roll: float) -> bool:
	return _quick(times, now, d.counter_hits, d.counter_gap) and roll < d.counter_chance


## The player is behind it: `off` deg off its front, `dist` m away (the
## back-check's zone, d.flank_*). Never with flank_time 0.
static func flanked(off: float, dist: float, d: HollowAIData) -> bool:
	return d.flank_time > 0.0 and off >= d.flank_angle and dist <= d.flank_range


## `now` is at least the `n`-th hit, each of the last `n` within `gap` s of
## the one before (`times`: the earlier ones, oldest first). Never for n = 0.
static func _quick(times: Array, now: float, n: int, gap: float) -> bool:
	if n <= 0 or times.size() < n - 1:
		return false
	var prev := now
	for j in range(times.size() - 1, times.size() - n, -1):
		if prev - float(times[j]) > gap:
			return false
		prev = float(times[j])
	return true


## How many swings of a string to throw: 1 + the index `roll` picks from
## the length weights; `count` (all) when there are none.
static func string_length(lengths: PackedFloat32Array, count: int, roll: float) -> int:
	if lengths.is_empty():
		return count
	return clampi(pick(lengths, roll) + 1, 1, count)
