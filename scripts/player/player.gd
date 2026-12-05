## The player character: free locomotion + sprint (Phase 2) and committed
## actions (Phase 3: roll, backstep, sprint stop; attacks in Phase 4).
## Gameplay state is code; animation follows it. The AnimationTree is advanced
## manually from _physics_process (per-actor time scale later for hitstop).
##
## Two states: LOCO (Locomotion steers) and ACTION (an ActionRunner owns the
## body until the action ends or a cancel window lets input out).
## Roll/sprint share one button (HoldTap): hold = sprint, tap (on release) =
## roll toward the stick, or backstep with the stick neutral. Presses go
## through a one-slot InputBuffer so a press during an action fires when the
## action allows it.
class_name Player
extends CharacterBody3D

signal roll_tapped
signal action_started(id: StringName)

enum State { LOCO, ACTION }

@export var tuning: PlayerTuning
## Movement is relative to this camera's yaw. Without one, "forward" is +Z.
@export var camera_rig: CameraRig
@export_group("Actions")
@export var roll_action: ActionData = preload("res://data/actions/roll.tres")
@export var backstep_action: ActionData = preload("res://data/actions/backstep.tres")
@export var sprint_stop_action: ActionData = preload("res://data/actions/sprint_stop.tres")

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
var state := State.LOCO
var runner := ActionRunner.new()
var buffer := InputBuffer.new()
## Last buffered-press outcome ("roll fired after 0.12 s", "roll dropped: no
## stamina") and when it happened (real ms), for the overlay.
var press_log := ""
var press_log_ms := 0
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

	var move_dir := _camera_relative(stick)

	roll_button.hold_time = tuning.sprint_hold_time
	buffer.max_age = tuning.buffer_max_age
	var buffered := buffer.action
	buffer.tick(delta)
	if buffered != &"" and not buffer.has():
		_log_press("%s dropped after %.2f s: %s" % [buffered, tuning.buffer_max_age,
			"no stamina" if not stamina.can_act() else "no cancel window open"])
	if roll_button.update(inp.roll, delta):
		roll_tapped.emit()
		# Direction captured now, at the press, not when the buffer fires.
		buffer.push(&"roll" if move_dir != Vector2.ZERO else &"backstep", move_dir)
	if not roll_button.holding:
		_sprint_locked = false
	var want_sprint := state == State.LOCO and roll_button.holding and stick != Vector2.ZERO \
			and not _sprint_locked
	sprinting = want_sprint and stamina.drain(tuning.sprint_cost, delta)
	if want_sprint and not sprinting:
		_sprint_locked = true
	if not sprinting and not (state == State.ACTION and runner.action.regen_block):
		stamina.tick(delta)
	_since_sprint = 0.0 if sprinting else _since_sprint + delta

	var prev_yaw := loco.yaw
	_try_buffered()
	# Letting go of the stick at sprint speed skids to a stop instead of the
	# normal stop (the sprint_stop action: braking plus the Sprint_Exit clip).
	# Releasing button and stick together usually lets go of the button a
	# frame or two first, so a stop shortly after sprinting still counts.
	if state == State.LOCO and stick == Vector2.ZERO and sprint_stop_action != null:
		var from_sprint := loco.speed > (tuning.run_speed + tuning.sprint_speed) * 0.5 \
				or (_since_sprint <= tuning.sprint_stop_grace and loco.speed > tuning.run_speed * 0.5)
		if from_sprint:
			_start_action(sprint_stop_action, Vector2.ZERO)
	var hv: Vector3
	if state == State.ACTION:
		hv = _step_action(move_dir, delta)
	else:
		hv = loco.step(move_dir, inp.walk, sprinting, delta)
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
	var lean_goal := 0.0 if state == State.ACTION else clampf(turn_rate / tuning.lean_turn_rate, -1.0, 1.0)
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


# --- actions ---------------------------------------------------------------------

func current_action() -> ActionData:
	return runner.action if state == State.ACTION else null


func is_action(id: StringName) -> bool:
	return state == State.ACTION and runner.action.id == id


func is_skidding() -> bool:
	return is_action(&"sprint_stop")


## I-frames: hits are ignored while true (Phase 5 hurtboxes read this).
func is_invulnerable() -> bool:
	return state == State.ACTION and runner.is_open(ActionData.Win.IFRAMES)


## Clears the buffered press (getting hit, Phase 5).
func clear_buffer() -> void:
	buffer.clear()


func _action_for(id: StringName) -> ActionData:
	match id:
		&"roll":
			return roll_action
		&"backstep":
			return backstep_action
	return null


## Fires the buffered press if the current state allows it and there is stamina.
func _try_buffered() -> void:
	if not buffer.has():
		return
	if state == State.ACTION and not runner.is_open(ActionData.Win.CANCEL_TO_ROLL) \
			and not runner.finished():
		return
	var next := _action_for(buffer.action)
	if next == null or not stamina.can_act():
		return  # stays buffered until it expires (stamina may come back)
	_log_press("%s fired after %.2f s" % [buffer.action, buffer.age])
	var press := buffer.consume()
	_start_action(next, press.direction)


func _log_press(text: String) -> void:
	press_log = text
	press_log_ms = Time.get_ticks_msec()


func _start_action(action: ActionData, dir: Vector2) -> void:
	if action.stamina_cost > 0.0:
		stamina.spend(action.stamina_cost)
	if action.face_input and dir != Vector2.ZERO:
		loco.face(dir)
		rotation.y = loco.yaw
	var anim: Animation = null
	if action.clip != &"" and anim_tree.has_animation(action.clip):
		anim = anim_tree.get_animation(action.clip)
	runner.start(action, anim)
	state = State.ACTION
	sprinting = false
	if anim != null:
		slots.play_action(action.clip, action.blend_in, action.speed, action.clip_start)
	action_started.emit(action.id)


## One physics step of the running action; returns the horizontal velocity.
func _step_action(move_dir: Vector2, delta: float) -> Vector3:
	var a := runner.action
	if runner.is_open(ActionData.Win.ROTATION_FREE):
		loco.turn_toward(move_dir, delta)
		rotation.y = loco.yaw
	var rm := runner.step(delta)
	var hv: Vector3
	if a.motion == ActionData.Motion.BRAKE:
		hv = loco.brake(a.brake_decel, delta)
	else:
		hv = model.skeleton.global_basis * rm / delta
		hv.y = 0.0
		loco.set_velocity(hv)
	if runner.finished():
		_end_action(a.blend_out)
		_try_buffered()
	elif move_dir != Vector2.ZERO and runner.is_open(ActionData.Win.CANCEL_TO_MOVE):
		_end_action(tuning.loco_fade)
	return hv


func _end_action(fade: float) -> void:
	runner.stop()
	state = State.LOCO
	if slots.is_in_action():
		slots.to_locomotion(fade)


func _on_tuning_changed() -> void:
	stamina.configure(tuning)
	loco_blend.build(tuning, anim_tree, model.skeleton)
