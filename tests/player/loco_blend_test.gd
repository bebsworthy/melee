extends GdUnitTestSuite


func test_interp_cycle_is_piecewise_linear_and_clamped() -> void:
	var speeds := PackedFloat32Array([2.0, 4.0, 8.0])
	var cycles := PackedFloat32Array([0.6, 1.0, 0.8])
	assert_float(LocoBlend.interp_cycle(speeds, cycles, 0.0)).is_equal_approx(0.6, 1e-5)
	assert_float(LocoBlend.interp_cycle(speeds, cycles, 3.0)).is_equal_approx(0.8, 1e-5)
	assert_float(LocoBlend.interp_cycle(speeds, cycles, 6.0)).is_equal_approx(0.9, 1e-5)
	assert_float(LocoBlend.interp_cycle(speeds, cycles, 20.0)).is_equal_approx(0.8, 1e-5)


## Real clips: the left foot passes the right once per cycle in each, and the
## phase found must be a point where the feet are level (crossing).
func test_foot_cross_phase_on_real_clips() -> void:
	var model: CharacterModel = auto_free(load("res://scenes/player/character_model.tscn").instantiate())
	add_child(model)
	var ual1: AnimationLibrary = load("res://assets/animations/UAL1_RM.glb")
	var custom := CharacterModel.custom_library()
	for clip in [&"Walk", &"Jog_Fwd", &"Sprint", &"Jog_Fwd_Soft", &"Jog_Fwd_LeanL_Soft", &"Jog_Fwd_LeanR_Soft"]:
		var anim := ual1.get_animation(clip) if ual1.has_animation(clip) else custom.get_animation(clip)
		assert_object(anim).override_failure_message("missing clip %s" % clip).is_not_null()
		var p := LocoBlend.foot_cross_phase(anim, model.skeleton)
		assert_float(p).is_between(0.0, 1.0)
		var tracks := {}
		var sk := model.skeleton
		for k in anim.get_track_count():
			var bone := sk.find_bone(String(anim.track_get_path(k)).get_slice(":", 1))
			if bone < 0: continue
			if not tracks.has(bone): tracks[bone] = [-1, -1]
			if anim.track_get_type(k) == Animation.TYPE_POSITION_3D: tracks[bone][0] = k
			elif anim.track_get_type(k) == Animation.TYPE_ROTATION_3D: tracks[bone][1] = k
		var t := p * anim.length
		var gap := LocoBlend._fk_z(anim, sk, tracks, sk.find_bone("foot_l"), t) \
				- LocoBlend._fk_z(anim, sk, tracks, sk.find_bone("foot_r"), t)
		assert_float(absf(gap)).override_failure_message("%s gap %.3f at phase %.2f" % [clip, gap, p]).is_less(0.12)
