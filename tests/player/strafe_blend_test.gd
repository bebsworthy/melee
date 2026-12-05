extends GdUnitTestSuite


func _dirs(list: Array) -> Array:
	var out := []
	for d in list:
		out.append({"angle": deg_to_rad(d[0]), "stride": d[1]})
	return out


func test_stride_interpolates_between_neighbours_and_wraps() -> void:
	var dirs := _dirs([[-90, 1.0], [0, 2.0], [90, 3.0], [180, 4.0]])
	assert_float(StrafeBlend.stride_at(dirs, deg_to_rad(0))).is_equal_approx(2.0, 1e-4)
	assert_float(StrafeBlend.stride_at(dirs, deg_to_rad(45))).is_equal_approx(2.5, 1e-4)
	# Between 180° and -90° (wrapping through ±180°).
	assert_float(StrafeBlend.stride_at(dirs, deg_to_rad(-135))).is_equal_approx(2.5, 1e-4)


func test_locked_speeds_and_target_facing() -> void:
	var t := PlayerTuning.new()
	var l := Locomotion.new(t, 0.0)
	var face := Vector2(0, 1)  # target straight ahead (+Z)
	var v := Vector3.ZERO
	for i in 120:
		v = l.step(Vector2(1, 0), false, false, 1.0 / 60.0, face)  # stick right
	assert_float(Vector2(v.x, v.z).length()).is_equal_approx(t.lock_run_speed, 0.01)
	assert_float(absf(l.yaw)).is_less(0.01)  # still facing the target, not the stick
	for i in 120:
		v = l.step(Vector2(0.5, 0), false, false, 1.0 / 60.0, face)  # half tilt: walk
	assert_float(Vector2(v.x, v.z).length()).is_equal_approx(t.lock_walk_speed, 0.01)


## Real clips: the fitted foot speed matches the root for the accurate walk,
## and corrects the jog strafes whose root tracks disagree with their feet.
func test_foot_speed_on_real_clips() -> void:
	var model: CharacterModel = auto_free(load("res://scenes/player/character_model.tscn").instantiate())
	add_child(model)
	var ual1: AnimationLibrary = load("res://assets/animations/UAL1_RM.glb")
	var ual2: AnimationLibrary = load("res://assets/animations/UAL2_RM.glb")
	var sk := model.skeleton
	var walk := ual2.get_animation(&"Walk_Fwd")
	var vw := StrafeBlend.root_velocity(walk)
	assert_float(StrafeBlend.foot_speed(walk, sk, vw) / vw.length()).is_between(0.9, 1.1)
	var left := ual1.get_animation(&"Jog_Left")
	var vl := StrafeBlend.root_velocity(left)
	assert_float(StrafeBlend.foot_speed(left, sk, vl) / vl.length()).is_between(0.5, 0.75)
	var right := ual1.get_animation(&"Jog_Right")
	var vr := StrafeBlend.root_velocity(right)
	assert_float(StrafeBlend.foot_speed(right, sk, vr) / vr.length()).is_between(0.9, 1.15)
