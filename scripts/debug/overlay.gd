## Debug overlay (F1 / View): live player and camera state, stamina bar.
## Phase 3 adds the action timeline bar and input-buffer contents.
class_name DebugOverlay
extends CanvasLayer

const FONT_SIZE := 22

var player: Player
var rig: CameraRig

var _label: Label
var _stamina_bar: ProgressBar


func _ready() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(16, 12)
	add_child(box)
	_stamina_bar = ProgressBar.new()
	_stamina_bar.custom_minimum_size = Vector2(320, 22)
	_stamina_bar.show_percentage = false
	_stamina_bar.modulate = Color(0.45, 0.95, 0.5)
	box.add_child(_stamina_bar)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible


func _process(_delta: float) -> void:
	if not visible or player == null:
		return
	var s := player.stamina
	_stamina_bar.min_value = s.max_value * s.floor_ratio
	_stamina_bar.max_value = s.max_value
	_stamina_bar.value = s.value
	var real := player.get_real_velocity()
	var lines := PackedStringArray([
		"%d fps   state: %s%s   step phase %.2f" % [Engine.get_frames_per_second(),
			"SprintStop" if player.is_skidding() else "Locomotion",
			"  (walk toggle)" if player.walk_toggled else "", player.loco_blend.phase],
		"speed %.2f m/s  (target %.2f, anim %.2f)   lean %+.2f   vertical %.2f   floor %s" % [
			Vector2(real.x, real.z).length(), player.loco.target_speed, player.anim_speed, player.lean,
			real.y, player.is_on_floor()],
		"stamina %.0f / %.0f%s" % [s.value, s.max_value, "   SPRINT" if player.sprinting else ""],
		"roll/sprint button: held %.2fs %s" % [player.roll_button.held, "(hold)" if player.roll_button.holding else ""],
		"move stick  raw %s → %s  |%.2f|" % [_v(player.stick_raw), _v(player.stick), player.stick.length()],
	])
	if rig != null:
		lines.append("look stick %s   cam yaw %.0f° pitch %.0f°   arm %.2f / %.2f m" % [
			_v(rig.look_stick), rad_to_deg(rig.yaw), rad_to_deg(rig.pitch), rig.arm.get_hit_length(), rig.arm.spring_length])
	lines.append("F1/View overlay   F4/Menu tuning   click: capture mouse   Esc: release   Alt: walk")
	_label.text = "\n".join(lines)


static func _v(v: Vector2) -> String:
	return "(%+.2f, %+.2f)" % [v.x, v.y]
