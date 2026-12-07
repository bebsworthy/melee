extends GdUnitTestSuite


func _guard() -> PerfectGuard:
	var g := PerfectGuard.new()
	g.base_window = 0.2
	g.floor_window = 0.067
	g.spam_step = 0.045
	g.spam_reset = 0.5
	return g


func test_window_from_press() -> void:
	var g := _guard()
	assert_bool(g.is_active(1.0)).is_false()
	g.press(1.0)
	assert_bool(g.is_active(1.0)).is_true()
	assert_bool(g.is_active(1.19)).is_true()
	assert_bool(g.is_active(1.21)).is_false()


func test_spam_shrinks_window_to_floor() -> void:
	var g := _guard()
	g.press(0.0)
	assert_float(g.window).is_equal_approx(0.2, 1e-5)
	g.press(0.3)
	assert_float(g.window).is_equal_approx(0.155, 1e-5)
	g.press(0.6)
	g.press(0.9)
	g.press(1.2)
	assert_float(g.window).is_equal_approx(0.067, 1e-5)


func test_spam_resets_after_a_pause() -> void:
	var g := _guard()
	g.press(0.0)
	g.press(0.2)
	g.press(0.4)
	g.press(1.0)  # 0.6 s since the last press
	assert_float(g.window).is_equal_approx(0.2, 1e-5)


func test_close_ends_the_window() -> void:
	var g := _guard()
	g.press(0.0)
	g.close()
	assert_bool(g.is_active(0.05)).is_false()


func test_parry_scale_tightens_the_window() -> void:
	# Phase 15: a shield's parry window is the deflect's × 0.75, spam floor
	# included.
	var g := _guard()
	g.press(0.0, 0.75)
	assert_float(g.window).is_equal_approx(0.15, 1e-5)
	assert_bool(g.is_active(0.14)).is_true()
	assert_bool(g.is_active(0.16)).is_false()
	for i in 6:
		g.press(0.1 * (i + 1), 0.75)
	assert_float(g.window).is_equal_approx(0.067 * 0.75, 1e-5)
