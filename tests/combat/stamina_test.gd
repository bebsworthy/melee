extends GdUnitTestSuite


func _stamina() -> Stamina:
	var s := Stamina.new()
	s.configure(PlayerTuning.new())  # max 100, regen 45/s, delay 0.4 s, floor -60%
	return s


func test_spend_can_go_into_debt_down_to_floor() -> void:
	var s := _stamina()
	s.value = 10.0
	assert_bool(s.spend(30.0)).is_true()
	assert_float(s.value).is_equal_approx(-20.0, 1e-4)
	s.value = 5.0
	assert_bool(s.spend(500.0)).is_true()
	assert_float(s.value).is_equal_approx(-60.0, 1e-4)


func test_spend_refused_at_or_below_zero() -> void:
	var s := _stamina()
	s.value = 0.0
	assert_bool(s.spend(15.0)).is_false()
	assert_float(s.value).is_equal(0.0)


func test_drain_stops_at_zero() -> void:
	var s := _stamina()
	s.value = 1.0
	assert_bool(s.drain(10.0, 0.05)).is_true()
	assert_float(s.value).is_equal_approx(0.5, 1e-4)
	assert_bool(s.drain(10.0, 0.1)).is_false()
	assert_float(s.value).is_equal(0.0)


func test_regen_waits_for_delay_then_refills() -> void:
	var s := _stamina()
	s.spend(50.0)
	s.tick(0.3)
	assert_float(s.value).is_equal_approx(50.0, 1e-4)  # still in the 0.4 s delay
	s.tick(0.2)  # 0.1 s of delay left, 0.1 s of regen
	assert_float(s.value).is_equal_approx(54.5, 1e-3)
	for i in 100:
		s.tick(0.1)
	assert_float(s.value).is_equal(100.0)


func test_regen_scale() -> void:
	var s := _stamina()
	s.value = 0.0
	s.tick(1.0, 0.2)
	assert_float(s.value).is_equal_approx(9.0, 1e-3)


func test_absorb_holds_until_empty_then_breaks() -> void:
	var s := _stamina()
	assert_bool(s.absorb(40.0)).is_true()
	assert_float(s.value).is_equal_approx(60.0, 1e-4)
	assert_bool(s.absorb(60.0)).is_false()  # reaching 0 breaks the guard
	assert_float(s.value).is_equal(0.0)
	s.tick(0.3)
	assert_float(s.value).is_equal(0.0)  # regen delay restarted


func test_absorb_keeps_debt() -> void:
	var s := _stamina()
	s.value = -20.0
	assert_bool(s.absorb(10.0)).is_false()
	assert_float(s.value).is_equal_approx(-20.0, 1e-4)
