extends GdUnitTestSuite


func test_to_wall_from_the_middle_is_the_short_axis() -> void:
	assert_float(Colosseum.to_wall(Vector3.ZERO)).is_equal_approx(13.0, 0.01)


func test_to_wall_along_the_axes() -> void:
	assert_float(Colosseum.to_wall(Vector3(10, 0, 0))).is_equal_approx(8.0, 0.01)
	assert_float(Colosseum.to_wall(Vector3(0, 2, -10))).is_equal_approx(3.0, 0.01)


func test_to_wall_is_zero_on_the_wall_and_negative_past_it() -> void:
	var on := Vector3(cos(0.7) * Colosseum.HALF.x, 0, sin(0.7) * Colosseum.HALF.y)
	assert_float(Colosseum.to_wall(on)).is_equal_approx(0.0, 0.01)
	assert_float(Colosseum.to_wall(on * 1.1)).is_less(0.0)
