## The player character (Phase 2: free locomotion + sprint).
## Gameplay state is code; animation follows it. The AnimationTree is advanced
## manually from _physics_process (per-actor time scale later for hitstop).
##
## Roll/sprint share one button (HoldTap): hold = sprint now, tap = roll in Phase 3
## (emitted as `roll_tapped`).
class_name Player
extends CharacterBody3D

signal roll_tapped

@export var tuning: PlayerTuning
## Movement is relative to this camera's yaw. Without one, "forward" is +Z.
@export var camera_rig: CameraRig

@onready var model: CharacterModel = $Model
@onready var anim_tree: AnimationTree = $AnimationTree

var loco: Locomotion
var stamina := Stamina.new()
var roll_button := HoldTap.new()
var slots: AnimSlots
## False while a menu (tuning panel) owns the input.
var input_enabled := true
## Scripted input for smoke tests: {move: Vector2 (raw stick, up = -y), walk: bool, roll: bool}.
var input_override: Variant = null
var walk_toggled := false
var sprinting := false
## Raw and processed move stick, and the speed fed to the blend space (debug overlay).
var stick_raw := Vector2.ZERO
var stick := Vector2.ZERO
var anim_speed := 0.0
## Run lean fed to the blend space: +1 = full lean left (turning left), -1 = right.
var lean := 0.0
## Out of stamina mid-sprint: the button must be released before sprinting again.
var _sprint_locked := false
var _loco_blend: AnimationNodeBlendSpace2D


func _ready() -> void:
	loco = Locomotion.new(tuning, rotation.y)
	stamina.configure(tuning)
	stamina.value = tuning.stamina_max
	model.setup_mixer(anim_tree)
	_loco_blend = AnimationNodeBlendSpace2D.new()
	slots = AnimSlots.new(anim_tree, _loco_blend)
	_rebuild_loco_blend()
	tuning.changed.connect(_on_tuning_changed)


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event.is_action_pressed(&"walk_toggle"):
		walk_toggled = not walk_toggled


func _physics_process(delta: float) -> void:
	var inp := _read_input()
	stick_raw = inp.move
	stick = Stick.radial(stick_raw, tuning.move_inner_deadzone, tuning.move_outer_deadzone)

	roll_button.hold_time = tuning.sprint_hold_time
	if roll_button.update(inp.roll, delta):
		roll_tapped.emit()
	if not roll_button.holding:
		_sprint_locked = false
	var want_sprint := roll_button.holding and stick != Vector2.ZERO and not _sprint_locked
	sprinting = want_sprint and stamina.drain(tuning.sprint_cost, delta)
	if want_sprint and not sprinting:
		_sprint_locked = true
	if not sprinting:
		stamina.tick(delta)

	var prev_yaw := loco.yaw
	var hv := loco.step(_camera_relative(stick), inp.walk, sprinting, delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	rotation.y = loco.yaw

	# Blend by the speed actually achieved, so pushing into a wall doesn't run in place.
	var real := get_real_velocity()
	anim_speed = minf(loco.speed, Vector2(real.x, real.z).length())
	# Lean into turns: positive yaw rate turns left.
	var turn_rate := angle_difference(prev_yaw, loco.yaw) / delta
	var lean_goal := clampf(turn_rate / tuning.lean_turn_rate, -1.0, 1.0)
	lean = lerpf(lean, lean_goal, 1.0 - exp(-delta / maxf(tuning.lean_smoothing, 0.001)))
	slots.set_loco_blend(Vector2(lean, anim_speed))
	anim_tree.advance(delta)


func _read_input() -> Dictionary:
	if input_override != null:
		return {"move": input_override.get("move", Vector2.ZERO),
			"walk": input_override.get("walk", false), "roll": input_override.get("roll", false)}
	if not input_enabled:
		return {"move": Vector2.ZERO, "walk": walk_toggled, "roll": false}
	return {
		"move": Stick.read_actions(&"move_left", &"move_right", &"move_forward", &"move_back"),
		"walk": walk_toggled,
		"roll": Input.is_action_pressed(&"roll_sprint"),
	}


## Stick (x right, y down) → world ground-plane direction (x, z) relative to the camera.
func _camera_relative(s: Vector2) -> Vector2:
	var yaw := camera_rig.yaw if camera_rig != null else PI
	var b := Basis(Vector3.UP, yaw)
	var forward := -b.z
	var w := b.x * s.x + forward * -s.y
	return Vector2(w.x, w.z)


# --- locomotion blend space ---------------------------------------------------

## x = lean (-1 right .. +1 left), y = speed. Idle / walk / run / sprint sit on
## x = 0; the banked jogs sit at run speed, x = ±1. Each moving clip is
## time-stretched so its authored ground speed matches the tuned speed at its
## point (no foot sliding at the tiers). `sync` keeps every clip advancing, so
## the jog and its lean variants (same length) stay in step when lean fades in.
func _rebuild_loco_blend() -> void:
	while _loco_blend.get_blend_point_count() > 0:
		_loco_blend.remove_blend_point(0)
	_loco_blend.min_space = Vector2(-1.0, 0.0)
	_loco_blend.max_space = Vector2(1.0, tuning.sprint_speed)
	_loco_blend.sync = true
	_loco_blend.add_blend_point(_clip_node(tuning.idle_clip, 1.0), Vector2.ZERO, -1, &"idle")
	for p in [[&"walk", tuning.walk_clip, 0.0, tuning.walk_speed], [&"run", tuning.run_clip, 0.0, tuning.run_speed],
			[&"run_lean_l", tuning.run_lean_left_clip, 1.0, tuning.run_speed],
			[&"run_lean_r", tuning.run_lean_right_clip, -1.0, tuning.run_speed],
			[&"sprint", tuning.sprint_clip, 0.0, tuning.sprint_speed]]:
		var native := CharacterModel.clip_root_speed(anim_tree.get_animation(p[1]))
		_loco_blend.add_blend_point(_clip_node(p[1], p[3] / native if native > 0.0 else 1.0),
				Vector2(p[2], p[3]), -1, p[0])


func _clip_node(clip: StringName, rate: float) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = clip
	if not is_equal_approx(rate, 1.0):
		n.use_custom_timeline = true
		n.timeline_length = anim_tree.get_animation(clip).length / rate
		n.stretch_time_scale = true
		n.loop_mode = Animation.LOOP_LINEAR
	return n


func _on_tuning_changed() -> void:
	stamina.configure(tuning)
	_rebuild_loco_blend()
