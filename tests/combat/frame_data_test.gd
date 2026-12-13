extends GdUnitTestSuite


func _swing(id: StringName, hs: float, he: float, duration: float, damage := 10.0) -> ActionData:
	var a := ActionData.new()
	a.id = id
	a.hitbox_start = hs
	a.hitbox_end = he
	a.duration = duration
	a.damage = damage
	return a


func _roll() -> ActionData:
	var r := ActionData.new()
	r.id = &"roll"
	r.duration = 0.7
	r.iframes_start = 0.0
	r.iframes_end = 0.4
	r.attack_cancel_start = 0.6
	r.attack_cancel_end = 0.7
	return r


func test_enemy_is_by_prefix() -> void:
	assert_bool(FrameData.is_enemy(_swing(&"hollow_light", 0.2, 0.3, 1.0))).is_true()
	assert_bool(FrameData.is_enemy(_swing(&"knight_heavy_delay", 0.2, 0.3, 1.0))).is_true()
	assert_bool(FrameData.is_enemy(_swing(&"light_a", 0.2, 0.3, 1.0))).is_false()


func test_basic_timings() -> void:
	var a := _swing(&"light_a", 0.15, 0.33, 0.87, 12.0)
	a.stamina_cost = 15.0
	a.chain_start = 0.33
	a.chain_end = 0.87
	a.cancel_roll_start = 0.6
	a.cancel_roll_end = 0.87
	assert_float(FrameData.startup(a).x).is_equal_approx(0.15, 0.0001)
	assert_float(FrameData.active(a)).is_equal_approx(0.18, 0.0001)
	assert_float(FrameData.recovery(a)).is_equal_approx(0.54, 0.0001)
	assert_float(FrameData.roll_out(a)).is_equal_approx(0.27, 0.0001)
	assert_float(FrameData.cycle(a)).is_equal_approx(0.33, 0.0001)
	assert_float(FrameData.per_stamina(a)).is_equal_approx(0.8, 0.0001)


func test_no_roll_cancel_means_full_recovery() -> void:
	var a := _swing(&"heavy_a", 0.5, 0.7, 1.5)
	assert_float(FrameData.roll_out(a)).is_equal_approx(0.8, 0.0001)
	assert_float(FrameData.cycle(a)).is_equal_approx(1.5, 0.0001)


func test_enemy_charge_window_runs_slow() -> void:
	var a := _swing(&"hollow_heavy_delay", 0.72, 0.92, 2.1)
	a.charge_start = 0.55
	a.charge_end = 0.65
	a.charge_speed = 0.2
	# 0.1 s of window at 0.2× = 0.5 s: 0.4 s more.
	assert_float(FrameData.startup(a).x).is_equal_approx(1.12, 0.0001)
	assert_float(FrameData.real(a, 0.6)).is_equal_approx(0.8, 0.0001)  # halfway through
	# The player's charge is held by choice: no hold in the sheet.
	var p := _swing(&"heavy_a", 0.72, 0.92, 2.1)
	p.charge_start = 0.55
	p.charge_end = 0.65
	assert_float(FrameData.startup(p).x).is_equal_approx(0.72, 0.0001)


func test_delayed_swing_startup_is_a_range() -> void:
	var a := _swing(&"knight_heavy_delay", 0.72, 0.92, 2.1)
	a.charge_start = 0.55
	a.charge_end = 0.65
	a.delay_min = 0.3
	a.delay_max = 0.6
	var s := FrameData.startup(a)
	assert_float(s.x).is_equal_approx(1.02, 0.0001)
	assert_float(s.y).is_equal_approx(1.32, 0.0001)


func test_hits_to() -> void:
	assert_int(FrameData.hits_to(100.0, 30.0)).is_equal(4)
	assert_int(FrameData.hits_to(100.0, 25.0)).is_equal(4)
	assert_int(FrameData.hits_to(100.0, 0.0)).is_equal(0)


func test_chain_follows_links_and_stops_on_loops() -> void:
	var a := _swing(&"light_a", 0.1, 0.2, 0.8, 10.0)
	a.next_light = &"light_b"
	a.chain_start = 0.3
	a.chain_end = 0.8
	a.stamina_cost = 10.0
	var b := _swing(&"light_b", 0.1, 0.2, 1.0, 20.0)
	b.next_light = &"light_a"  # loops back
	b.stamina_cost = 15.0
	var c := FrameData.chain(&"light_a", {&"light_a": a, &"light_b": b})
	assert_array(c.ids).is_equal([&"light_a", &"light_b"])
	assert_int(c.hits).is_equal(2)
	assert_float(c.damage).is_equal_approx(30.0, 0.0001)
	assert_float(c.stamina).is_equal_approx(25.0, 0.0001)
	assert_float(c.time).is_equal_approx(0.3 + 1.0, 0.0001)


func test_punish_margin() -> void:
	var enemy := _swing(&"hollow_light", 0.4, 0.5, 1.4)  # 0.9 s recovery
	var light := _swing(&"light_a", 0.15, 0.33, 0.87)
	assert_float(FrameData.punish(enemy, light)).is_equal_approx(0.75, 0.0001)
	var fast := _swing(&"hollow_jab", 0.2, 0.3, 0.4)  # 0.1 s recovery: safe
	assert_float(FrameData.punish(fast, light)).is_less(0.0)


func test_roll_punish() -> void:
	var roll := _roll()
	var roll_light := _swing(&"roll_light", 0.08, 0.18, 0.7)
	var light := _swing(&"light_a", 0.15, 0.33, 0.87)
	var enemy := _swing(&"hollow_heavy", 0.7, 0.9, 2.0)
	var rp := FrameData.roll_punish(enemy, roll, roll_light, light)
	assert_bool(rp.covers).is_true()
	assert_float(rp.leeway).is_equal_approx(0.2, 0.0001)
	# Rolled at 0.7, the roll attack lands at 0.7 + 0.6 + 0.08 = 1.38; enemy ends at 2.0.
	assert_float(rp.margin).is_equal_approx(0.62, 0.0001)
	var long := _swing(&"hollow_sweep", 0.5, 1.0, 2.0)  # active 0.5 > i-frames 0.4
	assert_bool(FrameData.roll_punish(long, roll, roll_light, light).covers).is_false()


func test_early_roll_turn() -> void:
	var roll := _roll()
	var a := _swing(&"hollow_light", 0.4, 0.5, 1.4)
	a.track_until = 0.4
	a.track_speed = 90.0
	# Earliest dodging roll starts at 0.5 - 0.4 = 0.1; tracking lasts to 0.4: 0.3 s × 90°/s.
	assert_float(FrameData.early_roll_turn(a, roll)).is_equal_approx(27.0, 0.0001)
	a.track_speed = 0.0
	assert_float(FrameData.early_roll_turn(a, roll)).is_equal(0.0)


func test_block_costs() -> void:
	var a := _swing(&"hollow_heavy", 0.7, 0.9, 2.0, 30.0)
	a.block_stamina = 55.0
	var sword := GuardData.new()  # absorb 0.7, stability 0
	var b := FrameData.block(a, sword)
	assert_float(b.chip).is_equal_approx(9.0, 0.0001)
	assert_float(b.stamina).is_equal_approx(55.0, 0.0001)
	var shield := GuardData.new()
	shield.absorb = 1.0
	shield.stability = 0.45
	a.guard_pressure = 2.0
	b = FrameData.block(a, shield)
	assert_float(b.chip).is_equal(0.0)
	assert_float(b.stamina).is_equal_approx(60.5, 0.0001)


func test_combat_log_stats() -> void:
	var s := CombatLogStats.new()
	s.add_text("\n".join([
		"# combat log 2026-12-08",
		"#1 light_a start  t=1.00s  player (0, 0, 0) yaw 0°",
		"#1 light_a HIT Hollow at t=0.20, contact (0, 1, 1)",
		"#2 light_a start  t=2.00s  player (0, 0, 0) yaw 0°",
		"#2 light_a MISS (5 ticks): closest 0.30 m to Hollow at t=0.25 (...), out of reach",
		"#3 heavy_a start  t=3.00s",
		"#3 heavy_a ended at t=0.10 before its hitbox opened",
		"hollow: swing hollow_light at 1.4 m",
		"hollow: swing hollow_light at 1.2 m",
		"hollow: swing hollow_heavy at 1.2 m (delay 0.30 s)",
		"took hollow_light from Hollow: HIT 14 damage (hp 86)",
		"took hollow_heavy from Hollow: BLOCKED 9 damage (hp 77)",
		"took knight_riposte from Knight: CRIT 45 damage (hp 32)",
		"parried by Knight",
		"[  12.50] #4 light_b start  t=12.50s",
		"[  12.73] #4 light_b HIT Paladin at t=0.23, contact (0, 1, 1)",
		"[  12.73] #4 light_b → Paladin: BLOCKED 0 damage, 5 stance, blocked (hp 240, stance 105, idle)",
		"[  13.10] took hollow_light from Paladin: HIT 10 damage (hp 22), flinch, during light_c",
	]))
	assert_dict(s.player["light_a"]).is_equal({"swings": 2, "hit": 1, "miss": 1, "cancelled": 0})
	assert_int(s.player["heavy_a"].cancelled).is_equal(1)
	assert_dict(s.player["light_b"]).is_equal({"swings": 1, "hit": 1, "miss": 0, "cancelled": 0})
	var hl: Dictionary = s.enemy["hollow_light"]
	assert_int(hl.swings).is_equal(2)
	assert_int(hl.HIT).is_equal(2)
	assert_int(CombatLogStats.taken(hl)).is_equal(2)
	assert_float(hl.damage).is_equal_approx(24.0, 0.0001)
	assert_int(s.enemy["hollow_heavy"].BLOCKED).is_equal(1)
	assert_int(s.enemy["knight_riposte"].CRIT).is_equal(1)
	assert_int(s.enemy["knight_riposte"].swings).is_equal(0)
	assert_int(s.parried).is_equal(1)
