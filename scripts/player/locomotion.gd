## Free movement (no lock-on): speed tiers (walk / run / sprint) and a facing
## that turns toward the stick with exponential smoothing.
## Velocity is a ground-plane vector steered straight at the stick direction:
## speeding up along the heading uses the accel rate; slowing down or changing
## heading uses the (faster) decel rate. So a reversal brakes through zero and
## re-accelerates on the spot instead of arcing wide at full speed (the "floaty"
## feel), and the body turns to face the stick independently.
## Pure logic (unit-tested); Player feeds camera-relative input.
class_name Locomotion
extends RefCounted

var tuning: PlayerTuning
## Ground velocity (x, z) and its length (m/s).
var velocity := Vector2.ZERO
var speed := 0.0
## Facing (rad, 0 = +Z, model forward).
var yaw := 0.0
## Speed tier requested by the last step.
var target_speed := 0.0


func _init(p_tuning: PlayerTuning, p_yaw := 0.0) -> void:
	tuning = p_tuning
	yaw = p_yaw


## Speed tier for a stick magnitude (0..1).
func tier_speed(mag: float, walk: bool, sprint: bool) -> float:
	if mag <= 0.0:
		return 0.0
	if sprint:
		return tuning.sprint_speed
	if walk or mag < tuning.walk_threshold:
		return tuning.walk_speed
	return tuning.run_speed


## One step. `dir` is the world-space input on the ground plane (x, z),
## scaled by stick magnitude. Returns the horizontal velocity.
func step(dir: Vector2, walk: bool, sprint: bool, delta: float) -> Vector3:
	var mag := minf(dir.length(), 1.0)
	target_speed = tier_speed(mag, walk, sprint)
	var want := Vector2.ZERO
	if mag > 0.0:
		want = dir.normalized() * target_speed
		var k := 1.0 - exp(-delta / maxf(tuning.turn_time, 0.001))
		yaw = wrapf(yaw + angle_difference(yaw, atan2(dir.x, dir.y)) * k, -PI, PI)
	var speeding_up := want.length() > speed + 1e-4 and want.dot(velocity) >= 0.0
	var ramp := tuning.accel_time if speeding_up else tuning.decel_time
	velocity = velocity.move_toward(want, tuning.run_speed / maxf(ramp, 0.001) * delta)
	speed = velocity.length()
	return Vector3(velocity.x, 0.0, velocity.y)


## Drops all ground speed (teleports, hard stops).
func halt() -> void:
	velocity = Vector2.ZERO
	speed = 0.0


func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))
