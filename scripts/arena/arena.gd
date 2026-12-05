## Phase 2 playground: greybox arena with the player, orbit camera, debug
## overlay (F1 / View) and tuning panel (F4 / Menu).
## Click to capture the mouse, Esc to release it.
##
## Headless smoke: godot --headless --path . res://scenes/arena/arena.tscn -- --smoke
##   drives the player with scripted input (run, sprint, turn, stop) and checks
##   speeds, stamina drain/regen, turning, floor contact, the camera arm, and
##   walking up the stairs and the ramp.
##   Add --shots=/abs/dir (windowed run, no --headless) to save a PNG at each stage.
extends Node3D

@onready var player: Player = $Player
@onready var rig: CameraRig = $CameraRig

var overlay: DebugOverlay
var panel: TuningPanel


func _ready() -> void:
	overlay = DebugOverlay.new()
	overlay.player = player
	overlay.rig = rig
	add_child(overlay)
	panel = TuningPanel.new()
	panel.resources = [player.tuning, rig.tuning, player.roll_action, player.backstep_action,
		player.sprint_stop_action]
	add_child(panel)
	add_child(TimeControls.new())
	panel.opened_changed.connect(_on_panel_opened)
	if "--smoke" in OS.get_cmdline_user_args():
		_smoke()


func _on_panel_opened(open: bool) -> void:
	player.input_enabled = not open
	rig.input_enabled = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not panel.is_open \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


# --- headless smoke -------------------------------------------------------------

func _smoke() -> void:
	var t := player.tuning
	var fails := PackedStringArray()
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

	# Walk (slowest tier, least momentum) up the stairs and the ramp: the top
	# must be reachable without a lip blocking the capsule.
	var stairs_y := await _climb(Vector3(-15, 0, -9), 5.0, "5_stairs")
	if stairs_y < 1.9:
		fails.append("walk up stairs stopped at y=%.2f z=%.2f" % [stairs_y, player.global_position.z])
	var ramp_y := await _climb(Vector3(15, 0, -12), 6.0, "6_ramp")
	if ramp_y < 1.9:
		fails.append("walk up ramp stopped at y=%.2f z=%.2f" % [ramp_y, player.global_position.z])

	if fails.is_empty():
		print("SMOKE_OK arena run=%.2f sprint=%.2f skid=%.2f lean=%.2f stamina_after_sprint=%.0f arm=%.2f %s stairs_y=%.2f ramp_y=%.2f" % [
			run, sprint, skid_speed, lean, drained, arm, roll, stairs_y, ramp_y])
	else:
		print("SMOKE_FAIL arena: " + "; ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)


## Roll (distance, duration, i-frames, stamina), backstep, a buffered roll
## chain and a roll out of a sprint-stop skid. Returns a summary for SMOKE_OK.
func _smoke_actions(at: Vector3, fails: PackedStringArray) -> String:
	var ra := player.roll_action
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
	if absf(r.stamina_spent - ra.stamina_cost) > 0.5:
		fails.append("roll cost %.1f stamina, want %.0f" % [r.stamina_spent, ra.stamina_cost])

	await _reset(at)
	var b := await _tap_and_track(Vector2.ZERO, &"backstep")
	if b.dir.z > -0.9 or absf(b.dist - player.backstep_action.distance) > 0.3:
		fails.append("backstep moved %.2f m along %s, want %.2f back (-Z)" % [b.dist, b.dir, player.backstep_action.distance])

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


## Teleports the player to `at`, stopped and facing +Z (camera behind).
func _reset(at: Vector3) -> void:
	player.input_override = {"move": Vector2.ZERO}
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.loco.halt()
	player.loco.yaw = 0.0
	player.rotation.y = 0.0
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
