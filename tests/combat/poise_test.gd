extends GdUnitTestSuite


func test_shrugs_off_until_empty_then_reacts_and_refills() -> void:
	var p := Poise.new(20.0)
	assert_bool(p.hit(8.0)).is_true()
	assert_bool(p.hit(8.0)).is_true()
	assert_bool(p.hit(8.0)).is_false()  # 20 - 24 < 0
	assert_float(p.value).is_equal(20.0)


func test_no_poise_always_reacts() -> void:
	var p := Poise.new(0.0)
	assert_bool(p.hit(1.0)).is_false()


func test_hyperarmor_scales_poise_damage() -> void:
	var p := Poise.new(20.0, 2.0, 0.3)
	assert_bool(p.hit(50.0, true)).is_true()  # 15 of 20
	assert_float(p.value).is_equal_approx(5.0, 0.0001)


func test_refills_after_the_delay_unhit() -> void:
	var p := Poise.new(20.0, 2.0)
	p.hit(15.0)
	p.tick(1.9)
	assert_float(p.value).is_equal_approx(5.0, 0.0001)
	p.tick(0.2)
	assert_float(p.value).is_equal(20.0)


func test_a_hit_restarts_the_delay() -> void:
	var p := Poise.new(20.0, 2.0)
	p.hit(5.0)
	p.tick(1.5)
	p.hit(5.0)
	p.tick(1.5)
	assert_float(p.value).is_equal_approx(10.0, 0.0001)


func test_set_max_keeps_the_fraction() -> void:
	var p := Poise.new(20.0)
	p.hit(10.0)
	p.set_max(40.0)
	assert_float(p.value).is_equal_approx(20.0, 0.0001)
	var none := Poise.new(0.0)
	none.set_max(40.0)
	assert_float(none.value).is_equal(40.0)
