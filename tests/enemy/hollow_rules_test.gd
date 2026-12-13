extends GdUnitTestSuite

const B := HollowRules.Band

var d := HollowAIData.new()


func before() -> void:
	d.acts = [_act(&"light", 40, 10, 0), _act(&"heavy", 15, 25, 0, 6.0), _act(&"approach", 0, 0, 85)]


func _act(id: StringName, c: float, m: float, f: float, cd := 0.0) -> HollowAct:
	var a := HollowAct.new()
	a.id = id
	a.weight_close = c
	a.weight_mid = m
	a.weight_far = f
	a.cooldown = cd
	return a


func test_bands() -> void:
	assert_int(HollowRules.band(1.5, d)).is_equal(B.CLOSE)
	assert_int(HollowRules.band(3.0, d)).is_equal(B.MID)
	assert_int(HollowRules.band(8.0, d)).is_equal(B.FAR)
	assert_int(HollowRules.band(13.0, d)).is_equal(B.OUT)


func test_band_weights_pick_the_act() -> void:
	var w := HollowRules.weights(d.acts, B.CLOSE, {}, [])
	assert_array(Array(w)).is_equal([40.0, 15.0, 0.0])
	# Rolls map onto the cumulative weights (40 / 55).
	assert_int(HollowRules.pick(w, 0.0)).is_equal(0)
	assert_int(HollowRules.pick(w, 0.72)).is_equal(0)
	assert_int(HollowRules.pick(w, 0.73)).is_equal(1)
	assert_int(HollowRules.pick(w, 1.0)).is_equal(1)
	# Far: only the approach.
	assert_int(HollowRules.pick(HollowRules.weights(d.acts, B.FAR, {}, []), 0.5)).is_equal(2)


func test_seeded_picks_follow_the_weights() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var w := HollowRules.weights(d.acts, B.MID, {}, [])  # light 10, heavy 25
	var heavy := 0
	for i in 1000:
		if HollowRules.pick(w, rng.randf()) == 1:
			heavy += 1
	assert_int(heavy).is_between(660, 760)  # 25 / 35 = 71%


func test_cooldowns_zero_the_weight_then_expire() -> void:
	var cd := {&"heavy": 6.0}
	assert_float(HollowRules.weights(d.acts, B.MID, cd, [])[1]).is_equal(0.0)
	HollowRules.tick_cooldowns(cd, 5.9)
	assert_float(HollowRules.weights(d.acts, B.MID, cd, [])[1]).is_equal(0.0)
	HollowRules.tick_cooldowns(cd, 0.2)
	assert_bool(cd.has(&"heavy")).is_false()
	assert_float(HollowRules.weights(d.acts, B.MID, cd, [])[1]).is_equal(25.0)


func test_never_three_times_in_a_row() -> void:
	assert_float(HollowRules.weights(d.acts, B.CLOSE, {}, [&"light"])[0]).is_equal(40.0)
	assert_float(HollowRules.weights(d.acts, B.CLOSE, {}, [&"heavy", &"light", &"light"])[0]).is_equal(0.0)
	assert_float(HollowRules.weights(d.acts, B.CLOSE, {}, [&"light", &"light", &"heavy"])[0]).is_equal(40.0)
	# Nothing left: no pick.
	var none := HollowRules.weights(d.acts, B.OUT, {}, [])
	assert_int(HollowRules.pick(none, 0.5)).is_equal(-1)


func test_mods_scale_an_act() -> void:
	var w := HollowRules.weights(d.acts, B.CLOSE, {}, [], {&"heavy": 2.0})
	assert_float(w[1]).is_equal(30.0)


func test_interrupts() -> void:
	# Heal within 5 m at 60%.
	assert_str(HollowRules.interrupt(&"heal", 4.0, d, 0.59)).is_equal("punish")
	assert_str(HollowRules.interrupt(&"heal", 4.0, d, 0.61)).is_equal("")
	assert_str(HollowRules.interrupt(&"heal", 5.5, d, 0.0)).is_equal("")
	# Whiff within 2.5 m at 40%.
	assert_str(HollowRules.interrupt(&"whiff", 2.0, d, 0.39)).is_equal("counter")
	assert_str(HollowRules.interrupt(&"whiff", 2.6, d, 0.0)).is_equal("")
	# An attack starting within 3 m: guard at 25%.
	assert_str(HollowRules.interrupt(&"attack_start", 2.9, d, 0.24)).is_equal("guard")
	assert_str(HollowRules.interrupt(&"attack_start", 2.9, d, 0.26)).is_equal("")
	assert_str(HollowRules.interrupt(&"noise", 1.0, d, 0.0)).is_equal("")


func test_sight_cone() -> void:
	var o := Vector3.ZERO
	var f := Vector3(0, 0, 1)
	assert_bool(HollowRules.in_cone(o, f, Vector3(0, 0, 10), 18.0, 110.0)).is_true()
	assert_bool(HollowRules.in_cone(o, f, Vector3(0, 0, 19), 18.0, 110.0)).is_false()
	# 54° off its nose is in a 110° cone, 56° isn't.
	assert_bool(HollowRules.in_cone(o, f, Vector3(sin(deg_to_rad(54)), 0, cos(deg_to_rad(54))) * 5, 18.0, 110.0)).is_true()
	assert_bool(HollowRules.in_cone(o, f, Vector3(sin(deg_to_rad(56)), 0, cos(deg_to_rad(56))) * 5, 18.0, 110.0)).is_false()
	assert_bool(HollowRules.in_cone(o, f, Vector3(0, 0, -5), 18.0, 110.0)).is_false()


func test_leash() -> void:
	assert_bool(HollowRules.leash(20.0, 10.0, d)).is_false()
	assert_bool(HollowRules.leash(26.0, 10.0, d)).is_true()  # past 25 m, player not close
	assert_bool(HollowRules.leash(26.0, 5.0, d)).is_false()  # player within 6 m
	assert_bool(HollowRules.leash(41.0, 1.0, d)).is_true()  # past 40 m: always


func test_attack_tokens() -> void:
	AttackTokens.reset()
	var a := RefCounted.new()
	var b := RefCounted.new()
	assert_bool(AttackTokens.take(a)).is_true()
	assert_bool(AttackTokens.take(a)).is_true()
	assert_bool(AttackTokens.take(b)).is_false()
	AttackTokens.give(a)
	assert_bool(AttackTokens.take(b)).is_true()
	AttackTokens.reset()


func test_steer_skips_the_waypoint_under_its_feet() -> void:
	# The path starts where the body was at the last repath, raised 0.6 m:
	# just behind it now. It must keep heading on (+x), not back.
	var path := PackedVector3Array([Vector3(0, 0.6, 0), Vector3(5, 0.6, 0), Vector3(5, 0.6, 5)])
	assert_vector(HollowRules.steer(Vector3(0.7, 0, 0), path, 0.6)).is_equal_approx(Vector2(1, 0), Vector2(0.001, 0.001))
	assert_vector(HollowRules.steer(Vector3(0.0, 0, 0), path, 0.6)).is_equal_approx(Vector2(1, 0), Vector2(0.001, 0.001))
	# Past the corner's reach: on to the last waypoint.
	assert_vector(HollowRules.steer(Vector3(4.8, 0, 0.1), path, 0.6)).is_equal_approx(Vector2(0, 1), Vector2(0.05, 0.05))
	# Nothing far enough: zero.
	assert_vector(HollowRules.steer(Vector3(5, 0, 4.8), path, 0.6)).is_equal(Vector2.ZERO)
	assert_vector(HollowRules.steer(Vector3.ZERO, PackedVector3Array(), 0.6)).is_equal(Vector2.ZERO)


func test_sight_rate() -> void:
	var o := Vector3.ZERO
	var f := Vector3(0, 0, 1)
	# Sharp cone: 0.3 s right in front, 1.5 s at 20 m.
	assert_float(HollowRules.sight_rate(o, f, Vector3(0, 0, 0.0), d)).is_equal_approx(1.0 / 0.3, 0.01)
	assert_float(HollowRules.sight_rate(o, f, Vector3(0, 0, 20), d)).is_equal_approx(1.0 / 1.5, 0.01)
	assert_float(HollowRules.sight_rate(o, f, Vector3(0, 0, 21), d)).is_equal(0.0)
	# 60° off: side vision only (3× slower), and only within 10 m.
	var side := Vector3(sin(deg_to_rad(60)), 0, cos(deg_to_rad(60)))
	var t5 := lerpf(0.3, 1.5, 5.0 / 20.0)
	assert_float(HollowRules.sight_rate(o, f, side * 5, d)).is_equal_approx(1.0 / (t5 * 3.0), 0.01)
	assert_float(HollowRules.sight_rate(o, f, side * 11, d)).is_equal(0.0)
	# Behind: nothing.
	assert_float(HollowRules.sight_rate(o, f, Vector3(0, 0, -2), d)).is_equal(0.0)


func test_hear_rate() -> void:
	assert_float(HollowRules.hear_rate(&"walk", 2.0, d)).is_equal(0.4)
	assert_float(HollowRules.hear_rate(&"walk", 3.0, d)).is_equal(0.0)
	assert_float(HollowRules.hear_rate(&"jog", 5.5, d)).is_equal(1.2)
	assert_float(HollowRules.hear_rate(&"jog", 6.5, d)).is_equal(0.0)
	assert_float(HollowRules.hear_rate(&"sprint", 11.0, d)).is_equal(1.2)
	assert_float(HollowRules.hear_rate(&"action", 9.0, d)).is_equal(1.2)
	assert_float(HollowRules.hear_rate(&"", 0.5, d)).is_equal(0.0)
	# Walking up behind to backstab range (2.5 → 1.5 m at 1.5 m/s): under half.
	assert_float(HollowRules.hear_rate(&"walk", 2.0, d) * (1.0 / 1.5)).is_less(d.suspicious_at)


func test_parry_the_third_light_of_a_quick_string() -> void:
	var k := HollowAIData.new()
	k.parry_hits = 3
	k.parry_gap = 0.9
	k.parry_chance = 0.6
	# Third light, gaps 0.6 and 0.7: parried when the roll is under the chance.
	assert_bool(HollowRules.parry([1.0, 1.6], 2.3, k, 0.59)).is_true()
	assert_bool(HollowRules.parry([1.0, 1.6], 2.3, k, 0.61)).is_false()
	# The second light never is; a slow gap breaks the string.
	assert_bool(HollowRules.parry([1.6], 2.3, k, 0.0)).is_false()
	assert_bool(HollowRules.parry([0.0, 1.6], 2.3, k, 0.0)).is_false()
	assert_bool(HollowRules.parry([1.0, 1.6], 2.6, k, 0.0)).is_false()
	# Only the last parry_hits count: an old slow gap doesn't matter.
	assert_bool(HollowRules.parry([-5.0, 1.0, 1.6], 2.3, k, 0.0)).is_true()
	# Off by default (the hollow).
	assert_bool(HollowRules.parry([1.0, 1.6], 2.3, HollowAIData.new(), 0.0)).is_false()


func test_string_length() -> void:
	var w := PackedFloat32Array([0.3, 0.45, 0.25])
	assert_int(HollowRules.string_length(w, 3, 0.1)).is_equal(1)
	assert_int(HollowRules.string_length(w, 3, 0.5)).is_equal(2)
	assert_int(HollowRules.string_length(w, 3, 0.9)).is_equal(3)
	assert_int(HollowRules.string_length(PackedFloat32Array(), 3, 0.1)).is_equal(3)
	assert_int(HollowRules.string_length(w, 2, 0.9)).is_equal(2)
	# Seeded: the counts follow the weights.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := [0, 0, 0]
	for i in 2000:
		n[HollowRules.string_length(w, 3, rng.randf()) - 1] += 1
	assert_float(n[0] / 2000.0).is_between(0.26, 0.34)
	assert_float(n[1] / 2000.0).is_between(0.41, 0.49)
	assert_float(n[2] / 2000.0).is_between(0.21, 0.29)


func test_guard_counter_after_quick_blocks() -> void:
	var k := HollowAIData.new()
	k.counter_hits = 2
	k.counter_gap = 0.9
	k.counter_chance = 0.7
	# The second quick block: countered when the roll is under the chance.
	assert_bool(HollowRules.guard_counter([1.0], 1.6, k, 0.69)).is_true()
	assert_bool(HollowRules.guard_counter([1.0], 1.6, k, 0.71)).is_false()
	# One block never is; nor two slow ones.
	assert_bool(HollowRules.guard_counter([], 1.6, k, 0.0)).is_false()
	assert_bool(HollowRules.guard_counter([0.5], 1.6, k, 0.0)).is_false()
	# A third quick one gets another roll.
	assert_bool(HollowRules.guard_counter([0.2, 1.0], 1.6, k, 0.0)).is_true()
	# Off by default, and its own switch: parrying doesn't turn it on.
	k.counter_hits = 0
	k.parry_hits = 2
	assert_bool(HollowRules.guard_counter([1.0], 1.6, k, 0.0)).is_false()


func test_the_paladin_is_a_wall() -> void:
	var k: HollowAIData = load("res://data/enemy/paladin_ai.tres")
	var actions := ActionData.load_dir()
	for a in k.acts:
		for id in a.actions + ([a.alt] if a.alt != &"" else []):
			assert_bool(actions.has(id)).override_failure_message("no action %s" % id).is_true()
	# It counters and never parries; holding a guard brings the bash.
	assert_int(k.parry_hits).is_equal(0)
	assert_bool(actions.has(k.counter_action)).is_true()
	var w := HollowRules.weights(k.acts, B.CLOSE, {}, [], {k.turtle_act: k.turtle_mult})
	assert_float(w[k.acts.find(k.act(&"bash"))]).is_equal(75.0)
	# Readable: the bash starts in at least 0.4 s and leaves at least 0.7 s;
	# the counter starts at least 0.55 s after the block.
	var bash: ActionData = actions[&"paladin_bash"]
	assert_float(FrameData.startup(bash).x).is_greater_equal(0.4)
	assert_float(FrameData.recovery(bash)).is_greater_equal(0.7)
	assert_float(FrameData.startup(actions[k.counter_action]).x).is_greater_equal(0.55)


func test_flanked_behind_and_close() -> void:
	var p := HollowAIData.new()
	# Off by default (the hollow, the knight).
	assert_bool(HollowRules.flanked(180.0, 1.0, p)).is_false()
	p.flank_time = 0.5
	p.flank_angle = 100.0
	p.flank_range = 2.5
	assert_bool(HollowRules.flanked(150.0, 1.3, p)).is_true()
	assert_bool(HollowRules.flanked(100.0, 2.5, p)).is_true()
	# At its side, or out of reach: not.
	assert_bool(HollowRules.flanked(90.0, 1.3, p)).is_false()
	assert_bool(HollowRules.flanked(170.0, 2.6, p)).is_false()
