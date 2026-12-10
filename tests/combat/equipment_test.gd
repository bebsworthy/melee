extends GdUnitTestSuite
## Gear on any character (MEL-wzrk, docs/design/09-paladin-spec.md §2).

const MODEL := "res://scenes/player/character_model.tscn"
const HOLLOW := "res://scenes/enemy/hollow.tscn"
const R := WeaponData.Hand.RIGHT
const L := WeaponData.Hand.LEFT


func _lo(id: String) -> Loadout:
	return load("res://data/loadouts/%s.tres" % id)


func _gear(id: String) -> Equipment:
	var model: CharacterModel = auto_free(load(MODEL).instantiate())
	add_child(model)
	var g := Equipment.new()
	g.setup(model, _lo(id), load("res://data/tuning/armor_tuning.tres"))
	return g


func _enemy(scene: String, gear: String) -> Hollow:
	var e: Hollow = auto_free(load(scene).instantiate())
	e.loadout = _lo(gear)
	e.active = false
	add_child(e)
	return e


func _hit(e: Hollow, id: String) -> HitEvent:
	var a: ActionData = load("res://data/actions/%s.tres" % id)
	var ev := HitEvent.from_attack(null, a, null)
	ev.direction = -e.global_basis.z  # from the front
	return ev


func test_every_loadout_has_its_id_and_fits() -> void:
	for id in ["player", "paladin", "bare", "dummy", "hollow", "knight"]:
		assert_str(String(_lo(id).id)).is_equal(id)
		var g := _gear(id)
		assert_object(g.model.right_weapon).is_same(_lo(id).held(R))
		assert_object(g.model.left_weapon).is_same(_lo(id).held(L))
		assert_int(g.model.armor.size()).is_equal(_lo(id).armor.size())


func test_changing_loadout_takes_the_old_one_off() -> void:
	var g := _gear("player")
	g.cycle(L)  # the heater goes on the back
	assert_bool(g.model.worn.has(&"heater_shield")).is_true()
	g.set_loadout(_lo("paladin"))
	assert_bool(g.model.worn.is_empty()).is_true()
	assert_str(String(g.model.left_weapon.id)).is_equal("tower_shield")
	assert_float(g.stats.absorb).is_equal_approx(0.4, 0.02)
	assert_float(g.through(100.0)).is_equal_approx(100.0 * (1.0 - g.stats.absorb), 0.01)
	g.set_loadout(null)
	assert_object(g.model.sword).is_null()
	assert_object(g.model.shield).is_null()
	assert_bool(g.model.armor.is_empty()).is_true()
	assert_bool(g.model.body_mesh().visible).is_true()
	assert_float(g.stats.absorb).is_equal(0.0)
	assert_int(_lo("player").left_index).is_equal(0)  # the data file is untouched


func test_each_shield_has_its_strike_line() -> void:
	for id in ["heater_shield", "tower_shield"]:
		var w: WeaponData = load("res://data/weapons/%s.tres" % id)
		var g := _gear("bare")
		g.model.equip(w, L)
		assert_int(g.model.shield_line().size()).is_equal(w.strike_line.size())
		assert_int(w.strike_line.size()).is_greater(3)


func test_armor_absorbs_and_adds_poise_on_an_enemy() -> void:
	var e := _enemy(HOLLOW, "paladin")
	var s := e.gear.stats
	assert_float(e.poise.max_value).is_equal_approx(e.poise_max + s.poise, 0.01)
	var ev := _hit(e, "light_a")
	e.take_hit(ev)
	assert_float(e.max_hp - e.hp).is_equal_approx(ev.damage * (1.0 - s.absorb), 0.01)
	assert_str(String(e.reaction)).is_empty()  # shrugged off
	# A critical too.
	var hp := e.hp
	e.crit_start(CritRules.Kind.RIPOSTE, null)
	e.crit_hit(ev)
	assert_float(hp - e.hp).is_equal_approx(ev.damage * (1.0 - s.absorb), 0.01)


func test_the_tint_stays_off_the_gear() -> void:
	var e := _enemy(HOLLOW, "paladin")
	assert_object(e.model.body_mesh().material_override).is_not_null()
	for slot: StringName in e.model.armor:
		assert_object((e.model.armor[slot] as MeshInstance3D).material_override).is_null()


func test_any_enemy_blocks_with_its_shield() -> void:
	var sword := _enemy(HOLLOW, "hollow")
	var tower := _enemy(HOLLOW, "paladin")
	var heater := _enemy(HOLLOW, "knight")
	for e: Hollow in [sword, tower, heater]:
		e.guarding = true
		var g := e.model.left_weapon.guard if e.model.left_weapon != null else null
		var ev := _hit(e, "light_a")
		e.take_hit(ev)
		assert_int(ev.result).is_equal(HitEvent.Result.BLOCKED)
		assert_bool(ev.on_shield).is_equal(g != null)
		# The sword's guard chips and costs no stance; a shield's the reverse.
		assert_float(e.max_hp - e.hp).is_equal_approx(
			0.0 if g != null else ev.damage * (1.0 - e.guard_absorb), 0.01)
		assert_float(e.stance_max - e.stance).is_equal_approx(ev.stance if g != null else 0.0, 0.01)
		assert_float(e.guard_max - e.guard_stamina).is_equal_approx(maxf(ev.damage, ev.stance)
			* e.guard_cost_scale * ev.action.guard_pressure * (1.0 - (g.stability if g != null else 0.0)), 0.01)


func test_a_blocked_hit_that_breaks_the_stance_goes_through() -> void:
	var e := _enemy(HOLLOW, "knight")
	e.guarding = true
	e.stance = 1.0
	var ev := _hit(e, "heavy_a")
	e.take_hit(ev)
	assert_bool(ev.stance_break).is_true()
	assert_bool(e.is_crit_open()).is_true()
	assert_float(e.max_hp - e.hp).is_equal_approx(ev.damage, 0.01)


func test_reach_is_measured_from_the_model() -> void:
	var arming: WeaponData = load("res://data/weapons/arming_sword.tres")
	var longsword: WeaponData = load("res://data/weapons/longsword.tres")
	assert_float(arming.reach()).is_equal_approx(WeaponData.BASE_REACH, 0.001)
	assert_float(longsword.reach()).is_equal_approx(1.03, 0.005)
	var light: ActionData = load("res://data/actions/light_a.tres")
	var bash: ActionData = load("res://data/actions/shield_bash.tres")
	assert_float(_gear("player").model.extra_reach(light)).is_equal_approx(0.0, 0.001)
	var paladin := _gear("paladin").model
	assert_float(paladin.extra_reach(light)).is_equal_approx(0.157, 0.005)
	assert_float(paladin.extra_reach(bash)).is_equal(0.0)


func test_a_weapon_scales_the_hits_made_with_it() -> void:
	var longsword: WeaponData = load("res://data/weapons/longsword.tres")
	for id in ["light_a", "heavy_a", "heavy_charged", "riposte", "hollow_heavy"]:
		var a: ActionData = load("res://data/actions/%s.tres" % id)
		for w: WeaponData in [load("res://data/weapons/arming_sword.tres"), null]:
			var plain := HitEvent.from_attack(null, a, w)
			assert_float(plain.damage).is_equal(a.damage)
			assert_float(plain.stance).is_equal(a.stance_damage)
			assert_float(plain.block_stamina).is_equal(a.block_stamina)
			assert_float(WeaponData.stamina_of(w, a)).is_equal(1.0)
		var ev := HitEvent.from_attack(null, a, longsword)
		assert_float(ev.damage).is_equal_approx(a.damage * 1.15, 0.001)
		assert_float(ev.stance).is_equal_approx(a.stance_damage * 1.25, 0.001)
		assert_float(ev.block_stamina).is_equal_approx(a.block_stamina * 1.25, 0.001)
		assert_int(ev.tier).is_equal(a.tier)
	# The shield's strike and the roll don't care about the sword.
	var bash: ActionData = load("res://data/actions/shield_bash.tres")
	var hit := HitEvent.from_attack(null, bash, longsword)
	assert_float(hit.damage).is_equal(bash.damage)
	assert_float(hit.stance).is_equal(bash.stance_damage)
	assert_float(WeaponData.stamina_of(longsword, bash)).is_equal(1.0)
	assert_float(WeaponData.stamina_of(longsword, load("res://data/actions/roll.tres"))).is_equal(1.0)
	assert_float(WeaponData.stamina_of(longsword, load("res://data/actions/light_a.tres"))).is_equal_approx(1.15, 0.001)


func test_the_sheet_uses_the_same_numbers_as_a_hit() -> void:
	var longsword: WeaponData = load("res://data/weapons/longsword.tres")
	for id in ["heavy_a", "shield_bash"]:
		var a: ActionData = load("res://data/actions/%s.tres" % id)
		var ev := HitEvent.from_attack(null, a, longsword)
		var shown := longsword.applied(a)
		assert_float(shown.damage).is_equal_approx(ev.damage, 0.001)
		assert_float(shown.stance_damage).is_equal_approx(ev.stance, 0.001)
		assert_float(shown.block_stamina).is_equal_approx(ev.block_stamina, 0.001)
		assert_float(shown.stamina_cost).is_equal_approx(
			a.stamina_cost * WeaponData.stamina_of(longsword, a), 0.001)
