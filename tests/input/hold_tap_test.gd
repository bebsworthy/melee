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
