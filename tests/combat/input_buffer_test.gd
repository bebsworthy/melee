extends GdUnitTestSuite


func test_push_then_consume_returns_action_and_direction() -> void:
	var b := InputBuffer.new()
	b.push(&"roll", Vector2(0, 1))
	assert_bool(b.has(&"roll")).is_true()
	assert_bool(b.has(&"backstep")).is_false()
	var press := b.consume()
	assert_str(String(press.action)).is_equal("roll")
	assert_vector(press.direction).is_equal(Vector2(0, 1))
	assert_bool(b.has()).is_false()


func test_last_press_wins() -> void:
	var b := InputBuffer.new()
	b.push(&"roll", Vector2(1, 0))
	b.tick(0.1)
	b.push(&"backstep")
	assert_str(String(b.action)).is_equal("backstep")
	assert_vector(b.direction).is_equal(Vector2.ZERO)
	assert_float(b.age).is_equal(0.0)


func test_expires_after_max_age() -> void:
	var b := InputBuffer.new()
	b.max_age = 0.25
	b.push(&"roll")
	b.tick(0.2)
	assert_bool(b.has()).is_true()
	b.tick(0.1)
	assert_bool(b.has()).is_false()


func test_clear_empties_slot() -> void:
	var b := InputBuffer.new()
	b.push(&"roll", Vector2(0, 1))
	b.clear()
	assert_bool(b.has()).is_false()
	assert_str(String(b.consume().action)).is_equal("")
