extends GdUnitTestSuite


func test_launch_peaks_at_the_height_and_lands_at_the_air_time() -> void:
	var l := JumpMath.launch(0.8, 0.75)
	var v0 := l.x
	var g := l.y
	assert_float(v0 * v0 / (2.0 * g)).is_equal_approx(0.8, 1e-4)
	assert_float(2.0 * v0 / g).is_equal_approx(0.75, 1e-4)


func test_time_to_land() -> void:
	var l := JumpMath.launch(0.8, 0.75)
	# From the ground at takeoff: the whole air time.
	assert_float(JumpMath.time_to_land(0.0, l.x, l.y)).is_equal_approx(0.75, 1e-4)
	# At the apex: half of it.
	assert_float(JumpMath.time_to_land(0.8, 0.0, l.y)).is_equal_approx(0.375, 1e-4)
	# Falling 2 m from rest at 20 m/s²: sqrt(0.2).
	assert_float(JumpMath.time_to_land(2.0, 0.0, 20.0)).is_equal_approx(sqrt(0.2), 1e-4)
	assert_float(JumpMath.time_to_land(INF, 0.0, 20.0)).is_equal(INF)


func test_hang_rate() -> void:
	# Before the hang, the wind-up plays at 1 even with time to spare.
	assert_float(JumpMath.hang_rate(0.0, 0.15, 0.3, 1.0, 0.1, 1.5)).is_equal(1.0)
	# In the hang, the pose holds while the strike (0.15 s at 1) would land early...
	assert_float(JumpMath.hang_rate(0.15, 0.15, 0.3, 0.6, 0.1, 1.5)).is_equal(0.1)
	# ...and plays at 1 once it lands on time.
	assert_float(JumpMath.hang_rate(0.15, 0.15, 0.3, 0.15, 0.1, 1.5)).is_equal_approx(1.0, 1e-4)
	# Late: speeds up, capped at the max rate.
	assert_float(JumpMath.hang_rate(0.05, 0.15, 0.3, 0.2, 0.1, 1.5)).is_equal_approx(1.25, 1e-4)
	assert_float(JumpMath.hang_rate(0.2, 0.15, 0.3, 0.05, 0.1, 1.5)).is_equal(1.5)
	# Landed or past land_at, or no hang: plain speed.
	assert_float(JumpMath.hang_rate(0.2, 0.15, 0.3, 0.6, 0.1, 1.5, true)).is_equal(1.0)
	assert_float(JumpMath.hang_rate(0.35, 0.15, 0.3, 0.6, 0.1, 1.5)).is_equal(1.0)
	assert_float(JumpMath.hang_rate(0.1, 0.0, 0.3, 0.6, 0.1, 1.5)).is_equal(1.0)
