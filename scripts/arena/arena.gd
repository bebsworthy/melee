## Playground: greybox arena with the player, three training dummies, orbit camera, debug
## overlay (F1 / View) and tuning panel (F4 / Menu).
## Click to capture the mouse, Esc to release it.
##
## Headless smoke: godot --headless --path . res://scenes/arena/arena.tscn -- --smoke
##   drives the player with scripted input (run, sprint, turn, stop) and checks
##   speeds, stamina drain/regen, turning, floor contact, the camera arm, and
##   walking up the stairs and the ramp; then rolls, backstep, buffer, time
##   controls, attacks on the dummy (hits, chain, heavy, hitstop, cancels) and
##   lock-on (acquire, camera, strafe, switch, attack snap / warp, release),
##   then defense against the attacking dummy (flinch, block, deflect, guard
##   break, knockdown, roll i-frames, combo escape, heal, death and respawn).
##   Hit grids: -- --hitgrid [--turn|--close|--footslide [--free]].
##   Add --shots=/abs/dir (windowed run, no --headless) to save a PNG at each stage.
extends Node3D

@onready var player: Player = $Player
@onready var rig: CameraRig = $CameraRig
@onready var dummy: TrainingDummy = $Dummy
@onready var dummy2: TrainingDummy = $Dummy2
@onready var dummy3: TrainingDummy = $Dummy3
@onready var hollow: Hollow = $Hollow
@onready var knight: Hollow = $Knight
@onready var paladin: Hollow = $Paladin
## The enemies with a brain.
@onready var enemies: Array[Hollow] = [hollow, knight, paladin]
## F8 cycles the player through these loadouts.
const GEAR: Array[StringName] = [&"player", &"paladin", &"bare"]

var overlay: DebugOverlay
var input_bar: InputBar
var panel: TuningPanel
var feedback: HitFeedback
var hud: Hud


## Context-attack smoke: sprint attacks start this far (m) from the dummy;
## the roll and backstep start this far in front of it.
const RUN_TRIGGER := 2.4
const ROLL_FROM := 4.2
const BACKSTEP_FROM := 1.3


func _ready() -> void:
	overlay = DebugOverlay.new()
	overlay.player = player
	overlay.rig = rig
	add_child(overlay)
	input_bar = InputBar.new()
	input_bar.player = player
	add_child(input_bar)
	panel = TuningPanel.new()
	# Sound and effects (Phase 11): pooled players and bursts, and each
	# character's own (trail, whoosh, footsteps, falls).
	add_child(Sfx.new())
	add_child(Vfx.new())
	for a in [player, dummy, dummy2, dummy3, hollow, knight, paladin]:
		ActorFx.attach(a)
	# Foot IK and head look-at (Phase 12): the player and the enemies.
	for a in [player, hollow, knight, paladin]:
		BodyIK.attach(a)
	feedback = HitFeedback.new()
	feedback.rig = rig
	add_child(feedback)
	player.hit_landed.connect(feedback.play)
	for d in [dummy, dummy2, dummy3]:
		d.target = player
		d.hit_landed.connect(feedback.play)
	# The right-hand dummy swings back (F5 toggles); scripted runs start it off.
	var scripted := "--smoke" in OS.get_cmdline_user_args() or "--hitgrid" in OS.get_cmdline_user_args() \
			or "--footik" in OS.get_cmdline_user_args()
	dummy.attacks_enabled = not scripted
	rig.auto_enabled = not scripted  # on again in _smoke_camera
	# The hollow (Phase 10) fights on the navmesh baked from the level. Scripted
	# runs take it out of the scene until their hollow section.
	_bake_navmesh()
	# The knight (Phase 16) and the paladin (MEL-wzrk) likewise.
	for e in enemies:
		e.set_target(player)
		e.hit_landed.connect(feedback.play)
		if scripted:
			e.active = false
			remove_child(e)
	overlay.enemies = enemies
	hud = Hud.new()
	hud.player = player
	hud.dummy = dummy
	add_child(hud)
	var ids := player.actions.keys()
	ids.sort()
	panel.resources = [player.tuning, player.crit, player.armor_tuning, rig.tuning, feedback.tuning, Vfx.main.tuning,
		(player.get_node(^"IK") as BodyIK).tuning, Sfx.main.library, hollow.ai_data, knight.ai_data,
		paladin.ai_data, hollow.body_tuning, paladin.body_tuning]
	for e in Sfx.main.library.events:
		panel.resources.append(e)
	if Sfx.main.overrides != null:
		panel.resources.append(Sfx.main.overrides)
		for e in Sfx.main.overrides.events:
			panel.resources.append(e)
	for act in hollow.ai_data.acts + knight.ai_data.acts + paladin.ai_data.acts:
		panel.resources.append(act)
	for id in ["sword_shield", "sword_tower_shield", "sword"]:
		panel.resources.append(StanceData.load_id(id))
	for id in ids:
		panel.resources.append(player.actions[id])
	for g in GEAR:
		var w: WeaponData = (load("res://data/loadouts/%s.tres" % g) as Loadout).held(WeaponData.Hand.RIGHT)
		if not panel.resources.has(w):
			panel.resources.append(w)
	add_child(panel)
	add_child(TimeControls.new())
	panel.opened_changed.connect(_on_panel_opened)
	if "--only=gear" in OS.get_cmdline_user_args():
		_smoke_gear_run()
	elif "--smoke" in OS.get_cmdline_user_args():
		_smoke()
	elif "--hitgrid" in OS.get_cmdline_user_args():
		_hitgrid()
	elif "--footik" in OS.get_cmdline_user_args():
		_footik()


func _on_panel_opened(open: bool) -> void:
	player.input_enabled = not open
	rig.input_enabled = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_dummy_attack"):
		dummy.attacks_enabled = not dummy.attacks_enabled
	if event.is_action_pressed(&"debug_hollow_act"):
		# F6: the nearest enemy's next decision is this act (cycles through
		# its table).
		var e := _nearest_enemy()
		if e != null:
			var acts := e.ai_data.acts
			var i := acts.find(e.ai_data.act(e.ai.forced))
			e.ai.forced = acts[(i + 1) % acts.size()].id
	if event.is_action_pressed(&"debug_gear"):
		_next_gear()
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not panel.is_open \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


## F8: the player's next gear set.
func _next_gear() -> bool:
	var i := GEAR.find(player.loadout.id)
	return player.set_loadout(load("res://data/loadouts/%s.tres" % GEAR[(i + 1) % GEAR.size()]))


func _nearest_enemy() -> Hollow:
	var best: Hollow = null
	for e in enemies:
		if e.is_inside_tree() and (best == null or _flat_dist(e) < _flat_dist(best)):
			best = e
	return best


## Navmesh for the hollow, baked once from the level's static colliders
## (the CSG greybox) at start.
func _bake_navmesh() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_BOTH
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"nav_source"
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	$Geometry.add_to_group(&"nav_source")
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	add_child(region)
	# Deferred: the CSG shapes build their meshes after entering the tree.
	region.bake_navigation_mesh.call_deferred(false)


# --- headless smoke -------------------------------------------------------------

## The loadout's armor, taken off for the bare checks.
var _worn: Array[ArmorData] = []


## Every check but the armor and gear ones measures the rules without armor:
## a bare body at a medium load, whose tier scales are all 1.
func _wear_ballast() -> void:
	_worn = player.loadout.armor.duplicate()
	var ballast := ArmorData.new()
	ballast.weight = player.armor_tuning.equip_load_max * player.armor_tuning.light_below
	player.set_armor([ballast])


## `--smoke --only=gear`: the gear sets and the paladin (MEL-wzrk), in a run of
## their own: the full one is close to the test script's time limit.
func _smoke_gear_run() -> void:
	var fails := PackedStringArray()
	_wear_ballast()
	await _wait(0.5)
	var gear := await _smoke_gear(fails)
	var pal := await _smoke_paladin(fails)
	var chip := await _smoke_block_kill(fails)
	var ups := await _smoke_getups(fails)
	if fails.is_empty():
		print("SMOKE_OK arena gear: %s %s %s %s" % [gear, pal, chip, ups])
	else:
		print("SMOKE_FAIL arena gear: " + "; ".join(fails))
	await _quiet()
	get_tree().quit(0 if fails.is_empty() else 1)


func _smoke() -> void:
	var t := player.tuning
	var fails := PackedStringArray()
	_wear_ballast()
	await _wait(0.5)
	if not player.is_on_floor():
		fails.append("not on floor after spawn (y=%.2f)" % player.global_position.y)
	var start := player.global_position

	player.input_override = {"move": Vector2(0, -1)}  # stick up; camera behind → +Z
	await _wait(1.2)
	await _shot("1_run")
	var run := _hspeed()
	if absf(run - t.run_speed) > 0.15:
		fails.append("run speed %.2f, want %.2f" % [run, t.run_speed])
	if player.global_position.z - start.z < 3.0:
		fails.append("did not run forward (+Z): moved %.2f" % (player.global_position.z - start.z))

	player.input_override = {"move": Vector2(0, -1), "roll": true}
	await _wait(1.0)
	await _shot("2_sprint")
	var sprint := _hspeed()
	if not player.sprinting or absf(sprint - t.sprint_speed) > 0.2:
		fails.append("sprint %s at %.2f, want %.2f" % [player.sprinting, sprint, t.sprint_speed])
	var drained := player.stamina.value
	if drained > t.stamina_max - 5.0:
		fails.append("sprint did not drain stamina (%.1f)" % drained)

	# Let go of the stick mid-sprint: skid, not an instant stop.
	player.input_override = {"move": Vector2.ZERO, "roll": true}
	await _wait(0.15)
	await _shot("2a_skid")
	var skidding := player.is_skidding()
	var skid_speed := _hspeed()
	if not skidding or skid_speed < 1.0:
		fails.append("no sprint-stop skid (skidding %s, %.2f m/s)" % [skidding, skid_speed])
	await _wait(1.3)
	if player.is_skidding() or _hspeed() > 0.05:
		fails.append("skid did not end (%.2f m/s)" % _hspeed())
	# Let go of button and stick "together" (button ~0.1 s first): still a skid.
	player.input_override = {"move": Vector2(0, -1), "roll": true}
	await _wait(0.8)
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(0.1)
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.1)
	if not player.is_skidding():
		fails.append("release button + stick together: no skid (%.2f m/s)" % _hspeed())
	await _wait(1.3)
	# Stopping from a jog takes a beat (stop_time), not one frame.
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(0.8)
	player.input_override = {"move": Vector2.ZERO}
	await _wait(player.tuning.stop_time * 0.4)
	var jog_stop := _hspeed()
	if jog_stop < 0.5 or player.is_skidding():
		fails.append("jog stop abrupt or skidding (%.2f m/s after %.2f s)" % [jog_stop, player.tuning.stop_time * 0.4])
	await _wait(0.5)
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(0.6)

	player.input_override = {"move": Vector2(1, 0)}  # stick right → camera right = -X
	await _wait(0.12)
	var lean := player.lean  # turning right → banked jog leans right (negative)
	await _shot("3a_lean")
	if lean > -0.3:
		fails.append("no right lean while turning right (lean %.2f)" % lean)
	await _wait(0.68)
	await _shot("3_turn")
	if absf(angle_difference(player.rotation.y, -PI / 2.0)) > 0.1:
		fails.append("turn: yaw %.2f, want %.2f" % [player.rotation.y, -PI / 2.0])
	if player.stamina.value <= drained:
		fails.append("stamina did not regen after sprint (%.1f)" % player.stamina.value)

	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.5)
	await _shot("4_stop")
	if _hspeed() > 0.05:
		fails.append("did not stop (%.2f m/s)" % _hspeed())
	var arm := rig.arm.get_hit_length()
	if arm < 1.0:
		fails.append("camera arm collapsed (%.2f m)" % arm)

	var roll := await _smoke_actions(start, fails)
	var combat := await _smoke_combat(fails)
	var context := await _smoke_context(fails)
	var lock := await _smoke_lock(fails)
	var defense := await _smoke_defense(fails)
	var charge := await _smoke_charge(fails)
	var crit := await _smoke_crit(fails)
	var hol := await _smoke_hollow(fails)
	var kn := await _smoke_knight(fails)
	var fx := await _smoke_fx(fails)
	var ik := await _smoke_ik(fails)
	var stance := await _smoke_stance(fails)
	var shield := await _smoke_shield(fails)
	var inputs := await _smoke_inputs(fails)
	var jump := await _smoke_jump(fails)
	var armor := await _smoke_armor(fails)
	var cam := await _smoke_camera(fails)
	var vox := await _smoke_voices(fails)

	# Walk (slowest tier, least momentum) up the stairs and the ramp: the top
	# must be reachable without a lip blocking the capsule.
	var stairs_y := await _climb(Vector3(-15, 0, -9), 5.0, "5_stairs")
	if stairs_y < 1.9:
		fails.append("walk up stairs stopped at y=%.2f z=%.2f" % [stairs_y, player.global_position.z])
	var ramp_y := await _climb(Vector3(15, 0, -12), 6.0, "6_ramp")
	if ramp_y < 1.9:
		fails.append("walk up ramp stopped at y=%.2f z=%.2f" % [ramp_y, player.global_position.z])

	if fails.is_empty():
		print("SMOKE_OK arena run=%.2f sprint=%.2f skid=%.2f lean=%.2f stamina_after_sprint=%.0f arm=%.2f %s %s stairs_y=%.2f ramp_y=%.2f" % [
			run, sprint, skid_speed, lean, drained, arm, roll, combat + " " + context + " " + lock + " " + defense + " " + charge + " " + crit + " " + hol + " " + kn + " " + fx + " " + ik + " " + stance + " " + shield + " " + inputs + " " + jump + " " + armor + " " + cam + " " + vox,
			stairs_y, ramp_y])
	else:
		print("SMOKE_FAIL arena: " + "; ".join(fails))
	await _quiet()
	get_tree().quit(0 if fails.is_empty() else 1)


## Roll (distance, duration, i-frames, stamina), backstep, a buffered roll
## chain and a roll out of a sprint-stop skid. Returns a summary for SMOKE_OK.
func _smoke_actions(at: Vector3, fails: PackedStringArray) -> String:
	var ra := player.action(&"roll")
	await _reset(at)
	player.stamina.value = player.stamina.max_value
	# Tap roll with the stick up (camera behind → +Z), let go once it starts.
	var r := await _tap_and_track(Vector2(0, -1), &"roll")
	await _shot("7_roll")
	if absf(r.dist - ra.distance) > 0.3 or r.dir.z < 0.9:
		fails.append("roll moved %.2f m along %s, want %.2f along +Z" % [r.dist, r.dir, ra.distance])
	if absf(r.time - ra.duration) > 0.05:
		fails.append("roll lasted %.2f s, want %.2f" % [r.time, ra.duration])
	if not r.iframes_at_start or absf(r.iframe_time - ra.iframes_end) > 0.05:
		fails.append("roll i-frames start %s, %.2f s, want 0..%.2f" % [r.iframes_at_start, r.iframe_time, ra.iframes_end])
	var roll_cost := ra.stamina_cost * player.guard_data().move_cost_scale  # the shield in hand: × 1.15
	if absf(r.stamina_spent - roll_cost) > 0.5:
		fails.append("roll cost %.1f stamina, want %.1f" % [r.stamina_spent, roll_cost])

	await _reset(at)
	var b := await _tap_and_track(Vector2.ZERO, &"backstep")
	var bd := player.action(&"backstep").distance
	if b.dir.z > -0.9 or absf(b.dist - bd) > 0.3:
		fails.append("backstep moved %.2f m along %s, want %.2f back (-Z)" % [b.dist, b.dir, bd])

	# Press roll again late in the first roll: the buffer chains it.
	await _reset(at)
	var started := [0]
	var count := func(_id: StringName) -> void: started[0] += 1
	player.action_started.connect(count)
	_tap(Vector2(0, -1))
	await _wait(ra.duration - 0.15)
	_tap(Vector2(0, -1))
	await _wait(0.3)
	player.action_started.disconnect(count)
	if started[0] != 2 or not player.is_action(&"roll"):
		fails.append("buffered roll did not chain (%d actions, in %s)" % [started[0], player.current_action()])
	await _wait(1.0)

	# Roll out of a sprint-stop skid (cancel_roll window).
	await _reset(at)
	player.input_override = {"move": Vector2(0, -1), "roll": true}
	await _wait(1.0)
	player.input_override = {"move": Vector2.ZERO, "roll": false}
	await _wait(0.15)
	var skid := player.is_skidding()
	_tap(Vector2.ZERO)
	await _wait(0.12)
	if not skid or not player.is_action(&"backstep"):
		fails.append("no backstep out of the skid (skid %s, now %s)" % [skid, player.current_action()])
	await _wait(1.0)

	# Real key events (not input_override) in slow-mo: a quick tap still
	# backsteps (stick neutral).
	Engine.time_scale = 0.25
	await _reset(at)
	player.stamina.value = player.stamina.max_value
	player.input_override = null
	_key_event(&"roll_sprint", true)
	await _wait_real(0.12)
	_key_event(&"roll_sprint", false)
	await _wait_real(0.1)
	if not player.is_action(&"backstep"):
		fails.append("slow-mo tap did not backstep (%s; %s)" % [player.current_action(), player.press_log])
	Engine.time_scale = 1.0
	await _wait(1.0)

	# F3 pauses and resumes; "." steps one tick while paused.
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(0.5)
	_key_event(&"debug_pause", true)
	_key_event(&"debug_pause", false)
	await _wait_real(0.1)
	var paused := get_tree().paused
	var p0 := player.global_position
	await _wait_real(0.1)
	var still := player.global_position.distance_to(p0)
	_key_event(&"debug_step", true)
	_key_event(&"debug_step", false)
	await _wait_real(0.1)
	var stepped := player.global_position.distance_to(p0)
	var paused_after_step := get_tree().paused
	_key_event(&"debug_pause", true)
	_key_event(&"debug_pause", false)
	await _wait_real(0.1)
	if not paused or still > 1e-4 or stepped < 0.01 or stepped > 0.2 or not paused_after_step \
			or get_tree().paused:
		fails.append("pause/step: paused %s, moved %.3f while paused, step moved %.3f, paused after step %s, resumed %s" % [
			paused, still, stepped, paused_after_step, not get_tree().paused])
	get_tree().paused = false
	player.input_override = {"move": Vector2.ZERO}
	return "roll=%.2fm/%.2fs iframes=%.2f backstep=%.2fm" % [r.dist, r.time, r.iframe_time, b.dist]


## Attacks on the dummy from 1.3 m in front of it: one light hit (damage, one
## hit per swing), the light chain A → B → C, a heavy (stagger, hitstop that
## freezes the player), and a roll out of a light's recovery.
func _smoke_combat(fails: PackedStringArray) -> String:
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	var at := dummy.global_position + front * 1.3
	var face := atan2(-front.x, -front.z)
	var la := player.action(&"light_a")

	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	_press(&"light")
	await _wait(1.0)
	await _shot("8_light")
	if dummy.hits != 1 or absf(dummy.hp - (dummy.max_hp - la.damage)) > 0.01:
		fails.append("light: dummy hits %d, hp %.0f (want 1, %.0f)" % [dummy.hits, dummy.hp, dummy.max_hp - la.damage])
	var light_hits := dummy.hits

	# Chain: each press lands inside the previous attack's chain window.
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	var ids: Array[StringName] = []
	var log_id := func(id: StringName) -> void: ids.append(id)
	player.action_started.connect(log_id)
	_press(&"light")
	await _wait(0.45)
	_press(&"light")
	await _wait(0.5)
	_press(&"light")
	await _wait(1.8)
	player.action_started.disconnect(log_id)
	if ids != [&"light_a", &"light_b", &"light_c"] or dummy.hits != 3:
		fails.append("chain: actions %s, dummy hits %d (want light_a/b/c, 3)" % [ids, dummy.hits])
	var chain_hits := dummy.hits

	# Heavy: a stagger on its feet (no knockdown).
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	await _press(&"heavy")
	var stood := [false]
	await _until(func() -> bool:
		stood[0] = stood[0] or dummy.reaction == dummy.heavy_stagger
		return dummy.hits > 0 and player.state == Player.State.LOCO, 3.0)
	if not stood[0] or dummy.is_down():
		fails.append("heavy: dummy staggered %s, down %s (want a stagger on its feet)" % [stood[0],
			dummy.is_down()])
	await _wait(0.6)

	# Charged heavy: knockdown, and hitstop freezes the player's clock and body.
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	player.input_override = {"heavy": true}
	var frozen_ok := false
	var stop_seen := 0.0
	var staggered := false
	for i in 150:
		await get_tree().physics_frame
		if player.is_action(&"heavy_charged"):
			player.input_override = {}
		if player.hitstop > 0.0 and not frozen_ok:
			stop_seen = player.hitstop
			var t0 := player.runner.t
			await get_tree().physics_frame
			frozen_ok = is_equal_approx(player.runner.t, t0)
		staggered = staggered or dummy.reaction == dummy.knockdown
	await _shot("9_heavy")
	if dummy.hits != 1 or not staggered or not frozen_ok:
		fails.append("charged heavy: dummy hits %d, knocked down %s, hitstop %.3f froze clock %s" % [
			dummy.hits, staggered, stop_seen, frozen_ok])
	# Knocked down: it stays down, kips up, then is back to idle.
	var got_up := false
	for i in 150:
		await get_tree().physics_frame
		if not got_up and dummy.reaction == dummy.knockdown_getup:
			got_up = true
			await _wait(0.1)
			await _shot("9b_kipup")
	await _wait(0.4)
	if not got_up or dummy.reaction != &"":
		fails.append("knockdown: kip-up seen %s, now %s (want idle)" % [got_up, dummy.reaction])

	# Hits during the kip-up interrupt it; a killing one falls at once.
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	player.input_override = {"heavy": true}
	for i in 300:
		await get_tree().physics_frame
		if player.is_action(&"heavy_charged"):
			player.input_override = {}
		if dummy.reaction == dummy.knockdown_getup:
			break
	var poke := HitEvent.new()
	poke.damage = 1.0
	poke.direction = -front
	dummy.take_hit(poke)
	if dummy.reaction == dummy.knockdown_getup:
		fails.append("light hit during kip-up: no reaction")
	dummy.hp = 1.0
	var ev := HitEvent.new()
	ev.damage = 5.0
	dummy.take_hit(ev)
	if dummy.reaction != dummy.death:
		fails.append("killed during kip-up: reaction %s, want %s" % [dummy.reaction, dummy.death])
	await _wait(0.5)

	# Death: stays down, then gets up refilled (short respawn for the test).
	await _reset(at, face)
	dummy.reset()
	var respawn := dummy.respawn_time
	dummy.respawn_time = 0.5
	dummy.hp = 5.0
	_press(&"light")
	await _wait(1.0)
	var died := dummy.is_dead() and dummy.reaction == dummy.death
	var rose := false
	for i in 240:
		await get_tree().physics_frame
		rose = rose or (dummy.reaction == dummy.death_getup and dummy.hp == dummy.max_hp)
	await _wait(1.8)
	dummy.respawn_time = respawn
	if not died or not rose or dummy.reaction != &"":
		fails.append("death: died %s, got up refilled %s, now %s (want idle)" % [died, rose, dummy.reaction])

	# Roll out of a light's recovery (cancel_roll window), not during the swing.
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	_press(&"light")
	await _wait(0.45)
	_tap(Vector2(0, 1))  # stick back: roll away; buffered until cancel_roll opens
	await _wait(0.05)
	var early := player.current_action()
	await _wait(la.cancel_roll_start - 0.5 + 0.12)
	if early == null or early.id != &"light_a" or not player.is_action(&"roll"):
		fails.append("roll cancel: at 0.5 s in %s (want light_a), after cancel_roll opens in %s (want roll); last press: %s" % [
			early.id if early else &"-", player.current_action().id if player.current_action() else &"-",
			player.press_log])
	await _wait(1.0)
	player.input_override = {"move": Vector2.ZERO}
	dummy.reset()
	# Hit jolt: the head snaps toward the push, then springs back.
	dummy.reset()
	await _wait(0.5)
	var sk := dummy.model.skeleton
	var head := sk.find_bone(&"Head")
	# Modified poses are only readable while the skeleton reports its update.
	var seen := {"head": Vector3.ZERO}
	var grab := func() -> void: seen.head = sk.global_transform * sk.get_bone_global_pose(head).origin
	sk.skeleton_updated.connect(grab)
	await get_tree().process_frame
	await get_tree().process_frame
	var h0: Vector3 = seen.head
	var push := -front
	dummy.jolt.kick(push, 0.4)
	await get_tree().process_frame
	await get_tree().process_frame
	var snap: float = (seen.head - h0).dot(push)
	await _wait(0.8)
	var back: float = (seen.head - h0).length()
	sk.skeleton_updated.disconnect(grab)
	if snap < 0.1 or back > 0.03:
		fails.append("hit jolt: head moved %.2f m toward the push (want > 0.1), %.2f m off after 0.8 s" % [snap, back])
	return "light_hits=%d chain_hits=%d heavy_hitstop=%.2f jolt=%.2fm" % [light_hits, chain_hits,
		stop_seen, snap]


## Context attacks (Phase 7) on the dummy: sprint + light = run_light (and
## heavy = run_heavy); a light one tick after letting go of sprint is a plain
## light_a (no grace); light pressed during a roll fires roll_light when the
## roll's attack window opens, then chains into light_b; a light after a
## backstep is backstep_light. Each context attack must hit.
func _smoke_context(fails: PackedStringArray) -> String:
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	var face := atan2(-front.x, -front.z)
	var ids: Array[StringName] = []
	var log_id := func(id: StringName) -> void: ids.append(id)
	player.action_started.connect(log_id)
	var out := PackedStringArray()

	# Running attacks: sprint at the dummy, attack from run_trigger m.
	for button: StringName in [&"light", &"heavy"]:
		var want := &"run_light" if button == &"light" else &"run_heavy"
		await _reset(dummy.global_position + front * 9.0, face)
		dummy.reset()
		player.stamina.value = player.stamina.max_value
		ids.clear()
		player.input_override = {"move": Vector2(0, -1), "roll": true}
		await _until(func() -> bool: return _flat_dist(dummy) < RUN_TRIGGER, 3.0)
		var ready := player.run_attack_ready()
		player.input_override = {"move": Vector2(0, -1), "roll": true, button: true}
		await get_tree().physics_frame
		await get_tree().physics_frame
		player.input_override = {"move": Vector2.ZERO}
		var hit_d := [-1.0]
		await _until(func() -> bool:
			if dummy.hits > 0 and hit_d[0] < 0.0:
				hit_d[0] = _flat_dist(dummy)
			return not player.is_action(want) and ids.size() > 0, 3.0)
		await _shot("10_" + want)
		if not ready or ids.is_empty() or ids[0] != want or dummy.hits != 1:
			fails.append("%s: ready %s, actions %s, dummy hits %d (want %s, 1)" % [
				want, ready, ids, dummy.hits, want])
		out.append("%s_hit_at=%.2fm" % [want, hit_d[0]])
		await _wait(0.5)

	# No grace: let go of sprint (stick held), attack on the next tick.
	await _reset(dummy.global_position + front * 12.0 + dummy.global_basis.x * 4.0, face)
	player.stamina.value = player.stamina.max_value
	ids.clear()
	player.input_override = {"move": Vector2(0, -1), "roll": true}
	await _wait(1.0)
	player.input_override = {"move": Vector2(0, -1)}
	await get_tree().physics_frame
	player.input_override = {"move": Vector2(0, -1), "light": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	await _wait(1.2)
	if ids.is_empty() or ids[0] != &"light_a":
		fails.append("sprint released then light: %s (want light_a, grace 0)" % [ids])

	# Locked on, sprinting straight at the target: run_light, and the warp
	# never stretches it (warp_can_stretch off).
	await _reset(dummy.global_position + front * 9.0, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	await _tick_input({"lock": true})
	var locked := player.lock_target == dummy
	ids.clear()
	player.input_override = {"move": Vector2(0, -1), "roll": true}
	await _until(func() -> bool: return _flat_dist(dummy) < RUN_TRIGGER, 3.0)
	player.input_override = {"move": Vector2(0, -1), "roll": true, "light": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	var max_warp := [0.0]
	await _until(func() -> bool:
		if player.is_action(&"run_light"):
			max_warp[0] = maxf(max_warp[0], player.warp)
		return not player.is_action(&"run_light") and ids.size() > 0, 3.0)
	if not locked or ids.is_empty() or ids[0] != &"run_light" or dummy.hits != 1 \
			or max_warp[0] > 1.0:
		fails.append("locked run_light: locked %s, actions %s, hits %d, max warp %.2f (want run_light, 1, <= 1)" % [
			locked, ids, dummy.hits, max_warp[0]])
	await _wait(0.5)

	# Locked on, sprinting round the target (sideways): a plain light_a.
	await _reset(dummy.global_position + front * 5.0, face)
	player.stamina.value = player.stamina.max_value
	if player.lock_target == null:
		await _tick_input({"lock": true})
	ids.clear()
	player.input_override = {"move": Vector2(1, 0), "roll": true}
	await _wait(0.8)
	var heading := player.run_heading_to_target()
	player.input_override = {"move": Vector2(1, 0), "roll": true, "light": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return player.state == Player.State.LOCO and ids.size() > 0, 3.0)
	if ids.is_empty() or ids[0] != &"light_a" or heading <= player.tuning.run_attack_lock_cone:
		fails.append("locked circling sprint + light: %s at %.0f° (want light_a, > %.0f°)" % [
			ids, heading, player.tuning.run_attack_lock_cone])
	out.append("circling=%.0f°" % heading)
	if player.lock_target != null:
		await _tick_input({"lock": true})
	await _wait(0.5)

	# Rolling attack, then the chain continues at light_b.
	var roll := player.action(&"roll")
	await _reset(dummy.global_position + front * ROLL_FROM, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	ids.clear()
	_tap(Vector2(0, -1))
	await _until(func() -> bool: return player.is_action(&"roll"), 0.5)
	var c0 := player.clock
	await _wait(0.4)
	await _press(&"light")
	var early := player.current_action()
	await _until(func() -> bool: return player.is_action(&"roll_light"), 1.0)
	var fired_at := player.clock - c0
	await _wait(0.35)
	await _press(&"light")
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if early == null or early.id != &"roll" or ids != [&"roll", &"roll_light", &"light_b"] \
			or dummy.hits != 2:
		fails.append("rolling attack: in %s after the press, actions %s, dummy hits %d (want roll, roll/roll_light/light_b, 2)" % [
			early.id if early else &"-", ids, dummy.hits])
	out.append("roll_light_after=%.2fs" % fired_at)
	if absf(fired_at - roll.attack_cancel_start) > 0.04:
		fails.append("roll_light started %.2f s into the roll, want %.2f" % [fired_at,
			roll.attack_cancel_start])

	# Backstep attack.
	await _reset(dummy.global_position + front * BACKSTEP_FROM, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	ids.clear()
	_tap(Vector2.ZERO)
	await _until(func() -> bool: return player.is_action(&"backstep"), 0.5)
	await _wait(0.15)
	await _press(&"light")
	var hit_d := [-1.0]
	await _until(func() -> bool:
		if dummy.hits > 0 and hit_d[0] < 0.0:
			hit_d[0] = _flat_dist(dummy)
		return player.state == Player.State.LOCO, 3.0)
	if ids != [&"backstep", &"backstep_light"] or dummy.hits != 1:
		fails.append("backstep attack: actions %s, dummy hits %d (want backstep/backstep_light, 1)" % [
			ids, dummy.hits])
	out.append("backstep_light_hit_at=%.2fm" % hit_d[0])

	player.action_started.disconnect(log_id)
	player.input_override = {"move": Vector2.ZERO}
	dummy.reset()
	return " ".join(out)


## Debug: attacks the dummy from a grid of distances and angles and prints the
## hits per attack (-- --hitgrid, headless).
func _hitgrid() -> void:
	await _wait(0.5)
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	if "--close" in OS.get_cmdline_user_args():
		# Standing still against the dummy (bodies touching), dummy slightly
		# off-centre: the play-log misses #8-20 (0.70 m, -9°).
		for ang in [-180, -90, -60, -30, -20, -9, 0, 9, 20, 30, 60, 90]:
			var row := PackedStringArray()
			for d in [0.62, 0.7, 0.8, 0.9]:
				# Placed in front of the dummy, facing ang° off the line to it.
				var dir: Vector3 = front.rotated(Vector3.UP, deg_to_rad(ang))
				await _reset(dummy.global_position + front * d, atan2(-dir.x, -dir.z))
				dummy.reset()
				player.stamina.value = player.stamina.max_value
				player.input_override = {"heavy": true}
				await get_tree().physics_frame
				await get_tree().physics_frame
				player.input_override = {}
				await _wait(1.6)
				row.append("%.2f:%d" % [d, dummy.hits])
			print("HITGRID heavy close ang=%+d  %s" % [ang, "  ".join(row)])
		await _quiet()
		get_tree().quit(0)
		return
	if "--footslide" in OS.get_cmdline_user_args():
		# Locked on, strafe in 8 directions at walk and jog: how fast does the
		# planted foot (the slower one) move over the ground? ~0 = feet stick.
		var sk := player.model.skeleton
		var bones: Array[int] = []
		for bn in [&"foot_l", &"foot_r", &"ball_l", &"ball_r"]:
			bones.append(sk.find_bone(bn))
		for walk in [true, false]:
			var row := PackedStringArray()
			for deg in [0, 45, 90, 135, 180, -135, -90, -45]:
				await _reset(dummy.global_position + front * 12.0, atan2(-front.x, -front.z))
				if not "--free" in OS.get_cmdline_user_args():
					player._set_lock(dummy)
				var st := Vector2(0, -1).rotated(deg_to_rad(deg))
				player.input_override = {"move": st, "walk": walk}
				await _wait(0.6)
				var prev: Array[Vector3] = []
				var samples := PackedFloat32Array()
				for i in 60:
					await get_tree().physics_frame
					var dt := get_physics_process_delta_time()
					var cur: Array[Vector3] = []
					for bi in bones:
						cur.append(sk.global_transform * sk.get_bone_global_pose(bi).origin)
					if not prev.is_empty() and dt > 0.0:
						var low := INF
						for k in cur.size():
							low = minf(low, Vector2(cur[k].x - prev[k].x, cur[k].z - prev[k].z).length() / dt)
						samples.append(low)
					prev = cur
				samples.sort()
				var slide := samples[samples.size() / 5] if samples.size() > 0 else 0.0
				row.append("%+4d°:%.2f@%.1f" % [deg, slide, _hspeed()])
				player.input_override = {"move": Vector2.ZERO}
				player._set_lock(null)
			print("FOOTSLIDE %s  %s" % ["walk" if walk else "jog ", "  ".join(row)])
		await _quiet()
		get_tree().quit(0)
		return
	if "--turn" in OS.get_cmdline_user_args():
		# Heavy from close range with the stick held at an angle (turning in
		# the rotation_free window): does the body slide around the dummy?
		for stick_deg in [-90, -45, -20, 0, 20, 45, 90]:
			var row := PackedStringArray()
			for d in [0.62, 0.7, 0.8]:
				var at: Vector3 = dummy.global_position + front * d
				await _reset(at, atan2(-front.x, -front.z))
				dummy.reset()
				player.stamina.value = player.stamina.max_value
				var p0 := player.global_position
				var st := Vector2(0, -1).rotated(deg_to_rad(stick_deg))
				player.input_override = {"move": st, "heavy": true}
				await get_tree().physics_frame
				await get_tree().physics_frame
				player.input_override = {"move": st}
				await _wait(0.75)
				var side := (player.global_position - p0).length()
				await _wait(0.9)
				player.input_override = {}
				row.append("%.2f:%d moved %.2f" % [d, dummy.hits, side])
			print("HITGRID heavy stick=%+d  %s" % [stick_deg, "  ".join(row)])
		await _quiet()
		get_tree().quit(0)
		return
	for button in [&"light", &"heavy"]:
		for ang in [-60, -30, 0, 30, 60]:
			var row := PackedStringArray()
			for d in [0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8]:
				var dir: Vector3 = front.rotated(Vector3.UP, deg_to_rad(ang))
				var at: Vector3 = dummy.global_position + dir * d
				await _reset(at, atan2(-dir.x, -dir.z))
				dummy.reset()
				player.stamina.value = player.stamina.max_value
				var p0 := player.global_position
				_press(button)
				await _wait(1.7)
				row.append("%.1f:%d(%.2f)" % [d, dummy.hits, p0.distance_to(dummy.global_position)])
			print("HITGRID %s ang=%+d  %s" % [button, ang, "  ".join(row)])
	await _quiet()
	get_tree().quit(0)


## Presses an attack button for two ticks.
func _press(button: StringName) -> void:
	player.input_override = {button: true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {}


## Holds roll for two ticks with `stick`, then releases it (a tap fires on release).
func _tap(stick: Vector2) -> void:
	player.input_override = {"move": stick, "roll": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": stick}


## Taps roll and tracks the action `id` it should start until it ends.
func _tap_and_track(stick: Vector2, id: StringName) -> Dictionary:
	var out := {"dist": 0.0, "dir": Vector3.ZERO, "time": 0.0, "iframe_time": 0.0,
		"iframes_at_start": false, "stamina_spent": 0.0}
	var stamina_before := player.stamina.value
	var p0 := player.global_position
	_tap(stick)
	var frames := 0
	while not player.is_action(id) and frames < 30:
		p0 = player.global_position
		await get_tree().physics_frame
		frames += 1
	if not player.is_action(id):
		return out
	out.stamina_spent = stamina_before - player.stamina.value
	out.iframes_at_start = player.is_invulnerable()
	player.input_override = {"move": Vector2.ZERO}
	var dt := 1.0 / Engine.physics_ticks_per_second
	while player.is_action(id):
		out.time += dt
		if player.is_invulnerable():
			out.iframe_time += dt
		await get_tree().physics_frame
	var d := player.global_position - p0
	d.y = 0.0
	out.dist = d.length()
	out.dir = d.normalized()
	return out


## Teleports the player to `at`, stopped and facing `yaw` (0 = +Z), camera behind.
## Lock-on: acquire from the spawn (camera and body turn to the target),
## strafe round it, switch right / left, attack snap + warp, release on press,
## release when the target dies, recenter when nothing is in range.
func _smoke_lock(fails: PackedStringArray) -> String:
	for d in [dummy, dummy2, dummy3]:
		d.reset()
	await _reset(Vector3.ZERO, 0.0)
	await _tick_input({"lock": true})
	var t := player.lock_target
	if t == null:
		fails.append("lock: nothing acquired from the spawn")
		return "lock=none"
	await _wait(0.8)
	var to := t.global_position - player.global_position
	var cam_fwd := -rig.camera.global_basis.z
	var cam_err := rad_to_deg(Vector2(cam_fwd.x, cam_fwd.z).angle_to(Vector2(to.x, to.z)))
	var face_err := rad_to_deg(Vector2(player.loco.forward().x, player.loco.forward().z).angle_to(
			Vector2(to.x, to.z)))
	if absf(cam_err) > 8.0 or absf(face_err) > 8.0:
		fails.append("lock: camera %.0f°, body %.0f° off the target (want < 8°)" % [cam_err, face_err])
	if rig.lock_target != t:
		fails.append("lock: camera has no lock target")

	# Strafe right round it: keep facing it, about the same distance, strafe blend up.
	var d0 := _flat_dist(t)
	player.input_override = {"move": Vector2(1, 0)}
	await _wait(1.2)
	var spd := _hspeed()
	to = t.global_position - player.global_position
	face_err = rad_to_deg(Vector2(player.loco.forward().x, player.loco.forward().z).angle_to(
			Vector2(to.x, to.z)))
	if absf(face_err) > 15.0 or player.strafe_weight < 0.9 or absf(spd - player.tuning.lock_run_speed) > 0.3 \
			or absf(_flat_dist(t) - d0) > 1.2:
		fails.append("strafe: facing %.0f° off, weight %.2f, %.2f m/s (want %.2f), distance %.2f → %.2f" % [
			face_err, player.strafe_weight, spd, player.tuning.lock_run_speed, d0, _flat_dist(t)])
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.6)

	# Switch: the new target is on the requested side of the old one on screen.
	var switched := 0
	for side in [1, -1, -1, 1]:
		var old := player.lock_target
		var eye := rig.camera.global_position
		var view := -rig.camera.global_basis.z
		await _tick_input({"switch": side})
		var now := player.lock_target
		if now != old:
			switched += 1
			var gap := TargetLock.screen_angle(eye, view, now.lock_point()) \
					- TargetLock.screen_angle(eye, view, old.lock_point())
			if gap * side <= 0.0:
				fails.append("switch %+d went the wrong way (%s → %s)" % [side, old.name, now.name])
		await _wait(0.5)
	if switched == 0:
		fails.append("switch: target never changed")

	# Attack snap + warp: 2.0 m in front of the dummy, body and stick turned
	# away; the light goes at the target and its startup closes in.
	player._set_lock(null)
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	await _reset(dummy.global_position + front * 2.0, atan2(front.x, front.z))
	player._set_lock(dummy)
	player.stamina.value = player.stamina.max_value
	player.input_override = {"move": Vector2(1, 0), "light": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2(1, 0)}
	to = dummy.global_position - player.global_position
	var snap := rad_to_deg(Vector2(player.loco.forward().x, player.loco.forward().z).angle_to(
			Vector2(to.x, to.z)))
	var max_warp := 0.0
	for i in 20:
		await get_tree().physics_frame
		max_warp = maxf(max_warp, player.warp)
	player.input_override = {"move": Vector2.ZERO}
	await _wait(1.0)
	if absf(snap) > 5.0 or max_warp <= 1.0 or dummy.hits != 1:
		fails.append("locked attack: facing %.0f° off at start, warp max %.2f, hits %d (want < 5°, > 1, 1)" % [
			snap, max_warp, dummy.hits])

	# Release on press; release when the target dies.
	await _tick_input({"lock": true})
	if player.lock_target != null or rig.lock_target != null:
		fails.append("lock: press did not release")
	player._set_lock(dummy)
	dummy.hp = 0.0
	await _wait(0.1)
	if player.lock_target != null:
		fails.append("lock: kept a dead target")
	dummy.reset()

	# Nothing in range: the camera swings behind the player.
	await _reset(Vector3(20, 0, -20), 0.0)
	rig.yaw = wrapf(rig.yaw + 1.2, -PI, PI)
	await _tick_input({"lock": true})
	await _wait(0.6)
	var behind := rad_to_deg(angle_difference(rig.yaw, wrapf(player.loco.yaw + PI, -PI, PI)))
	if player.lock_target != null or absf(behind) > 3.0:
		fails.append("lock with nothing in range: target %s, camera %.0f° from behind" % [
			player.lock_target, behind])
	player.input_override = null
	return "lock=%s cam_err=%.0f° strafe=%.2fm/s switches=%d warp=%.2f" % [t.name, cam_err, spd,
		switched, max_warp]


## One-tick scripted press (lock / switch), then back to no input.
func _tick_input(inp: Dictionary) -> void:
	inp["move"] = inp.get("move", Vector2.ZERO)
	player.input_override = inp
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	await get_tree().physics_frame


func _flat_dist(n: Node3D) -> float:
	var d := n.global_position - player.global_position
	return Vector2(d.x, d.z).length()


func _reset(at: Vector3, yaw := 0.0) -> void:
	player.input_override = {"move": Vector2.ZERO}
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.loco.halt()
	player.loco.yaw = yaw
	player.rotation.y = yaw
	player.reset_physics_interpolation()
	rig.snap()
	await _wait(0.3)


## Teleports the player to `from` facing +Z, walks forward (+Z) for `seconds`
## and returns the final height.
func _climb(from: Vector3, seconds: float, tag: String) -> float:
	await _reset(from)
	player.input_override = {"move": Vector2(0, -1), "walk": true}
	await _wait(seconds)
	await _shot(tag)
	player.input_override = {"move": Vector2.ZERO}
	return player.global_position.y


## Silences the sound pool and lets the audio server drop its playbacks
## before a scripted run quits.
func _quiet() -> void:
	# An enemy this run left out of the scene would leak: back in to be freed.
	for e in enemies:
		if not e.is_inside_tree():
			add_child(e)
	if Sfx.main != null:
		Sfx.main.silence()
	for i in 3:
		await get_tree().process_frame
	# The audio thread drops a stopped playback on its next mix; headless
	# frames can be far shorter than that, so give it real time too.
	await get_tree().create_timer(0.1, true, false, true).timeout


func _shot(tag: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var path := a.trim_prefix("--shots=").path_join("arena_%s.png" % tag)
			get_viewport().get_texture().get_image().save_png(path)
			print("SHOT ", path)


func _key_event(action: StringName, pressed: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = pressed
	Input.parse_input_event(e)


func _wait_real(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true, true).timeout


func _hspeed() -> float:
	var v := player.get_real_velocity()
	return Vector2(v.x, v.z).length()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


# --- charged heavy, guard counter, stance (Phase 8) --------------------------------

## Tap heavy = heavy_a at its normal time; held = heavy_charged (45 damage,
## 30 stance, ~1 s); released mid-charge = heavy_a, later. Block the
## dummy's swing: a heavy in the counter window is guard_counter (30 stance);
## a light there is a normal light. A hit that empties stance breaks it (stagger,
## crit_open, refill); stance regenerates only after the delay.
func _smoke_charge(fails: PackedStringArray) -> String:
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	var at := dummy.global_position + front * 1.3
	var face := atan2(-front.x, -front.z)
	var ids: Array[StringName] = []
	var log_id := func(id: StringName) -> void: ids.append(id)
	player.action_started.connect(log_id)
	var out := PackedStringArray()
	# [hold (s), want ids, want damage, min hit time, max hit time]
	var cases := [
		[0.03, [&"heavy_a"], 35.0, 0.45, 0.7],
		[0.45, [&"heavy_a"], 35.0, 0.6, 1.0],
		[1.3, [&"heavy_a", &"heavy_charged"], 45.0, 0.85, 1.2],
	]
	for c: Array in cases:
		await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
		await _reset(at, face)
		dummy.reset()
		player.stamina.value = player.stamina.max_value
		ids.clear()
		player.input_override = {"move": Vector2.ZERO, "heavy": true}
		var c0 := player.clock
		var hit_t := [-1.0]
		var react := [&""]
		var hold: float = c[0]
		await _until(func() -> bool:
			if player.clock - c0 >= hold:
				player.input_override = {"move": Vector2.ZERO}
			if dummy.hits > 0 and hit_t[0] < 0.0:
				hit_t[0] = player.clock - c0
				react[0] = dummy.reaction
			return hit_t[0] >= 0.0 and player.clock - c0 >= hold, 3.0)
		player.input_override = {"move": Vector2.ZERO}
		var stance_lost := dummy.stance_max - dummy.stance
		var want_ids: Array = c[1]
		var want_stance: float = player.action(want_ids[-1]).stance_damage
		var want_react := dummy.knockdown if c[2] > 40.0 else dummy.heavy_stagger
		if react[0] != want_react:
			fails.append("heavy held %.2f s: dummy reaction %s (want %s)" % [hold, react[0], want_react])
		if ids != want_ids or absf(dummy.last_damage - c[2]) > 0.01 or hit_t[0] < c[3] \
				or hit_t[0] > c[4] or absf(stance_lost - want_stance) > 0.5:
			fails.append("heavy held %.2f s: actions %s, damage %.0f at %.2f s, stance -%.0f (want %s, %.0f at %.2f..%.2f s, -%.0f)" % [
				hold, ids, dummy.last_damage, hit_t[0], stance_lost, want_ids, c[2], c[3], c[4], want_stance])
		out.append("heavy_%.2fs_hit=%.2fs" % [hold, hit_t[0]])
		await _wait(0.2)
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)

	# Guard counter: block the dummy's light, then heavy.
	var interval := dummy.attack_interval
	dummy.attack_interval = 0.4
	dummy.attacks_enabled = true
	await _defense_setup(at, face, [&"dummy_light"])
	var blocked := [false]
	var on_hit := func(ev: HitEvent) -> void:
		blocked[0] = blocked[0] or ev.result == HitEvent.Result.BLOCKED
	player.hit_taken.connect(on_hit)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _until(func() -> bool: return blocked[0], 3.0)
	player.hit_taken.disconnect(on_hit)
	dummy.attacks_enabled = false
	var open_after_block := player.guard_counter_open()
	await _wait(0.1)  # past the block's hitstop
	ids.clear()
	var s0 := dummy.stance
	player.input_override = {"move": Vector2.ZERO, "heavy": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if not blocked[0] or not open_after_block or ids != [&"guard_counter"] \
			or absf(s0 - dummy.stance - 30.0) > 0.5:
		fails.append("guard counter: blocked %s, open %s, actions %s, stance %.0f → %.0f (want guard_counter, -30)" % [
			blocked[0], open_after_block, ids, s0, dummy.stance])
	# A light in the window is a normal light.
	dummy.attacks_enabled = true
	await _defense_setup(at, face, [&"dummy_light"])
	blocked[0] = false
	player.hit_taken.connect(on_hit)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _until(func() -> bool: return blocked[0], 3.0)
	player.hit_taken.disconnect(on_hit)
	dummy.attacks_enabled = false
	await _wait(0.1)
	ids.clear()
	await _press(&"light")
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if ids != [&"light_a"]:
		fails.append("light in the counter window: %s (want light_a)" % [ids])
	# The window closes: a heavy long after the block is a plain heavy_a.
	dummy.attacks_enabled = true
	await _defense_setup(at, face, [&"dummy_light"])
	blocked[0] = false
	player.hit_taken.connect(on_hit)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _until(func() -> bool: return blocked[0], 3.0)
	player.hit_taken.disconnect(on_hit)
	dummy.attacks_enabled = false
	player.input_override = {"move": Vector2.ZERO}
	await _wait(player.tuning.guard_counter_window + 0.1)
	ids.clear()
	await _press(&"heavy")
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if ids != [&"heavy_a"]:
		fails.append("heavy after the counter window: %s (want heavy_a)" % [ids])
	dummy.attack_interval = interval

	# Stance break.
	await _reset(at, face)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	dummy.stance = 4.0
	await _press(&"light")
	await _until(func() -> bool: return dummy.stance_breaks > 0, 1.5)
	var broke_ok := dummy.reaction == dummy.stance_break_clip and dummy.is_crit_open() \
			and absf(dummy.stance - dummy.stance_max) < 0.01 and player.defense_log == "STANCE BREAK"
	await _wait(dummy.stance_break_time + 0.2)
	if not broke_ok or dummy.is_crit_open() or dummy.reaction != &"":
		fails.append("stance break: breaks %d, reaction %s, crit open %s, stance %.0f, callout %s; after %.1f s crit %s, reaction %s" % [
			dummy.stance_breaks, dummy.reaction, broke_ok, dummy.stance, player.defense_log,
			dummy.stance_break_time, dummy.is_crit_open(), dummy.reaction])
	# Regen waits for the delay, then refills.
	dummy.stance = 20.0
	dummy._stance_idle = 0.0
	await _wait(0.5)
	var held := dummy.stance
	dummy._stance_idle = dummy.stance_regen_delay
	await _wait(0.5)
	if absf(held - 20.0) > 0.01 or dummy.stance < 24.0:
		fails.append("stance regen: %.1f after 0.5 s (want 20), %.1f after the delay (want ~26.5)" % [
			held, dummy.stance])
	dummy.reset()
	player.action_started.disconnect(log_id)
	player.input_override = {"move": Vector2.ZERO}
	return " ".join(out)


# --- defense (Phase 6) -----------------------------------------------------------

## The right dummy swings at the player standing 1.3 m in front of it:
## unguarded light (flinch), guard held early (block), guard pressed just
## before the hit (deflect: the dummy staggers), guard with no stamina (guard
## break), unguarded heavy (knockdown), a roll through the swing (i-frames);
## then synthetic hits for the combo escape, heal (and heal interrupted) and
## death (ragdoll, respawn).
func _smoke_defense(fails: PackedStringArray) -> String:
	var t := player.tuning
	var results: Array = []
	var on_hit := func(ev: HitEvent) -> void: results.append(ev.result)
	player.hit_taken.connect(on_hit)
	var front := dummy.global_basis.z
	var at := dummy.global_position + front * 1.3
	var face := atan2(-front.x, -front.z)
	var interval := dummy.attack_interval
	dummy.attack_interval = 0.4
	dummy.attacks_enabled = true
	var light: ActionData = player.actions[&"dummy_light"]
	var heavy: ActionData = player.actions[&"dummy_heavy"]
	var R := HitEvent.Result

	# 1. Unguarded light: flinch, damage, buffer cleared.
	await _defense_setup(at, face, [&"dummy_light"])
	var flinched := false
	player.buffer.push(&"light", Vector2.ZERO)
	var hp0 := player.hp
	for i in 120:
		await get_tree().physics_frame
		flinched = flinched or player.is_action(&"flinch")
		if not results.is_empty():
			break
	if results != [R.HIT] or not flinched or absf(player.hp - (hp0 - light.damage)) > 0.01 \
			or player.buffer.has():
		fails.append("light hit: results %s flinch %s hp %.1f (want HIT, flinch, %.1f), buffer %s" % [
			results, flinched, player.hp, hp0 - light.damage, player.buffer.has()])
	await _shot("7a_flinch")
	await _wait(0.8)

	# 2. Guard held well before the hit: block (stamina, chip damage).
	await _defense_setup(at, face, [&"dummy_light"])
	results.clear()
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	hp0 = player.hp
	var st0 := player.stamina.value
	await _until(func() -> bool: return not results.is_empty(), 3.0)
	var chip := light.damage * (1.0 - player.guard_data().absorb)
	var cost := light.block_stamina * (1.0 - player.guard_data().stability)
	if results != [R.BLOCKED] or absf(player.hp - (hp0 - chip)) > 0.01 \
			or absf(player.stamina.value - (st0 - cost)) > 1.0:
		fails.append("block: results %s hp %.1f (want %.1f) stamina %.1f (want ~%.1f)" % [
			results, player.hp, hp0 - chip, player.stamina.value, st0 - cost])
	await _shot("7b_block")
	var guard_w := player.guard_weight
	if guard_w < 0.99:
		fails.append("guard layer weight %.2f while guarding" % guard_w)
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.6)

	# 3. Guard pressed just before the hit: deflect, the dummy staggers.
	await _defense_setup(at, face, [&"dummy_light"])
	results.clear()
	await _until(func() -> bool: return dummy.is_attacking() \
			and dummy.runner.t >= light.hitbox_start - 0.08, 3.0)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	hp0 = player.hp
	st0 = player.stamina.value
	await _until(func() -> bool: return not results.is_empty(), 1.0)
	await get_tree().physics_frame
	var staggered := dummy.reaction == dummy.deflected_clip and not dummy.is_attacking()
	if results != [R.DEFLECTED] or player.hp != hp0 or not staggered or dummy.deflects != 1:
		fails.append("deflect: results %s hp %.1f (want %.1f) dummy staggered %s deflects %d" % [
			results, player.hp, hp0, staggered, dummy.deflects])
	await _shot("7c_deflect")
	player.input_override = {"move": Vector2.ZERO}
	await _wait(1.0)

	# 4. Guard with almost no stamina vs the heavy: guard break.
	await _defense_setup(at, face, [&"dummy_heavy"])
	results.clear()
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _wait(0.3)
	player.stamina.value = 10.0
	var broke := false
	for i in 240:
		await get_tree().physics_frame
		player.stamina.value = minf(player.stamina.value, 10.0)
		broke = broke or player.is_action(&"guard_break")
		if not results.is_empty():
			break
	await get_tree().physics_frame
	broke = broke or player.is_action(&"guard_break")
	if results != [R.GUARD_BREAK] or not broke:
		fails.append("guard break: results %s, guard_break action %s" % [results, broke])
	await _shot("7d_guard_break")
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return not dummy.is_attacking(), 3.0)
	await _wait(0.6)

	# 5. Unguarded heavy: knockdown (with wake-up i-frames).
	await _defense_setup(at, face, [&"dummy_heavy"])
	results.clear()
	hp0 = player.hp
	var knocked := false
	var wake_iframes := false
	for i in 300:
		await get_tree().physics_frame
		knocked = knocked or player.is_action(&"knockdown")
		wake_iframes = wake_iframes or (player.is_action(&"knockdown") and player.is_invulnerable())
		if knocked and not player.is_action(&"knockdown"):
			break
	if results != [R.HIT] or not knocked or not wake_iframes \
			or absf(player.hp - (hp0 - heavy.damage)) > 0.01:
		fails.append("heavy hit: results %s knockdown %s iframes %s hp %.1f (want %.1f)" % [
			results, knocked, wake_iframes, player.hp, hp0 - heavy.damage])
	await _wait(0.4)

	# 6. Roll sideways as the light comes in: i-frames, no damage.
	await _defense_setup(at, face, [&"dummy_light"])
	results.clear()
	hp0 = player.hp
	var dodges0 := player.dodges
	await _until(func() -> bool: return dummy.is_attacking() \
			and dummy.runner.t >= light.hitbox_start - 0.04, 3.0)
	await _tap(Vector2(-1, 0))
	await _until(func() -> bool: return not dummy.is_attacking(), 2.0)
	if not results.is_empty() or player.hp != hp0:
		fails.append("roll through swing: hit %s hp %.1f (want no hit)" % [results, player.hp])
	var dodged := player.dodges - dodges0
	dummy.attacks_enabled = false
	dummy.attack_interval = interval
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.5)

	# 7. Combo escape: the Nth hit in a row gets an invulnerable reaction.
	await _reset(at, face)
	player.hp = t.hp_max
	var escape_ok := true
	for n in t.combo_escape_hits:
		var ev := _hit_event(light)
		player.take_hit(ev)
		await get_tree().physics_frame
		var want_escape := n + 1 >= t.combo_escape_hits
		if player.combo_hits != n + 1 or player.is_invulnerable() != want_escape:
			escape_ok = false
			fails.append("combo escape: hit %d combo %d invulnerable %s (want %d, %s)" % [
				n + 1, player.combo_hits, player.is_invulnerable(), n + 1, want_escape])
		await _wait(0.1)
	await _wait(1.0)

	# 8. Heal: +flask_heal, one flask; interrupted before the drink: no flask used.
	await _reset(at + front * 2.0, face)
	player.hp = 40.0
	player.flasks = t.flask_count
	await _tick_input({"heal": true})
	await _wait(1.4)
	var healed := player.hp
	if absf(healed - minf(40.0 + t.flask_heal, t.hp_max)) > 0.01 or player.flasks != t.flask_count - 1:
		fails.append("heal: hp %.1f flasks %d (want %.1f, %d)" % [healed, player.flasks,
			minf(40.0 + t.flask_heal, t.hp_max), t.flask_count - 1])
	await _tick_input({"heal": true})
	await _wait(0.2)
	player.take_hit(_hit_event(light))
	await _wait(1.4)
	if player.flasks != t.flask_count - 1:
		fails.append("heal interrupted: flasks %d, want %d" % [player.flasks, t.flask_count - 1])

	# 9. Death: ragdoll falls, then respawn at the start with everything refilled.
	await _wait(0.6)
	var respawn := t.respawn_time
	t.respawn_time = 1.5
	player.hp = 1.0
	# Roll held as the killing hit lands, released while dead: no roll on
	# respawn (Playtest 12b: the unseen release completed a tap).
	player.input_override = {"roll": true}
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.take_hit(_hit_event(heavy))
	player.input_override = {}
	# The physical head body (modified bone poses aren't readable from here).
	var head := player.ragdoll.get_node("PB_Head") as Node3D
	var head0 := head.global_position.y
	await _wait(1.0)
	await _shot("7e_ragdoll")
	var head1 := head.global_position.y
	var limp := player.is_dead() and player.ragdoll.is_ragdoll() and head1 < head0 - 0.8
	if not limp:
		fails.append("death: dead %s ragdoll %s head y %.2f → %.2f (want a fall > 0.8 m)" % [
			player.is_dead(), player.ragdoll.is_ragdoll(), head0, head1])
	await _until(func() -> bool: return not player.is_dead(), 2.0)
	await _wait(0.3)
	if player.current_action() != null:
		fails.append("respawn: started %s (a roll held at death?)" % player.current_action().id)
	var back := not player.is_dead() and player.hp == t.hp_max and player.flasks == t.flask_count \
			and player.global_position.distance_to(Vector3.ZERO) < 0.3 and not player.ragdoll.is_ragdoll()
	if not back:
		fails.append("respawn: dead %s hp %.0f flasks %d at %s" % [player.is_dead(), player.hp,
			player.flasks, player.global_position])
	t.respawn_time = respawn
	player.hit_taken.disconnect(on_hit)
	return "defense=ok dodges=%d head_fall=%.2f" % [dodged, head0 - head1] if fails.is_empty() \
			else "defense=FAIL"


## Player in place facing the dummy, full HP and stamina; the dummy reset to
## swing `ids` (first swing after its interval).
func _defense_setup(at: Vector3, yaw: float, ids: Array[StringName]) -> void:
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	await _reset(at, yaw)
	player.hp = player.tuning.hp_max
	player.stamina.value = player.stamina.max_value
	dummy.attack_ids = ids
	dummy.reset()


func _hit_event(a: ActionData) -> HitEvent:
	var ev := HitEvent.from_attack(dummy, a, dummy.model.right_weapon)
	ev.victim = player
	ev.position = player.global_position + Vector3.UP
	var d := player.global_position - dummy.global_position
	d.y = 0.0
	ev.direction = d.normalized()
	return ev


## Waits (physics ticks) until `cond` is true or `timeout` s pass; returns cond.
func _until(cond: Callable, timeout: float) -> bool:
	var n := int(timeout * Engine.physics_ticks_per_second)
	for i in n:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


# --- riposte and backstab (Phase 9) ------------------------------------------------

## Deflect the dummy's swing, then light: a riposte (95 damage, both
## invulnerable, the player slid to the sync spot, stance reset). A stance
## break opens a riposte too. Behind an idle dummy, light: a backstab (65).
## 61° off its back, or with a wall between: a plain light. A normal hit on
## a crit_open target deals the open bonus and closes the opening.
func _smoke_crit(fails: PackedStringArray) -> String:
	var ids: Array[StringName] = []
	var log_id := func(id: StringName) -> void: ids.append(id)
	player.action_started.connect(log_id)
	var interval := dummy.attack_interval
	var light: ActionData = player.actions[&"dummy_light"]
	var riposte: ActionData = player.actions[&"riposte"]
	var backstab: ActionData = player.actions[&"backstab"]
	var out := PackedStringArray()

	# 1. Deflect → riposte.
	dummy.attack_interval = 0.4
	dummy.attacks_enabled = true
	var front := _dummy_front()
	await _defense_setup(dummy.global_position + front * 1.3, atan2(-front.x, -front.z), [&"dummy_light"])
	await _until(func() -> bool: return dummy.is_attacking() \
			and dummy.runner.t >= light.hitbox_start - 0.08, 3.0)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _until(func() -> bool: return dummy.is_crit_open(), 1.0)
	dummy.attacks_enabled = false
	var opened := dummy.crit_open
	await _wait(0.1)
	ids.clear()
	var hp0 := dummy.hp
	dummy.stance = 10.0
	_side_view(true)
	await _press(&"light")
	await _until(func() -> bool: return player.is_action(&"riposte") \
			and player.runner.t > player.crit.sync_time + 0.05, 1.0)
	var invuln := player.is_invulnerable() and dummy.is_invulnerable()
	await _shot("9a1_riposte_sync")
	await _until(func() -> bool: return dummy.crits_taken > 0, 2.0)
	# The thrust lunges in from further out: measure the gap at the hit.
	var gap := _flat_dist(dummy)
	await _shot("9a2_riposte_stab")
	var dealt := hp0 - dummy.hp
	await _wait(0.35)
	await _shot("9a3_riposte_after")
	await _wait(0.8)
	await _shot("9a4_riposte_down")
	_side_view(false)
	if opened <= 0.0 or ids != [&"riposte"] or absf(dealt - riposte.damage) > 0.5 or not invuln \
			or absf(gap - player.crit.riposte_offset) > 0.15 or dummy.stance != dummy.stance_max:
		fails.append("riposte: crit_open %.2f, actions %s, damage %.1f (want %.0f), invulnerable %s, gap %.2f m (want %.2f), stance %.0f" % [
			opened, ids, dealt, riposte.damage, invuln, gap, player.crit.riposte_offset, dummy.stance])
	out.append("riposte=%.0f gap=%.2f" % [dealt, gap])
	await _until(func() -> bool: return not dummy.crit_lock and player.state == Player.State.LOCO, 6.0)
	if dummy.crit_lock:
		fails.append("riposte: the dummy is still crit-locked")

	# 2. Stance break → riposte.
	await _defense_setup(dummy.global_position + front * 1.3, atan2(-front.x, -front.z), [])
	dummy.stance = 3.0
	await _press(&"light")
	await _until(func() -> bool: return dummy.is_crit_open(), 1.0)
	var broke := dummy.is_crit_open()
	await _until(func() -> bool: return player.state == Player.State.LOCO \
			or player.runner.is_open(ActionData.Win.CHAIN), 2.0)
	ids.clear()
	var c0 := dummy.crits_taken
	await _press(&"light")
	await _until(func() -> bool: return dummy.crits_taken > c0, 2.0)
	if not broke or ids.is_empty() or ids[0] != &"riposte" or dummy.crits_taken != c0 + 1:
		fails.append("stance-break riposte: crit_open %s, actions %s" % [broke, ids])
	await _until(func() -> bool: return not dummy.crit_lock and player.state == Player.State.LOCO, 6.0)

	# 3. Backstab an idle dummy.
	dummy.reset()
	front = _dummy_front()
	await _reset(dummy.global_position - front * 1.2, atan2(front.x, front.z))
	ids.clear()
	hp0 = dummy.hp
	_side_view(true)
	await _press(&"light")
	await _wait(0.25)
	await _shot("9b1_backstab_sync")
	await _until(func() -> bool: return dummy.crits_taken > c0 + 1, 2.0)
	await _shot("9b2_backstab_stab")
	dealt = hp0 - dummy.hp
	gap = _flat_dist(dummy)
	await _wait(0.6)
	await _shot("9b3_backstab_after")
	await _wait(1.6)
	await _shot("9b4_backstab_down")
	# Get-up: the body moves during the blend so the pelvis stays put (it
	# slid back ~1 m before).
	await _until(func() -> bool: return dummy.reaction == dummy.backstab_getup, 5.0)
	var pel0 := _dummy_pelvis()
	await _wait(0.35)
	var drift := Vector2(_dummy_pelvis().x - pel0.x, _dummy_pelvis().z - pel0.z).length()
	await _shot("9b5_backstab_getup")
	await _wait(0.8)
	await _shot("9b6_backstab_up")
	_side_view(false)
	if drift > 0.2:
		fails.append("backstab get-up: the pelvis moved %.2f m during the blend (want < 0.2)" % drift)
	out.append("getup_drift=%.2f" % drift)
	if ids != [&"backstab"] or absf(dealt - backstab.damage) > 0.5:
		fails.append("backstab: actions %s, damage %.1f (want %.0f)" % [ids, dealt, backstab.damage])
	out.append("backstab=%.0f gap=%.2f" % [dealt, gap])
	await _until(func() -> bool: return not dummy.crit_lock and player.state == Player.State.LOCO, 7.0)

	# 4. 61° off its back: a plain light.
	dummy.reset()
	front = _dummy_front()
	var off := (-front).rotated(Vector3.UP, deg_to_rad(61.0)) * 1.2
	await _reset(dummy.global_position + off, atan2(-off.x, -off.z))
	ids.clear()
	await _press(&"light")
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if ids != [&"light_a"]:
		fails.append("61° off the back: %s (want light_a)" % [ids])

	# 5. A wall between: no critical.
	dummy.reset()
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 0.1)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(front.x, front.z)),
		dummy.global_position - front * 0.65 + Vector3.UP)
	await _reset(dummy.global_position - front * 1.4, atan2(front.x, front.z))
	ids.clear()
	c0 = dummy.crits_taken
	await _press(&"light")
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	wall.queue_free()
	if ids != [&"light_a"] or dummy.crits_taken != c0:
		fails.append("wall between: %s, crits %d (want light_a, none)" % [ids, dummy.crits_taken - c0])

	# 6. Open bonus: a light from the side on a crit_open dummy.
	dummy.reset()
	front = _dummy_front()
	var side := front.rotated(Vector3.UP, PI * 0.5) * 1.2
	await _reset(dummy.global_position + side, atan2(-side.x, -side.z))
	dummy.crit_open = 1.0
	hp0 = dummy.hp
	await _press(&"light")
	await _until(func() -> bool: return dummy.hp < hp0, 1.0)
	var want: float = player.actions[&"light_a"].damage * player.crit.open_bonus
	if absf(hp0 - dummy.hp - want) > 0.5 or dummy.is_crit_open():
		fails.append("open bonus: damage %.1f (want %.1f), still open %s" % [hp0 - dummy.hp, want,
			dummy.is_crit_open()])
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)

	player.action_started.disconnect(log_id)
	dummy.attack_interval = interval
	dummy.attack_ids = [&"dummy_light", &"dummy_heavy"]
	dummy.reset()
	return " ".join(out) if fails.is_empty() else "crit=FAIL"


## Screenshots only: a side view without the overlay.
func _side_view(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	overlay.visible = not on
	input_bar.visible = not on
	if on:
		rig.yaw = player.loco.yaw + PI * 0.5


func _dummy_pelvis() -> Vector3:
	var sk := dummy.model.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(&"pelvis")).origin


func _dummy_front() -> Vector3:
	var f := dummy.global_basis.z
	f.y = 0.0
	return f.normalized()


# --- the hollow (Phase 10) ------------------------------------------------------------

## The hollow aggroes at 15 m and approaches, swings within 4 s at close
## range, punishes a heal within 5 m, opens a riposte when its swing is
## deflected, and walks home when leashed.
func _smoke_hollow(fails: PackedStringArray) -> String:
	var d := hollow.ai_data
	var out := PackedStringArray()
	add_child(hollow)
	hollow.active = true
	hollow.ai.rng.seed = 7
	var home := hollow.home.origin
	var hdist := func() -> float: return _flat_dist(hollow)

	# 1. Aggro at 15 m (in its sight cone, facing it), then it comes at you.
	await _hollow_reset(home + Vector3(0, 0, 15))
	var aggro := await _until(func() -> bool: return hollow.ai.state == HollowAI.State.BATTLE, 2.0)
	var d0: float = hdist.call()
	await _wait(1.5)
	var d1: float = hdist.call()
	await _shot("10a_hollow_approach")
	if not aggro or d1 > d0 - 1.0:
		fails.append("hollow aggro at 15 m: state %s, distance %.1f → %.1f m" % [hollow.ai.state_name(), d0, d1])
	out.append("hollow_aggro=%.1fm approach=%.1fm" % [d0, d0 - d1])

	# 2. At close range it swings within 4 s.
	await _hollow_reset(home + Vector3(0, 0, 1.8), true)
	var s0 := hollow.ai.swings
	var t0 := Time.get_ticks_msec()
	var swung := await _until(func() -> bool: return hollow.ai.swings > s0, 4.0)
	var first := (Time.get_ticks_msec() - t0) / 1000.0
	await _until(func() -> bool: return hollow.runner.is_open(ActionData.Win.HITBOX), 2.0)
	await _shot("10b_hollow_swing")
	if not swung:
		fails.append("hollow at 1.8 m: no swing in 4 s (state %s, goals %s)" % [hollow.ai.state_name(), hollow.ai.goals])
	out.append("hollow_first_swing=%.1fs" % first)

	# 3. A heal within 5 m is punished (chance 1 for the test).
	var chance := d.heal_punish_chance
	d.heal_punish_chance = 1.0
	await _hollow_reset(home + Vector3(0, 0, 3.5), true)
	await _until(func() -> bool: return not hollow.is_attacking(), 3.0)
	var p0: int = hollow.ai.interrupts.get(&"punish", 0)
	s0 = hollow.ai.swings
	player.flasks = player.tuning.flask_count
	await _press(&"heal")
	var punished := await _until(func() -> bool: return hollow.ai.swings > s0, 2.5)
	d.heal_punish_chance = chance
	if hollow.ai.interrupts.get(&"punish", 0) != p0 + 1 or not punished:
		fails.append("hollow heal punish: interrupts %s, swung %s" % [hollow.ai.interrupts, punished])
	out.append("heal_punish=%s" % punished)

	# 4. Deflect its light → riposte.
	await _hollow_reset(home + Vector3(0, 0, 1.6), true)
	var light: ActionData = hollow.actions[&"hollow_light"]
	await _until(func() -> bool: return not hollow.is_attacking(), 3.0)
	hollow.ai.goals.clear()
	hollow.ai.forced = &"light"
	await _until(func() -> bool: return hollow.runner.is_running() and hollow.runner.action.id == &"hollow_light" \
			and hollow.runner.t >= light.hitbox_start - 0.08, 3.0)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	var opened := await _until(func() -> bool: return hollow.is_crit_open(), 1.0)
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.1)
	var hp0 := hollow.hp
	var ids: Array[StringName] = []
	var log_id := func(id: StringName) -> void: ids.append(id)
	player.action_started.connect(log_id)
	await _press(&"light")
	await _until(func() -> bool: return hollow.crits_taken > 0, 2.0)
	await _shot("10c_hollow_riposte")
	player.action_started.disconnect(log_id)
	var dealt := hp0 - hollow.hp
	if not opened or ids.is_empty() or ids[0] != &"riposte" or absf(dealt - 95.0) > 0.5:
		fails.append("hollow deflect → riposte: opened %s, actions %s, damage %.1f" % [opened, ids, dealt])
	out.append("hollow_riposte=%.0f" % dealt)
	await _until(func() -> bool: return not hollow.crit_lock, 5.0)

	# 5. Leashed (short leash for the test): it walks home.
	var la := d.leash_always
	var lf := d.leash_fight
	d.leash_always = 5.0
	d.leash_fight = 4.0
	await _hollow_reset(home + Vector3(0, 0, 9), false)
	hollow.ai.on_hit()
	var left := await _until(func() -> bool: return hollow.ai.state == HollowAI.State.RETURN, 8.0)
	var far := _flat(hollow.global_position - home).length()
	# Out of sight behind it, so it doesn't come back for you.
	await _reset(home + Vector3(0, 0, -7), PI)
	var h0 := hollow.ai.homecomings
	var back := await _until(func() -> bool: return hollow.ai.homecomings > h0, 10.0)
	d.leash_always = la
	d.leash_fight = lf
	if not left or not back:
		fails.append("hollow leash: left %s (%.1f m from home), back %s, state %s" % [left, far, back,
			hollow.ai.state_name()])
	out.append("hollow_leash=%.1fm home=%s" % [far, back])

	# 6. Following the navmesh (player 20 m away, round the corner of the
	# ramp): it heads on, never turning back and forth over a stale waypoint.
	await _hollow_reset(home + Vector3(-18, 0, 17), true)
	var flips := 0
	var prev_yaw := hollow.rotation.y
	var prev_dy := 0.0
	var gap0 := _flat_dist(hollow)
	for i in int(2.5 * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var dy := angle_difference(prev_yaw, hollow.rotation.y)
		prev_yaw = hollow.rotation.y
		if absf(dy) > deg_to_rad(0.3) and absf(prev_dy) > deg_to_rad(0.3) and signf(dy) != signf(prev_dy):
			flips += 1
		prev_dy = dy
	var closed := gap0 - _flat_dist(hollow)
	if flips > 2 or closed < 5.0:
		fails.append("hollow nav path: %d turn reversals in 2.5 s, closed %.1f m" % [flips, closed])
	out.append("hollow_path_flips=%d closed=%.1fm" % [flips, closed])

	# 7. Stealth: standing still right behind it, it doesn't notice; a
	# backstab starts the fight and it gets up turned toward you (no chain).
	await _hollow_reset(home + Vector3(0, 0, -1.4))
	await _wait(1.0)
	var unaware := hollow.ai.state == HollowAI.State.IDLE
	var c0 := hollow.crits_taken
	await _press(&"light")
	var stabbed := await _until(func() -> bool: return hollow.crits_taken > c0, 2.0)
	var fighting := hollow.ai.state == HollowAI.State.BATTLE
	await _until(func() -> bool: return not hollow.crit_lock and hollow.reaction == &"", 8.0)
	await _wait(0.6)
	var to_p := player.global_position - hollow.global_position
	var facing := rad_to_deg(absf(angle_difference(hollow.rotation.y, atan2(to_p.x, to_p.z))))
	if not unaware or not stabbed or not fighting or facing > 45.0:
		fails.append("hollow stealth: unaware %s (%s, aware %.2f), backstab %s, fighting %s, facing %.0f°" % [
			unaware, hollow.ai.state_name(), hollow.ai.awareness, stabbed, fighting, facing])
	out.append("hollow_backstab_aggro=%s facing=%.0f°" % [fighting, facing])

	# 8. Jogging up behind it is heard before you reach it.
	await _hollow_reset(home + Vector3(0, 0, -8))
	player.input_override = {"move": Vector2(0, -1)}
	var heard := await _until(func() -> bool: return hollow.ai.state == HollowAI.State.BATTLE, 3.0)
	var heard_at := _flat_dist(hollow)
	player.input_override = {"move": Vector2.ZERO}
	if not heard or heard_at < 2.0:
		fails.append("hollow hearing: jogging up from behind, noticed %s at %.1f m (%s)" % [heard, heard_at,
			hollow.ai.sensed])
	out.append("hollow_heard_jog=%.1fm" % heard_at)

	# 9. Killed by a backstab, it stands at home again, hittable and fighting
	# (the critical's lock used to stay on: no hits, no brain).
	await _hollow_reset(home + Vector3(0, 0, -1.4))
	await _wait(0.5)
	hollow.hp = 10.0
	var deaths0 := hollow.deaths
	await _press(&"light")
	var respawned := await _until(func() -> bool: return hollow.deaths > deaths0 and hollow.reaction == &"",
		hollow.respawn_time + 8.0)
	await _wait(0.2)
	var hit_ev := HitEvent.new()
	hit_ev.attacker = player
	hit_ev.victim = hollow
	hit_ev.action = light
	hit_ev.damage = 5.0
	hit_ev.tier = light.tier
	hit_ev.direction = Vector3(0, 0, 1)
	var hits0 := hollow.hits
	var locked := hollow.crit_lock
	hollow.take_hit(hit_ev)
	if not respawned or locked or hollow.hits != hits0 + 1 or hollow.ai.state != HollowAI.State.BATTLE:
		fails.append("hollow backstab death: respawned %s, crit_lock %s, hit taken %s, state %s" % [respawned,
			locked, hollow.hits == hits0 + 1, hollow.ai.state_name()])
	out.append("hollow_respawn_after_backstab=%s" % (respawned and not locked))

	hollow.active = false
	hollow._respawn_home()
	player.hp = player.tuning.hp_max
	return " ".join(out)


## Hollow at home (idle, full HP); the player at `at` facing it. `battle`:
## it starts fighting at once.
func _hollow_reset(at: Vector3, battle := false) -> void:
	hollow._respawn_home()
	player.hp = player.tuning.hp_max
	var to := hollow.home.origin - at
	await _defense_setup(at, atan2(to.x, to.z), [])
	# Again: it may have noticed the player where the last test left them.
	hollow._respawn_home()
	if battle:
		hollow.ai.on_hit()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)



# --- the knight (Phase 16) ----------------------------------------------------------

## The knight: shield up while it strafes; the guard drops before a swing;
## a blocked heavy costs its stance, not HP; a quick three-light string is
## parried on the third (chance forced to 1), the player is thrown open,
## riposted for 45 and gets up alive from full; a delayed overhead holds its
## wind-up 0.3–0.6 s; a roll during a wind-up is caught (held, turned to).
func _smoke_knight(fails: PackedStringArray) -> String:
	var out := PackedStringArray()
	var d := knight.ai_data
	add_child(knight)
	knight.active = true
	knight.ai.rng.seed = 11
	var home := knight.home
	var G := HollowAI.Goal
	var saved := [d.parry_chance, d.guard_chance, d.hold_min, d.hold_max]

	# 1. Strafing in battle, the shield is up.
	await _knight_reset(home * Vector3(0, 0, 3.0), true)
	knight.ai.goals = [{"kind": G.STRAFE, "life": 3.0}]
	var guarded := await _until(func() -> bool: return knight.guarding and knight.guard_weight > 0.9, 1.5)
	await _shot("16a_knight_guard")
	if not guarded:
		fails.append("knight strafe: no guard (%s, goals %s)" % [knight.ai.state_name(), knight.ai.goals])

	# 2. The guard drops guard_drop s before a first swing.
	await _knight_reset(home * Vector3(0, 0, 1.8), true)
	knight.ai.goals = [{"kind": G.STRAFE, "life": 0.6}]
	await _wait(0.6)
	knight.ai.goals.clear()
	knight.ai.forced = &"string"
	var s0 := knight.ai.swings
	var last_guard := 0.0
	var t := 0.0
	while t < 3.0 and knight.ai.swings == s0:
		if knight.guarding:
			last_guard = t
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var drop := t - last_guard
	if knight.ai.swings == s0 or drop < d.guard_drop - 0.05:
		fails.append("knight guard drop: swung %s, guard down %.2f s before it (want ≥ %.2f)" % [
			knight.ai.swings > s0, drop, d.guard_drop])
	out.append("knight_guard_drop=%.2fs" % drop)

	# Steady target for the hits: it guards in place (close hold, every
	# attack start answered with a guard), the player locked on.
	d.guard_chance = 1.0
	d.hold_min = 0.5
	d.hold_max = 2.5

	# 3. A blocked heavy costs stance (its shield absorbs all the damage).
	await _knight_reset(home * Vector3(0, 0, 1.6), true)
	knight.ai.goals = [{"kind": G.GUARD, "life": 10.0}]
	player._set_lock(knight)
	await _until(func() -> bool: return knight.guard_weight > 0.9, 1.0)
	var b0 := knight.blocks
	var heavy := player.action(&"heavy_a")
	_press(&"heavy")
	await _until(func() -> bool: return knight.blocks > b0 or knight.hits > 0, 2.5)
	var lost := knight.stance_max - knight.stance
	if knight.blocks != b0 + 1 or absf(lost - heavy.stance_damage) > 0.5 or knight.hp < knight.max_hp:
		fails.append("knight block: blocks %d, stance lost %.1f (want %.0f), hp %.0f / %.0f" % [knight.blocks - b0,
			lost, heavy.stance_damage, knight.hp, knight.max_hp])
	out.append("knight_block_stance=%.0f" % lost)

	# 4. Three quick lights into its guard: the third is parried, the player
	# riposted (45: 1.5× its heavy) and back on their feet.
	d.parry_chance = 1.0
	await _knight_reset(home * Vector3(0, 0, 1.6), true)
	knight.ai.goals = [{"kind": G.GUARD, "life": 10.0}]
	player._set_lock(knight)
	await _until(func() -> bool: return knight.guard_weight > 0.9, 1.0)
	var p0 := knight.parries_done
	var hp0 := player.hp
	_press(&"light")
	await _wait(0.45)
	_press(&"light")
	await _wait(0.5)
	_press(&"light")
	var parried := await _until(func() -> bool: return knight.parries_done > p0, 2.0)
	var opened := player.is_crit_open() or player.crit_lock
	var riposted := await _until(func() -> bool: return player.crits_taken > 0, 2.5)
	await _shot("16b_knight_riposte")
	var dealt := hp0 - player.hp
	var rip: ActionData = player.action(&"knight_riposte")
	var up := await _until(func() -> bool: return player.state == Player.State.LOCO, 5.0)
	if not parried or not opened or not riposted or absf(dealt - rip.damage) > 0.5 or player.hp <= 0.0 or not up:
		fails.append("knight parry → riposte: parried %s (blocks %d), open %s, riposted %s, damage %.1f (want %.0f), hp %.0f, up %s" % [
			parried, knight.blocks, opened, riposted, dealt, rip.damage, player.hp, up])
	out.append("knight_parry=%s riposte=%.0f hp=%.0f" % [parried, dealt, player.hp])
	player._set_lock(null)
	d.parry_chance = saved[0]
	d.guard_chance = saved[1]
	d.hold_min = saved[2]
	d.hold_max = saved[3]

	# 5. A delayed overhead holds its wind-up delay_min..delay_max longer.
	await _knight_reset(home * Vector3(0, 0, 6.0), false)
	knight.active = false
	var delayed: ActionData = knight.actions[&"knight_heavy_delay"]
	knight.start_attack(delayed.id)
	t = 0.0
	while t < 3.0 and not knight.runner.is_open(ActionData.Win.HITBOX):
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var hold := t - delayed.hitbox_start
	if hold < delayed.delay_min - 0.05 or hold > delayed.delay_max + 0.05 \
			or absf(hold - knight.swing_delay) > 0.05:
		fails.append("knight delayed overhead: hit %.2f s late (delay %.2f, want %.1f–%.1f)" % [hold,
			knight.swing_delay, delayed.delay_min, delayed.delay_max])
	out.append("knight_delay=%.2fs" % hold)
	await _until(func() -> bool: return not knight.is_attacking(), 3.0)

	# 6. A roll during a wind-up is caught: the swing holds, turned to the
	# landing.
	await _knight_reset(home * Vector3(0, 0, 2.2), true)
	knight.ai.goals = [{"kind": G.GUARD, "life": 10.0}]
	await _wait(0.2)
	var light: ActionData = knight.actions[&"hollow_light"]
	knight.start_attack(light.id)
	await _wait(0.1)
	await _tap(Vector2(1, 0))
	t = 0.1
	while t < 3.0 and knight.is_attacking() and not knight.runner.is_open(ActionData.Win.HITBOX):
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	var to_p := player.global_position - knight.global_position
	var off := rad_to_deg(absf(angle_difference(knight.rotation.y, atan2(to_p.x, to_p.z))))
	var late := t - light.hitbox_start
	if not knight.caught or late < d.roll_catch_hold - 0.05 or off > 35.0:
		fails.append("knight roll catch: caught %s, hit %.2f s late (want ≥ %.2f), %.0f° off the player" % [
			knight.caught, late, d.roll_catch_hold, off])
	out.append("knight_roll_catch=%.2fs off=%.0f°" % [late, off])
	player.input_override = {"move": Vector2.ZERO}

	knight.active = false
	knight._respawn_home()
	await _until(func() -> bool: return player.state == Player.State.LOCO, 4.0)
	player.hp = player.tuning.hp_max
	return " ".join(out)


func _knight_reset(at: Vector3, battle := false) -> void:
	await _enemy_reset(knight, at, battle)


## `e` at home (idle, full HP); the player at `at` facing it. `battle`: it
## starts fighting at once.
func _enemy_reset(e: Hollow, at: Vector3, battle := false) -> void:
	e.active = false  # it would start on the player while they are put in place
	e._respawn_home()
	player.hp = player.tuning.hp_max
	var to := e.home.origin - at
	await _defense_setup(at, atan2(to.x, to.z), [])
	e._respawn_home()
	e.active = true
	if battle:
		e.ai.on_hit()


# --- the paladin (MEL-wzrk) -----------------------------------------------------------

## The paladin: the shield stays up while it walks in; a blocked heavy costs
## stance, not HP; two quick blocked lights bring the counter (chance forced to
## 1), late enough to roll; its bash breaks a held guard within two and
## staggers through armor; sprinting round it gets behind; it dies to the
## heavies its armor says.
func _smoke_paladin(fails: PackedStringArray) -> String:
	var out := PackedStringArray()
	var d := paladin.ai_data
	# Each enemy can be fought alone: one at the end of its leash is still out
	# of the others' sight from home.
	for i in enemies.size():
		for j in range(i + 1, enemies.size()):
			var a := enemies[i]
			var b := enemies[j]
			var apart := a.home.origin.distance_to(b.home.origin)
			var reach := maxf(a.ai_data.leash_fight + b.ai_data.sight_range,
				b.ai_data.leash_fight + a.ai_data.sight_range)
			if apart <= reach:
				fails.append("%s and %s homes %.1f m apart (want > %.1f)" % [a.name, b.name, apart, reach])
	add_child(paladin)
	paladin.ai.rng.seed = 11
	var home := paladin.home
	var dt := 1.0 / Engine.physics_ticks_per_second
	var G := HollowAI.Goal
	var saved := [d.counter_chance, d.guard_chance, d.hold_min, d.hold_max]

	# 1. It walks in from 9 m behind the shield.
	await _enemy_reset(paladin, home * Vector3(0, 0, 9.0), true)
	var ticks := 0
	var up := 0
	var t := 0.0
	while t < 3.5:
		paladin.ai.goals = [{"kind": G.APPROACH, "life": 1.0}] as Array[Dictionary]
		await get_tree().physics_frame
		t += dt
		if t > 0.4:
			ticks += 1
			up += 1 if paladin.guarding else 0
	var walked := paladin.global_position.distance_to(home.origin)
	await _shot("19a_paladin_walks_in")
	if up < ticks or walked < 3.5 * paladin.body_tuning.walk_speed * 0.8:
		fails.append("paladin walk-in: guard up %d of %d ticks, %.1f m" % [up, ticks, walked])
	out.append("paladin_walk_in=%.1fm" % walked)

	# A steady target: it guards in place.
	d.guard_chance = 1.0
	d.hold_min = 0.5
	d.hold_max = 2.5
	d.counter_chance = 0.0

	# 2. A blocked heavy costs stance and no HP.
	await _paladin_guards(1.6)
	var heavy := player.action(&"heavy_a")
	var b0 := paladin.blocks
	_press(&"heavy")
	await _until(func() -> bool: return paladin.blocks > b0 or paladin.hits > 0, 2.5)
	var lost := paladin.stance_max - paladin.stance
	if paladin.blocks != b0 + 1 or absf(lost - heavy.stance_damage) > 0.5 or paladin.hp < paladin.max_hp:
		fails.append("paladin block: blocks %d, stance lost %.1f (want %.0f), hp %.0f / %.0f" % [
			paladin.blocks - b0, lost, heavy.stance_damage, paladin.hp, paladin.max_hp])

	# 3. Two quick lights into the shield: the counter. Standing there it lands;
	# a roll once the second light lets go dodges it.
	d.counter_chance = 1.0
	var counter: ActionData = paladin.model.right_weapon.applied(paladin.actions[&"paladin_counter"])
	for roll: bool in [false, true]:
		await _paladin_guards(1.6)
		b0 = paladin.blocks
		var c0 := paladin.counters
		_press(&"light")
		await _wait(0.45)
		_press(&"light")
		var came := await _until(func() -> bool: return paladin.counters > c0, 1.5)
		var blocked := paladin.blocks - b0
		t = 0.0
		var rolled := false
		while t < 2.0 and came and not paladin.runner.is_open(ActionData.Win.HITBOX):
			if roll and not rolled and t > counter.hitbox_start - 0.15:
				rolled = true
				_tap(Vector2(1, 0))
			await get_tree().physics_frame
			t += dt
		await _shot("19b_paladin_counter%s" % ("_rolled" if roll else ""))
		await _until(func() -> bool: return not paladin.is_attacking(), 2.0)
		var took := player.tuning.hp_max - player.hp
		var want := 0.0 if roll else counter.damage
		if not came or blocked != 2 or t < 0.55 or absf(took - want) > 0.5:
			fails.append("paladin counter (%s): came %s after %d blocks, hits %.2f s later, took %.1f (want %.1f)" % [
				"rolled" if roll else "stood", came, blocked, t, took, want])
		out.append("paladin_counter%s=%.0f@%.2fs" % ["_rolled" if roll else "", took, t])
		player._set_lock(null)
		await _until(func() -> bool: return player.state == Player.State.LOCO, 4.0)
	d.counter_chance = saved[0]
	d.guard_chance = saved[1]
	d.hold_min = saved[2]
	d.hold_max = saved[3]

	# 4. Its bash into a held guard: the first is held, the second breaks it
	# and a riposte follows.
	await _enemy_reset(paladin, home * Vector3(0, 0, 1.4), true)
	player._set_lock(paladin)
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	var bash: ActionData = paladin.actions[&"paladin_bash"]
	var results := PackedStringArray()
	var left := PackedStringArray()
	var on_hit := func(ev: HitEvent) -> void:
		results.append(HitEvent.Result.keys()[ev.result])
		left.append("%.0f" % player.stamina.value)
	player.hit_taken.connect(on_hit)
	var crits := player.crits_taken
	t = 0.0
	while t < 8.0 and not "GUARD_BREAK" in results:
		paladin.ai.forced = &"bash"
		await get_tree().physics_frame
		t += dt
		if paladin.is_attacking() and paladin.runner.action == bash and paladin.runner.t > 0.04 \
				and paladin.runner.t < 0.05 and results.is_empty():
			await _shot("19c_paladin_bash_windup")
	await _shot("19d_paladin_bash_break")
	player.input_override = {"move": Vector2.ZERO}
	var riposted := await _until(func() -> bool: return player.crits_taken > crits, 2.5)
	player.hit_taken.disconnect(on_hit)
	player._set_lock(null)
	if Array(results.slice(0, 2)) != ["BLOCKED", "GUARD_BREAK"] or not riposted:
		fails.append("paladin bash into a guard: %s (stamina %s), riposted %s" % [results, left, riposted])
	out.append("paladin_bash=%s stamina=%s" % ["+".join(results.slice(0, 2)), "/".join(left.slice(0, 2))])

	# 5. Unguarded, in armor: it staggers through the poise.
	await _until(func() -> bool: return player.state == Player.State.LOCO, 5.0)
	player.set_armor(_worn)
	await _enemy_reset(paladin, home * Vector3(0, 0, 1.4), true)
	paladin.active = false
	paladin.start_attack(bash.id)
	t = 0.0
	while t < 2.0 and player.hp == player.tuning.hp_max and paladin.is_attacking():
		await get_tree().physics_frame
		t += dt
	var hurt := player.tuning.hp_max - player.hp
	var want := bash.damage * (1.0 - player.armor_stats.absorb)
	if absf(hurt - want) > 0.1 or not player.is_action(&"flinch") or t < 0.4:
		fails.append("paladin bash in armor: took %.1f (want %.1f), flinch %s, after %.2f s" % [
			hurt, want, player.is_action(&"flinch"), t])
	out.append("paladin_bash_lands=%.2fs" % t)
	_wear_ballast()

	# 6. Sprinting round it gets to its side (then the back-check cuts);
	# circling it locked on doesn't.
	var bc0 := paladin.ai.back_checks
	var sprint := await _paladin_circle(true)
	var circled := paladin.ai.back_checks - bc0
	var locked := await _paladin_circle(false)
	if sprint < 90.0 or locked > 90.0:
		fails.append("paladin turn: %.0f° off its front sprinting round it (want > 90), %.0f° locked on (want < 90)" % [
			sprint, locked])
	# ... and circling it brings the back-check.
	if circled < 1:
		fails.append("paladin: sprinting round it for 3 s brought no back-check")
	out.append("paladin_flank=%.0f°/%.0f° back_checks=%d" % [sprint, locked, circled])

	# 6b. Staying behind it brings the back-check: it turns and cuts; a roll
	# timed on the cut gets through.
	for roll: bool in [false, true]:
		await _enemy_reset(paladin, home * Vector3(0.15, 0, -1.3), true)
		paladin.ai.goals = [{"kind": HollowAI.Goal.GUARD, "life": 0.2}]
		var checks := paladin.ai.back_checks
		var waited := 0.0
		while paladin.ai.back_checks == checks and waited < 2.0:
			await get_tree().physics_frame
			waited += 1.0 / Engine.physics_ticks_per_second
		var act := paladin.runner.action
		if paladin.ai.back_checks == checks or act == null or act.id != d.flank_left:
			fails.append("paladin back-check: none after %.1f s behind its left (%s)" % [waited,
				act.id if act != null else &"-"])
			break
		if roll:
			# Just before the cut (its roll catch holds a swing rolled early).
			await _until(func() -> bool: return paladin.runner.t >= act.hitbox_start - 0.15, 1.0)
			var away := _flat(player.global_position - paladin.global_position).normalized()
			var stick := away.rotated(Vector3.UP, -rig.yaw)
			_tap(Vector2(stick.x, stick.z))
		else:
			await _until(func() -> bool: return paladin.runner.t >= act.hitbox_start, 1.0)
			var to := _flat(player.global_position - paladin.global_position)
			var off := rad_to_deg(paladin.global_basis.z.angle_to(to))
			if off > 30.0:
				fails.append("paladin back-check: %.0f° off the player at its hit (want 30)" % off)
		await _until(func() -> bool: return not paladin.is_attacking(), 2.0)
		var taken := player.tuning.hp_max - player.hp
		if (taken > 0.0) == roll:
			fails.append("paladin back-check%s: took %.0f" % [" rolled" if roll else "", taken])
		out.append("paladin_back_check%s=%.1fs/%.0f" % ["_rolled" if roll else "", waited, taken])
		paladin.active = false
	player.input_override = {"move": Vector2.ZERO}

	# 6c. Strafing round it close, locked on, never attacking (a playtest's
	# loop: it swung straight past, then stood in its recovery while the
	# player walked to its back). Without its aim (lead, track_mult,
	# recover_turn) and with it: aimed, its swings land and the back is rare.
	var aim_saved := [d.lead, d.track_mult, d.recover_turn]
	d.lead = 0.0
	d.track_mult = 1.0
	d.recover_turn = 0.0
	var plain := await _paladin_strafe(1.3, 10.0)
	d.lead = aim_saved[0]
	d.track_mult = aim_saved[1]
	d.recover_turn = aim_saved[2]
	var aimed := await _paladin_strafe(1.3, 10.0)
	if aimed.hits < 2 or aimed.err > 25.0 or aimed.backs > 1 or aimed.backs >= maxi(plain.backs, 1):
		fails.append("paladin strafed round: %s (without its aim: %s), want >= 2 hits, err <= 25°, <= 1 back" % [
			aimed, plain])
	out.append("paladin_strafed=%d/%d hits err=%.0f° backs=%d (no aim: %d/%d err=%.0f° backs=%d)" % [
		aimed.hits, aimed.swings, aimed.err, aimed.backs, plain.hits, plain.swings, plain.err, plain.backs])

	# 6d. The shield bash against it (a playtest's loop: a bash cancelled its
	# swings, a heavy followed in the stagger). Its shield stays up through a
	# wind-up and a bash bounces off it, the player thrown back; into its idle
	# guard, the bounce brings its counter. From the side the bash lands, but
	# its plate cuts the stagger: none in hyperarmor, half before.
	var pbash := player.action(&"shield_bash")
	var overhead: ActionData = paladin.actions[&"hollow_heavy"]
	for guarded: bool in [false, true]:
		if guarded:
			await _paladin_guards(1.4)
		else:
			await _enemy_reset(paladin, home * Vector3(0, 0, 1.4), true)
			player._set_lock(paladin)
			var waited := 0.0
			while not paladin.is_attacking() and waited < 2.0:
				paladin.ai.forced = &"overhead"
				await get_tree().physics_frame
				waited += dt
		var bo0 := paladin.bounces
		var pb0 := player.bounced_count
		var co0 := paladin.counters
		var swing := paladin.runner.action
		await _press(&"skill")
		await _until(func() -> bool: return paladin.bounces > bo0 or paladin.hits > 0, 1.0)
		await _shot("19f_paladin_bash_bounced%s" % ("_guard" if guarded else "_windup"))
		var still := paladin.is_attacking() and paladin.runner.action == swing
		if paladin.bounces != bo0 + 1 or player.bounced_count != pb0 + 1 or not player.is_action(&"parried") \
				or (not guarded and not still) or (guarded and paladin.counters != co0 + 1):
			fails.append("paladin bash bounce (%s): bounces %d, player bounced %d (%s), swing goes on %s, counters %d" % [
				"guard" if guarded else "wind-up", paladin.bounces - bo0, player.bounced_count - pb0,
				player.runner.action.id if player.runner.action != null else &"-", still, paladin.counters - co0])
		out.append("paladin_bounce_%s=%s" % ["guard" if guarded else "windup",
			"counter" if paladin.counters > co0 else ("swing on" if still else "-")])
		player._set_lock(null)
		await _until(func() -> bool: return not paladin.is_attacking(), 3.0)
		await _until(func() -> bool: return player.state == Player.State.LOCO, 4.0)
	var staggered := PackedStringArray()
	for at: float in [0.45, 0.1]:  # in hyperarmor (0.3+), then before it
		await _enemy_reset(paladin, home * Vector3(0, 0, 1.4), false)
		paladin.active = false
		paladin.start_attack(overhead.id)
		await _until(func() -> bool: return paladin.runner.t >= at, 1.0)
		var hyper := paladin.runner.is_open(ActionData.Win.HYPERARMOR)
		var act := paladin.runner.action
		var ev := HitEvent.from_attack(player, pbash, player.model.left_weapon)
		ev.victim = paladin
		ev.position = paladin.global_position + Vector3.UP
		ev.direction = paladin.global_basis.x  # from its side, past the shield
		paladin.take_hit(ev)
		var held := 0.0
		while paladin.reaction == paladin.heavy_stagger and held < 2.0:
			await get_tree().physics_frame
			held += dt
		var want_s := ArmorRules.stagger(pbash.stagger, paladin.gear.stats.poise, hyper, paladin.gear.tuning)
		staggered.append("%.2f" % held)
		if absf(held - want_s) > 0.1 or hyper != (at > 0.3) or (want_s == 0.0 and paladin.runner.action != act):
			fails.append("paladin side bash at %.2f s: staggered %.2f s (want %.2f), swing %s" % [at, held, want_s,
				paladin.runner.action.id if paladin.runner.action != null else &"stopped"])
	if staggered[1] == "0.00":
		fails.append("paladin side bash before its hyperarmor didn't stagger it")
	out.append("paladin_side_bash=%ss" % "/".join(staggered))

	# 7. Heavies in the back until it falls: as many as its HP and armor say.
	await _enemy_reset(paladin, home * Vector3(0, 0, -2.0), false)
	paladin.active = false
	var n := 0
	while not paladin.is_dead() and n < 30:
		var ev := HitEvent.from_attack(player, heavy, player.model.right_weapon)
		ev.victim = paladin
		ev.position = paladin.global_position + Vector3.UP
		ev.direction = paladin.global_basis.z
		paladin.take_hit(ev)
		n += 1
		await get_tree().physics_frame
	var want_n := ceili(paladin.max_hp / (heavy.damage * (1.0 - paladin.gear.stats.absorb)))
	if n != want_n or want_n != 12:
		fails.append("paladin died to %d heavies (its armor says %d, want 12)" % [n, want_n])
	out.append("paladin_heavies=%d" % n)
	paladin._respawn_home()
	player.input_override = {"move": Vector2.ZERO}
	return " ".join(out)


# --- getting up (MEL-wzrk) ------------------------------------------------------------

## A charged heavy can't be repeated on an enemy's get-up, with no immunity
## behind it: hit early in the get-up or from behind it falls again; the knight
## and the paladin block one once the shield is up (and pay stance); the hollow
## rolls out of reach and can be hit in the roll. Floored from behind, each
## turns to face the player as it gets up. Then the player's own charged
## heavies, at the timing that looped the old get-up, from in front and behind.
## A blocked hit whose chip damage kills: the hollow (it blocks with its
## sword, which lets damage through) dies behind its guard and doesn't stand
## there dead (MEL-dmkc playtest).
func _smoke_block_kill(fails: PackedStringArray) -> String:
	if hollow.get_parent() == null:
		add_child(hollow)
	for x in enemies:
		x.active = false
	await _enemy_reset(hollow, hollow.home * Vector3(0, 0, 1.6), true)
	hollow.guarding = true
	hollow.hp = 1.0
	var ev := HitEvent.from_attack(player, player.action(&"heavy_a"), player.model.right_weapon)
	ev.victim = hollow
	ev.position = hollow.global_position + Vector3.UP
	ev.direction = -hollow.global_basis.z
	hollow.take_hit(ev)
	await _wait(0.3)
	if ev.result != HitEvent.Result.BLOCKED or not hollow.is_dead() or hollow.reaction != hollow.death:
		fails.append("block kill: result %s, dead %s, reaction %s (want the death clip)" % [
			HitEvent.Result.keys()[ev.result], hollow.is_dead(), hollow.reaction])
	var out := "block_kill=%s" % hollow.reaction
	await _enemy_reset(hollow, hollow.home * Vector3(0, 0, 1.6))
	return out


func _smoke_getups(fails: PackedStringArray) -> String:
	var out := PackedStringArray()
	var charged := player.action(&"heavy_charged")
	for e: Hollow in [hollow, knight, paladin]:
		if e.get_parent() == null:
			add_child(e)
		for x in enemies:
			x.active = false
		AttackTokens.reset()
		var d := e.ai_data
		var id := String(e.name).to_lower()
		var front := e.home * Vector3(0, 0, 1.3)
		var saved := d.wake_roll

		# 1. A hit on the get-up, from each side, early and late.
		d.wake_roll = 0.0
		for c: Array in [["early", 0.1, 1.0], ["late", 0.6, 1.0], ["behind", 0.6, -1.0]]:
			await _enemy_reset(e, front, true)
			_floor(e, charged, 1.0)
			await _until(func() -> bool: return e.reaction == e.knockdown_getup and e._step_t >= c[1], 4.0)
			var hp := e.hp
			var stance := e.stance
			_floor(e, charged, c[2])
			var blocks: bool = d.wake_guard > 0.0 and c[0] == "late"
			var fell := e.reaction == e.knockdown
			if fell == blocks or (blocks and (e.hp < hp or stance - e.stance < charged.stance_damage - 0.5)) \
					or (not blocks and e.hp >= hp):
				fails.append("%s get-up hit %s: fell %s, hp -%.0f, stance -%.0f (want %s)" % [id, c[0], fell,
					hp - e.hp, stance - e.stance, "a block" if blocks else "a fall"])

		# 2. The hollow's roll: out of reach, and a hit in it lands.
		if saved > 0.0:
			d.wake_roll = 1.0
			for hit: bool in [false, true]:
				await _enemy_reset(e, front, true)
				_floor(e, charged, 1.0)
				var rolls := e.wake_rolls
				await _until(func() -> bool: return e.wake_rolls > rolls, 4.0)
				var from := e.global_position
				if hit:
					await _wait(0.3)
					var hp := e.hp
					_floor(e, charged, 1.0)
					if e.hp >= hp or e.reaction == &"" or e.is_attacking():
						fails.append("%s roll: a hit in it did %.0f, %s" % [id, hp - e.hp, e.debug_state()])
				else:
					await _until(func() -> bool: return not e.is_attacking(), 2.0)
					var away := (e.global_position - from).dot(-e.home.basis.z)
					if away < 1.8:
						fails.append("%s roll: %.1f m away (want 1.8)" % [id, away])
					out.append("%s_roll=%.1fm" % [id, away])
			# After a riposte too: it lets go of the critical and rolls.
			await _enemy_reset(e, front, true)
			var r0 := e.wake_rolls
			e.crit_start(CritRules.Kind.RIPOSTE, player)
			var ev := HitEvent.from_attack(player, player.action(&"riposte"), player.model.right_weapon)
			ev.victim = e
			ev.direction = -e.global_basis.z
			e.crit_hit(ev)
			await _until(func() -> bool: return e.wake_rolls > r0, 4.0)
			if e.wake_rolls == r0 or e.crit_lock:
				fails.append("%s after a riposte: rolled %s, crit-locked %s" % [id, e.wake_rolls > r0, e.crit_lock])
		d.wake_roll = saved

		# 3. Floored from behind: the blow spins it round, so it falls away
		# from the player and lands facing them (MEL-wkhx: it used to fall
		# back into the player and spin round lying on the floor), gets up
		# without turning while low, and stands facing the player; the knight
		# and the paladin block a hit late in it.
		var back := e.home * Vector3(0, 0, -1.3)
		d.wake_roll = 0.0
		for late: bool in [false, true]:
			await _enemy_reset(e, back, true)
			_floor(e, charged, -1.0)
			if not late:
				var w := await _watch_getup(e)
				if w.landed > 30.0 or w.floor_turn > 5.0 or w.away < 0.0:
					fails.append("%s floored from behind: %.0f° off the player as it got up (want 30), turned %.0f° lying (want 5), its pelvis %+.1f m further from the player (want >= 0: not into them)"
						% [id, w.landed, w.floor_turn, w.away])
				out.append("%s_landed=%.0f°/%.1fm" % [id, w.landed, w.away])
			await _until(func() -> bool: return e.getting_up and e._step_t >= 0.95, 4.0)
			if late:
				var hp := e.hp
				_floor_at(e, charged, _flat(e.global_position - player.global_position).normalized())
				var fell := e.reaction == e.knockdown
				if d.wake_guard > 0.0 and (fell or e.hp < hp):
					fails.append("%s floored from behind: a hit late in the get-up went through (fell %s, hp -%.0f)"
						% [id, fell, hp - e.hp])
				continue
			await _until(func() -> bool: return not e.getting_up, 2.0)
			var to := _flat(player.global_position - e.global_position)
			var off := rad_to_deg(absf(angle_difference(e.rotation.y, atan2(to.x, to.z))))
			if off > 20.0:
				fails.append("%s floored from behind: stood %.0f° off the player (want 20)" % [id, off])
			out.append("%s_turned=%.0f°" % [id, 180.0 - off])
		d.wake_roll = saved

		# 4. The loop: after each fall, the next charged heavy at one timing,
		# from in front and from behind.
		var falls := 6
		for side: float in [1.0, -1.0]:
			var again := 0
			e.wake_rng.seed = 5
			for i in falls:
				await _enemy_reset(e, front if side > 0.0 else back, true)
				player._set_lock(e)
				player.stamina.value = player.stamina.max_value
				var k0 := e.knockdowns
				_floor(e, charged, side)
				await _wait(1.25)
				player.input_override = {"move": Vector2.ZERO, "heavy": true}
				await _wait(1.05)
				player.input_override = {"move": Vector2.ZERO}
				await _wait(0.8)
				again += e.knockdowns - k0 - 1
				player._set_lock(null)
				await _until(func() -> bool: return player.state == Player.State.LOCO, 4.0)
			var where := "" if side > 0.0 else " from behind"
			if again > falls / 2:
				fails.append("%s: %d of %d repeated charged heavies%s floored it again" % [id, again, falls, where])
			out.append("%s_refloored%s=%d/%d" % [id, "" if side > 0.0 else "_behind", again, falls])
		e.active = false
		e._respawn_home()
	player.input_override = {"move": Vector2.ZERO}
	return " ".join(out)


## Watches `e` from a knockdown to the end of its get-up: how far off the
## player it is as the get-up starts (deg), how much it turned while getting
## up with its pelvis under wake_turn_height (deg), how much further from the
## player its pelvis lies than it stood (m).
func _watch_getup(e: Hollow) -> Dictionary:
	var d0 := _flat(player.global_position - _pelvis_at(e)).length()
	var landed := -1.0
	var away := 0.0
	var floor_turn := 0.0
	var yaw := e.rotation.y
	var t := 0.0
	while t < 6.0:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if e.getting_up:
			if landed < 0.0:
				var to := _flat(player.global_position - e.global_position)
				landed = rad_to_deg(absf(angle_difference(e.rotation.y, atan2(to.x, to.z))))
				away = _flat(player.global_position - _pelvis_at(e)).length() - d0
			if e._pelvis_height() < e.ai_data.wake_turn_height:
				floor_turn += rad_to_deg(absf(angle_difference(yaw, e.rotation.y)))
		elif landed >= 0.0:
			break
		yaw = e.rotation.y
	return {"landed": landed, "floor_turn": floor_turn, "away": away}


## Where `e`'s pelvis is (world): its body, which a knockdown clip carries
## away from its root.
func _pelvis_at(e: Node3D) -> Vector3:
	var sk: Skeleton3D = e.model.skeleton
	var b := sk.find_bone(&"pelvis")
	return sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else e.global_position


## A charged heavy lands on `e`, from in front (1) or behind it (-1).
func _floor(e: Hollow, a: ActionData, side: float) -> void:
	_floor_at(e, a, -e.global_basis.z * side)


## A charged heavy lands on `e` going `dir` (attacker → victim).
func _floor_at(e: Hollow, a: ActionData, dir: Vector3) -> void:
	var ev := HitEvent.from_attack(player, a, player.model.right_weapon)
	ev.victim = e
	ev.position = e.global_position + Vector3.UP
	ev.direction = dir
	if e.reaction == &"":
		e.guarding = false
	e.take_hit(ev)


## The paladin behind its shield `from` m from the player, who is locked on.
func _paladin_guards(from: float) -> void:
	await _enemy_reset(paladin, paladin.home * Vector3(0, 0, from), true)
	paladin.ai.goals = [{"kind": HollowAI.Goal.GUARD, "life": 10.0}]
	player._set_lock(paladin)
	await _until(func() -> bool: return paladin.guard_weight > 0.9, 1.0)


## The player circles the paladin (which strafes in place) for 3 s, sprinting
## from 2.2 m or locked on from 2 m; returns the most it got off its front (deg).
func _paladin_circle(sprint: bool) -> float:
	var r := 2.2 if sprint else 2.0
	await _enemy_reset(paladin, paladin.home * Vector3(0, 0, r), true)
	if not sprint:
		player._set_lock(paladin)
	var most := 0.0
	var t := 0.0
	while t < 3.0:
		paladin.ai.goals = [{"kind": HollowAI.Goal.GUARD, "life": 1.0}]
		var to := _flat(player.global_position - paladin.global_position)
		var tangent := to.normalized().cross(Vector3.UP)
		var dir := (tangent - to.normalized() * (to.length() - r)).normalized()
		var stick := dir.rotated(Vector3.UP, -rig.yaw)
		player.input_override = {"move": Vector2(stick.x, stick.z), "roll": sprint}
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		to = _flat(player.global_position - paladin.global_position)
		most = maxf(most, rad_to_deg(paladin.global_basis.z.angle_to(to)))
	if sprint:
		await _shot("19e_paladin_flanked")
	player._set_lock(null)
	player.input_override = {"move": Vector2.ZERO}
	return most


## The player strafes round the paladin locked on, `r` m out, for `secs` s and
## never attacks; the paladin fights as it likes. Returns {swings, hits (taken),
## err: median degrees between its front and the player at each swing's hitbox,
## backs: times the player got into backstab position}. HP is topped up.
func _paladin_strafe(r: float, secs: float) -> Dictionary:
	await _enemy_reset(paladin, paladin.home * Vector3(0, 0, r), true)
	player._set_lock(paladin)
	var swings0: int = paladin.ai.swings
	var hits := 0
	var backs := 0
	var was_back := false
	var errs: Array[float] = []
	var cur: ActionData = null
	var done := false
	var last_t := 0.0
	var t := 0.0
	while t < secs:
		var to := _flat(player.global_position - paladin.global_position)
		var tangent := to.normalized().cross(Vector3.UP)
		var dir := (tangent - to.normalized() * (to.length() - r)).normalized()
		var stick := dir.rotated(Vector3.UP, -rig.yaw)
		player.input_override = {"move": Vector2(stick.x, stick.z)}
		var hp := player.hp
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if player.hp < hp:
			hits += 1
			player.hp = player.tuning.hp_max
		var a := paladin.runner.action if paladin.is_attacking() else null
		if a != cur or (a != null and paladin.runner.t < last_t):
			cur = a
			done = false
		if a != null:
			last_t = paladin.runner.t
		if cur != null and not done and cur.hitbox_end > cur.hitbox_start \
				and paladin.runner.t >= cur.hitbox_start:
			to = _flat(player.global_position - paladin.global_position)
			errs.append(rad_to_deg(paladin.global_basis.z.angle_to(to)))
			done = true
		var back := player.crit_kind_for(paladin) == CritRules.Kind.BACKSTAB
		if back and not was_back:
			backs += 1
		was_back = back
	player._set_lock(null)
	player.input_override = {"move": Vector2.ZERO}
	paladin.active = false
	errs.sort()
	return {"swings": paladin.ai.swings - swings0, "hits": hits,
		"err": errs[errs.size() / 2] if not errs.is_empty() else 180.0, "backs": backs}


# --- sound and effects (Phase 11) -------------------------------------------------

## Each outcome plays one sound and one effect on its tick, nothing twice; a
## swing whooshes once and draws its trail; running steps, a roll rolls; a
## 20-hit burst stays within the voice pool.
func _smoke_fx(fails: PackedStringArray) -> String:
	var out := PackedStringArray()
	var sfx := Sfx.main
	var vfx := Vfx.main
	var combat_ids := [&"hit_flesh", &"hit_heavy", &"hurt", &"block", &"deflect", &"guard_break"]
	await _defense_setup(Vector3(-3, 0, 2.5), 0.0, [])
	var light: ActionData = player.actions[&"light_a"]
	var heavy: ActionData = player.actions[&"heavy_a"]
	var cases := [
		[HitEvent.Result.HIT, light, dummy, &"hit_flesh", &"hit"],
		[HitEvent.Result.HIT, heavy, dummy, &"hit_heavy", &"hit_heavy"],
		[HitEvent.Result.HIT, light, player, &"hurt", &"hit"],
		[HitEvent.Result.BLOCKED, light, player, &"block", &"block"],
		[HitEvent.Result.DEFLECTED, light, player, &"deflect", &"deflect"],
		[HitEvent.Result.GUARD_BREAK, heavy, dummy, &"guard_break", &"guard_break"],
	]
	var ok := 0
	for c in cases:
		await get_tree().physics_frame
		var ev := HitEvent.new()
		ev.attacker = dummy2
		ev.victim = c[2]
		ev.action = c[1]
		ev.damage = 0.0
		ev.tier = (c[1] as ActionData).tier
		ev.result = c[0]
		ev.position = (c[2] as Node3D).global_position + Vector3.UP
		ev.direction = Vector3(0, 0, 1)
		feedback.play(ev)
		var sounds := 0
		for id in combat_ids:
			sounds += sfx.played_now(id)
		if sfx.played_now(c[3]) != 1 or sounds != 1 or vfx.played_now(c[4]) != 1:
			fails.append("fx %s: sound %s ×%d (combat sounds %d), effect %s ×%d" % [
				HitEvent.Result.keys()[c[0]], c[3], sfx.played_now(c[3]), sounds, c[4], vfx.played_now(c[4])])
		else:
			ok += 1
		await _wait(0.05)
		await _shot("11_fx_%s" % c[3])
	out.append("fx_outcomes=%d/%d%s" % [ok, cases.size(), " (private takes)" if sfx.overrides != null else ""])
	await _wait(0.4)

	# A light in the air: one whoosh, a trail while it swings.
	var pfx: ActorFx = player.get_node("Fx")
	await _reset(Vector3(8, 0, -6), PI)
	var w0 := pfx.whooshes
	var trail_max := 0
	player.input_override = {"light": true}
	for i in 50:
		await get_tree().physics_frame
		if i == 1:
			player.input_override = {}
		if pfx.trail.samples.size() >= 6 and trail_max < 6:
			await _shot("11_fx_trail")
		trail_max = maxi(trail_max, pfx.trail.samples.size())
	if pfx.whooshes != w0 + 1 or trail_max < 3:
		fails.append("fx swing: whooshes %d (want 1), trail samples %d" % [pfx.whooshes - w0, trail_max])
	out.append("whoosh=%d trail=%d" % [pfx.whooshes - w0, trail_max])
	await _wait(0.5)

	# Running: footsteps (and none standing); a roll: its sound.
	await _reset(Vector3(8, 0, -6), 0.0)
	var s0 := pfx.steps
	await _wait(1.0)
	var idle_steps := pfx.steps - s0
	s0 = pfx.steps
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(1.5)
	var run_steps := pfx.steps - s0
	player.input_override = {"move": Vector2.ZERO}
	var r0: int = sfx.counts.get(&"roll", 0)
	await _tap(Vector2(0, -1))
	await _wait(0.8)
	var rolled: int = sfx.counts.get(&"roll", 0) - r0
	if idle_steps != 0 or run_steps < 3 or run_steps > 9 or rolled != 1:
		fails.append("fx foley: %d steps standing, %d running 1.5 s, roll sounds %d" % [idle_steps, run_steps, rolled])
	out.append("steps=%d roll=%d" % [run_steps, rolled])

	# A pooled burst moved far from its last spot starts there, not smeared
	# along the move by physics interpolation (dust trailing back to where
	# that emitter last fired).
	var pool: Array = vfx._bursts[&"dust_step"]
	var far := Vector3(-12, 0, 12)
	for i in pool.size():
		vfx.dust(far, &"step")
	await get_tree().physics_frame
	var moved: CPUParticles3D = pool[vfx._next[&"dust_step"]]
	vfx.dust(far + Vector3(10, 0, 0), &"step")
	await get_tree().process_frame
	var smear := moved.get_global_transform_interpolated().origin.distance_to(far + Vector3(10, 0, 0))
	if smear > 0.01:
		fails.append("fx pooled dust drawn %.2f m from where it was placed" % smear)
	out.append("dust_smear=%.2f" % smear)

	# Body falls happened earlier (knockdowns, backstabs, deaths).
	var falls := 0
	for d in [dummy, dummy2, dummy3, hollow]:
		falls += (d.get_node("Fx") as ActorFx).falls
	if falls == 0:
		fails.append("fx: no body falls detected in the whole run")
	out.append("falls=%d" % falls)

	# A 20-hit burst over 20 ticks: the pool never goes past its size.
	var peak_voices := 0
	for i in 20:
		var ev := HitEvent.new()
		ev.attacker = dummy2
		ev.victim = dummy
		ev.action = light
		ev.tier = light.tier
		ev.position = dummy.global_position + Vector3.UP
		ev.direction = Vector3(0, 0, 1)
		feedback.play(ev)
		peak_voices = maxi(peak_voices, sfx.pool.count())
		await get_tree().physics_frame
	if peak_voices > sfx.library.voices or sfx.pool.count(&"hit_flesh") > sfx.event(&"hit_flesh").max_voices:
		fails.append("fx burst: %d voices (cap %d)" % [peak_voices, sfx.library.voices])
	out.append("burst_voices=%d/%d dropped=%d" % [peak_voices, sfx.library.voices, sfx.dropped])
	return " ".join(out)


# --- foot IK and head look-at (Phase 12) --------------------------------------------

## The stairs (10 steps of 0.2 × 0.35 m, x -17..-13, z -6.85..-3.35) and the ramp.
const STAIRS_FOOT := Vector3(-15, 0, -9)
const STAIRS_TOP := Vector3(-15, 2.1, -1.5)
const STAIRS_MID := Vector3(-15, 0.9, -5.1)
const RAMP_FOOT := Vector3(15, 0, -12)

## Walks (or stands, `dir` zero) for `seconds` from `from` facing `yaw`,
## sampling the player's IK each tick: planted feet's errors at full weight
## (|final ankle height - (ground + animated height)|, m) and the deepest
## pelvis drop.
func _ik_walk(from: Vector3, yaw: float, seconds: float, dir: Vector2) -> Dictionary:
	await _reset(from, yaw)
	var ik := player.get_node(^"IK") as BodyIK
	await _until(func() -> bool: return ik.feet_weight >= 1.0, 1.0)
	var errs: Array[float] = []
	var drop := 0.0
	player.input_override = {"move": dir, "walk": true}
	for i in int(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		drop = minf(drop, ik.pelvis * ik.feet_weight)
		if ik.feet_weight < 1.0:
			continue
		for f in ik.feet:
			if f.planted and not is_nan(f.ground):
				errs.append(absf(f.error))
	player.input_override = {"move": Vector2.ZERO}
	errs.sort()
	var n := errs.size()
	return {"n": n, "p50": errs[n / 2] if n > 0 else 0.0, "p90": errs[n * 9 / 10] if n > 0 else 0.0,
		"max": errs[n - 1] if n > 0 else 0.0, "drop": drop, "y": player.global_position.y}


static func _ik_line(tag: String, r: Dictionary) -> String:
	return "%s n=%d p50=%.3f p90=%.3f max=%.3f drop=%.2f y=%.2f" % [tag, r.n, r.p50, r.p90, r.max,
		r.drop, r.y]


## `-- --footik`: the stairs and ramp walks, logged (no pass / fail).
func _footik() -> void:
	await _wait(0.5)
	for run in [["stand_on_stairs", STAIRS_MID, PI, 1.5, Vector2.ZERO],
			["stairs_up", STAIRS_FOOT, 0.0, 5.0, Vector2(0, -1)],
			["stairs_down", STAIRS_TOP, PI, 4.0, Vector2(0, -1)],
			["ramp_up", RAMP_FOOT, 0.0, 6.0, Vector2(0, -1)],
			["flat", Vector3(0, 0, -15), PI, 2.0, Vector2(0, -1)]]:
		var r := await _ik_walk(run[1], run[2], run[3], run[4])
		print("FOOTIK " + _ik_line(run[0], r))
		await _shot("12_" + run[0])
	if not hollow.is_inside_tree():
		hollow.free()
	await _quiet()
	get_tree().quit(0)


## Smoke: planted feet within 3 cm of the steps (90% of samples) standing on
## the stairs and walking up them; the pelvis drop within its limit; no IK in
## a roll; the head tracks a lock target within 10° (inside its reach).
func _smoke_ik(fails: PackedStringArray) -> String:
	var ik := player.get_node(^"IK") as BodyIK
	var out: Array[String] = []
	var stand := await _ik_walk(STAIRS_MID, PI, 1.0, Vector2.ZERO)
	var up := await _ik_walk(STAIRS_FOOT, 0.0, 5.0, Vector2(0, -1))
	for r: Dictionary in [stand, up]:
		if r.n == 0 or r.p90 > 0.03 or r.drop < -ik.tuning.pelvis_max - 0.001:
			fails.append("foot IK on stairs: " + _ik_line("", r))
	out.append("ik_stand_p90=%.3f ik_stairs_p90=%.3f drop=%.2f" % [stand.p90, up.p90, minf(stand.drop, up.drop)])
	# A roll: the feet let go.
	await _reset(Vector3(0, 0, -15), PI)
	await _until(func() -> bool: return ik.feet_weight >= 1.0, 1.0)
	await _tap(Vector2(0, -1))
	await _until(func() -> bool: return player.is_action(&"roll"), 0.5)
	await _wait(0.15)
	var in_roll := ik.feet_weight
	player.input_override = {"move": Vector2.ZERO}
	if in_roll > 0.0:
		fails.append("foot IK during a roll: weight %.2f" % in_roll)
	out.append("ik_roll_weight=%.2f" % in_roll)
	await _wait(1.0)
	# The head: locked on a dummy in front, then on one off to the side while
	# the body turns; the head stays on it.
	await _reset(dummy.global_position + Vector3(2.5, 0, -2.5), 0.0)
	player._set_lock(dummy)
	var looked := await _until(func() -> bool: return ik.look_weight >= 1.0, 1.0)
	await _wait(0.3)
	var err := ik.look_error
	player._set_lock(null)
	if not looked or err < 0.0 or err > 10.0:
		fails.append("head look-at: weight %.2f, yaw error %.1f°" % [ik.look_weight, err])
	out.append("look_err=%.1f" % err)
	return " ".join(out)



# --- input history (Phase 14b) --------------------------------------------------------

## Each outcome the input bar shows, from scripted presses: fired at once,
## replaced by a later press, fired from the buffer (+ms), expired, cleared by
## a hit, refused, and a guard press that never raised the guard.
func _smoke_inputs(fails: PackedStringArray) -> String:
	await _reset(Vector3(0, 0, -15), PI)
	player.hp = player.tuning.hp_max
	await _wait(0.3)
	var n0 := player.presses.count
	var loco := func() -> bool: return player.state == Player.State.LOCO
	var at := func(t: float) -> Callable: return func() -> bool: return player.runner.t >= t
	await _press(&"light")  # 1 fires at once
	await _until(loco, 2.0)
	await _press(&"light")  # 2
	await _until(at.call(0.1), 1.0)
	await _press(&"heavy")  # 3 replaced by 4
	await _press(&"light")  # 4 fires light_b when the chain opens (0.33 s)
	await _until(loco, 3.0)
	await _wait(0.3)
	await _tap(Vector2(0, -1))  # 5 (fires on the release, next tick)
	await _wait(0.05)
	player.input_override = {}
	await _press(&"heal")  # 6 expires during the roll
	await _until(loco, 2.0)
	await _wait(0.3)
	await _press(&"light")  # 7
	await _until(at.call(0.1), 1.0)
	await _press(&"heavy")  # 8 lost to a hit
	player.take_hit(_hit_event(player.action(&"dummy_light")))
	await _until(loco, 3.0)
	await _wait(0.3)
	await _press(&"swap_right")  # 9 nothing to swap
	await _wait(0.1)
	await _press(&"light")  # 10
	await _until(at.call(0.1), 1.0)
	await _press(&"guard")  # 11 released before light_a ends
	await _until(loco, 2.0)
	await _wait(0.1)
	var O := InputHistory.Outcome
	var want := [[&"light", O.FIRED, "light_a"], [&"light", O.FIRED, "light_a"],
		[&"heavy", O.REPLACED, "→ light"], [&"light", O.FIRED, "light_b +"], [&"roll", O.FIRED, "roll"],
		[&"heal", O.EXPIRED, "in roll"], [&"light", O.FIRED, "light_a"], [&"heavy", O.CLEARED, "hit"],
		[&"swap_right", O.REFUSED, "nothing to swap"], [&"light", O.FIRED, "light_a"],
		[&"guard", O.REFUSED, "in light_a"]]
	var got := player.presses.entries.filter(func(e: Dictionary) -> bool: return e.n > n0)
	var ok := 0
	for i in want.size():
		var e: Dictionary = got[i] if i < got.size() else {}
		if not e.is_empty() and e.button == want[i][0] and e.outcome == want[i][1] \
				and String(e.detail).begins_with(want[i][2]):
			ok += 1
		else:
			fails.append("input %d: %s (want %s %s %s)" % [i + 1, "none" if e.is_empty() else "%s %s %s" % [
				e.button, O.keys()[e.outcome], e.detail], want[i][0], O.keys()[want[i][1]], want[i][2]])
	if got.size() != want.size():
		fails.append("inputs: %d presses logged, want %d" % [got.size(), want.size()])
	# A tap shorter than a tick: pressed and released in one event flush. The
	# polled state never sees it down; the just-pressed read must.
	player.input_override = null
	await _wait(0.2)
	var n1 := player.presses.count
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = &"attack_light"
		ev.pressed = down
		Input.parse_input_event(ev)
	var settled := func() -> bool: return player.presses.count > n1 and player.presses.entries[-1].outcome != O.PENDING
	await _until(settled, 1.0)
	var tap: Dictionary = player.presses.entries[-1] if player.presses.count > n1 else {}
	if tap.is_empty() or tap.outcome != O.FIRED:
		fails.append("sub-tick tap: %s (want light FIRED)" % ("no entry" if tap.is_empty() else "%s %s %s" % [
			tap.button, O.keys()[tap.outcome], tap.detail]))
	else:
		ok += 1
	player.input_override = {}
	await _until(loco, 2.0)
	player.hp = player.tuning.hp_max
	return "inputs=%d/%d" % [ok, want.size() + 1]


# --- loadouts and stances (Phase 14) -----------------------------------------------

## Starts in sword_shield with the shield in hand. D-pad left while running:
## stow_left on the upper body (speed kept, no guard), the shield on the back
## at 0.3 s, the sword stance; again: draw_left back to sword_shield. A roll or
## a hit before the switch point cancels and keeps the shield. D-pad right
## does nothing (one right-hand weapon).
func _smoke_stance(fails: PackedStringArray) -> String:
	var shield_id := &"heater_shield"
	await _reset(Vector3(0, 0, -15), PI)
	await _wait(0.3)
	if player.stance.id != &"sword_shield" or player.model.shield == null or not player.model.worn.is_empty():
		fails.append("start loadout: stance %s, shield in hand %s, worn %s" % [player.stance.id,
			player.model.shield != null, player.model.worn.keys()])
	if player.arm_weight < 0.99 or player.slots.layer_clip("guard") != &"ual2/Shield_OneShot":
		fails.append("sword_shield layers: arm %.2f, guard clip %s" % [player.arm_weight,
			player.slots.layer_clip("guard")])
	var out: Array[String] = []
	for want: StringName in [&"sword", &"sword_shield"]:
		var sprint := want == &"sword_shield"  # the first swap while running, the second sprinting
		var r := await _swap_walk(&"swap_left", sprint)
		var keep := player.tuning.sprint_speed if sprint else player.tuning.run_speed
		var stowed := want == &"sword"
		if not r.started or absf(r.time - 0.6) > 0.05 or absf(r.switch_at - 0.3) > 0.03:
			fails.append("swap to %s: started %s, %.2f s, switch at %.2f (want 0.60 / 0.30)" % [
				want, r.started, r.time, r.switch_at])
		if r.speed_min < keep - 0.1 or r.guarded:
			fails.append("swap to %s: speed fell to %.2f m/s (want %.2f), guard up %s" % [want,
				r.speed_min, keep, r.guarded])
		if player.stance.id != want or (player.model.shield == null) != stowed \
				or player.model.worn.has(shield_id) != stowed:
			fails.append("after swap: stance %s (want %s), shield in hand %s, worn %s" % [
				player.stance.id, want, player.model.shield != null, player.model.worn.keys()])
		var guard_clip := player.slots.layer_clip("guard")
		if guard_clip != player.stance.guard_clip:
			fails.append("after swap to %s: guard clip %s" % [want, guard_clip])
		await _wait(0.4)
		await _shot("8a_stance_" + String(want))
		if stowed and player.arm_weight > 0.01:
			fails.append("sword stance: arm layer still %.2f" % player.arm_weight)
		out.append("%s_%s=%.2f" % [want, "sprint" if sprint else "run", r.speed_min])
	# Cancels: a roll, then a hit, before the switch point.
	for how in ["roll", "hit"]:
		await _reset(Vector3(0, 0, -15), PI)
		player.hp = player.tuning.hp_max
		await _press(&"swap_left")
		await _until(func() -> bool: return player.swapping(), 0.3)
		await _wait(0.12)
		if how == "roll":
			await _tap(Vector2(0, -1))
		else:
			player.take_hit(_hit_event(player.action(&"dummy_light")))
		await _wait(0.4)
		player.input_override = {"move": Vector2.ZERO}
		if player.swapping() or player.stance.id != &"sword_shield" or player.model.shield == null:
			fails.append("swap cancelled by a %s: still swapping %s, stance %s, shield %s" % [how,
				player.swapping(), player.stance.id, player.model.shield != null])
		await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
	# The roll tucks the shield arm in front; the shield hand keeps its fist.
	await _reset(Vector3(0, 0, -15), PI)
	await _tap(Vector2(0, -1))
	await _wait(0.25)
	await _shot("8d_roll")
	player.input_override = {"move": Vector2.ZERO}
	if player.tuck_weight < 0.99 or player.grip_weight < 0.99:
		fails.append("roll with the shield: tuck %.2f, grip %.2f (want 1)" % [player.tuck_weight,
			player.grip_weight])
	await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
	await _wait(0.3)
	if player.tuck_weight > 0.01:
		fails.append("tuck layer still %.2f after the roll" % player.tuck_weight)
	await _press(&"swap_right")
	await _wait(0.1)
	if player.swapping():
		fails.append("swap_right started with one right-hand weapon")
	await _wait(0.5)
	# The reach (pictures only): stow, then draw, caught near the switch.
	for tag in ["8b_stow", "8c_draw"]:
		await _press(&"swap_left")
		await _until(func() -> bool: return player.swapping(), 0.3)
		await _wait(0.27)
		await _shot(tag)
		await _until(func() -> bool: return not player.swapping(), 1.0)
		await _wait(0.3)
	return "stance " + " ".join(out)


## The shield in combat (Phase 15): with it in hand a block takes no damage
## and costs 55% stamina, sounds like the shield and sparks from its face; a
## perfect guard parries (the dummy thrown open for parried_time); rolls cost
## × 1.15 and regen runs × 0.85; the skill is the shield bash (8 damage, 15
## stance). Stowed, the sword's numbers come back and the skill is refused.
func _smoke_shield(fails: PackedStringArray) -> String:
	var events: Array[HitEvent] = []
	var on_hit := func(ev: HitEvent) -> void: events.append(ev)
	player.hit_taken.connect(on_hit)
	var front := dummy.global_basis.z
	var at := dummy.global_position + front * 1.3
	var face := atan2(-front.x, -front.z)
	var interval := dummy.attack_interval
	dummy.attack_interval = 0.4
	var light: ActionData = player.actions[&"dummy_light"]
	var out: Array[String] = []
	for shielded in [true, false]:
		if (player.stance.id == &"sword_shield") != shielded:
			await _reset(Vector3(0, 0, -15), PI)
			await _press(&"swap_left")
			await _until(func() -> bool: return not player.swapping(), 1.5)
			await _wait(0.2)
		var tag := "shield" if shielded else "sword"
		var s := player.guard_data()
		if s.parry != shielded or GuardData.is_shield(player.model) != shielded:
			fails.append("%s: stance %s, parry %s" % [tag, player.stance.id, s.parry])
		# Block: chip, stamina, sound, sparks at the shield.
		dummy.attacks_enabled = true
		await _defense_setup(at, face, [&"dummy_light"])
		events.clear()
		player.input_override = {"move": Vector2.ZERO, "guard": true}
		var hp0 := player.hp
		var st0 := player.stamina.value
		var block_sfx := &"block_shield" if shielded else &"block"
		var n0: int = Sfx.main.counts.get(block_sfx, 0)
		await _until(func() -> bool: return not events.is_empty(), 3.0)
		var chip := light.damage * (1.0 - s.absorb)
		var cost := light.block_stamina * (1.0 - s.stability)
		var ev: HitEvent = events[0] if not events.is_empty() else null
		if ev == null or ev.result != HitEvent.Result.BLOCKED or ev.on_shield != shielded \
				or absf(player.hp - (hp0 - chip)) > 0.01 or absf(player.stamina.value - (st0 - cost)) > 1.0:
			fails.append("%s block: %s hp %.1f (want %.1f) stamina %.1f (want ~%.1f)" % [tag,
				"none" if ev == null else "%s on_shield %s" % [HitEvent.Result.keys()[ev.result], ev.on_shield],
				player.hp, hp0 - chip, player.stamina.value, st0 - cost])
		if Sfx.main.counts.get(block_sfx, 0) != n0 + 1:
			fails.append("%s block: no %s sound" % [tag, block_sfx])
		if shielded and ev != null and ev.position.distance_to(player.model.shield_face()) > 0.15:
			fails.append("shield block sparks %.2f m from the shield face" % ev.position.distance_to(
				player.model.shield_face()))
		if shielded:
			await _shot("9a_shield_block")
		out.append("%s_block=%.0f/%.1f" % [tag, chip, st0 - player.stamina.value])
		player.input_override = {"move": Vector2.ZERO}
		await _wait(0.6)
		# Perfect guard: a parry with the shield, a deflect without.
		await _defense_setup(at, face, [&"dummy_light"])
		events.clear()
		var parries0 := dummy.parries
		await _until(func() -> bool: return dummy.is_attacking() \
				and dummy.runner.t >= light.hitbox_start - 0.06, 3.0)
		player.input_override = {"move": Vector2.ZERO, "guard": true}
		await _until(func() -> bool: return not events.is_empty(), 1.0)
		await get_tree().physics_frame
		var open := dummy.crit_open
		var want_open := dummy.parried_time if shielded else dummy.deflected_time
		ev = events[0] if not events.is_empty() else null
		if ev == null or ev.result != HitEvent.Result.DEFLECTED or ev.on_shield != shielded \
				or dummy.parries - parries0 != (1 if shielded else 0) or absf(open - want_open) > 0.1 \
				or player.defense_log != ("PARRY" if shielded else "DEFLECT"):
			fails.append("%s perfect guard: %s, parries +%d, open %.2f (want %.2f), callout %s" % [tag,
				"none" if ev == null else "%s on_shield %s" % [HitEvent.Result.keys()[ev.result], ev.on_shield],
				dummy.parries - parries0, open, want_open, player.defense_log])
		if shielded:
			await _shot("9b_parry")
		out.append("%s_open=%.2f" % [tag, open])
		player.input_override = {"move": Vector2.ZERO}
		dummy.attacks_enabled = false
		await _until(func() -> bool: return dummy.crit_open <= 0.0, 3.0)
		# Roll cost and regen.
		await _defense_setup(at, face, [&"dummy_light"])
		st0 = player.stamina.value
		await _tap(Vector2(0, -1))
		await _wait(0.1)
		var roll_cost := st0 - player.stamina.value
		var want_cost: float = player.action(&"roll").stamina_cost * (1.15 if shielded else 1.0)
		if absf(roll_cost - want_cost) > 0.5:
			fails.append("%s roll cost %.1f (want %.1f)" % [tag, roll_cost, want_cost])
		player.input_override = {"move": Vector2.ZERO}
		await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
		player.stamina.value = 20.0
		player.stamina.tick(10.0, 0.0)  # past the regen delay, no regen
		await _wait(0.5)
		var rate := (player.stamina.value - 20.0) / 0.5
		var want_rate := player.stamina.regen_rate * (0.85 if shielded else 1.0)
		if absf(rate - want_rate) > 3.0:
			fails.append("%s regen %.1f/s (want %.1f)" % [tag, rate, want_rate])
		out.append("%s_roll=%.1f regen=%.0f" % [tag, roll_cost, rate])
		# The skill: the shield bash, or refused without the shield.
		await _defense_setup(at, face, [&"dummy_light"])
		var landed: Array[HitEvent] = []
		var on_land := func(e: HitEvent) -> void: landed.append(e)
		player.hit_landed.connect(on_land)
		var hp_d := dummy.hp
		var stance_d := dummy.stance
		await _press(&"skill")
		var bashed := await _until(func() -> bool: return player.is_action(&"shield_bash"), 0.3)
		if shielded:
			await _until(func() -> bool: return not landed.is_empty(), 1.0)
			if not bashed or landed.is_empty() or absf(hp_d - dummy.hp - 8.0) > 0.01 \
					or absf(stance_d - dummy.stance - 15.0) > 0.5:
				fails.append("shield bash: started %s, hits %d, dummy hp -%.1f stance -%.1f (want 8 / 15)" % [
					bashed, landed.size(), hp_d - dummy.hp, stance_d - dummy.stance])
			# It staggers the dummy; a light right after lands while it lasts.
			var staggered := dummy.reaction == dummy.heavy_stagger
			var bash_hp := hp_d - dummy.hp
			var bash_stance := stance_d - dummy.stance
			await _wait(0.05)
			await _shot("9c_bash")
			# Pressed as a player would: within the buffer (0.25 s) of the chain window.
			var chain_at := player.action(&"shield_bash").chain_start - 0.1
			await _until(func() -> bool: return not player.is_action(&"shield_bash") or player.runner.t >= chain_at, 1.0)
			player.buffer.push(&"light", Vector2.ZERO)
			var bash_t := Time.get_ticks_msec()
			await _until(func() -> bool: return landed.size() >= 2, 1.0)
			var follow_ms := Time.get_ticks_msec() - bash_t
			var follow: StringName = landed[1].action.id if landed.size() >= 2 else &""
			var left_ms := int((player.action(&"shield_bash").stagger - 0.05) * 1000.0)
			if not staggered or follow != &"light_a" or follow_ms >= left_ms:
				fails.append("bash follow-up: staggered %s, then %s (want light_a) after %d ms (stagger left %d)" % [
					staggered, follow, follow_ms, left_ms])
			out.append("bash=%.0f/%.0f follow=%dms" % [bash_hp, bash_stance, follow_ms])
			# Locked on from 2 m: the warp brings the shield (not the sword) in range.
			await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
			await _defense_setup(dummy.global_position + front * 2.0, face, [&"dummy_light"])
			player._set_lock(dummy)
			landed.clear()
			await _press(&"skill")
			await _until(func() -> bool: return not landed.is_empty(), 1.2)
			var gap := player._flat_to(dummy.global_position).length()
			player._set_lock(null)
			if landed.is_empty():
				fails.append("locked bash from 2 m missed (ended %.2f m away)" % gap)
			out.append("locked_bash_gap=%.2f" % gap)
		else:
			var last: Dictionary = player.presses.entries[-1]
			if bashed or last.button != &"skill" or last.outcome != InputHistory.Outcome.REFUSED:
				fails.append("skill without the shield: bash %s, press %s %s" % [bashed, last.button,
					InputHistory.Outcome.keys()[last.outcome]])
		player.hit_landed.disconnect(on_land)
		await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
		await _wait(0.3)
	# Draw the shield again for what follows.
	await _reset(Vector3(0, 0, -15), PI)
	await _press(&"swap_left")
	await _until(func() -> bool: return not player.swapping(), 1.5)
	await _wait(0.2)
	player.hit_taken.disconnect(on_hit)
	dummy.attack_interval = interval
	dummy.reset()
	return "shield " + " ".join(out)


## Runs (or sprints) forward, presses `button` and holds guard; tracks the
## swap until it ends: {started, time, switch_at (stance change), speed_min,
## guarded}.
func _swap_walk(button: StringName, sprint := false) -> Dictionary:
	var out := {"started": false, "time": 0.0, "switch_at": -1.0, "speed_min": INF, "guarded": false}
	var walk := {"move": Vector2(0, -1), "roll": sprint}
	player.input_override = walk
	await _wait(1.0)
	var s0 := player.stance
	player.input_override = walk.merged({button: true, "guard": true})
	if not await _until(func() -> bool: return player.swapping(), 0.3):
		player.input_override = {"move": Vector2.ZERO}
		return out
	out.started = true
	player.input_override = walk.merged({"guard": true})
	var dt := 1.0 / Engine.physics_ticks_per_second
	while player.swapping():
		out.time += dt
		out.speed_min = minf(out.speed_min, player.loco.speed)
		out.guarded = out.guarded or player.guarding
		if out.switch_at < 0.0 and player.stance != s0:
			out.switch_at = out.time
		await get_tree().physics_frame
	player.input_override = {"move": Vector2.ZERO}
	return out

# --- jump and falls (MEL-fmgw) ------------------------------------------------------

## Holds `hold` (plus jump for two ticks) and tracks one jump until it lands:
## apex, air time, ground distance takeoff → landing, facing, the foot IK
## weight's lowest in the air. `each(t_air)` runs every airborne tick
## (scripted presses).
func _jump_once(hold: Dictionary, each := Callable()) -> Dictionary:
	var ik := player.get_node(^"IK") as BodyIK
	var j0 := player.jumps
	var l0 := player.landings
	var p0 := player.global_position
	var down := hold.duplicate()
	down["jump"] = true
	player.input_override = down
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.input_override = hold.duplicate()
	var out := {"jumped": false, "apex": 0.0, "air": 0.0, "dist": 0.0, "yaw0": player.loco.yaw,
		"yaw1": 0.0, "land": &"", "ik_min": 1.0, "clock_land": -1.0}
	if not await _until(func() -> bool: return player.jumps > j0, 0.3):
		return out
	out.jumped = true
	p0 = player.global_position - player.get_real_velocity() / Engine.physics_ticks_per_second
	var c0 := player.clock - 1.0 / Engine.physics_ticks_per_second
	await _until(func() -> bool:
		out.apex = maxf(out.apex, player.global_position.y - p0.y)
		if player.air_t > 0.2:
			out.ik_min = minf(out.ik_min, ik.feet_weight)
		if each.is_valid() and player.airborne:
			each.call(player.air_t)
		return player.landings > l0, 3.0)
	out.air = player.clock - c0
	out.clock_land = player.clock
	out.dist = _flat(player.global_position - p0).length()
	out.yaw1 = player.loco.yaw
	out.land = player.current_action().id if player.current_action() != null else &""
	return out


## Standing, running and sprint jumps (height, air time, distance, facing,
## stamina, foot IK); no jump without stamina; a roll pressed in the air
## fires after the landing; jump attacks hit the dummy at touchdown (light
## at the apex and early; heavy: 42 / 30 stance, a stagger); walking off
## the ramp's platform falls and lands long; a jump in the coyote time; a
## hit in the air knocks down on landing.
## Armor stats (MEL-wejt) on the player in its own set: a light hit is shrugged
## off with the damage cut by absorb, enough of them empty the poise and
## flinch, a heavy load makes the roll dearer and slower, an overload turns
## the roll into a backstep.
func _smoke_armor(fails: PackedStringArray) -> String:
	var at := dummy.global_position + dummy.global_basis.z * 3.0
	await _reset(at, 0.0)
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	player.set_armor(_worn)
	player.hp = player.tuning.hp_max
	await _wait(0.1)
	await _shot("17_armor")
	var s := player.armor_stats
	var light: ActionData = player.actions[&"dummy_light"]
	var hp0 := player.hp
	player.take_hit(_hit_event(light))
	await get_tree().physics_frame
	var taken := hp0 - player.hp
	var want := light.damage * (1.0 - s.absorb)
	if s.absorb <= 0.0 or absf(taken - want) > 0.01 or player.is_action(&"flinch"):
		fails.append("armored light hit: took %.1f (want %.1f, absorb %.2f), flinch %s" % [
			taken, want, s.absorb, player.is_action(&"flinch")])
	var hits := 1
	while not player.is_action(&"flinch") and hits < 20:
		player.hp = player.tuning.hp_max
		player.take_hit(_hit_event(light))
		await get_tree().physics_frame
		hits += 1
	var want_hits := ceili(player.poise.max_value / light.damage)
	if hits != want_hits:
		fails.append("armor poise: flinched on hit %d (want %d, poise %.0f)" % [hits, want_hits, player.poise.max_value])

	var rolls := PackedStringArray()
	var rs: Array[Dictionary] = []
	var at_tune := player.armor_tuning
	for load: float in [0.5, 0.8]:
		var lead := ArmorData.new()
		lead.weight = load * player.armor_tuning.equip_load_max
		player.set_armor([lead])
		await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
		await _reset(Vector3(0, 0, -15), PI)
		player.stamina.value = player.stamina.max_value
		var r := await _tap_and_track(Vector2(0, -1), &"roll")
		rolls.append("%s %.1f/%.2fs" % [player.armor_stats.tier_name(), r.stamina_spent, r.time])
		rs.append(r)
	# Medium vs heavy: dearer and slower by the tiers' scales.
	var cost_k := at_tune.move_cost_scale[2] / at_tune.move_cost_scale[1]
	var slow_k := at_tune.roll_speed[1] / at_tune.roll_speed[2]
	if rs[0].time <= 0.0 or rs[1].time <= 0.0 \
			or absf(rs[1].stamina_spent / rs[0].stamina_spent - cost_k) > 0.02 \
			or absf(rs[1].time / rs[0].time - slow_k) > 0.05:
		fails.append("heavy roll: %s (want cost ×%.2f, time ×%.2f)" % [", ".join(rolls), cost_k, slow_k])
	var lead := ArmorData.new()
	lead.weight = player.armor_tuning.equip_load_max
	player.set_armor([lead])
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	var over := await _tap_and_track(Vector2(0, -1), &"backstep")
	if over.time <= 0.0:
		fails.append("overloaded: a roll press did not backstep")
	player.input_override = {"move": Vector2.ZERO}
	player.set_armor([])
	return "armor absorb=%.2f flinch_at_hit=%d rolls=%s" % [s.absorb, hits, ",".join(rolls)]


## F8 (MEL-wzrk): the player in each gear set. In the paladin's it holds the
## longsword and the tower shield, blocks with that shield's numbers, and its
## bash and light land; refused during an action; the last set has no armor.
func _smoke_gear(fails: PackedStringArray) -> String:
	var at := dummy.global_position + dummy.global_basis.z * 1.1
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	var start: Loadout = player.loadout.duplicate()
	_next_gear()
	var m := player.model
	if player.loadout.id != &"paladin" or m.right_weapon.id != &"longsword" or m.left_weapon.id != &"tower_shield" \
			or player.stance.id != &"sword_tower_shield" or player.guard_data() != m.left_weapon.guard \
			or m.armor.size() != 5 or not m.worn.is_empty():
		fails.append("F8 gear: %s, R %s, L %s, stance %s, %d armor pieces, worn %s" % [player.loadout.id,
			m.right_weapon.id, m.left_weapon.id if m.left_weapon != null else &"-", player.stance.id,
			m.armor.size(), m.worn.keys()])
	var s := player.armor_stats
	if s.absorb <= 0.3 or player.poise.max_value < s.poise:
		fails.append("paladin armor: absorb %.2f, poise %.0f" % [s.absorb, player.poise.max_value])
	var landed := PackedStringArray()
	for press: StringName in [&"skill", &"light"]:
		await _reset(at, dummy.rotation.y + PI)
		player.stamina.value = player.stamina.max_value
		await _wait(0.3)
		var h0 := dummy.hits
		_press(press)
		await _wait(0.15)
		if player.set_loadout(start):
			fails.append("gear changed during %s" % press)
		await _until(func() -> bool: return dummy.hits > h0, 1.5)
		if dummy.hits > h0:
			landed.append(press)
		await _shot("18_paladin_%s" % press)
		await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	if landed.size() != 2:
		fails.append("paladin gear: only [%s] landed" % ", ".join(landed))
	var long := await _locked_light()
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _wait(0.5)
	await _shot("18_paladin_guard")
	player.input_override = {"move": Vector2.ZERO}
	await _wait(0.3)
	_next_gear()
	if player.loadout.id != &"bare" or not m.armor.is_empty() or player.armor_stats.absorb != 0.0 \
			or not m.body_mesh().visible:
		fails.append("F8 bare: %s, %d armor pieces" % [player.loadout.id, m.armor.size()])
	if not player.set_loadout(start):
		fails.append("gear: could not change back")
	# The longsword (MEL-wzrk §3): its damage, stance and stamina, and locked on
	# it strikes from further out by its extra reach.
	var short := await _locked_light()
	var a: ActionData = player.actions[&"light_a"]
	var w: WeaponData = load("res://data/weapons/longsword.tres")
	for c: Array in [["arming", short, a], ["longsword", long, w.applied(a)]]:
		var got: Dictionary = c[1]
		var want: ActionData = c[2]
		if absf(got.damage - want.damage) > 0.01 or absf(got.stance - want.stance_damage) > 0.5 \
				or absf(got.stamina - want.stamina_cost) > 0.5:
			fails.append("%s light: %s (want %.1f damage, %.1f stance, %.1f stamina)" % [c[0], got,
				want.damage, want.stance_damage, want.stamina_cost])
	if absf(long.gap - short.gap - (w.reach() - WeaponData.BASE_REACH)) > 0.08:
		fails.append("longsword spacing: hit at %.2f m, arming sword %.2f (want %.2f more)" % [long.gap, short.gap,
			w.reach() - WeaponData.BASE_REACH])
	return "gear=paladin:%s light=%.1f/%.1f@%.2fm longsword=%.1f/%.1f@%.2fm" % ["+".join(landed), short.damage,
		short.stamina, short.gap, long.damage, long.stamina, long.gap]


## A light at the dummy locked on from `from` m (from 2 m the warp runs out
## before either sword's striking distance): {damage, stance, stamina, gap (m,
## when it lands)}.
func _locked_light(from := 1.5) -> Dictionary:
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	await _reset(dummy.global_position + dummy.global_basis.z * from, dummy.rotation.y + PI)
	dummy.reset()
	player.stamina.value = player.stamina.max_value
	player._set_lock(dummy)
	await _wait(0.2)
	var out := {"damage": 0.0, "stance": 0.0, "stamina": 0.0, "gap": 0.0}
	var s0 := dummy.stance
	await _press(&"light")
	await _until(func() -> bool: return player.is_action(&"light_a"), 0.5)
	out.stamina = player.stamina.max_value - player.stamina.value
	if await _until(func() -> bool: return dummy.hits > 0, 1.5):
		out.damage = dummy.last_damage
		out.stance = s0 - dummy.stance
		out.gap = _flat_dist(dummy)
	player._set_lock(null)
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	dummy.reset()
	return out


func _smoke_jump(fails: PackedStringArray) -> String:
	var t := player.tuning
	var out := PackedStringArray()
	var open := Vector3(0, 0, -15)
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	# Standing jump.
	await _reset(open, PI)
	player.stamina.value = player.stamina.max_value
	var s0 := player.stamina.value
	var st := await _jump_once({"move": Vector2.ZERO})
	var spent := s0 - player.stamina.value
	if not st.jumped or absf(st.apex - t.jump_height) > t.jump_height * 0.05 \
			or absf(st.air - t.jump_air_time) > t.jump_air_time * 0.05 or st.dist > 0.1 \
			or st.land != &"jump_land" or st.ik_min > 0.01 or absf(spent - player.action(&"jump").stamina_cost) > 1.0:
		fails.append("standing jump: %s (want apex %.2f, air %.2f s, in place, jump_land, IK 0, stamina %.0f; spent %.1f)" % [
			st, t.jump_height, t.jump_air_time, player.action(&"jump").stamina_cost, spent])
	out.append("jump_apex=%.2fm air=%.2fs" % [st.apex, st.air])
	await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
	var ik := player.get_node(^"IK") as BodyIK
	await _until(func() -> bool: return ik.feet_weight >= 1.0, 1.0)
	if ik.feet_weight < 1.0:
		fails.append("foot IK not back after a landing (%.2f)" % ik.feet_weight)
	# Running and sprint jumps: the takeoff speed is kept, facing too.
	for c: Array in [["run", {"move": Vector2(0, -1)}, t.run_speed], ["sprint", {"move": Vector2(0, -1), "roll": true}, t.sprint_speed]]:
		await _reset(open + Vector3(0, 0, 8), PI)
		player.stamina.value = player.stamina.max_value
		player.input_override = c[1]
		await _wait(1.2)
		var r := await _jump_once(c[1])
		var want: float = c[2] * r.air
		if not r.jumped or absf(r.dist - want) > want * 0.1 or absf(angle_difference(r.yaw0, r.yaw1)) > 0.05:
			fails.append("%s jump: %s (want %.2f m, facing kept)" % [c[0], r, want])
		out.append("%s_jump=%.2fm" % [c[0], r.dist])
		player.input_override = {"move": Vector2.ZERO}
		await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	# No stamina: no jump.
	await _reset(open, PI)
	player.stamina.spend(player.stamina.value)  # empty, regen delayed
	var nj := await _jump_once({"move": Vector2.ZERO})
	if nj.jumped:
		fails.append("jumped with no stamina")
	await _wait(0.4)
	# A roll pressed just before the landing fires after it.
	await _reset(open, PI)
	player.stamina.value = player.stamina.max_value
	var rolled := [false]
	var ro := await _jump_once({"move": Vector2.ZERO}, func(_air: float) -> void:
		if not rolled[0] and player.velocity.y < 0.0 and player.air_t_land < 0.1:
			rolled[0] = true
			player.input_override = {"move": Vector2(0, -1), "roll": true}
		elif rolled[0]:
			player.input_override = {"move": Vector2(0, -1)})
	var roll_after := await _until(func() -> bool: return player.is_action(&"roll"), 0.5)
	if not rolled[0] or ro.land == &"roll" or not roll_after:
		fails.append("roll pressed in the air: landed in %s, rolled after %s" % [ro.land, roll_after])
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
	# Jump attacks on the dummy, standing 1.2 m in front of it.
	var front := dummy.global_basis.z
	front.y = 0.0
	front = front.normalized()
	var at := dummy.global_position + front * 1.2
	var face := atan2(-front.x, -front.z)
	# [attack, press when, damage, stance, reaction]
	for c: Array in [[&"light", "apex", &"jump_light"], [&"light", "early", &"jump_light"], [&"heavy", "apex", &"jump_heavy"]]:
		await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
		await _reset(at, face)
		dummy.reset()
		player.stamina.value = player.stamina.max_value
		var a := player.action(c[2])
		var pressed := [false]
		var hit_clock := [-1.0]
		var react := [&""]
		var jr := await _jump_once({"move": Vector2.ZERO}, func(air: float) -> void:
			var now: bool = air >= t.jump_attack_from + 0.02 if c[1] == "early" else player.velocity.y <= 0.0
			if not pressed[0] and now:
				pressed[0] = true
				player.input_override = {"move": Vector2.ZERO, c[0]: true}
			elif pressed[0]:
				player.input_override = {"move": Vector2.ZERO}
			if dummy.hits > 0 and hit_clock[0] < 0.0:
				hit_clock[0] = player.clock
				react[0] = dummy.reaction)
		await _until(func() -> bool:
			if dummy.hits > 0 and hit_clock[0] < 0.0:
				hit_clock[0] = player.clock
				react[0] = dummy.reaction
			return hit_clock[0] >= 0.0, 1.0)
		var lost := dummy.stance_max - dummy.stance
		var gap: float = hit_clock[0] - jr.clock_land if hit_clock[0] >= 0.0 else INF
		var want_react: StringName = dummy.heavy_stagger if a.tier == ActionData.Tier.HEAVY else react[0]
		if hit_clock[0] < 0.0 or absf(gap) > 0.1 or absf(dummy.last_damage - a.damage) > 0.01 \
				or absf(lost - a.stance_damage) > 0.5 or react[0] != want_react:
			fails.append("%s pressed %s: hit %.2f s from touchdown (want ±0.10), damage %.0f stance -%.0f reaction %s (want %.0f, -%.0f, %s); jump %s" % [
				c[2], c[1], gap, dummy.last_damage, lost, react[0], a.damage, a.stance_damage, want_react, jr])
		out.append("%s_%s=%+.2fs" % [c[2], c[1], gap])
		player.input_override = {"move": Vector2.ZERO}
		await _wait(0.3)
	dummy.reset()
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	# Walking off the ramp's platform (2 m): air loop, then the long landing.
	await _reset(Vector3(15, 2.05, 1.0), 0.0)
	var saw_air := [false]
	var l0 := player.landings
	player.input_override = {"move": Vector2(0, -1), "walk": true}
	await _until(func() -> bool:
		saw_air[0] = saw_air[0] or player.state == Player.State.AIR
		return player.landings > l0, 4.0)
	var fall: float = player.last_landing.get("fall", 0.0)
	var long_land := player.is_action(&"jump_land_long")
	player.input_override = {"move": Vector2.ZERO}
	if not saw_air[0] or not long_land or absf(fall - 2.0) > 0.1:
		fails.append("walk off a 2 m ledge: air %s, landed in %s, fall %.2f" % [saw_air[0],
			player.current_action().id if player.current_action() != null else &"-", fall])
	out.append("ledge_fall=%.2fm" % fall)
	await _until(func() -> bool: return player.state == Player.State.LOCO, 2.0)
	# A jump just after leaving the edge (coyote time) still jumps.
	await _reset(Vector3(15, 2.05, 1.0), 0.0)
	player.stamina.value = player.stamina.max_value
	player.input_override = {"move": Vector2(0, -1)}
	await _until(func() -> bool: return not player.is_on_floor(), 3.0)
	var j0 := player.jumps
	var cj := await _jump_once({"move": Vector2(0, -1)})
	if not cj.jumped or player.jumps != j0 + 1:
		fails.append("no jump in the coyote time (off the floor %.2f s)" % player._off_floor)
	player.input_override = {"move": Vector2.ZERO}
	await _until(func() -> bool: return player.state == Player.State.LOCO, 3.0)
	# Hit in the air: no flinch up there, knocked down on landing.
	await _reset(open, PI)
	player.hp = t.hp_max
	player.stamina.value = player.stamina.max_value
	var hit := [false]
	var hj := await _jump_once({"move": Vector2.ZERO}, func(_air: float) -> void:
		if not hit[0] and player.velocity.y <= 0.0:
			hit[0] = true
			player.take_hit(_hit_event(dummy.actions.get(&"dummy_light"))))
	if hj.land != &"knockdown" or player.hp >= t.hp_max:
		fails.append("hit in the air: landed in %s, hp %.0f" % [hj.land, player.hp])
	await _until(func() -> bool: return player.state == Player.State.LOCO, 4.0)
	player.hp = t.hp_max
	return " ".join(out)


# --- camera auto-recentre (MEL-deya) ------------------------------------------------

## Free camera: running sideways it holds still for auto_delay s after the
## last look input, then drifts toward the run direction at about
## auto_yaw_speed, so the run curves; back to stick up it is behind the
## player at once and stays there; no drift running at the camera, standing,
## or locked on, and look input stops it.
func _smoke_camera(fails: PackedStringArray) -> String:
	var t := rig.tuning
	rig.auto_enabled = true
	await _reset(Vector3(8, 0, -10), 0.0)
	rig.look_idle = 0.0  # as if the stick was just let go
	var y0 := rig.yaw
	player.input_override = {"move": Vector2(1, 0)}
	await _wait(t.auto_delay * 0.7)
	var early := absf(rad_to_deg(angle_difference(y0, rig.yaw)))
	await _wait(t.auto_delay * 0.3 + t.auto_ease * 4.0)
	var y1 := rig.yaw
	await _wait(1.0)
	var rate := rad_to_deg(angle_difference(y1, rig.yaw))
	if early > 0.5 or rate > -t.auto_yaw_speed * 0.8 or rate < -t.auto_yaw_speed * 1.2:
		fails.append("camera: running right, turned %.1f° in the delay, then %.0f°/s (want 0, -%.0f)" % [
			early, rate, t.auto_yaw_speed])
	# Look input: the drift stops on the spot.
	rig.look_idle = 0.0
	y1 = rig.yaw
	await _wait(t.auto_delay * 0.5)
	var held := absf(rad_to_deg(angle_difference(y1, rig.yaw)))
	await _wait(t.auto_delay)
	# Stick up out of the curve: settles behind the run.
	player.input_override = {"move": Vector2(0, -1)}
	await _wait(1.2)
	var behind := absf(rad_to_deg(CameraFollow.offset(rig.yaw, player.camera_travel())))
	if held > 0.5 or behind > t.auto_deadzone + 1.0:
		fails.append("camera: turned %.1f° right after look input, %.1f° from behind after the curve" % [held, behind])
	# Running at the camera, then standing: still.
	await _reset(Vector3(0, 0, 0), 0.0)
	player.input_override = {"move": Vector2(0, 1)}
	await _wait(0.6)
	y1 = rig.yaw
	await _wait(0.8)
	var back := absf(rad_to_deg(angle_difference(y1, rig.yaw)))
	player.input_override = {"move": Vector2.ZERO}
	await _wait(1.0)
	y1 = rig.yaw
	await _wait(0.5)
	var still := absf(rad_to_deg(angle_difference(y1, rig.yaw)))
	if back > 1.0 or still > 0.1:
		fails.append("camera: turned %.1f° running at it, %.1f° standing" % [back, still])
	rig.auto_enabled = false
	player.input_override = {"move": Vector2.ZERO}
	return "cam_drift=%.0f°/s behind=%.1f°" % [absf(rate), behind]


# --- voices (MEL-kpbc) --------------------------------------------------------------

## Each character has its vocal events (three takes or more, on the Voice
## bus), and each moment plays its one vocal once: a roll's grunt, an
## enemy heavy's, a hit's cry, the death cry instead of it on the killing
## hit. Nothing on a block or on the player's own attacks.
func _smoke_voices(fails: PackedStringArray) -> String:
	var n := 0
	for id: String in ["player_effort", "player_hurt", "player_death", "hollow_heavy",
			"hollow_hurt", "hollow_death", "knight_heavy", "knight_hurt", "knight_death"]:
		var e := Sfx.main.event(StringName("vox_" + id))
		if e == null or e.streams.size() < 3 or e.bus != &"Voice":
			fails.append("voices: no event vox_%s with 3 takes on the Voice bus" % id)
		else:
			n += e.streams.size()
	var ok := 0
	# [who, what, want, how, for how long]
	var light: ActionData = player.actions[&"dummy_light"]
	var hit := func(who: Node3D, damage: float) -> void:
		var ev := _hit_event(light)
		ev.victim = who
		ev.damage = damage
		if who != player:
			ev.attacker = player
			ev.position = who.global_position + Vector3.UP
			ev.direction = who.global_basis.z * -1.0
		who.call(&"take_hit", ev)
	var cases := [
		[player, "roll", {&"effort": 1}, func() -> void: _tap(Vector2(0, -1)), 1.0],
		[player, "heavy", {}, func() -> void: _press(&"heavy"), 1.6],
		[player, "charged heavy", {}, func() -> void:
			player.input_override = {"move": Vector2.ZERO, "heavy": true}, 2.4],
		[player, "hit", {&"hurt": 1}, hit.bind(player, 5.0), 0.8],
		[player, "killed", {&"death": 1}, hit.bind(player, 999.0), 0.5],
	]
	for e: Hollow in [hollow, knight]:
		var swing := &"hollow_heavy" if e == hollow else &"knight_heavy_delay"
		cases.append([e, "heavy", {&"heavy": 1}, e.start_attack.bind(swing), 2.5])
		cases.append([e, "hit", {&"hurt": 1}, hit.bind(e, 5.0), 0.8])
		cases.append([e, "killed", {&"death": 1}, hit.bind(e, 999.0), 0.5])
	for e: Hollow in [hollow, knight]:
		e.active = false
		e._respawn_home()
	await _defense_setup(Vector3(8, 0, -6), 0.0, [])
	for c in cases:
		var fx: ActorFx = (c[0] as Node).get_node("Fx")
		fx.vocals.clear()
		(c[3] as Callable).call()
		await _wait(c[4])
		player.input_override = {"move": Vector2.ZERO}
		if fx.vocals != c[2]:
			fails.append("voices: %s %s played %s (want %s)" % [(c[0] as Node).name, c[1], fx.vocals, c[2]])
		else:
			ok += 1
	await _until(func() -> bool: return player.state == Player.State.LOCO, player.tuning.respawn_time + 1.0)
	# Blocked: the shield's sound only.
	await _defense_setup(Vector3(-3, 0, 2.5), 0.0, [])
	var to := dummy.global_position - player.global_position
	await _reset(player.global_position, atan2(to.x, to.z))
	player.input_override = {"move": Vector2.ZERO, "guard": true}
	await _wait(0.6)
	var pfx: ActorFx = player.get_node("Fx")
	pfx.vocals.clear()
	hit.call(player, 5.0)
	await _wait(0.2)
	if not pfx.vocals.is_empty():
		fails.append("voices: a blocked hit played %s" % pfx.vocals)
	player.input_override = {"move": Vector2.ZERO}
	for e: Hollow in [hollow, knight]:
		e._respawn_home()
	await _wait(0.3)
	return "voices=%d/%d takes=%d" % [ok, cases.size(), n]
