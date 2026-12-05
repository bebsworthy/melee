extends GdUnitTestSuite

# Camera at the origin looking down -Z; +X is screen right.
const EYE := Vector3(0, 1.6, 4)
const VIEW := Vector3(0, 0, -1)
const ORIGIN := Vector3.ZERO


func _pts(list: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in list:
		out.append(p)
	return out


func test_screen_angle_sign() -> void:
	assert_float(TargetLock.screen_angle(EYE, VIEW, Vector3(3, 0, 0))).is_greater(0.0)
	assert_float(TargetLock.screen_angle(EYE, VIEW, Vector3(-3, 0, 0))).is_less(0.0)
	assert_float(TargetLock.screen_angle(EYE, VIEW, Vector3(0, 5, -3))).is_equal_approx(0.0, 1e-5)


func test_pick_prefers_centre_of_view() -> void:
	var c := _pts([Vector3(-2, 0, -2), Vector3(0.3, 0, -6), Vector3(4, 0, -1)])
	assert_int(TargetLock.pick(ORIGIN, EYE, VIEW, c, 15.0, 75.0)).is_equal(1)


func test_pick_respects_range_and_angle() -> void:
	var c := _pts([Vector3(0, 0, -20), Vector3(0, 0, 10)])  # too far; behind the camera
	assert_int(TargetLock.pick(ORIGIN, EYE, VIEW, c, 15.0, 75.0)).is_equal(-1)


func test_pick_distance_breaks_near_ties() -> void:
	var c := _pts([Vector3(0.2, 0, -12), Vector3(-0.2, 0, -3)])
	assert_int(TargetLock.pick(ORIGIN, EYE, VIEW, c, 15.0, 75.0)).is_equal(1)


func test_switch_goes_to_nearest_on_the_side_without_wrapping() -> void:
	var c := _pts([Vector3(-4, 0, -4), Vector3(0, 0, -4), Vector3(2, 0, -4), Vector3(5, 0, -4)])
	assert_int(TargetLock.switch_to(ORIGIN, EYE, VIEW, 1, c, 1, 15.0)).is_equal(2)
	assert_int(TargetLock.switch_to(ORIGIN, EYE, VIEW, 1, c, -1, 15.0)).is_equal(0)
	assert_int(TargetLock.switch_to(ORIGIN, EYE, VIEW, 3, c, 1, 15.0)).is_equal(-1)
	assert_int(TargetLock.switch_to(ORIGIN, EYE, VIEW, 0, c, -1, 15.0)).is_equal(-1)


func test_switch_skips_out_of_range() -> void:
	var c := _pts([Vector3(0, 0, -4), Vector3(1, 0, -30), Vector3(3, 0, -4)])
	assert_int(TargetLock.switch_to(ORIGIN, EYE, VIEW, 0, c, 1, 15.0)).is_equal(2)
