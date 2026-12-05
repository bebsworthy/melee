extends GdUnitTestSuite

const INNER := 0.15
const OUTER := 0.95


func test_inside_dead_zone_is_zero() -> void:
	assert_vector(Stick.radial(Vector2(0.1, 0.05), INNER, OUTER)).is_equal(Vector2.ZERO)
	assert_vector(Stick.radial(Vector2.ZERO, INNER, OUTER)).is_equal(Vector2.ZERO)


func test_beyond_outer_is_full_magnitude() -> void:
	assert_float(Stick.radial(Vector2(0.0, -0.97), INNER, OUTER).length()).is_equal_approx(1.0, 0.0001)
	# Keyboard diagonals arrive as (1, 1): clamp to unit length.
	assert_float(Stick.radial(Vector2(1, 1), INNER, OUTER).length()).is_equal_approx(1.0, 0.0001)


func test_no_jump_at_dead_zone_edge() -> void:
	var just_outside := Stick.radial(Vector2(INNER + 0.001, 0.0), INNER, OUTER)
	assert_float(just_outside.length()).is_less(0.01)


func test_direction_is_preserved() -> void:
	var raw := Vector2(0.3, -0.4)
	var out := Stick.radial(raw, INNER, OUTER)
	assert_float(out.normalized().dot(raw.normalized())).is_equal_approx(1.0, 0.0001)


func test_midpoint_is_linear_with_exponent_one() -> void:
	var mid := (INNER + OUTER) / 2.0
	assert_float(Stick.radial(Vector2(mid, 0), INNER, OUTER).length()).is_equal_approx(0.5, 0.0001)


func test_exponent_gives_finer_control_near_centre() -> void:
	var mid := (INNER + OUTER) / 2.0
	var curved := Stick.radial(Vector2(mid, 0), INNER, OUTER, 1.8).length()
	assert_float(curved).is_equal_approx(pow(0.5, 1.8), 0.0001)
	assert_float(curved).is_less(0.5)
