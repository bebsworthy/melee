extends GdUnitTestSuite

const MODEL := "res://scenes/player/character_model.tscn"


func test_counterpart_names() -> void:
	assert_str(ClipMirror.counterpart("hand_l")).is_equal("hand_r")
	assert_str(ClipMirror.counterpart("upperarm_r")).is_equal("upperarm_l")
	assert_str(ClipMirror.counterpart("spine_02")).is_equal("spine_02")


func test_mirrored_left_hand_follows_the_right_hand_reflected() -> void:
	var model: CharacterModel = auto_free(load(MODEL).instantiate())
	add_child(model)
	var ap: AnimationPlayer = auto_free(AnimationPlayer.new())
	add_child(ap)
	model.setup_mixer(ap)
	var sk := model.skeleton
	var src := ap.get_animation(&"ual1/Sword_Exit")
	var mir := ap.get_animation(&"mirror/Sword_Exit")
	assert_float(mir.length).is_equal_approx(src.length, 0.001)
	var ts := LocoBlend.bone_tracks(src, sk)
	var tm := LocoBlend.bone_tracks(mir, sk)
	var hl := sk.find_bone("hand_l")
	var hr := sk.find_bone("hand_r")
	var spine := sk.find_bone("spine_03")
	for t in [0.0, 0.33, 0.5, 0.67, 1.0]:
		var g := ClipMirror.pose(src, sk, ts, t)
		var gm := ClipMirror.pose(mir, sk, tm, t)
		var want := g[hr].origin
		want.x = -want.x
		assert_vector(gm[hl].origin).is_equal_approx(want, Vector3.ONE * 0.005)
		# A centre bone mirrors onto itself.
		var sw := g[spine].origin
		sw.x = -sw.x
		assert_vector(gm[spine].origin).is_equal_approx(sw, Vector3.ONE * 0.005)
