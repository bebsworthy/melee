extends GdUnitTestSuite
## The shields over plate arms (MEL-wzrk §4): no arm plate through the board,
## the fist on the grip bar, the tower shield carried upright.


func _model(loadout: String, shield: String) -> CharacterModel:
	var m: CharacterModel = auto_free(load("res://scenes/player/character_model.tscn").instantiate())
	add_child(m)
	for a: ArmorData in (load("res://data/loadouts/%s.tres" % loadout) as Loadout).armor:
		if a != null:
			m.dress_piece(a)
	m.equip(load("res://data/weapons/%s.tres" % shield), WeaponData.Hand.LEFT)
	var p := AnimationPlayer.new()
	m.add_child(p)
	m.setup_mixer(p)
	return m


## The body in its idle, the left arm as `clip` at `t`.
func _pose(m: CharacterModel, clip: StringName, t: float) -> void:
	var sk := m.skeleton
	var p := m.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p.play(&"ual2/Idle_Shield")
	p.seek(0.0, true)
	var anim := p.get_animation(clip)
	for path in Player.upper_body_tracks(sk, "clavicle_l"):
		var bone := String(path).get_slice(":", 1)
		var i := anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if i >= 0 and bone in ["clavicle_l", "upperarm_l", "lowerarm_l"]:
			sk.set_bone_pose_rotation(sk.find_bone(bone), anim.rotation_track_interpolate(i, t))
	# The shield follows its BoneAttachment3D a frame later.
	await get_tree().process_frame
	await get_tree().process_frame


func test_no_plate_goes_through_the_board() -> void:
	for armor: String in ["bare", "player", "paladin"]:
		for shield: String in ["heater_shield", "tower_shield"]:
			var m := _model(armor, shield)
			var clash := ShieldClash.new(m)
			assert_int(clash.verts).is_greater(100)
			var stance := StanceData.pick(&"sword", m.left_weapon.type)
			for at: Array in [[stance.arm_clip, stance.arm_time], [stance.guard_clip, stance.guard_hold_time],
					[stance.tuck_clip, stance.tuck_time]]:
				await _pose(m, at[0], at[1])
				var r := clash.sample()
				assert_float(r.depth).override_failure_message("%s arm through the %s in %s: %.0f mm (%s)" % [
					armor, shield, at[0], r.depth * 1000.0, r.bone]).is_less(0.005)
			# The check sees it: the same board 5 cm closer is hit by both plate arms.
			if armor != "bare":
				m.shield.translate_object_local(Vector3(0, 0, -0.05))
				assert_float(clash.sample().depth).is_greater(0.02)


func test_the_fist_closes_on_the_grip_bar() -> void:
	for shield: String in ["heater_shield", "tower_shield"]:
		var m := _model("bare", shield)
		await _pose(m, &"ual2/Idle_Shield", 0.0)
		var sk := m.skeleton
		var fist := Vector3.ZERO
		for f in ["index", "middle", "ring", "pinky"]:
			for j in ["01", "02", "03", "04_leaf"]:
				fist += sk.get_bone_global_pose(sk.find_bone("%s_%s_l" % [f, j])).origin / 16.0
		var bar := m.shield.find_child("Socket_Grip", true, false) as Node3D
		assert_float((sk.global_transform * fist).distance_to(bar.global_position)).is_less(0.015)


func test_the_tower_shield_is_carried_upright() -> void:
	var m := _model("bare", "tower_shield")
	var stance := StanceData.pick(&"sword", m.left_weapon.type)
	assert_str(String(stance.id)).is_equal("sword_tower_shield")
	await _pose(m, stance.arm_clip, stance.arm_time)
	var b := m.global_basis.inverse() * m.shield.global_basis
	assert_float(b.y.normalized().y).is_greater(0.95)
	# At the front left, its face outward.
	assert_float(b.z.normalized().x).is_greater(0.5)
	assert_float(b.z.normalized().z).is_greater(0.3)
