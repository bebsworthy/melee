extends GdUnitTestSuite

const SWORD := "res://data/weapons/arming_sword.tres"
const SHIELD := "res://data/weapons/heater_shield.tres"
const PLAYER := "res://data/loadouts/player.tres"

const R := WeaponData.Hand.RIGHT
const L := WeaponData.Hand.LEFT


func test_player_loadout_starts_with_sword_and_shield() -> void:
	var lo: Loadout = load(PLAYER).duplicate()
	assert_str(String(lo.held(R).id)).is_equal("arming_sword")
	assert_str(String(lo.held(L).id)).is_equal("heater_shield")
	assert_array(lo.worn()).is_empty()
	assert_str(String(lo.stance().id)).is_equal("sword_shield")


func test_left_cycles_shield_and_empty_and_wears_the_shield() -> void:
	var lo: Loadout = load(PLAYER).duplicate()
	assert_bool(lo.can_cycle(L)).is_true()
	assert_object(lo.peek(L)).is_null()
	assert_object(lo.cycle(L)).is_null()
	assert_object(lo.held(L)).is_null()
	assert_str(String(lo.worn()[0].id)).is_equal("heater_shield")
	assert_str(String(lo.stance().id)).is_equal("sword")
	assert_str(String(lo.cycle(L).id)).is_equal("heater_shield")
	assert_array(lo.worn()).is_empty()


func test_one_right_weapon_cannot_cycle() -> void:
	var lo: Loadout = load(PLAYER).duplicate()
	assert_bool(lo.can_cycle(R)).is_false()
	assert_str(String(lo.cycle(R).id)).is_equal("arming_sword")


func test_cycling_a_copy_leaves_the_file_alone() -> void:
	var file: Loadout = load(PLAYER)
	var lo: Loadout = file.duplicate()
	lo.cycle(L)
	assert_int(file.left_index).is_equal(0)


func test_empty_loadout_holds_nothing() -> void:
	var lo := Loadout.new()
	assert_object(lo.held(R)).is_null()
	assert_bool(lo.can_cycle(L)).is_false()
	assert_str(String(lo.stance().id)).is_equal("sword")


func test_stance_pick_falls_back_by_right_type() -> void:
	assert_str(String(StanceData.pick(&"sword", &"shield").id)).is_equal("sword_shield")
	assert_str(String(StanceData.pick(&"sword", &"").id)).is_equal("sword")
	# No sword_torch stance: the right hand's type decides.
	assert_str(String(StanceData.pick(&"sword", &"torch").id)).is_equal("sword")
	# Unknown right type: the fallback.
	assert_str(String(StanceData.pick(&"polearm", &"").id)).is_equal("sword")


func test_stance_guard_values_match_phase_6() -> void:
	# Phase 14 moves the values; Phase 15 changes the shield's.
	for id in ["sword", "sword_shield"]:
		var s := StanceData.load_id(id)
		assert_float(s.guard_arc).is_equal(140.0)
		assert_float(s.block_absorb).is_equal_approx(0.7, 0.001)
		assert_float(s.block_push).is_equal_approx(1.6, 0.001)
		assert_float(s.guard_regen_scale).is_equal_approx(0.2, 0.001)
