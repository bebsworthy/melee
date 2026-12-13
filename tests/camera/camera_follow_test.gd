extends GdUnitTestSuite

const SPEED := 1.0
const DEAD := 0.1
const BACK := 2.6


func _rate(off: float, pace := 1.0) -> float:
	return CameraFollow.rate(off, pace, SPEED, DEAD, BACK)


func test_offset_is_the_turn_to_look_along_the_travel() -> void:
	# yaw PI looks along +Z; -X is to its right, a negative (clockwise) turn.
	assert_float(CameraFollow.offset(PI, Vector2(0, 1))).is_equal_approx(0.0, 1e-4)
	assert_float(CameraFollow.offset(PI, Vector2(-1, 0))).is_equal_approx(-PI / 2, 1e-4)
	assert_float(CameraFollow.offset(PI, Vector2(1, 0))).is_equal_approx(PI / 2, 1e-4)


func test_turns_toward_the_travel_fastest_sideways() -> void:
	assert_float(_rate(PI / 2)).is_equal_approx(SPEED, 1e-4)
	assert_float(_rate(-PI / 2)).is_equal_approx(-SPEED, 1e-4)
	assert_float(_rate(PI / 4)).is_between(0.6, 0.8)
	assert_float(_rate(2.0)).is_between(0.01, 0.99)


func test_still_ahead_and_toward_the_camera() -> void:
	assert_float(_rate(0.05)).is_equal(0.0)
	assert_float(_rate(PI)).is_equal(0.0)
	assert_float(_rate(-2.7)).is_equal(0.0)


func test_scales_with_the_pace() -> void:
	assert_float(_rate(PI / 2, 0.4)).is_equal_approx(0.4, 1e-4)
	assert_float(_rate(PI / 2, 0.0)).is_equal(0.0)
