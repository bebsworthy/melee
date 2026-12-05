## The player character: free locomotion + sprint (Phase 2), committed actions
## (Phase 3: roll, backstep, sprint stop) and attacks (Phase 4: light chain,
## heavy, weapon sweep, hitstop).
## Gameplay state is code; animation follows it. The AnimationTree is advanced
## manually from _physics_process, so hitstop just stops advancing it.
##
## Two states: LOCO (Locomotion steers) and ACTION (an ActionRunner owns the
## body until the action ends or a cancel window lets input out).
## Roll/sprint share one button (HoldTap): hold = sprint, tap (on release) =
## roll toward the stick, or backstep with the stick neutral. Presses go
## through a one-slot InputBuffer so a press during an action fires when the
## action allows it (ActionRules: rolls in CANCEL_TO_ROLL, attacks in CHAIN
## following the combo links). Actions are loaded from data/actions/ by id.
class_name Player
extends CharacterBody3D

signal roll_tapped
signal action_started(id: StringName)
signal hit_landed(ev: HitEvent)

enum State { LOCO, ACTION }

const ACTIONS_DIR := "res://data/actions"
## Collision layer 3: enemy capsules.
const ENEMY_LAYER := 1 << 2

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
## Scripted input for smoke tests: {move: Vector2 (raw stick, up = -y), walk,
## roll, light, heavy: bool}.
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
## Every ActionData in data/actions/, by id.
var actions := {}
var sweep := WeaponSweep.new()
## Debug: numbered attack log (logs/combat.log), last result on the overlay.
var combat_log: CombatLog
## Remaining hitstop (s): the body and animation are frozen, input still buffers.
var hitstop := 0.0
var _light_was := false
var _heavy_was := false


func _ready() -> void:
	_load_actions()
	combat_log = CombatLog.new()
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
	var frozen := hitstop > 0.0
	if not frozen:  # the buffer doesn't age during hitstop
		var buffered := buffer.action
		buffer.tick(delta)
		if buffered != &"" and not buffer.has():
			_log_press("%s dropped after %.2f s: %s" % [buffered, tuning.buffer_max_age,
				"no stamina" if not stamina.can_act() else "no cancel / chain window open"])
	# Directions are captured now, at the press, not when the buffer fires.
	if roll_button.update(inp.roll, delta):
		roll_tapped.emit()
		buffer.push(&"roll" if move_dir != Vector2.ZERO else &"backstep", move_dir)
	if inp.light and not _light_was:
		buffer.push(&"light", move_dir)
	if inp.heavy and not _heavy_was:
		buffer.push(&"heavy", move_dir)
	_light_was = inp.light
	_heavy_was = inp.heavy
	if frozen:
		hitstop -= delta
		return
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
	var sprint_stop: ActionData = actions.get(&"sprint_stop")
	if state == State.LOCO and stick == Vector2.ZERO and sprint_stop != null:
		var from_sprint := loco.speed > (tuning.run_speed + tuning.sprint_speed) * 0.5 \
				or (_since_sprint <= tuning.sprint_stop_grace and loco.speed > tuning.run_speed * 0.5)
		if from_sprint:
			_start_action(sprint_stop, Vector2.ZERO)
	var hv: Vector3
	if state == State.ACTION:
		hv = _step_action(move_dir, delta)
		if state == State.ACTION and runner.action.motion == ActionData.Motion.ROOT_MOTION:
			hv = _stop_at_enemies(hv, delta)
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
	_update_sweep()


func _read_input() -> Dictionary:
	if input_override != null:
		return {"move": input_override.get("move", Vector2.ZERO),
			"walk": input_override.get("walk", false), "roll": input_override.get("roll", false),
			"light": input_override.get("light", false), "heavy": input_override.get("heavy", false)}
	if not input_enabled:
		return {"move": Vector2.ZERO, "walk": walk_toggled, "roll": false, "light": false, "heavy": false}
	return {
		"move": Stick.read_actions(&"move_left", &"move_right", &"move_forward", &"move_back"),
		"walk": walk_toggled,
		"roll": Input.is_action_pressed(&"roll_sprint"),
		"light": Input.is_action_pressed(&"attack_light"),
		"heavy": Input.is_action_pressed(&"attack_heavy"),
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


func action(id: StringName) -> ActionData:
	return actions.get(id)


## Freezes body and animation for `seconds` (hit feedback; the longer wins).
func apply_hitstop(seconds: float) -> void:
	hitstop = maxf(hitstop, seconds)


## I-frames: hits are ignored while true (Phase 6 hurtboxes read this).
func is_invulnerable() -> bool:
	return state == State.ACTION and runner.is_open(ActionData.Win.IFRAMES)


## Clears the buffered press (getting hit, Phase 5).
func clear_buffer() -> void:
	buffer.clear()


func _load_actions() -> void:
	for f in ResourceLoader.list_directory(ACTIONS_DIR):
		if f.ends_with(".tres"):
			var a := load(ACTIONS_DIR.path_join(f)) as ActionData
			if a != null and a.id != &"":
				actions[a.id] = a


## Fires the buffered press if the current state allows it and there is
## stamina. `ended`: the action that just finished this tick (its combo links
## still apply).
func _try_buffered(ended: ActionData = null) -> void:
	if not buffer.has():
		return
	var id: StringName
	if state == State.ACTION:
		id = ActionRules.pick(buffer.action, runner.action, runner.t, runner.finished())
	else:
		id = ActionRules.pick(buffer.action, ended, 0.0, true)
	var next: ActionData = actions.get(id)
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
	var rec: Animation = null
	if action.clip_rec != &"" and anim_tree.has_animation(action.clip_rec):
		rec = anim_tree.get_animation(action.clip_rec)
	_close_sweep()
	runner.start(action, anim, rec)
	if action.hitbox_end > action.hitbox_start:
		combat_log.attack_started(self, action)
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
	if runner.rec_started:
		slots.play_action(a.clip_rec, 0.05, a.speed)
	var hv: Vector3
	if a.motion == ActionData.Motion.BRAKE:
		hv = loco.brake(a.brake_decel, delta)
	else:
		hv = model.skeleton.global_basis * rm / delta
		hv.y = 0.0
		loco.set_velocity(hv)
	if runner.finished():
		_end_action(a.blend_out)
		_try_buffered(a)
	elif move_dir != Vector2.ZERO and runner.is_open(ActionData.Win.CANCEL_TO_MOVE):
		_end_action(tuning.loco_fade)
	return hv


## Root motion into an enemy stops at its body instead of sliding around it
## (which carried swings past the target).
func _stop_at_enemies(hv: Vector3, delta: float) -> Vector3:
	var motion := Vector3(hv.x, 0.0, hv.z) * delta
	if motion.length_squared() < 1e-10:
		return hv
	var col := KinematicCollision3D.new()
	if not test_move(global_transform, motion, col, 0.001, true):
		return hv
	for i in col.get_collision_count():
		var c := col.get_collider(i) as CollisionObject3D
		if c != null and c.collision_layer & ENEMY_LAYER:
			var travel := col.get_travel() / delta
			loco.set_velocity(Vector3(travel.x, 0.0, travel.z))
			return Vector3(travel.x, hv.y, travel.z)
	return hv


func _end_action(fade: float) -> void:
	_close_sweep()
	runner.stop()
	state = State.LOCO
	if slots.is_in_action():
		slots.to_locomotion(fade)


## Casts the weapon line (arm + sword) while a HITBOX window is open. The blade's pose is the one
## from the last rendered frame (the skeleton updates after physics), one tick
## behind the action clock: consistent, and well inside a 0.1 s window.
func _update_sweep() -> void:
	if not (state == State.ACTION and runner.is_open(ActionData.Win.HITBOX)):
		if sweep.active:
			_close_sweep()
		return
	if not sweep.active:
		sweep.begin()
	var line := model.weapon_line()
	combat_log.sample(self, line, runner.t)
	var hits := sweep.sweep(get_world_3d().direct_space_state, line)
	for h in hits:
		combat_log.hit(runner.t, (h.hurtbox as Hurtbox).actor, h.position)
		var ev := HitEvent.new()
		ev.attacker = self
		ev.action = runner.action
		ev.damage = runner.action.damage
		ev.tier = runner.action.tier
		ev.position = h.position
		var to: Vector3 = (h.hurtbox as Node3D).global_position - global_position
		to.y = 0.0
		ev.direction = to.normalized() if to.length() > 0.01 else loco.forward()
		(h.hurtbox as Hurtbox).receive(ev)
		hit_landed.emit(ev)


## Ends the current swing (window closed, action ended or replaced) and logs
## its result.
func _close_sweep() -> void:
	combat_log.window_closed(runner.t if runner.is_running() else 0.0)
	sweep.end()


func _on_tuning_changed() -> void:
	stamina.configure(tuning)
	loco_blend.build(tuning, anim_tree, model.skeleton)
