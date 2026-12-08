extends GdUnitTestSuite


func _attack(id: StringName, next_light := &"", next_heavy := &"") -> ActionData:
	var a := ActionData.new()
	a.id = id
	a.duration = 1.0
	a.next_light = next_light
	a.next_heavy = next_heavy
	a.hitbox_start = 0.2
	a.hitbox_end = 0.3
	a.chain_start = 0.3
	a.chain_end = 1.0
	a.cancel_roll_start = 0.6
	a.cancel_roll_end = 1.0
	return a


func test_locomotion_allows_everything_and_starts_chains() -> void:
	assert_str(ActionRules.pick(&"light", null, 0.0)).is_equal("light_a")
	assert_str(ActionRules.pick(&"heavy", null, 0.0)).is_equal("heavy_a")
	assert_str(ActionRules.pick(&"roll", null, 0.0)).is_equal("roll")
	assert_str(ActionRules.pick(&"backstep", null, 0.0)).is_equal("backstep")


func test_attack_waits_for_chain_window_then_follows_link() -> void:
	var a := _attack(&"light_a", &"light_b")
	assert_str(ActionRules.pick(&"light", a, 0.25)).is_equal("")  # mid swing
	assert_str(ActionRules.pick(&"light", a, 0.35)).is_equal("light_b")
	assert_str(ActionRules.pick(&"heavy", a, 0.35)).is_equal("heavy_a")  # no heavy link


func test_roll_waits_for_cancel_window() -> void:
	var a := _attack(&"light_a", &"light_b")
	assert_str(ActionRules.pick(&"roll", a, 0.4)).is_equal("")
	assert_str(ActionRules.pick(&"roll", a, 0.65)).is_equal("roll")


func test_ended_action_still_chains() -> void:
	var c := _attack(&"light_c", &"light_a", &"heavy_b")
	assert_str(ActionRules.pick(&"light", c, 1.0, true)).is_equal("light_a")
	assert_str(ActionRules.pick(&"heavy", c, 1.0, true)).is_equal("heavy_b")
	assert_str(ActionRules.pick(&"roll", c, 1.0, true)).is_equal("roll")


func test_non_attack_without_chain_window_blocks_attacks() -> void:
	var roll := ActionData.new()
	roll.id = &"roll"
	roll.duration = 0.7
	assert_str(ActionRules.pick(&"light", roll, 0.5)).is_equal("")
	assert_str(ActionRules.pick(&"light", roll, 0.7, true)).is_equal("light_a")


func test_heal_only_when_free() -> void:
	var light := _attack(&"light_a", &"light_b", &"")
	light.chain_start = 0.3
	light.chain_end = 0.8
	light.cancel_roll_start = 0.3
	light.cancel_roll_end = 0.8
	assert_str(ActionRules.pick(&"heal", null, 0.0)).is_equal("heal")
	assert_str(ActionRules.pick(&"heal", light, 0.5)).is_equal("")  # no cancel into a heal
	assert_str(ActionRules.pick(&"heal", light, 0.9, true)).is_equal("heal")


func _roll() -> ActionData:
	var r := ActionData.new()
	r.id = &"roll"
	r.duration = 0.7
	r.context_light = &"roll_light"
	r.attack_cancel_start = 0.6
	r.attack_cancel_end = 0.7
	return r


func test_sprint_gives_running_attacks() -> void:
	assert_str(ActionRules.pick(&"light", null, 0.0, false, true)).is_equal("run_light")
	assert_str(ActionRules.pick(&"heavy", null, 0.0, false, true)).is_equal("run_heavy")
	# Not sprinting (sprint released, grace 0): a plain light.
	assert_str(ActionRules.pick(&"light", null, 0.0, false, false)).is_equal("light_a")
	# Rolls are unaffected.
	assert_str(ActionRules.pick(&"roll", null, 0.0, false, true)).is_equal("roll")


func test_skid_light_is_a_plain_light() -> void:
	var skid := ActionData.new()
	skid.id = &"sprint_stop"
	skid.duration = 1.1
	skid.chain_end = 1.1
	assert_str(ActionRules.pick(&"light", skid, 0.2)).is_equal("light_a")


func test_roll_attack_waits_for_attack_window() -> void:
	var r := _roll()
	assert_str(ActionRules.pick(&"light", r, 0.4)).is_equal("")  # buffered
	assert_str(ActionRules.pick(&"light", r, 0.62)).is_equal("roll_light")
	# No context heavy: a heavy out of a roll is a plain heavy.
	assert_str(ActionRules.pick(&"heavy", r, 0.62)).is_equal("heavy_a")
	# A press fired as the roll ends still counts (window runs to the end).
	assert_str(ActionRules.pick(&"light", r, 0.0, true)).is_equal("roll_light")


func test_context_window_short_of_the_end_does_not_carry_over() -> void:
	var r := _roll()
	r.attack_cancel_end = 0.65
	assert_str(ActionRules.pick(&"light", r, 0.0, true)).is_equal("light_a")


func test_context_attack_chains_into_light_b() -> void:
	var rl := _attack(&"roll_light", &"light_b")
	assert_str(ActionRules.pick(&"light", rl, 0.35)).is_equal("light_b")


func test_broken_chain_starts_over() -> void:
	var a := _attack(&"light_a", &"light_b", &"heavy_b")
	assert_str(ActionRules.pick(&"light", a, 0.35, false, false, true)).is_equal("light_a")
	assert_str(ActionRules.pick(&"heavy", a, 0.35, false, false, true)).is_equal("heavy_a")
	assert_str(ActionRules.pick(&"light", a, 1.0, true, false, true)).is_equal("light_a")


func test_guard_counter_window_routes_heavy_only() -> void:
	assert_str(ActionRules.pick(&"heavy", null, 0.0, false, false, false, true)).is_equal("guard_counter")
	# A light is legal, just not a counter (Playtest 7: dropping it felt broken).
	assert_str(ActionRules.pick(&"light", null, 0.0, false, false, false, true)).is_equal("light_a")
	# Even while sprinting (the counter wins), and rolls are unaffected.
	assert_str(ActionRules.pick(&"heavy", null, 0.0, false, true, false, true)).is_equal("guard_counter")
	assert_str(ActionRules.pick(&"roll", null, 0.0, false, false, false, true)).is_equal("roll")


func test_swaps_wait_for_the_action_to_end() -> void:
	var light: ActionData = load("res://data/actions/light_a.tres")
	assert_str(String(ActionRules.pick(&"swap_left", null, 0.0))).is_equal("swap_left")
	assert_str(String(ActionRules.pick(&"swap_right", light, 0.2))).is_equal("")
	assert_str(String(ActionRules.pick(&"swap_left", light, light.duration, true))).is_equal("swap_left")


func test_skill_only_when_free() -> void:
	# The stance's skill (the shield bash) cancels nothing, like the heal.
	var light := _attack(&"light_a", &"light_b", &"")
	assert_str(ActionRules.pick(&"skill", null, 0.0)).is_equal("skill")
	assert_str(ActionRules.pick(&"skill", light, 0.5)).is_equal("")
	assert_str(ActionRules.pick(&"skill", light, 1.0, true)).is_equal("skill")


func test_jump_only_when_free() -> void:
	var light := _attack(&"light_a", &"light_b", &"")
	assert_str(ActionRules.pick(&"jump", null, 0.0)).is_equal("jump")
	assert_str(ActionRules.pick(&"jump", light, 0.5)).is_equal("")
	assert_str(ActionRules.pick(&"jump", light, 1.0, true)).is_equal("jump")


func test_in_the_air_attacks_are_jump_attacks_and_the_rest_waits() -> void:
	assert_str(ActionRules.pick(&"light", null, 0.0, true, false, false, false, true)).is_equal("jump_light")
	assert_str(ActionRules.pick(&"heavy", null, 0.0, true, true, false, true, true)).is_equal("jump_heavy")
	for p in [&"roll", &"backstep", &"heal", &"skill", &"jump", &"swap_left"]:
		assert_str(ActionRules.pick(p, null, 0.0, true, false, false, false, true)).is_equal("")
