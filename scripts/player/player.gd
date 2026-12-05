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
## Phase-synced walk/run/sprint blend.
var loco_blend := LocoBlend.new()
## Time into the sprint-stop skid; < 0 when not skidding.
var _skid_t := -1.0
## Seconds since the player last sprinted (for the skid grace window).
var _since_sprint := INF


func _ready() -> void:
	loco = Locomotion.new(tuning, rotation.y)
	stamina.configure(tuning)
	stamina.value = tuning.stamina_max
	model.setup_mixer(anim_tree)
	slots = AnimSlots.new(anim_tree, loco_blend.node)
	loco_blend.build(tuning, anim_tree, model.skeleton)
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
	_since_sprint = 0.0 if sprinting else _since_sprint + delta

	var prev_yaw := loco.yaw
	var hv: Vector3
	# Letting go of the stick at sprint speed skids to a stop instead of the
	# normal stop: a braking curve plus the Sprint_Exit clip, which the stick can
	# cancel once the skid has bitten. Releasing button and stick together
	# usually lets go of the button a frame or two first, so a stop shortly
	# after sprinting still counts.
	var from_sprint := loco.speed > (tuning.run_speed + tuning.sprint_speed) * 0.5 \
			or (_since_sprint <= tuning.sprint_stop_grace and loco.speed > tuning.run_speed * 0.5)
	if not is_skidding() and stick == Vector2.ZERO and from_sprint:
		_start_skid()
	if is_skidding():
		_skid_t += delta
		hv = loco.brake(tuning.sprint_stop_decel, delta)
		var cancel := _skid_t >= tuning.sprint_stop_cancel_time and stick != Vector2.ZERO
		if cancel or _skid_t >= tuning.sprint_stop_length:
			_end_skid(tuning.loco_fade if cancel else tuning.sprint_stop_fade_out)
	else:
		hv = loco.step(_camera_relative(stick), inp.walk, sprinting, delta)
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
	loco_blend.update(anim_tree, lean, anim_speed, delta)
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


# --- sprint stop -----------------------------------------------------------------

func is_skidding() -> bool:
	return _skid_t >= 0.0


func _start_skid() -> void:
	_skid_t = 0.0
	if tuning.sprint_stop_clip != &"":
		slots.play_action(tuning.sprint_stop_clip, tuning.sprint_stop_fade_in, tuning.sprint_stop_clip_speed)


func _end_skid(fade: float) -> void:
	_skid_t = -1.0
	if slots.is_in_action():
		slots.to_locomotion(fade)


func _on_tuning_changed() -> void:
	stamina.configure(tuning)
	loco_blend.build(tuning, anim_tree, model.skeleton)
