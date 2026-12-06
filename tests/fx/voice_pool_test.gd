extends GdUnitTestSuite


func test_burst_never_exceeds_the_cap() -> void:
	var pool := VoicePool.new(20)
	# A 20-hit burst, each hit: a flesh hit, a block-ish clank, a whoosh and
	# two footsteps, 30 ms apart, all long sounds.
	for k in 20:
		var now := k * 0.03
		pool.allocate(&"hit_flesh", 4, 3, now, 1.0)
		pool.allocate(&"block", 3, 3, now, 1.0)
		pool.allocate(&"swing", 1, 3, now, 1.0)
		pool.allocate(&"footstep", 0, 4, now, 1.0)
		pool.allocate(&"footstep", 0, 4, now, 1.0)
		assert_int(pool.count()).is_less_equal(20)
		assert_int(pool.count(&"hit_flesh")).is_less_equal(3)
		assert_int(pool.count(&"footstep")).is_less_equal(4)


func test_per_event_limit_replaces_the_oldest() -> void:
	var pool := VoicePool.new(8)
	var a := pool.allocate(&"hit", 4, 2, 0.0, 1.0)
	var b := pool.allocate(&"hit", 4, 2, 0.1, 1.0)
	var c := pool.allocate(&"hit", 4, 2, 0.2, 1.0)
	assert_int(c).is_equal(a)
	assert_int(pool.count(&"hit")).is_equal(2)
	assert_int(b).is_not_equal(a)


func test_full_pool_steals_lower_priority_only() -> void:
	var pool := VoicePool.new(2)
	pool.allocate(&"step", 0, 4, 0.0, 1.0)
	pool.allocate(&"swing", 1, 4, 0.1, 1.0)
	# A deflect steals the footstep (lowest priority).
	var d := pool.allocate(&"deflect", 7, 2, 0.2, 1.0)
	assert_int(d).is_equal(0)
	assert_str(String(pool.voices[0].id)).is_equal("deflect")
	# Another footstep can't steal anything above it: dropped.
	assert_int(pool.allocate(&"step", 0, 4, 0.3, 1.0)).is_equal(-1)


func test_ended_voices_are_freed() -> void:
	var pool := VoicePool.new(1)
	pool.allocate(&"a", 0, 1, 0.0, 0.5)
	assert_int(pool.allocate(&"b", 0, 1, 0.4, 0.5)).is_equal(0)  # steals (same priority)
	assert_str(String(pool.voices[0].id)).is_equal("b")
	pool.tick(1.0)
	assert_int(pool.count()).is_equal(0)
