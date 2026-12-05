extends GdUnitTestSuite

const DT := 1.0 / 60.0


## Root moves along +Z at 4 m/s for 1 s, then stands still until 2 s.
func _anim() -> Animation:
	var a := Animation.new()
	a.length = 2.0
	var tr := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tr, ActionRunner.ROOT_TRACK)
	a.position_track_insert_key(tr, 0.0, Vector3.ZERO)
	a.position_track_insert_key(tr, 1.0, Vector3(0, 0.5, 4))
	a.position_track_insert_key(tr, 2.0, Vector3(0, 0, 4))
	return a


func _action() -> ActionData:
	var d := ActionData.new()
	d.id = &"test"
	d.duration = 0.5
	d.iframes_end = 0.2
	d.cancel_roll_start = 0.3
	d.cancel_roll_end = 0.5
	return d


func _run(r: ActionRunner, seconds: float) -> Vector3:
	var total := Vector3.ZERO
	for i in roundi(seconds / DT):
		total += r.step(DT)
	return total


func test_windows_open_and_close() -> void:
	var r := ActionRunner.new()
	r.start(_action(), _anim())
	assert_bool(r.is_open(ActionData.Win.IFRAMES)).is_true()
	assert_bool(r.is_open(ActionData.Win.CANCEL_TO_ROLL)).is_false()
	assert_bool(r.is_open(ActionData.Win.CANCEL_TO_MOVE)).is_false()  # empty window
	_run(r, 0.25)
	assert_bool(r.is_open(ActionData.Win.IFRAMES)).is_false()
	assert_bool(r.is_open(ActionData.Win.CANCEL_TO_ROLL)).is_false()
	_run(r, 0.1)
	assert_bool(r.is_open(ActionData.Win.CANCEL_TO_ROLL)).is_true()
	assert_bool(r.finished()).is_false()
	_run(r, 0.16)
	assert_bool(r.finished()).is_true()


func test_root_motion_unscaled_is_horizontal() -> void:
	var r := ActionRunner.new()
	var d := _action()
	r.start(d, _anim())
	var moved := _run(r, 0.5)
	assert_float(moved.y).is_equal(0.0)
	assert_float(moved.z).is_equal_approx(2.0, 1e-3)


func test_distance_fits_root_motion() -> void:
	var r := ActionRunner.new()
	var d := _action()
	d.distance = 3.0
	r.start(d, _anim())
	assert_float(r.motion_scale()).is_equal_approx(1.5, 1e-4)
	assert_float(_run(r, 0.5).z).is_equal_approx(3.0, 1e-3)


func test_speed_and_clip_start_map_action_time_to_clip_time() -> void:
	var r := ActionRunner.new()
	var d := _action()
	d.speed = 2.0
	d.clip_start = 0.5
	d.distance = 1.0
	r.start(d, _anim())
	# Clip 0.5 → 1.5 s: only 0.5 s of travel (2 m) before the root stops.
	assert_float(r.motion_scale()).is_equal_approx(0.5, 1e-4)
	assert_float(r.clip_time_at(0.25)).is_equal_approx(1.0, 1e-4)
	assert_float(_run(r, 0.5).z).is_equal_approx(1.0, 1e-3)


func test_brake_motion_returns_no_root_motion() -> void:
	var r := ActionRunner.new()
	var d := _action()
	d.motion = ActionData.Motion.BRAKE
	r.start(d, _anim())
	assert_vector(_run(r, 0.5)).is_equal(Vector3.ZERO)
