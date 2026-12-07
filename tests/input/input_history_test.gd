extends GdUnitTestSuite


func _mouse(button: MouseButton, pressed: bool, shift := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.shift_pressed = shift
	return e


func _pad(button: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	return e


func test_a_raw_press_the_game_never_reads_is_unread() -> void:
	var h := InputHistory.new(false)
	h.event(_mouse(MOUSE_BUTTON_LEFT, true), 1000)
	assert_int(h.entries.size()).is_equal(1)
	assert_str(h.entries[0].glyph).is_equal("LMB")
	assert_str(String(h.entries[0].button)).is_equal("light")
	h.tick(1100)
	assert_int(h.entries[0].outcome).is_equal(InputHistory.Outcome.PENDING)
	h.tick(1200)
	assert_int(h.entries[0].outcome).is_equal(InputHistory.Outcome.UNREAD)
	assert_str(h.entries[0].detail).is_equal("not read")


func test_a_read_press_waits_for_its_outcome() -> void:
	var h := InputHistory.new(false)
	h.event(_pad(JOY_BUTTON_RIGHT_SHOULDER, true), 1000)
	var e := h.read(&"light", 1008)
	assert_str(e.glyph).is_equal("RB")
	h.tick(2000)
	assert_int(e.outcome).is_equal(InputHistory.Outcome.PENDING)
	h.resolve(e, InputHistory.Outcome.FIRED, "light_a")
	h.resolve(e, InputHistory.Outcome.EXPIRED, "late")  # resolved once
	assert_int(e.outcome).is_equal(InputHistory.Outcome.FIRED)
	assert_str(e.detail).is_equal("light_a")


func test_roll_counts_from_the_release() -> void:
	var h := InputHistory.new(false)
	h.event(_pad(JOY_BUTTON_B, true), 1000)
	h.tick(1500)  # held: read on release (tap) or at the hold time (sprint)
	assert_int(h.entries[0].outcome).is_equal(InputHistory.Outcome.PENDING)
	h.event(_pad(JOY_BUTTON_B, false), 1600)
	h.tick(1700)
	assert_int(h.entries[0].outcome).is_equal(InputHistory.Outcome.PENDING)
	h.tick(1800)
	assert_int(h.entries[0].outcome).is_equal(InputHistory.Outcome.UNREAD)


func test_a_held_trigger_is_one_press() -> void:
	var h := InputHistory.new(false)
	for v in [0.6, 0.8, 1.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_TRIGGER_RIGHT
		e.axis_value = v
		h.event(e, 1000)
	assert_int(h.entries.size()).is_equal(1)
	assert_str(h.entries[0].glyph).is_equal("RT")
	assert_str(String(h.entries[0].button)).is_equal("heavy")


func test_shift_lmb_is_only_the_heavy() -> void:
	var h := InputHistory.new(false)
	h.event(_mouse(MOUSE_BUTTON_LEFT, true, true), 1000)
	assert_int(h.entries.size()).is_equal(1)
	assert_str(String(h.entries[0].button)).is_equal("heavy")
	assert_str(h.entries[0].glyph).is_equal("Shift+LMB")


func test_shift_rmb_is_only_the_skill() -> void:
	var h := InputHistory.new(false)
	h.event(_mouse(MOUSE_BUTTON_RIGHT, true, true), 1000)
	assert_int(h.entries.size()).is_equal(1)
	assert_str(String(h.entries[0].button)).is_equal("skill")
	assert_str(h.entries[0].glyph).is_equal("Shift+RMB")
	h.event(_pad(JOY_BUTTON_LEFT_SHOULDER, true), 1100)
	assert_str(String(h.entries[1].button)).is_equal("guard")


func test_a_scripted_read_makes_its_own_entry() -> void:
	var h := InputHistory.new(false)
	var e := h.read(&"swap_left", 500)
	assert_str(e.glyph).is_equal("◀")
	assert_bool(e.read).is_true()


func test_keeps_the_newest() -> void:
	var h := InputHistory.new(false)
	for i in 20:
		h.resolve(h.read(&"light", i), InputHistory.Outcome.FIRED, "x")
	assert_int(h.entries.size()).is_equal(InputHistory.KEEP)
	assert_int(h.last(6).size()).is_equal(6)
	assert_int(h.last(6)[5].n).is_equal(20)
