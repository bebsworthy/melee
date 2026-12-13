## Free movement (no lock-on): speed tiers (walk / run / sprint) and a facing
## that turns toward the stick with exponential smoothing.
## Velocity is a ground-plane vector steered straight at the stick direction:
## speeding up along the heading uses the accel rate, slowing along it (stick
## released, dropping a tier) the stop rate, and changing heading the (fastest)
## decel rate. So a reversal brakes through zero and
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
## In the run tier (for the walk/run hysteresis).
var jogging := false


func _init(p_tuning: PlayerTuning, p_yaw := 0.0) -> void:
	tuning = p_tuning
	yaw = p_yaw


## Speed tier for a stick magnitude (0..1). Pure: `jogging` widens the run
## tier down to walk_threshold - walk_hysteresis. `locked`: lock-on strafe
## speeds (lock_walk_speed / lock_run_speed).
func tier_speed(mag: float, walk: bool, sprint: bool, p_jogging := false, locked := false) -> float:
	if mag <= 0.0:
		return 0.0
	if sprint:
		return tuning.sprint_speed
	var threshold := tuning.walk_threshold - (tuning.walk_hysteresis if p_jogging else 0.0)
	if walk or mag < threshold:
		return tuning.lock_walk_speed if locked else tuning.walk_speed
	return tuning.lock_run_speed if locked else tuning.run_speed


## One step. `dir` is the world-space input on the ground plane (x, z),
## scaled by stick magnitude. `face`: if set (lock-on), the body turns toward
## it instead of the stick and moves at the lock-on speeds (strafing).
## Returns the horizontal velocity.
func step(dir: Vector2, walk: bool, sprint: bool, delta: float, face := Vector2.ZERO) -> Vector3:
	var mag := minf(dir.length(), 1.0)
	var locked := face != Vector2.ZERO
	target_speed = tier_speed(mag, walk, sprint, jogging, locked)
	jogging = target_speed >= (tuning.lock_run_speed if locked else tuning.run_speed)
	var want := Vector2.ZERO
	if mag > 0.0:
		want = dir.normalized() * target_speed
	if locked:
		turn_toward(face, delta)
	elif mag > 0.0:
		turn_toward(dir, delta)
	var ramp := tuning.decel_time  # changing heading: grip
	if want.length() > speed + 1e-4 and want.dot(velocity) >= 0.0:
		ramp = tuning.accel_time
	elif speed > 1e-4 and (want == Vector2.ZERO or want.normalized().dot(velocity / speed) > 0.9):
		ramp = tuning.stop_time  # slowing down along the heading: stop / tier drop
	velocity = velocity.move_toward(want, tuning.run_speed / maxf(ramp, 0.001) * delta)
	speed = velocity.length()
	return Vector3(velocity.x, 0.0, velocity.y)


## Slows along the current heading at `decel` m/s² (skids, stops), facing kept.
func brake(decel: float, delta: float) -> Vector3:
	target_speed = 0.0
	jogging = false
	velocity = velocity.move_toward(Vector2.ZERO, decel * delta)
	speed = velocity.length()
	return Vector3(velocity.x, 0.0, velocity.y)


## Turns the facing toward a world ground direction with the free-move
## smoothing, at most turn_rate_max deg/s (0 = no limit).
func turn_toward(dir: Vector2, delta: float) -> void:
	if dir == Vector2.ZERO:
		return
	var k := 1.0 - exp(-delta / maxf(tuning.turn_time, 0.001))
	var turn := angle_difference(yaw, atan2(dir.x, dir.y)) * k
	if tuning.turn_rate_max > 0.0:
		var most := deg_to_rad(tuning.turn_rate_max) * delta
		turn = clampf(turn, -most, most)
	yaw = wrapf(yaw + turn, -PI, PI)


## Snaps the facing to a world ground direction (roll start).
func face(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		yaw = atan2(dir.x, dir.y)


## Sets the ground velocity directly (root-motion actions), so locomotion picks
## up from it when the action ends.
func set_velocity(v: Vector3) -> void:
	velocity = Vector2(v.x, v.z)
	speed = velocity.length()
	target_speed = 0.0
	jogging = false


## Drops all ground speed (teleports, hard stops).
func halt() -> void:
	velocity = Vector2.ZERO
	speed = 0.0


func forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))
