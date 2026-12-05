extends GdUnitTestSuite


func test_radial_gap_on_surface_is_zero() -> void:
	# On the guard end the half-extents are HANDLE_HALF_GUARD.
	var z := GripFit.HANDLE_Z.x
	assert_float(GripFit.radial_gap(Vector3(GripFit.HANDLE_HALF_GUARD.x, 0, z))).is_equal_approx(0.0, 1e-6)
	assert_float(GripFit.radial_gap(Vector3(0, GripFit.HANDLE_HALF_GUARD.y, z))).is_equal_approx(0.0, 1e-6)


func test_radial_gap_sign() -> void:
	assert_float(GripFit.radial_gap(Vector3(0.005, 0, 0))).is_less(0.0)
	assert_float(GripFit.radial_gap(Vector3(0.03, 0, 0))).is_greater(0.0)
	assert_float(GripFit.radial_gap(Vector3.ZERO)).is_less(0.0)


func test_handle_tapers_toward_pommel() -> void:
	var p := Vector3(0.015, 0, 0)
	var at_guard := GripFit.radial_gap(Vector3(p.x, p.y, GripFit.HANDLE_Z.x))
	var at_pommel := GripFit.radial_gap(Vector3(p.x, p.y, GripFit.HANDLE_Z.y))
	assert_float(at_guard).is_less(0.0)
	assert_float(at_pommel).is_greater(0.0)


func test_wrap_angle_half_and_full_turns() -> void:
	var half := PackedVector3Array([Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(-1, 0.001, 0)])
	assert_float(GripFit.wrap_angle(half, Transform3D.IDENTITY)).is_equal_approx(PI, 0.01)
	var three_q := PackedVector3Array([Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(-1, 0, 0.5), Vector3(0, -1, 0)])
	assert_float(GripFit.wrap_angle(three_q, Transform3D.IDENTITY)).is_equal_approx(1.5 * PI, 0.01)
