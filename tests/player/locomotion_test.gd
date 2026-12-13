extends GdUnitTestSuite

const DT := 1.0 / 60.0


func _run(l: Locomotion, dir: Vector2, seconds: float, walk := false, sprint := false) -> Vector3:
	var v := Vector3.ZERO
	var t := 0.0
	while t < seconds - 1e-6:
		v = l.step(dir, walk, sprint, DT)
		t += DT
	return v


func test_speed_tiers() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	assert_float(l.tier_speed(0.0, false, false)).is_equal(0.0)
	assert_float(l.tier_speed(0.3, false, false)).is_equal(t.walk_speed)
	assert_float(l.tier_speed(t.walk_threshold - 0.01, false, false)).is_equal(t.walk_speed)
	assert_float(l.tier_speed(t.walk_threshold, false, false)).is_equal(t.run_speed)
	assert_float(l.tier_speed(1.0, false, false)).is_equal(t.run_speed)
	assert_float(l.tier_speed(1.0, true, false)).is_equal(t.walk_speed)
	assert_float(l.tier_speed(1.0, false, true)).is_equal(t.sprint_speed)


func test_reaches_run_speed_within_accel_time() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	_run(l, Vector2(0, 1), t.accel_time + DT)
	assert_float(l.speed).is_equal_approx(t.run_speed, 1e-3)


func test_stops_within_stop_time() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	_run(l, Vector2(0, 1), 1.0)
	_run(l, Vector2.ZERO, t.stop_time - 0.05)
	assert_float(l.speed).is_greater(0.0)  # stops have some weight
	_run(l, Vector2.ZERO, 0.05 + DT)
	assert_float(l.speed).is_equal(0.0)


func test_turns_toward_input_and_moves_along_facing() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)  # facing +Z
	var v := _run(l, Vector2(1, 0), 1.0)  # stick toward +X
	assert_float(l.yaw).is_equal_approx(PI / 2.0, 0.01)
	assert_float(v.normalized().dot(Vector3.RIGHT)).is_greater(0.999)


func test_facing_holds_when_stick_released() -> void:
	var l := Locomotion.new(PlayerTuning.new(), 1.0)
	_run(l, Vector2.ZERO, 0.5)
	assert_float(l.yaw).is_equal(1.0)


func test_reversal_brakes_in_place_instead_of_arcing() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	_run(l, Vector2(0, 1), 1.0)  # running toward +Z
	var lateral := 0.0
	var time := 0.0
	while l.velocity.y > -t.run_speed + 1e-3 and time < 1.0:
		var v := l.step(Vector2(0, -1), false, false, DT)
		lateral = maxf(lateral, absf(v.x))
		time += DT
	assert_float(lateral).is_less(1e-4)  # straight line, no sideways arc
	assert_float(time).is_less_equal(t.decel_time * 2.0 + t.accel_time + DT)
	assert_float(absf(angle_difference(l.yaw, PI))).is_less(0.1)  # facing turned around too


func test_sprint_to_run_slows_at_stop_rate() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	_run(l, Vector2(0, 1), 1.0, false, true)
	assert_float(l.speed).is_equal_approx(t.sprint_speed, 1e-3)
	var need := (t.sprint_speed - t.run_speed) / (t.run_speed / t.stop_time)
	_run(l, Vector2(0, 1), need + DT)
	assert_float(l.speed).is_equal_approx(t.run_speed, 1e-3)


func test_walk_run_hysteresis() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	var dir := Vector2(0, 1)
	l.step(dir * (t.walk_threshold - 0.01), false, false, DT)
	assert_float(l.target_speed).is_equal(t.walk_speed)
	l.step(dir * t.walk_threshold, false, false, DT)
	assert_float(l.target_speed).is_equal(t.run_speed)
	# Dropping just under the threshold keeps jogging; past the band walks.
	l.step(dir * (t.walk_threshold - t.walk_hysteresis * 0.5), false, false, DT)
	assert_float(l.target_speed).is_equal(t.run_speed)
	l.step(dir * (t.walk_threshold - t.walk_hysteresis - 0.01), false, false, DT)
	assert_float(l.target_speed).is_equal(t.walk_speed)


func test_brake_keeps_heading_and_stops_at_decel_rate() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t)
	_run(l, Vector2(1, 0), 1.0, false, true)  # sprinting toward +X
	var steps := int(ceil(t.sprint_speed / 10.0 / DT))
	var v := Vector3.ZERO
	for i in steps - 1:
		v = l.brake(10.0, DT)
		assert_float(v.normalized().dot(Vector3.RIGHT)).is_greater(0.999)
	l.brake(10.0, DT)
	assert_float(l.speed).is_less(1e-4)  # stopped after sprint_speed / decel (float rounding)


## An enemy's turn limit: at most turn_rate_max deg/s; 0 = none (the player).
func test_turn_rate_max() -> void:
	var t := PlayerTuning.new()
	t.turn_rate_max = 110.0
	var l := Locomotion.new(t)
	for i in 30:
		l.step(Vector2.ZERO, true, false, DT, Vector2(0, -1))
	assert_float(absf(rad_to_deg(l.yaw))).is_equal_approx(55.0, 0.5)
	for i in 90:
		l.step(Vector2.ZERO, true, false, DT, Vector2(0, -1))
	assert_float(absf(rad_to_deg(l.yaw))).is_equal_approx(180.0, 1.0)
	assert_float(PlayerTuning.new().turn_rate_max).is_equal(0.0)
	var free := Locomotion.new(PlayerTuning.new())
	for i in 30:
		free.step(Vector2.ZERO, true, false, DT, Vector2(0, -1))
	assert_float(absf(rad_to_deg(free.yaw))).is_greater(170.0)
