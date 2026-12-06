## Debug overlay (F1 / View): live player and camera state, stamina bar, the
## running action's timeline (windows + cursor) and the input buffer.
## Runs while the game is paused (frame step) so it always shows the frame.
class_name DebugOverlay
extends CanvasLayer

const FONT_SIZE := 22

var player: Player
var rig: CameraRig
var hollow: Hollow

var _label: Label
var _stamina_bar: StaminaBar
var _timeline: ActionTimeline


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.position = Vector2(16, 12)
	add_child(box)
	_stamina_bar = StaminaBar.new()
	box.add_child(_stamina_bar)
	_timeline = ActionTimeline.new()
	box.add_child(_timeline)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible


func _process(_delta: float) -> void:
	if hollow != null:
		hollow.gizmos = visible
	if not visible or player == null:
		return
	var s := player.stamina
	_stamina_bar.stamina = s
	_stamina_bar.queue_redraw()
	var a := player.current_action()
	_timeline.action = a
	_timeline.t = player.runner.t if a != null else 0.0
	_timeline.queue_redraw()
	var real := player.get_real_velocity()
	var state := "Locomotion"
	if a != null:
		state = "Action %s  t %.2f / %.2f%s" % [a.id, player.runner.t, a.duration,
			"  I-FRAMES" if player.is_invulnerable() else ""]
	var buf := "buffer: %s" % ("-" if not player.buffer.has() else "%s %s age %.2f" % [
		player.buffer.action, _v(player.buffer.direction), player.buffer.age])
	if Time.get_ticks_msec() - player.press_log_ms < 2000 and player.press_log != "":
		buf += "   (last: %s)" % player.press_log
	if player.combat_log != null and player.combat_log.last != "":
		buf += "   attack %s" % player.combat_log.last
	var time := ""
	if player.hitstop > 0.0:
		state += "  HITSTOP"
	if get_tree().paused:
		time = "   PAUSED (F3 resume, . step)"
	elif Engine.time_scale != 1.0:
		time = "   SLOW-MO %.2fx" % Engine.time_scale
	var lines := PackedStringArray([
		"%d fps   state: %s%s   step phase %.2f%s" % [Engine.get_frames_per_second(), state,
			"  (walk toggle)" if player.walk_toggled else "", player.loco_blend.phase, time],
		"speed %.2f m/s  (target %.2f, anim %.2f)   lean %+.2f   vertical %.2f   floor %s" % [
			Vector2(real.x, real.z).length(), player.loco.target_speed, player.anim_speed, player.lean,
			real.y, player.is_on_floor()],
		"stamina %.0f / %.0f%s" % [s.value, s.max_value, "   SPRINT" if player.sprinting else ""],
		"roll/sprint button: held %.2fs %s   %s" % [player.roll_button.held,
			"(hold)" if player.roll_button.holding else "", buf],
		"move stick  raw %s → %s  |%.2f|" % [_v(player.stick_raw), _v(player.stick), player.stick.length()],
	])
	if rig != null:
		lines.append("look stick %s   cam yaw %.0f° pitch %.0f°   arm %.2f / %.2f m" % [
			_v(rig.look_stick), rad_to_deg(rig.yaw), rad_to_deg(rig.pitch), rig.arm.get_hit_length(), rig.arm.spring_length])
	if player.lock_target != null:
		var lt := player.lock_target
		lines.append("LOCK %s  %.1f m   strafe %.2f  local vel %s   warp %.2f" % [lt.name,
			Vector2(lt.global_position.x - player.global_position.x,
				lt.global_position.z - player.global_position.z).length(),
			player.strafe_weight, _v(player.strafe_vel), player.warp])
	else:
		lines.append("lock: -   (R3 / Q / middle mouse)")
	var pg := player.perfect_guard
	lines.append("HP %.0f   guard %s %.2f   perfect window %.3f s%s   combo hits %d%s   dodges %d" % [
		player.hp, "ON" if player.guarding else "-", player.guard_weight, pg.window,
		"  ACTIVE" if pg.is_active(player.clock) else "", player.combo_hits,
		"  ESCAPE" if player.is_invulnerable() and player.current_action() != null
			and player.current_action().id in Player.REACTIONS else "", player.dodges])
	lines.append("charge %s   guard counter %s" % ["HOLDING" if player.charging else "-",
		"OPEN (RT/F)" if player.guard_counter_open() else "-"])
	lines.append(player.crit_readout())
	var lo := player.loadout
	var wid := func(w: WeaponData) -> String: return String(w.id) if w != null else "empty"
	lines.append("loadout R %s  L %s  worn %s   stance %s  arm %.2f%s" % [wid.call(lo.held(WeaponData.Hand.RIGHT)),
		wid.call(lo.held(WeaponData.Hand.LEFT)), ", ".join(lo.worn().map(wid)) if not lo.worn().is_empty() else "-",
		player.stance.id, player.arm_weight, "   %s t %.2f / %.2f (switch %.2f)" % [player.upper.action.id,
			player.upper.t, player.upper.action.duration, player.upper.action.effect_at] if player.swapping() else ""])
	if hollow != null and hollow.is_inside_tree():
		lines.append_array(hollow.ai.readout())
	var ik := player.get_node_or_null(^"IK") as BodyIK
	if ik != null:
		lines.append(ik.readout())
	if Sfx.main != null:
		lines.append(Sfx.main.readout())
	lines.append("RB/LMB light   RT/F/Shift+LMB heavy   B/Space roll (tap) / sprint (hold)   R3/Q/MMB lock   flick / wheel: switch")
	lines.append("LB/RMB guard (tap just before a hit: deflect; RT/F right after a block: counter)   hold RT/F: charge heavy   X/R heal   F5 dummy attacks on/off   F6 hollow: force next act")
	lines.append("RB/LMB on a staggered target in front: riposte; behind an enemy: backstab")
	lines.append("F1/View overlay   F2 slow-mo   F3 pause   . step   F4/Menu tuning   Esc: release mouse   Alt: walk")
	_label.text = "\n".join(lines)


static func _v(v: Vector2) -> String:
	return "(%+.2f, %+.2f)" % [v.x, v.y]
