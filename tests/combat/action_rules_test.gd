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
