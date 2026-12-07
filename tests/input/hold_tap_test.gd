extends GdUnitTestSuite

const DT := 1.0 / 60.0


func _press(h: HoldTap, seconds: float) -> void:
	var t := 0.0
	while t < seconds - 1e-6:
		h.update(true, DT)
		t += DT


func test_short_press_is_a_tap_on_release() -> void:
	var h := HoldTap.new()
	_press(h, 0.1)
	assert_bool(h.holding).is_false()
	assert_bool(h.update(false, DT)).is_true()


func test_long_press_holds_and_release_is_not_a_tap() -> void:
	var h := HoldTap.new()
	_press(h, 0.3)
	assert_bool(h.holding).is_true()
	assert_bool(h.update(false, DT)).is_false()
	assert_bool(h.holding).is_false()


func test_idle_never_taps() -> void:
	var h := HoldTap.new()
	for i in 10:
		assert_bool(h.update(false, DT)).is_false()


func test_cancel_forgets_the_press_until_released() -> void:
	var b := HoldTap.new()
	b.update(true, 0.05)
	b.cancel()  # death while held: the release must not complete a tap
	assert_bool(b.update(false, 0.016)).is_false()
	assert_bool(b.update(true, 0.016)).is_false()
	assert_bool(b.update(false, 0.016)).is_true()  # a new press taps again


func test_cancel_ignores_a_button_held_through() -> void:
	var b := HoldTap.new()
	b.hold_time = 0.2
	b.update(true, 0.05)
	b.cancel()
	for i in 30:
		assert_bool(b.update(true, 0.016)).is_false()
	assert_bool(b.holding).is_false()
	assert_bool(b.update(false, 0.016)).is_false()
