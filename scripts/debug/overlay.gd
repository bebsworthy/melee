## Debug overlay (F1 / View): live player and camera state, stamina bar, the
## running action's timeline (windows + cursor) and the input buffer.
## Runs while the game is paused (frame step) so it always shows the frame.
class_name DebugOverlay
extends CanvasLayer

const FONT_SIZE := 18
## Width of the stamina bar and the action timeline (px), clear of the input
## bar (top right) in a 1600 px window.
const BAR_W := 720.0

var player: Player
var rig: CameraRig
## The enemies whose AI lines and gizmos show (the hollow, the knight).
var enemies: Array = []

## Controls help lines (H toggles).
var help := false
const HELP := [
	"RB/LMB light   RT/F/Shift+LMB heavy   B/Space roll (tap) / sprint (hold)   R3/Q/MMB lock   flick / wheel: switch",
	"LB/RMB guard (tap just before a hit: deflect, parry with the shield; RT/F right after a block: counter)   hold RT/F: charge heavy   X/R heal",
	"LT/E/Shift+RMB: shield bash (shield in hand)",
	"RB/LMB on a staggered target in front: riposte; behind an enemy: backstab   D-pad ◀ / Left: shield stow / draw",
	"F1/View overlay   F2 slow-mo   F3 pause   . step   F4/Menu tuning   F5 dummy attacks   F6 nearest enemy: force next act   F7 inputs   F8 gear   Esc: release mouse   Alt: walk",
]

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
	# A fixed width: in the box they would stretch to the widest text line,
	# which changes every frame (flicker), and run under the input bar.
	for bar: Control in [_stamina_bar, _timeline]:
		bar.custom_minimum_size.x = BAR_W
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_label = Label.new()
	# Monospaced, with fixed-width numbers: lines don't jitter as values change.
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "SF Mono", "Consolas", "DejaVu Sans Mono", "monospace"])
	_label.add_theme_font_override("font", mono)
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
	elif event.is_action_pressed(&"debug_help") and visible:
		help = not help


func _process(_delta: float) -> void:
	for e: Hollow in enemies:
		e.gizmos = visible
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
	# Lines for idle systems (charge, guard counter, crit, lock, swap, the
	# hollow's thinking) only show while they are on; the controls help sits
	# behind H. The input bar (F7, top right) shows presses and their fate.
	var head := "%3d fps   %s" % [Engine.get_frames_per_second(), "LOCO" if a == null else
		"ACTION %s %4.2f / %4.2f" % [a.id, player.runner.t, a.duration]]
	for flag in [[player.is_invulnerable(), "I-FRAMES"], [player.hitstop > 0.0, "HITSTOP"],
			[player.walk_toggled, "walk toggle"], [player.sprinting, "SPRINT"],
			[get_tree().paused, "PAUSED (F3 resume, . step)"],
			[Engine.time_scale != 1.0 and not get_tree().paused, "SLOW-MO %.2fx" % Engine.time_scale]]:
		if flag[0]:
			head += "   " + flag[1]
	head += "   [H help · F7 inputs]"
	var lines := PackedStringArray([head,
		"speed %5.2f m/s (→%5.2f, anim %5.2f)  lean %+5.2f  vy %+5.2f  floor %s  phase %4.2f   stamina %4.0f / %3.0f" % [
			Vector2(real.x, real.z).length(), player.loco.target_speed, player.anim_speed, player.lean,
			real.y, "✓" if player.is_on_floor() else "✗", player.loco_blend.phase, s.value, s.max_value],
	])
	var inp := "stick %s → %s |%.2f|" % [_v(player.stick_raw), _v(player.stick), player.stick.length()]
	if player.roll_button.held > 0.0:
		inp += "   roll/sprint held %4.2fs%s" % [player.roll_button.held, " (hold)" if player.roll_button.holding else ""]
	if player.buffer.has():
		inp += "   buffer %s %s %4.2fs" % [player.buffer.action, _v(player.buffer.direction), player.buffer.age]
	if rig != null:
		inp += "   look %s  cam yaw %4.0f° pitch %4.0f°  arm %4.2f / %4.2f m" % [_v(rig.look_stick),
			rad_to_deg(rig.yaw), rad_to_deg(rig.pitch), rig.arm.get_hit_length(), rig.arm.spring_length]
		if rig.auto_rate != 0.0:
			inp += "  auto %+4.0f°/s" % rad_to_deg(rig.auto_rate)
	lines.append(inp)
	if player.lock_target != null:
		var lt := player.lock_target
		lines.append("LOCK %s  %4.1f m   strafe %4.2f  local vel %s   warp %4.2f" % [lt.name,
			Vector2(lt.global_position.x - player.global_position.x,
				lt.global_position.z - player.global_position.z).length(),
			player.strafe_weight, _v(player.strafe_vel), player.warp])
	var pg := player.perfect_guard
	var fight := "HP %3.0f   guard %s %4.2f  perfect %5.3f s%s   combo %2d%s   dodges %2d" % [
		player.hp, "ON" if player.guarding else "--", player.guard_weight, pg.window,
		" ACTIVE" if pg.is_active(player.clock) else "", player.combo_hits,
		"  ESCAPE" if player.is_invulnerable() and a != null and a.id in Player.REACTIONS else "",
		player.dodges]
	if player.charging:
		fight += "   CHARGING"
	if player.guard_counter_open():
		fight += "   guard counter OPEN (RT/F)"
	if player.combat_log != null and player.combat_log.last != "":
		fight += "   attack %s" % player.combat_log.last
	lines.append(fight)
	var crit := player.crit_readout()
	if crit != "":
		lines.append(crit)
	var air := player.air_readout()
	if air != "":
		lines.append(air)
	var lo := player.loadout
	var wid := func(w: WeaponData) -> String: return String(w.id) if w != null else "empty"
	var kit := "gear %s  stance %s  R %s  L %s  worn %s   arm %4.2f tuck %4.2f grip %4.2f" % [lo.id, player.stance.id,
		wid.call(lo.held(WeaponData.Hand.RIGHT)), wid.call(lo.held(WeaponData.Hand.LEFT)),
		", ".join(lo.worn().map(wid)) if not lo.worn().is_empty() else "-",
		player.arm_weight, player.tuck_weight, player.grip_weight]
	if player.swapping():
		kit += "   %s %4.2f / %4.2f (switch %4.2f)" % [player.upper.action.id, player.upper.t,
			player.upper.action.duration, player.upper.action.effect_at]
	lines.append(kit)
	var arm := player.armor_readout()
	if arm != "":
		lines.append(arm)
	for e: Hollow in enemies:
		if not e.is_inside_tree():
			continue
		var hl := e.ai.readout()
		lines.append(hl[0])
		if e.ai.state_name() != "IDLE" or e.ai.forced != &"":
			lines.append(hl[1])
	var tail := PackedStringArray()
	var ik := player.get_node_or_null(^"IK") as BodyIK
	if ik != null:
		tail.append(ik.readout())
	if Sfx.main != null:
		tail.append(Sfx.main.readout())
	if not tail.is_empty():
		lines.append("   ".join(tail))
	if help:
		lines.append_array(HELP)
	_label.text = "\n".join(lines)


static func _v(v: Vector2) -> String:
	return "(%+5.2f, %+5.2f)" % [v.x, v.y]
