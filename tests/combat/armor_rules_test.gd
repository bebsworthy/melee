extends GdUnitTestSuite


func _piece(absorb: float, poise := 0.0, weight := 0.0) -> ArmorData:
	var a := ArmorData.new()
	a.absorb = absorb
	a.poise = poise
	a.weight = weight
	return a


func test_absorption_multiplies() -> void:
	# The spec's plate set: 0.09 / 0.20 / 0.07 / 0.12 → 40%.
	var plate := [_piece(0.09), _piece(0.20), _piece(0.07), _piece(0.12)]
	assert_float(ArmorRules.absorb(plate)).is_equal_approx(0.404, 0.001)
	assert_float(ArmorRules.absorb([_piece(0.5), _piece(0.5)])).is_equal_approx(0.75, 0.0001)


func test_nothing_worn_absorbs_nothing() -> void:
	assert_float(ArmorRules.absorb([])).is_equal(0.0)
	assert_float(ArmorRules.absorb([null, null])).is_equal(0.0)


func test_poise_and_weight_add_up() -> void:
	var set := [_piece(0.0, 6, 6), null, _piece(0.0, 16, 15)]
	assert_float(ArmorRules.poise(set)).is_equal(22.0)
	assert_float(ArmorRules.weight(set)).is_equal(21.0)


func test_load_tiers() -> void:
	var t := ArmorTuning.new()  # max 60: light < 18, medium < 42, heavy < 60
	assert_int(ArmorRules.stats([_piece(0, 0, 8)], t).tier).is_equal(ArmorRules.Tier.LIGHT)
	assert_int(ArmorRules.stats([_piece(0, 0, 22)], t).tier).is_equal(ArmorRules.Tier.MEDIUM)
	assert_int(ArmorRules.stats([_piece(0, 0, 50)], t).tier).is_equal(ArmorRules.Tier.HEAVY)
	var over := ArmorRules.stats([_piece(0, 0, 60)], t)
	assert_int(over.tier).is_equal(ArmorRules.Tier.OVERLOADED)
	assert_bool(over.can_roll()).is_false()


func test_tier_scales() -> void:
	var t := ArmorTuning.new()
	var heavy := ArmorRules.stats([_piece(0, 0, 50)], t)
	assert_float(heavy.regen_scale).is_equal_approx(0.9, 0.0001)
	assert_float(heavy.move_cost_scale).is_equal_approx(1.15, 0.0001)
	assert_float(heavy.roll_speed).is_equal_approx(0.85, 0.0001)
	var none := ArmorRules.stats([], t)
	assert_float(none.regen_scale).is_equal_approx(1.05, 0.0001)
	assert_bool(none.can_roll()).is_true()


func test_knight_set_is_the_spec_plate() -> void:
	var pieces := []
	for n in ["helm", "chest", "arms", "legs", "undersuit"]:
		pieces.append(load("res://data/armor/knight_%s.tres" % n))
	var s := ArmorRules.stats(pieces, load("res://data/tuning/armor_tuning.tres"))
	assert_float(s.absorb).is_equal_approx(0.404, 0.001)
	assert_float(s.poise).is_equal(40.0)
	assert_float(s.weight).is_equal(38.0)
	assert_int(s.tier).is_equal(ArmorRules.Tier.MEDIUM)


func test_forced_stagger_shortened_by_armor() -> void:
	var t := ArmorTuning.new()  # stagger_poise 80, × 0.3 in hyperarmor, none under 0.2 s
	assert_float(ArmorRules.stagger(0.8, 0.0, false, t)).is_equal_approx(0.8, 0.0001)
	assert_float(ArmorRules.stagger(0.8, 40.0, false, t)).is_equal_approx(0.4, 0.0001)
	assert_float(ArmorRules.stagger(0.8, 0.0, true, t)).is_equal_approx(0.24, 0.0001)
	assert_float(ArmorRules.stagger(0.8, 40.0, true, t)).is_equal(0.0)  # 0.12 s: an ordinary hit
	assert_float(ArmorRules.stagger(0.8, 80.0, false, t)).is_equal(0.0)
	assert_float(ArmorRules.stagger(0.0, 0.0, false, t)).is_equal(0.0)
