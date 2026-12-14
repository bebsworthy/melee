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


func test_sword_guard_keeps_phase_6_values() -> void:
	# No shield: the stance's guard, here GuardData's defaults.
	var s := StanceData.load_id("sword")
	assert_float(s.guard_arc).is_equal(140.0)
	assert_float(s.guard_regen_scale).is_equal_approx(0.2, 0.001)
	var g := GuardData.held(null, s)
	assert_float(g.absorb).is_equal_approx(0.7, 0.001)
	assert_float(g.push).is_equal_approx(1.6, 0.001)
	assert_float(g.stability).is_equal(0.0)
	assert_float(g.stamina_regen_scale).is_equal(1.0)
	assert_float(g.move_cost_scale).is_equal(1.0)
	assert_float(g.window_scale).is_equal(1.0)
	assert_bool(g.parry).is_false()
	assert_str(String(g.block_sfx)).is_equal("block")
	assert_str(String((load("res://data/weapons/arming_sword.tres") as WeaponData).skill)).is_empty()


func test_heater_shield_guard_phase_15_values() -> void:
	# docs/design/07-m3-spec.md §3: the shield's own numbers (each shield can
	# have its own), safer blocks and a parry, paid in stamina and mobility.
	var w := load("res://data/weapons/heater_shield.tres") as WeaponData
	var g := w.guard
	assert_object(g).is_not_null()
	assert_float(g.absorb).is_equal_approx(1.0, 0.001)
	assert_float(g.push).is_equal_approx(1.2, 0.001)
	assert_float(g.stability).is_equal_approx(0.45, 0.001)
	assert_float(g.stamina_regen_scale).is_equal_approx(0.85, 0.001)
	assert_float(g.move_cost_scale).is_equal_approx(1.15, 0.001)
	assert_float(g.window_scale).is_equal_approx(0.75, 0.001)
	assert_bool(g.parry).is_true()
	assert_str(String(g.block_sfx)).is_equal("block_shield")
	assert_str(String(g.perfect_sfx)).is_equal("parry")
	assert_str(String(w.skill)).is_equal("shield_bash")
	# The pose's numbers stay on the stance.
	var s := StanceData.load_id("sword_shield")
	assert_float(s.guard_arc).is_equal(160.0)
	assert_float(s.guard_regen_scale).is_equal_approx(0.2, 0.001)


func test_shield_bash_action() -> void:
	var a := load("res://data/actions/shield_bash.tres") as ActionData
	assert_float(a.damage).is_equal(8.0)
	assert_float(a.stance_damage).is_equal(15.0)
	assert_float(a.stamina_cost).is_equal(20.0)
	assert_float(a.guard_pressure).is_equal(2.0)
	assert_bool(a.strike_shield).is_true()
	assert_bool(a.hitbox_end > a.hitbox_start).is_true()
	# Playtest 13: an opener. It staggers past the follow-up light's hit
	# (chain from 0.7 s + light_a's 0.15 s), and locked on it closes to
	# shield range, not the sword's.
	var light := load("res://data/actions/light_a.tres") as ActionData
	assert_float(a.stagger).is_greater(a.chain_start + light.hitbox_start - a.hitbox_start)
	assert_float(a.lock_spacing).is_less(1.0)
	assert_float(a.chain_start).is_greater(a.hitbox_end)


func test_roll_and_backstep_cost_weight() -> void:
	for id in ["roll", "backstep"]:
		assert_bool((load("res://data/actions/%s.tres" % id) as ActionData).weight_cost).is_true()
	assert_bool((load("res://data/actions/light_a.tres") as ActionData).weight_cost).is_false()


func test_shield_stances_drink_with_the_sword_hand() -> void:
	# MEL-dmkc: the shield's arm layer holds the left arm, so a stance with a
	# shield drinks from the right hand (the mirrored clip, blade bent down).
	var base := load("res://data/actions/heal.tres") as ActionData
	assert_bool(StanceData.load_id("sword").actions.has(&"heal")).is_false()
	for id in ["sword_shield", "sword_tower_shield"]:
		var h: ActionData = StanceData.load_id(id).actions.get(&"heal")
		assert_object(h).is_not_null()
		assert_str(String(h.id)).is_equal("heal")
		assert_str(String(h.clip)).is_equal("mirror/Consume")
		assert_float(h.carry).is_equal(1.0)
		assert_bool(h.carry_wrist != Vector3.ZERO).is_true()
		assert_float(h.duration).is_equal(base.duration)
		assert_float(h.effect_at).is_equal(base.effect_at)
