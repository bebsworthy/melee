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
##
## Lock-on (Phase 5): the lock button picks the target nearest the centre of
## the view (TargetLock) or releases it; a right-stick / mouse flick or the
## wheel switches left / right. Locked, the body faces the target and strafes
## (StrafeBlend, mixed with the free blend); sprinting runs free. Attacks snap
## to the target, track it while rotation is free, and their startup root
## motion is warped toward a striking distance. The camera frames the target.
##
## Defense (Phase 6): holding guard in locomotion raises the sword (an
## upper-body layer; the legs keep walking, at walk speed). Hits from the
## front cost stamina (block_stamina of the attack) and some chip damage;
## running out breaks the guard. A hit within the perfect-guard window of the
## press is deflected (PerfectGuard: no damage, the attacker staggers).
## Unguarded hits flinch (light) or knock down (heavy) unless the armor's
## poise shrugs them off (MEL-wejt); they clear the buffer and can be rolled
## out of; the Nth hit in a row is the combo escape (its
## reaction is invulnerable). At 0 HP the body goes limp (Ragdoll) and
## respawns at the start. Heal drinks a flask (rooted; lost if interrupted
## before the drink).
##
## Criticals (Phase 9): a light press that would start an attack checks the
## lockable targets first (CritRules + a line-of-sight cast). A crit_open
## target in front gets a riposte, an exposed back a backstab: the player
## slides to the sync spot (crit.sync_time), both are invulnerable and don't
## collide, and the damage lands at the action's effect_at. Normal hits on a
## crit_open target deal crit.open_bonus more.
##
## Loadouts and stances (Phase 14): the Loadout says what each hand holds
## and cycles; the StanceData picked by the held weapon types gives the idle,
## the arm layer (the shield arm held in front, over locomotion and actions),
## the guard pose and the guard values. D-pad left / right (Left / Right
## arrows) swaps a hand: stow_left / draw_left play on the upper body (the
## `upper` runner, an upper_body action) while the legs walk; the item moves
## between the hand and the back at the action's effect_at, and the stance
## cross-fades. A roll or a hit before then cancels it.
class_name Player
extends CharacterBody3D

signal roll_tapped
signal action_started(id: StringName)
signal hit_landed(ev: HitEvent)
signal lock_changed(target: Node3D)
## Every hit that reached the player (ev.result says blocked / deflected / ...).
signal hit_taken(ev: HitEvent)
signal died
signal respawned
## Touched down after being airborne (MEL-fmgw): `fall` is the drop from the
## highest point (m).
signal landed(fall: float)

## AIR: airborne with no action running (after the takeoff, or falling).
enum State { LOCO, ACTION, DEAD, AIR }

## Weapon swap presses (buffered like the others; see _start_swap).
const SWAPS: Array[StringName] = [&"swap_left", &"swap_right"]
## Hit reactions (actions started by take_hit, not by input).
const REACTIONS: Array[StringName] = [&"flinch", &"knockdown", &"guard_break"]

const ACTIONS_DIR := "res://data/actions"
## Collision layer 3: enemy capsules.
const ENEMY_LAYER := 1 << 2
## Collision layer 1: level geometry (blocks a critical's line of sight).
const WORLD_LAYER := 1
## Critical actions by kind.
const CRITS := {CritRules.Kind.RIPOSTE: &"riposte", CritRules.Kind.BACKSTAB: &"backstab"}

@export var tuning: PlayerTuning
@export var crit: CritTuning
## Equip load tiers and base poise (MEL-wejt); null = data/tuning/armor_tuning.tres.
@export var armor_tuning: ArmorTuning
## What it carries and wears at start; then `gear`'s own copy.
@export var loadout: Loadout
var gear := Equipment.new()
## What the worn armor adds up to.
var armor_stats: ArmorRules.Stats:
	get:
		return gear.stats
## Flinch poise: base + armor; an unguarded hit it survives is shrugged off.
var poise := Poise.new()
## Movement is relative to this camera's yaw. Without one, "forward" is +Z.
@export var camera_rig: CameraRig
## Its voice: plays the vocal events `vox_<voice>_…` (MEL-kpbc, ActorFx);
## empty = silent.
@export var voice := &"player"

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
## Last buffered-press outcome ("RB light FIRED light_b +120ms") and when it
## happened (real ms), for scripted-run messages.
var press_log := ""
var press_log_ms := 0
## Every combat button press and its outcome (Phase 14b): the input bar and
## logs/inputs.log.
var presses: InputHistory
## History entries of the press in the buffer, a sprint hold and a guard press
## still waiting for their outcome.
var _buf_entry := {}
var _sprint_entry := {}
var _sprint_why := ""
var _guard_entry := {}
var _hold_was := false
var _guard_why := ""
## Seconds since the player last sprinted (for the skid grace window).
var _since_sprint := INF
## The last attack emptied stamina: the next attack press starts the chain over.
var _chain_broken := false
## Charging a heavy (CHARGE window, button held since the action started).
var charging := false
var _charge_ok := false
## Guard counter open until this clock time (after a block or deflect).
var _gc_until := -1.0
## Every ActionData in data/actions/, by id.
var actions := {}
var sweep := WeaponSweep.new()
## Debug: numbered attack log (logs/combat.log), last result on the overlay.
var combat_log: CombatLog
## Remaining hitstop (s): the body and animation are frozen, input still buffers.
var hitstop := 0.0
var _light_was := false
var _heavy_was := false
## Lock-on target (a "lockable" node with lock_point() / can_lock()), or null.
var lock_target: Node3D = null
var strafe_blend := StrafeBlend.new()
## Free (0) ↔ strafe (1) locomotion mix.
var strafe_weight := 0.0
## Local ground velocity fed to the strafe blend (debug overlay).
var strafe_vel := Vector2.ZERO
## Root-motion scale applied by the attack warp on the last step (debug).
var warp := 1.0
var _lock_was := false
var _flick_armed := true
var _pending_switch := 0
var _mouse_acc := 0.0
var _mouse_t0 := 0
var _mouse_cool := 0
var hp := 100.0
var flasks := 0
## Guard held (locomotion only) and the upper-body layer's weight / clip time.
var guarding := false
var guard_weight := 0.0
var _guard_t := 0.0
var perfect_guard := PerfectGuard.new()
## Gameplay clock (s): physics time, stopped during hitstop.
var clock := 0.0
## Hits in a row (each landing during the previous reaction) and whether the
## current reaction is the invulnerable combo escape.
var combo_hits := 0
var _escape := false
var _effect_done := false
var _guard_was := false
var _heal_was := false
var _skill_was := false
var _dead_t := 0.0
var _body_layer := 0
var _spawn := Transform3D.IDENTITY
## Last defense outcome ("DEFLECT", "BLOCK", ...) and when (real ms), for the HUD.
var defense_log := ""
var defense_log_ms := 0
## Swings dodged through i-frames (smoke / overlay).
var dodges := 0
var ragdoll: Ragdoll
var jolt: HitJolt
## The running critical's victim and the sync slide (from → to, position and yaw).
var _crit_victim: PhysicsBody3D
var _crit_kind := CritRules.Kind.NONE
var _crit_from := Vector3.ZERO
var _crit_from_yaw := 0.0
var _crit_to := Vector3.ZERO
var _crit_to_yaw := 0.0
## Criticals landed (smoke / overlay).
var crits := 0
## The player as a critical victim (Phase 16): open to a riposte until this
## clock time (parried, guard broken); locked in an enemy's riposte.
var crit_open_until := -1.0
var crit_lock := false
var _crit_by: PhysicsBody3D
## Times parried / riposted (smoke, overlay).
var parried_count := 0
## Our shield bashes that bounced off a shield (bounced).
var bounced_count := 0
var crits_taken := 0
## The stance of what the hands hold (Phase 14).
var stance: StanceData
## Upper-body actions (weapon swaps): their own clock; the body stays in LOCO.
var upper := ActionRunner.new()
## Arm layer weight; swap layer weight and clip time.
var arm_weight := 0.0
var tuck_weight := 0.0
var carry_weight := 0.0
var _carry_wrist := Vector3.ZERO
var grip_weight := 0.0
var swap_weight := 0.0
var _swap_t := 0.0
var _swap_hand := WeaponData.Hand.LEFT
var _swap_done := false
var _swap_was := {}
## Idle cross-fade: the IdleMix slot the stance's idle is in, and the mix.
var _idle_slot := "a"
var _idle_mix := 0.0
## Airborne (MEL-fmgw): from a jump's takeoff, or once off the floor longer
## than coyote_time, until touchdown. The body falls at `air_g` and moves at
## the air velocity (`_air_vel`, steered a little).
var airborne := false
var air_g := 20.0
## Seconds since takeoff; height above the ground and predicted time to land
## (from a ray down, this tick).
var air_t := 0.0
var air_height := INF
var air_t_land := INF
## The jump attack's clock rate this tick (the hang), for the overlay.
var jump_rate := 1.0
var _air_vel := Vector2.ZERO
var _air_cap := 0.0
var _air_top := 0.0
var _off_floor := 0.0
## Height of the floor last stood on (a fall's drop is measured from it).
var _floor_y := 0.0
var _air_attacked := false
## Hit while airborne: knocked down on landing.
var _air_hit: HitEvent
var _jump_was := false
## Jumps and landings (smoke), and the last landing: {fall, t (air time),
## action, action_t}.
var jumps := 0
var landings := 0
var last_landing := {}
@onready var hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	actions = ActionData.load_dir(ACTIONS_DIR)
	combat_log = CombatLog.new()
	presses = InputHistory.new()
	_spawn = global_transform
	_body_layer = collision_layer
	hp = tuning.hp_max
	flasks = tuning.flask_count
	perfect_guard.configure(tuning)
	hurtbox.dodged.connect(func() -> void: dodges += 1)
	loco = Locomotion.new(tuning, rotation.y)
	stamina.configure(tuning)
	stamina.value = tuning.stamina_max
	if armor_tuning == null:
		armor_tuning = load("res://data/tuning/armor_tuning.tres")
	model.setup_mixer(anim_tree)
	gear.setup(model, loadout, armor_tuning)
	loadout = gear.loadout
	stance = loadout.stance()
	_update_armor()
	loco_blend.stance = stance
	strafe_blend.stance = stance
	var mix := AnimationNodeBlendTree.new()
	mix.add_node("free", loco_blend.node)
	mix.add_node("strafe", strafe_blend.node)
	mix.add_node("mix", AnimationNodeBlend2.new())
	mix.connect_node("mix", 0, "free")
	mix.connect_node("mix", 1, "strafe")
	mix.connect_node("output", 0, "mix")
	loco_blend.param = "parameters/loco/free"
	strafe_blend.param = "parameters/loco/strafe"
	slots = AnimSlots.new(anim_tree, mix)
	var sk := model.skeleton
	slots.add_layer("arm", stance.arm_clip, upper_body_tracks(sk, stance.arm_from))
	slots.add_layer("tuck", stance.tuck_clip, upper_body_tracks(sk, stance.arm_from))
	slots.add_layer("grip", stance.grip_clip, upper_body_tracks(sk, stance.grip_from))
	slots.add_layer("guard", stance.guard_clip, upper_body_tracks(sk, stance.guard_from))
	slots.add_layer("swap", &"", upper_body_tracks(sk, &"clavicle_l"))
	jolt = HitJolt.new()
	model.skeleton.add_child(jolt)
	ragdoll = Ragdoll.new()
	model.skeleton.add_child(ragdoll)
	ragdoll.build()
	loco_blend.build(tuning, anim_tree, model.skeleton)
	strafe_blend.build(tuning, anim_tree, model.skeleton)
	tuning.changed.connect(_on_tuning_changed)
	armor_tuning.changed.connect(_update_armor)


func _input(event: InputEvent) -> void:
	if input_override == null and presses != null:
		presses.event(event, Time.get_ticks_msec())


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event.is_action_pressed(&"walk_toggle"):
		walk_toggled = not walk_toggled
	if not input_enabled or lock_target == null:
		return
	# Switching target with the mouse: wheel, or a quick horizontal flick.
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_pending_switch = -1
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_pending_switch = 1
	var mm := event as InputEventMouseMotion
	if mm != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var now := Time.get_ticks_msec()
		if now < _mouse_cool:
			return
		if now - _mouse_t0 > 200:
			_mouse_t0 = now
			_mouse_acc = 0.0
		_mouse_acc += mm.relative.x
		if absf(_mouse_acc) > tuning.switch_mouse_px:
			_pending_switch = int(signf(_mouse_acc))
			_mouse_acc = 0.0
			_mouse_cool = now + 300


## Track paths ("Armature/Skeleton3D:<bone>") of `from` and every bone below it.
static func upper_body_tracks(sk: Skeleton3D, from: StringName) -> Array:
	var out := []
	var root := sk.find_bone(from)
	for i in sk.get_bone_count():
		var b := i
		while b >= 0 and b != root:
			b = sk.get_bone_parent(b)
		if b == root:
			out.append(NodePath("Armature/Skeleton3D:" + sk.get_bone_name(i)))
	return out


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		presses.tick(Time.get_ticks_msec(), "dead")
		_dead_t += delta
		if _dead_t >= tuning.respawn_time:
			respawn()
		return
	var inp := _read_input()
	var now := Time.get_ticks_msec()
	presses.tick(now, "input off" if not input_enabled else "not read")
	stick_raw = inp.move
	stick = Stick.radial(stick_raw, tuning.move_inner_deadzone, tuning.move_outer_deadzone)

	var move_dir := _camera_relative(stick)
	_update_lock(inp)

	roll_button.hold_time = tuning.sprint_hold_time
	buffer.max_age = tuning.buffer_max_age
	var frozen := hitstop > 0.0
	if not frozen:  # the buffer doesn't age during hitstop
		var buffered := buffer.action
		buffer.tick(delta)
		if buffered != &"" and not buffer.has():
			_resolve_press(InputHistory.Outcome.EXPIRED, _busy_reason())
	# Directions are captured now, at the press, not when the buffer fires.
	if roll_button.update(inp.roll, delta) or (_pressed_since(inp, &"roll") and not inp.roll):
		roll_tapped.emit()
		_push(&"roll" if move_dir != Vector2.ZERO and armor_stats.can_roll() else &"backstep", move_dir, presses.read(&"roll", now))
	if roll_button.holding and not _hold_was:
		_sprint_entry = presses.read(&"roll", now)
	elif not roll_button.holding and _hold_was:
		presses.resolve(_sprint_entry, InputHistory.Outcome.REFUSED, "sprint: " + _sprint_why)
		_sprint_entry = {}
	_hold_was = roll_button.holding
	if (inp.light and not _light_was) or _pressed_since(inp, &"light"):
		_push(&"light", move_dir, presses.read(&"light", now))
	if (inp.heavy and not _heavy_was) or _pressed_since(inp, &"heavy"):
		_push(&"heavy", move_dir, presses.read(&"heavy", now))
	if (inp.heal and not _heal_was) or _pressed_since(inp, &"heal"):
		_push(&"heal", move_dir, presses.read(&"heal", now))
	if (inp.skill and not _skill_was) or _pressed_since(inp, &"skill"):
		_push(&"skill", move_dir, presses.read(&"skill", now))
	if (inp.jump and not _jump_was) or _pressed_since(inp, &"jump"):
		_push(&"jump", move_dir, presses.read(&"jump", now))
	_jump_was = inp.jump
	for sw in SWAPS:
		if (inp[sw] and not _swap_was.get(sw, false)) or _pressed_since(inp, sw):
			_push(sw, move_dir, presses.read(sw, now))
		_swap_was[sw] = inp[sw]
	_light_was = inp.light
	_heavy_was = inp.heavy
	_heal_was = inp.heal
	_skill_was = inp.skill
	var guard_pressed: bool = (inp.guard and not _guard_was) or _pressed_since(inp, &"guard")
	_guard_was = inp.guard
	if guard_pressed:
		presses.resolve(_guard_entry, InputHistory.Outcome.REFUSED, "released")
		_guard_entry = presses.read(&"guard", now)
		_guard_why = ""
	if frozen:
		hitstop -= delta
		jolt.paused = true
		return
	jolt.paused = false
	clock += delta
	if not roll_button.holding:
		_sprint_locked = false
	var want_sprint := state == State.LOCO and roll_button.holding and stick != Vector2.ZERO \
			and not _sprint_locked
	sprinting = want_sprint and stamina.drain(tuning.sprint_cost * move_cost_scale(), delta)
	if want_sprint and not sprinting:
		_sprint_locked = true
	if not _sprint_entry.is_empty():
		if sprinting:
			presses.resolve(_sprint_entry, InputHistory.Outcome.FIRED, "sprint")
			_sprint_entry = {}
		else:
			_sprint_why = _busy_reason() if state != State.LOCO else ("no stick" if stick == Vector2.ZERO
				else "no stamina" if _sprint_locked else "swapping" if swapping() else "-")
	var prev_yaw := loco.yaw
	if airborne:
		_probe_ground()
	_try_buffered()
	if upper.is_running():
		_step_swap(delta)
	_update_guard(inp.guard, guard_pressed, delta)
	if not _guard_entry.is_empty():
		if guarding:
			presses.resolve(_guard_entry, InputHistory.Outcome.FIRED, "guard" if perfect_guard.is_active(clock)
				else "guard (late: no parry)")
			_guard_entry = {}
		else:
			if inp.guard or _guard_why == "":
				_guard_why = _busy_reason() if state != State.LOCO else ("sprinting" if sprinting
					else "swapping" if swapping() else "released at once")
			if not inp.guard:
				presses.resolve(_guard_entry, InputHistory.Outcome.REFUSED, _guard_why)
				_guard_entry = {}
				_guard_why = ""
	if not sprinting and not (state == State.ACTION and runner.action.regen_block):
		stamina.tick(delta, (stance.guard_regen_scale if guarding else guard_data().stamina_regen_scale)
				* armor_stats.regen_scale)
	poise.tick(delta)
	_since_sprint = 0.0 if sprinting else _since_sprint + delta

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
		if state == State.ACTION and runner.action.motion == ActionData.Motion.ROOT_MOTION \
				and not runner.action.air:
			hv = _stop_at_enemies(hv, delta)
	elif state == State.AIR:
		hv = _air_motion(move_dir, delta, false)
	else:
		var face := _to_target() if lock_target != null and not sprinting else Vector2.ZERO
		hv = loco.step(move_dir, inp.walk or guarding, sprinting, delta, face)
	velocity.x = hv.x
	velocity.z = hv.z
	if airborne:
		velocity.y -= air_g * delta * 0.5  # half now, half after: an exact arc
	elif is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	if airborne:
		velocity.y -= air_g * delta * 0.5
	rotation.y = loco.yaw
	_update_air(delta)

	# Blend by the speed actually achieved, so pushing into a wall doesn't run in place.
	var real := get_real_velocity()
	anim_speed = minf(loco.speed, Vector2(real.x, real.z).length())
	# Lean into turns: positive yaw rate turns left.
	var turn_rate := angle_difference(prev_yaw, loco.yaw) / delta
	var lean_goal := 0.0 if state != State.LOCO else clampf(turn_rate / tuning.lean_turn_rate, -1.0, 1.0)
	lean = lerpf(lean, lean_goal, 1.0 - exp(-delta / maxf(tuning.lean_smoothing, 0.001)))
	loco_blend.update(anim_tree, lean, anim_speed, delta)
	# Strafe blend: ground velocity in the body's frame (x = left, y = forward).
	var local := Basis(Vector3.UP, loco.yaw).inverse() * Vector3(real.x, 0.0, real.z)
	strafe_vel = Vector2(local.x, local.z).limit_length(anim_speed)
	strafe_blend.update(anim_tree, strafe_vel, delta)
	var strafe_goal := 1.0 if lock_target != null and not sprinting else 0.0
	strafe_weight = lerpf(strafe_weight, strafe_goal, 1.0 - exp(-delta / maxf(tuning.strafe_fade, 0.001)))
	anim_tree.set("parameters/loco/mix/blend_amount", strafe_weight)
	slots.set_layer("guard", guard_weight, _guard_t)
	_update_stance_layers(delta)
	anim_tree.advance(delta)
	_update_sweep()


func _read_input() -> Dictionary:
	var sw := _pending_switch
	_pending_switch = 0
	if input_override != null:
		return {"move": input_override.get("move", Vector2.ZERO),
			"walk": input_override.get("walk", false), "roll": input_override.get("roll", false),
			"light": input_override.get("light", false), "heavy": input_override.get("heavy", false),
			"lock": input_override.get("lock", false), "switch": input_override.get("switch", sw),
			"guard": input_override.get("guard", false), "heal": input_override.get("heal", false),
			"skill": input_override.get("skill", false), "jump": input_override.get("jump", false),
			"swap_left": input_override.get("swap_left", false),
			"swap_right": input_override.get("swap_right", false)}
	if not input_enabled:
		return {"move": Vector2.ZERO, "walk": walk_toggled, "roll": false, "light": false,
			"heavy": false, "lock": false, "switch": 0, "guard": false, "heal": false, "skill": false,
			"jump": false, "swap_left": false, "swap_right": false}
	# Right-stick flick (locked only; otherwise the stick turns the camera).
	var look_x := Stick.read_actions(&"look_left", &"look_right", &"look_up", &"look_down").x
	if absf(look_x) < tuning.switch_flick_off:
		_flick_armed = true
	elif lock_target != null and _flick_armed and absf(look_x) > tuning.switch_flick_on:
		_flick_armed = false
		sw = int(signf(look_x))
	return {
		"move": Stick.read_actions(&"move_left", &"move_right", &"move_forward", &"move_back"),
		"walk": walk_toggled,
		"roll": Input.is_action_pressed(&"roll_sprint"),
		# Exact: Shift+LMB is the heavy, not a light too (and Shift+RMB the skill).
		"light": Input.is_action_pressed(&"attack_light", true),
		"heavy": Input.is_action_pressed(&"attack_heavy"),
		"lock": Input.is_action_pressed(&"lock_on"),
		"switch": sw,
		"guard": Input.is_action_pressed(&"guard", true),
		"heal": Input.is_action_pressed(&"heal"),
		"skill": Input.is_action_pressed(&"skill"),
		"jump": Input.is_action_pressed(&"jump"),
		"swap_left": Input.is_action_pressed(&"swap_left"),
		"swap_right": Input.is_action_pressed(&"swap_right"),
		# Pressed since the last tick, even if already released: a tap shorter
		# than a tick (a frame hitch, a fast mash) is otherwise never seen
		# (Playtest 12b: one RB in a light combo).
		"taps": {
			&"roll": Input.is_action_just_pressed(&"roll_sprint"),
			&"light": Input.is_action_just_pressed(&"attack_light", true),
			&"heavy": Input.is_action_just_pressed(&"attack_heavy"),
			&"lock": Input.is_action_just_pressed(&"lock_on"),
			&"guard": Input.is_action_just_pressed(&"guard", true),
			&"heal": Input.is_action_just_pressed(&"heal"),
			&"skill": Input.is_action_just_pressed(&"skill"),
			&"jump": Input.is_action_just_pressed(&"jump"),
			&"swap_left": Input.is_action_just_pressed(&"swap_left"),
			&"swap_right": Input.is_action_just_pressed(&"swap_right"),
		},
	}


# --- lock-on ---------------------------------------------------------------------

## Toggle on press, switch on flick, release when the target dies or is out of range.
func _update_lock(inp: Dictionary) -> void:
	var pressed: bool = (inp.lock and not _lock_was) or _pressed_since(inp, &"lock")
	_lock_was = inp.lock
	if lock_target != null and (not is_instance_valid(lock_target) or not lock_target.call(&"can_lock")
			or _flat_to(lock_target.global_position).length() > tuning.lock_release_range):
		_set_lock(null)
	if pressed:
		var e := presses.read(&"lock", Time.get_ticks_msec())
		if lock_target != null:
			_set_lock(null)
			presses.resolve(e, InputHistory.Outcome.FIRED, "unlock")
		else:
			var t := _find_target()
			if t == null and camera_rig != null:
				camera_rig.recenter(loco.yaw)
			_set_lock(t)
			presses.resolve(e, InputHistory.Outcome.FIRED, "lock " + String(t.name) if t != null
				else "no target: recenter")
	var side: int = inp.switch
	if lock_target != null and side != 0:
		var c := _lock_candidates()
		var view := _view()
		var i := TargetLock.switch_to(global_position, view[0], view[1], c.nodes.find(lock_target),
			c.points, side, tuning.lock_range)
		if i >= 0:
			_set_lock(c.nodes[i])


func _find_target() -> Node3D:
	var c := _lock_candidates()
	var view := _view()
	var i := TargetLock.pick(global_position, view[0], view[1], c.points, tuning.lock_range,
		tuning.lock_max_angle)
	return c.nodes[i] if i >= 0 else null


func _set_lock(t: Node3D) -> void:
	if t == lock_target:
		return
	lock_target = t
	if camera_rig != null:
		camera_rig.lock_target = t
	lock_changed.emit(t)


## Lockable nodes (alive) and their aim points: {nodes: Array[Node3D], points: Array[Vector3]}.
func _lock_candidates() -> Dictionary:
	var nodes: Array[Node3D] = []
	var points: Array[Vector3] = []
	for n in get_tree().get_nodes_in_group(&"lockable"):
		if n != self and n is Node3D and n.call(&"can_lock"):
			nodes.append(n)
			points.append(n.call(&"lock_point"))
	return {"nodes": nodes, "points": points}


## [eye, view direction]: the camera's, or the body's without one.
func _view() -> Array:
	if camera_rig != null:
		var cam := camera_rig.camera
		return [cam.global_position, -cam.global_basis.z]
	return [global_position + Vector3.UP * 1.6, loco.forward()]


## World ground direction to the lock target (normalized), or zero.
func _to_target() -> Vector2:
	if lock_target == null:
		return Vector2.ZERO
	var d := _flat_to(lock_target.global_position)
	return Vector2(d.x, d.z).normalized() if d.length() > 0.05 else Vector2.ZERO


func _flat_to(p: Vector3) -> Vector3:
	return Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)


static func is_attack(a: ActionData) -> bool:
	return a != null and a.hitbox_end > a.hitbox_start


## Stick (x right, y down) → world ground-plane direction (x, z) relative to the camera.
func _camera_relative(s: Vector2) -> Vector2:
	var yaw := camera_rig.yaw if camera_rig != null else PI
	var b := Basis(Vector3.UP, yaw)
	var forward := -b.z
	var w := b.x * s.x + forward * -s.y
	return Vector2(w.x, w.z)


## The free camera's auto-recentre (CameraRig): ground velocity / run speed
## while the stick moves the body (on foot or in the air), else zero. The
## velocity is the achieved one: pushing into a wall doesn't turn the camera.
func camera_travel() -> Vector2:
	if stick == Vector2.ZERO or not state in [State.LOCO, State.AIR]:
		return Vector2.ZERO
	var v := get_real_velocity()
	return Vector2(v.x, v.z) / tuning.run_speed


# --- actions ---------------------------------------------------------------------

## Foot IK weight goal (Phase 12, BodyIK): full in locomotion, the action's
## foot_ik during one, none dead or limp.
func ik_feet_goal() -> float:
	if state == State.DEAD or ragdoll.is_ragdoll():
		return 0.0
	if state == State.AIR:
		return 0.0
	var a := current_action()
	return a.foot_ik if a != null else 1.0


## Head look-at target (BodyIK): the lock target, in locomotion (not
## sprinting); attacks, rolls and reactions own the head.
func ik_look_target() -> Node3D:
	if state != State.LOCO or sprinting or lock_target == null or ragdoll.is_ragdoll():
		return null
	return lock_target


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


## I-frames (roll, knockdown wake-up, combo escape) or dead: hurtboxes let
## swings pass through.
func is_invulnerable() -> bool:
	return state == State.DEAD or crit_lock or (state == State.ACTION
			and (runner.is_open(ActionData.Win.IFRAMES) or _escape))


func is_dead() -> bool:
	return state == State.DEAD


## Clears the buffered press (getting hit).
func clear_buffer() -> void:
	if buffer.has():
		_resolve_press(InputHistory.Outcome.CLEARED, "hit")
	buffer.clear()


## Fires the buffered press if the current state allows it and there is
## stamina. `ended`: the action that just finished this tick (its combo links
## still apply).
func _try_buffered(ended: ActionData = null) -> void:
	if not buffer.has():
		return
	# Mid-swap only a roll or backstep goes (and cancels the swap).
	if swapping() and buffer.action != &"roll" and buffer.action != &"backstep":
		return
	var id: StringName
	if _in_air_free():
		id = ActionRules.pick(buffer.action, null, 0.0, true, false, false, false, true)
		if id == &"" or not _air_attack_ok():
			return  # waits for the landing (or the attack's height)
	elif state == State.ACTION:
		id = ActionRules.pick(buffer.action, runner.action, runner.t, runner.finished(), false,
			_chain_broken)
	else:
		id = ActionRules.pick(buffer.action, ended, 0.0, true, ended == null and run_attack_ready(),
			_chain_broken, guard_counter_open())
	if id == &"skill":
		var skill := skill_action()
		if skill == &"" or not actions.has(skill):
			_resolve_press(InputHistory.Outcome.REFUSED, "no skill")
			buffer.consume()
			return
		id = skill
	if id in SWAPS:
		var hand := WeaponData.Hand.LEFT if id == &"swap_left" else WeaponData.Hand.RIGHT
		if not loadout.can_cycle(hand):
			_resolve_press(InputHistory.Outcome.REFUSED, "nothing to swap")
			buffer.consume()
			return
		_start_swap(hand)
		_resolve_press(InputHistory.Outcome.FIRED, String(upper.action.id) if upper.is_running() else String(id))
		buffer.consume()
		return
	var next: ActionData = stance.actions.get(id, actions.get(id))
	# A light that would swing now: a riposte or backstab if one is on.
	if buffer.action == &"light" and is_attack(next) and not airborne:
		var c := find_crit()
		if not c.is_empty():
			_resolve_press(InputHistory.Outcome.FIRED, String(CRITS[c.kind]))
			buffer.consume()
			_start_crit(c.victim, c.kind)
			return
	if id == &"heal" and flasks <= 0:
		_resolve_press(InputHistory.Outcome.REFUSED, "no flasks")
		buffer.consume()
		return
	if next == null or (id != &"heal" and not stamina.can_act()):
		return  # stays buffered until it expires (stamina may come back)
	_resolve_press(InputHistory.Outcome.FIRED, String(id))
	var press := buffer.consume()
	_start_action(next, press.direction)


## After a block or deflect: a heavy press now is a guard counter.
func guard_counter_open() -> bool:
	return state == State.LOCO and clock < _gc_until


## A light / heavy press now would be a running attack: at sprint speed, and
## sprinting (or within run_attack_grace of it). Locked on, the sprint must
## also head at the target (run_attack_lock_cone).
func run_attack_ready() -> bool:
	var fast := loco.speed > (tuning.run_speed + tuning.sprint_speed) * 0.5
	if not fast or not (sprinting or _since_sprint < tuning.run_attack_grace):
		return false
	return lock_target == null or run_heading_to_target() <= tuning.run_attack_lock_cone


## Angle (deg) between the body's heading and the lock target (0 unlocked).
func run_heading_to_target() -> float:
	var to := _to_target()
	if to == Vector2.ZERO:
		return 0.0
	var f := loco.forward()
	return rad_to_deg(absf(Vector2(f.x, f.z).normalized().angle_to(to)))


# --- criticals ------------------------------------------------------------------

## The critical a light press would start now: {victim, kind}, or {} for
## none. The lock target is tried first, then the nearest.
func find_crit() -> Dictionary:
	if crit == null:
		return {}
	var cands := get_tree().get_nodes_in_group(&"lockable").filter(
		func(n: Node) -> bool: return n != self and n.has_method(&"crit_start"))
	cands.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		if (a == lock_target) != (b == lock_target):
			return a == lock_target
		return _flat_to(a.global_position).length() < _flat_to(b.global_position).length())
	for v: Node3D in cands:
		var kind := crit_kind_for(v)
		if kind != CritRules.Kind.NONE and _crit_los(v):
			return {"victim": v, "kind": kind}
	return {}


## Riposte / backstab / none against `v` by geometry and its state (no line of sight).
func crit_kind_for(v: Node3D) -> CritRules.Kind:
	return CritRules.check(global_position, loco.forward(), v.global_position, v.global_basis.z,
		v.call(&"is_crit_open"), v.call(&"can_be_backstabbed"), crit)


## A sphere cast chest to chest hits no level geometry.
func _crit_los(v: Node3D) -> bool:
	var from := global_position + Vector3.UP * 1.2
	var to := v.global_position + Vector3.UP * 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(crit.los_radius, 0.01)
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = to - from
	q.collision_mask = WORLD_LAYER
	q.exclude = [get_rid(), (v as CollisionObject3D).get_rid()]
	var r := get_world_3d().direct_space_state.cast_motion(q)
	return r.size() < 1 or r[0] >= 1.0


func _start_crit(v: PhysicsBody3D, kind: CritRules.Kind) -> void:
	var a: ActionData = actions.get(CRITS[kind])
	if a == null:
		return
	_start_action(a, Vector2.ZERO)
	_crit_victim = v
	_crit_kind = kind
	_crit_from = global_position
	_crit_from_yaw = loco.yaw
	# A lunging clip (root motion) starts further out by what it travels from
	# the end of the sync to the hit, so it arrives at the offset.
	var lead := (runner.travel_at(a.effect_at) - runner.travel_at(crit.sync_time)).length() \
			* runner.motion_scale()
	var spot := CritRules.sync_spot(kind, v.global_position, v.global_basis.z,
		(crit.riposte_offset if kind == CritRules.Kind.RIPOSTE else crit.backstab_offset) + lead)
	_crit_to = spot[0]
	_crit_to.y = global_position.y
	_crit_to_yaw = spot[1]
	add_collision_exception_with(v)
	v.call(&"crit_start", kind, self)
	combat_log.note("%s on %s (%.2f m)" % [a.id, v.name, _flat_to(v.global_position).length()])


## Sync slide toward the spot during the first crit.sync_time s (root motion
## takes over after).
func _step_crit_sync() -> void:
	var k := clampf(runner.t / maxf(crit.sync_time, 0.001), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var p := _crit_from.lerp(_crit_to, k)
	global_position = Vector3(p.x, global_position.y, p.z)
	loco.yaw = lerp_angle(_crit_from_yaw, _crit_to_yaw, k)
	rotation.y = loco.yaw


func _crit_land(a: ActionData) -> void:
	var v := _crit_victim
	if v == null or not is_instance_valid(v):
		return
	var ev := HitEvent.from_attack(self, a, model.right_weapon)
	ev.victim = v
	ev.position = v.call(&"lock_point")
	var to := _flat_to(v.global_position)
	ev.direction = to.normalized() if to.length() > 0.01 else loco.forward()
	v.call(&"crit_hit", ev)
	crits += 1
	combat_log.note("%s landed: %.0f damage" % [a.id, ev.damage])
	hit_landed.emit(ev)


func _crit_release() -> void:
	if _crit_victim != null and is_instance_valid(_crit_victim):
		remove_collision_exception_with(_crit_victim)
	_crit_victim = null
	_crit_kind = CritRules.Kind.NONE


## F1 line: the critical check against the lock target (or the nearest
## lockable within 4 m), with the thresholds.
## The overlay's critical line, "" while no critical is on or near.
func crit_readout() -> String:
	if crit == null:
		return ""
	var v: Node3D = lock_target
	if v == null:
		var best := 4.0
		for n in get_tree().get_nodes_in_group(&"lockable"):
			if n != self and n.has_method(&"crit_start") and _flat_to(n.global_position).length() < best:
				best = _flat_to(n.global_position).length()
				v = n
	if v == null or not v.has_method(&"crit_start"):
		return ""
	var m := CritRules.measure(global_position, loco.forward(), v.global_position, v.global_basis.z)
	var kind := crit_kind_for(v)
	var verdict := "-" if kind == CritRules.Kind.NONE else String(CRITS[kind]).to_upper()
	if kind != CritRules.Kind.NONE and not _crit_los(v):
		verdict = "blocked (line of sight)"
	if kind == CritRules.Kind.NONE and float(v.get(&"crit_open")) <= 0.0:
		return ""  # nothing on: the overlay drops the line
	return "crit %s: open %3.1f s  dist %5.2f (R ≤%.1f B ≤%.1f)  front %3.0f° (R ≤%.0f)  back %3.0f° (B ≤%.0f)  facing %3.0f° (≤%.0f)  → %s" % [
		v.name, v.get(&"crit_open"), m.dist, crit.riposte_range, crit.backstab_range, m.front,
		crit.riposte_front_angle, 180.0 - m.front, crit.backstab_back_angle, m.facing, crit.facing_angle, verdict]


## `button` was pressed since the last tick (scripted input has no taps).
static func _pressed_since(inp: Dictionary, button: StringName) -> bool:
	return inp.get("taps", {}).get(button, false)


## Buffers `action` for history entry `e` (a press still in the buffer is
## replaced: the buffer holds one).
func _push(action: StringName, dir: Vector2, e: Dictionary) -> void:
	if buffer.has():
		_resolve_press(InputHistory.Outcome.REPLACED, "→ " + String(e.glyph))
	buffer.push(action, dir)
	_buf_entry = e


## Resolves the buffered press's history entry; a fire that waited in the
## buffer notes how long (game time).
func _resolve_press(outcome: InputHistory.Outcome, detail: String) -> void:
	if outcome == InputHistory.Outcome.FIRED and buffer.age > 0.02:
		detail += " +%dms" % roundi(buffer.age * 1000.0)
	presses.resolve(_buf_entry, outcome, detail)
	if not _buf_entry.is_empty():
		press_log = "%s %s %s %s" % [_buf_entry.glyph, _buf_entry.button,
			InputHistory.Outcome.keys()[outcome], detail]
		press_log_ms = Time.get_ticks_msec()
	_buf_entry = {}


## Why a press can't act now, for the input history.
func _busy_reason() -> String:
	if not stamina.can_act():
		return "no stamina"
	if state == State.ACTION:
		return "in " + String(runner.action.id)
	if swapping():
		return "swapping"
	if state == State.DEAD:
		return "dead"
	if state == State.AIR:
		return "in the air"
	return "not allowed"


func _start_action(action: ActionData, dir: Vector2) -> void:
	_cancel_swap()
	_crit_release()
	_escape = false
	_effect_done = false
	_gc_until = -1.0
	charging = false
	_charge_ok = action.charge_to != &"" and _heavy_was
	if action.stamina_cost > 0.0:
		stamina.spend(action.stamina_cost * (move_cost_scale() if action.weight_cost else 1.0) \
				* WeaponData.stamina_of(model.right_weapon, action))
	_chain_broken = is_attack(action) and stamina.value <= 0.0
	# Locked on, attacks go at the target whatever the stick says.
	if lock_target != null and is_attack(action) and _to_target() != Vector2.ZERO:
		dir = _to_target()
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
	if action.air and not airborne:
		_launch()
	elif action.air and is_attack(action):
		_air_attacked = true
	jump_rate = 1.0
	action_started.emit(action.id)


## One physics step of the running action; returns the horizontal velocity.
func _step_action(move_dir: Vector2, delta: float) -> Vector3:
	var a := runner.action
	var locked_attack := lock_target != null and is_attack(a)
	if runner.is_open(ActionData.Win.ROTATION_FREE):
		loco.turn_toward(_to_target() if locked_attack else move_dir, delta)
		rotation.y = loco.yaw
	if a.air and locked_attack and runner.t < a.hitbox_end and _to_target() != Vector2.ZERO:
		var to := _to_target()
		loco.yaw = rotate_toward(loco.yaw, atan2(to.x, to.y), deg_to_rad(tuning.jump_attack_turn) * delta)
		rotation.y = loco.yaw
	# Warp: before the hitbox, scale the remaining root travel so the swing
	# arrives at striking distance (only toward the target, never past it).
	warp = 1.0
	var warp_end := a.warp_until if a.warp_until > 0.0 else a.hitbox_start
	if locked_attack and not a.air and runner.t < warp_end:
		var rem := (runner.travel_at(warp_end) - runner.travel_at(runner.t)).length() \
				* runner.motion_scale()
		if rem > 0.02:
			var spacing := a.lock_spacing if a.lock_spacing > 0.0 else tuning.lock_attack_spacing
			spacing += model.extra_reach(a)
			var need := _flat_to(lock_target.global_position).length() - spacing
			warp = clampf(need / rem, 0.0, tuning.lock_warp_max if a.warp_can_stretch else 1.0)
	# Charge: held through the CHARGE window, the action runs slow; reaching
	# the window's end still held commits to the charged attack.
	if _charge_ok and not _heavy_was:
		_charge_ok = false
	charging = _charge_ok and runner.is_open(ActionData.Win.CHARGE)
	var scale := a.charge_speed if charging else 1.0
	if a.hang_at > 0.0:
		jump_rate = JumpMath.hang_rate(runner.t, a.hang_at, a.land_at if a.land_at > 0.0 else a.hitbox_end,
			air_t_land, a.hang_speed, tuning.jump_attack_max_rate, not airborne)
		scale *= jump_rate
	# Heavy armor slows the roll and backstep (ArmorTuning.roll_speed).
	if a.weight_cost:
		scale *= armor_stats.roll_speed
	if a.charge_to != &"" or a.hang_at > 0.0 or not is_equal_approx(scale, 1.0):
		slots.set_action_speed(a.speed * scale)
	var t0 := runner.t
	var rm := runner.step(delta * scale) * warp
	if _crit_victim != null and t0 < crit.sync_time:
		_step_crit_sync()
		rm = Vector3.ZERO
	if charging and t0 < a.charge_end and runner.t >= a.charge_end:
		_commit_charge(a)
	if a.effect_at > 0.0 and not _effect_done and runner.t >= a.effect_at:
		_effect_done = true
		_apply_effect(a)
	if runner.rec_started:
		slots.play_action(a.clip_rec, 0.05, a.speed)
	var hv: Vector3
	if a.air and airborne:
		hv = _air_motion(move_dir, delta, locked_attack)
	elif a.air:
		hv = loco.brake(tuning.land_brake, delta)
	elif a.motion == ActionData.Motion.BRAKE:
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


func _commit_charge(a: ActionData) -> void:
	charging = false
	_charge_ok = false
	var c: ActionData = actions.get(a.charge_to)
	if c == null:
		return
	stamina.spend(maxf(c.stamina_cost - a.stamina_cost, 0.0) * WeaponData.stamina_of(model.right_weapon, c))
	runner.swap(c)
	slots.set_action_speed(c.speed)
	combat_log.attack_started(self, c)
	action_started.emit(c.id)


# --- jump and falls (MEL-fmgw) ----------------------------------------------------

## Airborne with nothing holding the body: the air loop, or the jump's takeoff
## (a jump attack can replace it).
func _in_air_free() -> bool:
	if not airborne:
		return false
	return state == State.AIR or (state == State.ACTION and runner.action.air and not is_attack(runner.action))


## A jump attack may start now: one per jump, from jump_attack_from after
## takeoff, while high enough above the ground.
func _air_attack_ok() -> bool:
	return not _air_attacked and air_t >= tuning.jump_attack_from \
			and air_height >= tuning.jump_attack_min_height


## The jump's takeoff (from _start_action of an `air` action on the ground):
## launch speed and gravity from jump_height / jump_air_time.
func _launch() -> void:
	var l := JumpMath.launch(tuning.jump_height, tuning.jump_air_time)
	_go_airborne(l.y)
	velocity.y = l.x
	jumps += 1


func _go_airborne(g: float) -> void:
	airborne = true
	air_g = g
	air_t = 0.0
	_air_top = maxf(global_position.y, _floor_y)
	_air_attacked = false
	_air_hit = null
	_air_vel = Vector2(velocity.x, velocity.z)
	_air_cap = maxf(_air_vel.length(), tuning.run_speed)
	sprinting = false
	_probe_ground()


## Airborne with no action: the air loop.
func _enter_air() -> void:
	state = State.AIR
	slots.play_action(tuning.air_clip, tuning.air_fade)


## Horizontal velocity in the air: the takeoff's, steered a little toward the
## stick (or, `aim`, toward the lock target), never above _air_cap.
func _air_motion(move_dir: Vector2, delta: float, aim: bool) -> Vector3:
	var steer := move_dir
	var acc := tuning.air_control
	if aim and lock_target != null:
		steer = _to_target()
		acc = tuning.jump_attack_steer
	if steer != Vector2.ZERO:
		_air_vel = (_air_vel + steer.normalized() * acc * delta).limit_length(_air_cap)
	var v := Vector3(_air_vel.x, 0.0, _air_vel.y)
	loco.set_velocity(v)
	return v


## Height above the ground below (a ray on the level's layer) and the time to
## land from it at the current vertical speed.
func _probe_ground() -> void:
	var from := global_position + Vector3.UP * 0.1
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 50.0, WORLD_LAYER, [get_rid()])
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	air_height = global_position.y - (r.position as Vector3).y if not r.is_empty() else INF
	air_t_land = JumpMath.time_to_land(air_height, velocity.y, air_g)


## After the move: touchdown, or leaving the floor (past coyote_time: falling).
func _update_air(delta: float) -> void:
	if state == State.DEAD:
		return
	if airborne:
		air_t += delta
		_air_top = maxf(_air_top, global_position.y)
		var real := get_real_velocity()
		_air_vel = Vector2(real.x, real.z)  # a wall stops it
		if air_t > 0.05 and is_on_floor():
			_land()
		return
	_off_floor = 0.0 if is_on_floor() else _off_floor + delta
	if is_on_floor():
		_floor_y = global_position.y
	if _off_floor > tuning.coyote_time and not crit_lock:
		_go_airborne(tuning.gravity)
		if state == State.LOCO:
			_enter_air()


func _land() -> void:
	var fall := _air_top - global_position.y
	airborne = false
	_off_floor = 0.0
	_floor_y = global_position.y
	velocity.y = 0.0
	landings += 1
	var a := current_action()
	last_landing = {"fall": fall, "t": air_t, "action": a.id if a != null else &"",
		"action_t": runner.t if a != null else 0.0}
	landed.emit(fall)
	if _air_hit != null:
		var ev := _air_hit
		_air_hit = null
		_react(actions.get(&"knockdown"), ev)
		return
	if state == State.AIR or (a != null and a.air and not is_attack(a)):
		var land: ActionData = actions.get(&"jump_land_long" if fall > tuning.long_fall_height else &"jump_land")
		if land != null:
			_start_action(land, Vector2.ZERO)
		else:
			_end_action(tuning.loco_fade)


## F1 line while airborne, "" on the ground.
func air_readout() -> String:
	if not airborne:
		return ""
	return "air %4.2f s  h %5.2f m  vy %+5.1f  land in %4.2f s  g %4.1f  attack %s  rate %4.2f%s" % [
		air_t, air_height, velocity.y, air_t_land, air_g,
		"used" if _air_attacked else ("ok" if _air_attack_ok() else "-"), jump_rate,
		"  HIT → knockdown" if _air_hit != null else ""]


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
	_crit_release()
	if crit_lock:  # the riposte never landed (the hold ran out)
		_crit_victim_end()
	_close_sweep()
	_escape = false
	runner.stop()
	state = State.LOCO
	if airborne:
		_enter_air()
	elif slots.is_in_action():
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
	var line := model.hit_line(runner.action)
	combat_log.sample(self, line, runner.t)
	var hits := sweep.sweep(get_world_3d().direct_space_state, line, [hurtbox.get_rid()])
	var swing := runner.action
	for h in hits:
		if state != State.ACTION or runner.action != swing:
			break  # parried: the swing is over
		combat_log.hit(runner.t, (h.hurtbox as Hurtbox).actor, h.position)
		var ev := HitEvent.from_attack(self, swing, model.right_weapon)
		var actor := (h.hurtbox as Hurtbox).actor
		if crit != null and actor != null and actor.has_method(&"is_crit_open") and actor.call(&"is_crit_open"):
			ev.damage *= crit.open_bonus
		ev.position = h.position
		var to: Vector3 = (h.hurtbox as Node3D).global_position - global_position
		to.y = 0.0
		ev.direction = to.normalized() if to.length() > 0.01 else loco.forward()
		var hp0: Variant = actor.get(&"hp") if actor != null else null
		var stance0: Variant = actor.get(&"stance") if actor != null else null
		(h.hurtbox as Hurtbox).receive(ev)
		combat_log.outcome(ev, actor, hp0 if hp0 is float else 0.0, stance0 if stance0 is float else 0.0)
		if ev.stance_break:
			_log_defense("STANCE BREAK")
		hit_landed.emit(ev)


## Ends the current swing (window closed, action ended or replaced) and logs
## its result.
func _close_sweep() -> void:
	combat_log.window_closed(runner.t if runner.is_running() else 0.0)
	sweep.end()


func _on_tuning_changed() -> void:
	stamina.configure(tuning)
	perfect_guard.configure(tuning)
	loco_blend.build(tuning, anim_tree, model.skeleton)
	strafe_blend.build(tuning, anim_tree, model.skeleton)


# --- defense, getting hit, heal, death ------------------------------------------

## Guard: held in locomotion (not sprinting). A press that raises it opens the
## perfect-guard window. The upper-body layer fades with it and plays the
## guard clip toward the hold pose (raise, and back from a block recoil).
func _update_guard(held: bool, pressed: bool, delta: float) -> void:
	var was := guarding
	guarding = held and state == State.LOCO and not sprinting and not swapping()
	if guarding and not was:
		_guard_t = stance.guard_raise_from if guard_weight < 0.05 else _guard_t
		if pressed:
			perfect_guard.press(clock, guard_data().window_scale)
	if not guarding:
		perfect_guard.close()
	var goal := 1.0 if guarding else 0.0
	guard_weight = move_toward(guard_weight, goal, delta / maxf(stance.guard_fade, 0.001))
	_guard_t = move_toward(_guard_t, stance.guard_hold_time, stance.guard_raise_speed * delta)


## Hurtbox entry point. Sets ev.result before HitFeedback plays it.
func take_hit(ev: HitEvent) -> void:
	if state == State.DEAD:
		return
	var hp0 := hp
	var doing := _doing()
	clear_buffer()
	var block_cost := ev.block_stamina * ev.action.guard_pressure if ev.action != null else ev.damage
	var g := guard_data()
	block_cost *= 1.0 - g.stability
	if guarding and _in_guard_arc(ev.direction):
		ev.guard = g
		ev.on_shield = GuardData.is_shield(model)
		if ev.on_shield:
			var face := model.shield_face()
			if face != Vector3.INF:
				ev.position = face
		if ev.action != null and ev.action.strike_shield and g.stops_bash:
			# A shield bash bounces off a shield that stops it (the tower).
			ev.result = HitEvent.Result.DEFLECTED
			ev.reaction = "bash bounced"
			_guard_recoil(ev.direction, 0.5)
			if ev.attacker != null:
				var bounce := &"bounced" if ev.attacker.has_method(&"bounced") else &"deflected"
				if ev.attacker.has_method(bounce):
					ev.attacker.call(bounce, self)
			_log_defense("BASH BOUNCED")
			_gc_until = clock + tuning.guard_counter_window
		elif perfect_guard.is_active(clock):
			ev.result = HitEvent.Result.DEFLECTED
			ev.reaction = "parry" if g.parry else "deflect"
			perfect_guard.close()
			_guard_recoil(ev.direction, 0.5)
			# A shield parries: the attacker is thrown open (longer than a
			# deflect's stagger). Victims without parried() take a deflect.
			var hook := &"parried" if g.parry else &"deflected"
			if ev.attacker != null and not ev.attacker.has_method(hook):
				hook = &"deflected"
			if ev.attacker != null and ev.attacker.has_method(hook):
				ev.attacker.call(hook, self)
			_log_defense("PARRY" if g.parry else "DEFLECT")
			_gc_until = clock + tuning.guard_counter_window
		elif stamina.absorb(block_cost):
			ev.result = HitEvent.Result.BLOCKED
			ev.reaction = "blocked (%.0f stamina, %.0f left)" % [block_cost, stamina.value]
			_damage(ev.damage * (1.0 - g.absorb), ev)
			if state != State.DEAD:
				_guard_recoil(ev.direction, 1.0)
				loco.set_velocity(ev.direction * g.push)
				_log_defense("BLOCK")
				_gc_until = clock + tuning.guard_counter_window
		else:
			ev.result = HitEvent.Result.GUARD_BREAK
			ev.reaction = "guard broken"
			_damage(ev.damage * (1.0 - g.absorb), ev)
			if state != State.DEAD:
				_react(actions.get(&"guard_break"), ev)
				loco.set_velocity(ev.direction * g.push)
				crit_open_until = clock + tuning.crit_open_time
				_log_defense("GUARD BREAK")
	else:
		ev.result = HitEvent.Result.HIT
		crit_open_until = -1.0  # a normal hit uses up the opening
		_damage(ev.damage, ev)
		# A staggering hit (a shield bash) goes through hyperarmor and poise,
		# unless the armor cuts it short (ArmorRules.stagger).
		var stagger := ev.action != null and gear.stagger(ev.action.stagger,
				state == State.ACTION and (runner.is_open(ActionData.Win.HYPERARMOR) or charging)) > 0.0
		if state == State.DEAD:
			ev.reaction = "killed"
		elif not stagger and state == State.ACTION and (runner.is_open(ActionData.Win.HYPERARMOR) or charging):
			ev.reaction = "shrugged off (hyperarmor)"
			jolt.kick(ev.direction, 0.25)
		elif airborne:
			ev.reaction = "in the air (knockdown on landing)"
			_air_hit = ev  # knocked down on landing
			jolt.kick(ev.direction, 0.25)
		elif not stagger and poise.hit(ev.damage):
			ev.reaction = "shrugged off (poise %.0f left)" % poise.value
			jolt.kick(ev.direction, 0.25)  # armor poise: shrugged off
		else:
			var heavy := ev.tier == ActionData.Tier.HEAVY
			ev.reaction = "knockdown" if heavy else ("staggered" if stagger else "flinch")
			_react(actions.get(&"knockdown" if heavy else &"flinch"), ev)
			if not heavy:
				loco.set_velocity(ev.direction * tuning.flinch_push)
	_log_taken(ev, HitEvent.Result.keys()[ev.result], hp0, doing)
	hit_taken.emit(ev)


# --- the player as a critical victim (Phase 16) ----------------------------------

## Our swing was parried by an enemy's shield (the knight): thrown open, a
## riposte can follow for crit_open_time s.
func parried(by: Node3D) -> void:
	if state == State.DEAD or crit_lock:
		return
	parried_count += 1
	clear_buffer()
	guarding = false
	var to := _flat_to(by.global_position) if by != null else loco.forward()
	_start_action(actions.get(&"parried"), Vector2(to.x, to.z).normalized())
	combo_hits = 0
	jolt.kick(-to.normalized(), 0.3)
	crit_open_until = clock + tuning.crit_open_time
	_log_defense("PARRIED")
	combat_log.note("parried by %s" % (by.name if by != null else &"?"))


## Our shield bash bounced off a shield that stops it (the paladin's tower):
## thrown back as by a parry, but not open to a riposte.
func bounced(by: Node3D) -> void:
	if state == State.DEAD or crit_lock:
		return
	bounced_count += 1
	clear_buffer()
	guarding = false
	var to := _flat_to(by.global_position) if by != null else loco.forward()
	_start_action(actions.get(&"parried"), Vector2(to.x, to.z).normalized())
	combo_hits = 0
	jolt.kick(-to.normalized(), 0.3)
	_log_defense("BOUNCED")
	combat_log.note("bash bounced off %s" % (by.name if by != null else &"?"))


## Our swing was deflected (an enemy's sword guard): as a parry.
func deflected(by: Node3D) -> void:
	parried(by)


func is_crit_open() -> bool:
	return clock < crit_open_until and not crit_lock and state != State.DEAD


## Enemies don't backstab (yet).
func can_be_backstabbed() -> bool:
	return false


## An enemy's riposte starts (its sync slide): held in place, untouchable,
## until crit_hit (or the hold runs out).
func crit_start(_kind: CritRules.Kind, by: PhysicsBody3D) -> void:
	clear_buffer()
	crit_open_until = -1.0
	crit_lock = true
	_crit_by = by
	if by != null:
		add_collision_exception_with(by)
	guarding = false
	var to := _flat_to(by.global_position) if by != null else loco.forward()
	_start_action(actions.get(&"riposted"), Vector2(to.x, to.z).normalized())
	_escape = false
	_log_defense("RIPOSTED")


## The riposte's stab lands: its damage, then knocked down (no combo escape).
func crit_hit(ev: HitEvent) -> void:
	crits_taken += 1
	_crit_victim_end()
	ev.result = HitEvent.Result.HIT
	var hp0 := hp
	_damage(ev.damage, ev)
	_log_taken(ev, "CRIT", hp0)
	if state != State.DEAD:
		combo_hits = 0
		_start_action(actions.get(&"knockdown"), Vector2(-ev.direction.x, -ev.direction.z))
		_escape = false
		jolt.kick(ev.direction, 0.3)
	hit_taken.emit(ev)


## One combat-log line per hit taken (CombatLogStats reads it: what each
## enemy swing does to the player).
## After the HP: the reaction (HitEvent.reaction) and what the player was
## doing when it came (`_doing()`, read before the hit).
func _log_taken(ev: HitEvent, result: String, hp0: float, doing := "") -> void:
	if combat_log == null:
		return
	var line := "took %s from %s: %s %.0f damage (hp %.0f)" % [
		ev.action.id if ev.action != null else &"?",
		ev.attacker.name if ev.attacker != null else &"?", result, hp0 - hp, hp]
	if ev.reaction != "":
		line += ", " + ev.reaction
	if doing != "":
		line += ", during " + doing
	if ev.attacker != null:
		var to := _flat_to(ev.attacker.global_position)
		line += " (%.1f m, %+.0f°)" % [to.length(),
			rad_to_deg(loco.forward().signed_angle_to(to, Vector3.UP)) if to.length() > 0.01 else 0.0]
	if state == State.DEAD:
		line += " — DIED"
	combat_log.note(line)


## What the player is doing, for the combat log: the action (and its phase),
## else guarding / sprinting / in the air / moving / standing.
func _doing() -> String:
	if state == State.DEAD:
		return "dead"
	if state == State.ACTION and runner.is_running():
		var a := runner.action
		var phase := "recovery" if runner.t >= a.hitbox_end and a.hitbox_end > a.hitbox_start \
				else ("hitbox" if runner.is_open(ActionData.Win.HITBOX) else "wind-up") \
				if a.hitbox_end > a.hitbox_start else "%.2f s" % runner.t
		return "%s (%s)" % [a.id, phase]
	if airborne:
		return "air"
	if guarding:
		return "guard"
	var v := Vector2(velocity.x, velocity.z).length()
	return "standing" if v < 0.3 else ("moving %.1f m/s" % v)


func _crit_victim_end() -> void:
	crit_lock = false
	if _crit_by != null and is_instance_valid(_crit_by):
		remove_collision_exception_with(_crit_by)
	_crit_by = null


## The guard in use: the held shield's, else the stance's (Phase 15).
func guard_data() -> GuardData:
	return GuardData.held(model, stance)


## The skill button's action: the left hand's item's skill (the shield bash),
## else the right hand's; &"" if neither has one.
func skill_action() -> StringName:
	if model.shield != null and model.left_weapon != null and model.left_weapon.skill != &"":
		return model.left_weapon.skill
	if model.sword != null and model.right_weapon != null:
		return model.right_weapon.skill
	return &""


## Hit from within the guard arc in front: `dir` is attacker → player.
func _in_guard_arc(dir: Vector3) -> bool:
	var f := loco.forward()
	return Vector2(-dir.x, -dir.z).normalized().dot(Vector2(f.x, f.z).normalized()) \
			>= cos(deg_to_rad(stance.guard_arc * 0.5))


func _guard_recoil(dir: Vector3, amount: float) -> void:
	_guard_t = lerpf(stance.guard_hold_time, stance.guard_recoil_time, amount)
	jolt.kick(dir, 0.12 * amount)


## Every hit's damage, after the guard: the armor takes its share.
func _damage(amount: float, ev: HitEvent) -> void:
	hp = maxf(hp - gear.through(amount), 0.0)
	if hp <= 0.0:
		_die(ev.direction)


## Starts a hit reaction; counts the hit toward the combo escape.
func _react(a: ActionData, ev: HitEvent) -> void:
	if a == null:
		return
	var in_reaction := state == State.ACTION and runner.action.id in REACTIONS
	combo_hits = combo_hits + 1 if in_reaction else 1
	var to_attacker := Vector2(-ev.direction.x, -ev.direction.z)
	guarding = false
	_start_action(a, to_attacker)
	_escape = combo_hits >= tuning.combo_escape_hits
	jolt.kick(ev.direction, 0.15)


func _log_defense(text: String) -> void:
	defense_log = text
	defense_log_ms = Time.get_ticks_msec()


func _apply_effect(a: ActionData) -> void:
	if a.id in CRITS.values():
		_crit_land(a)
	elif a.id == &"heal" and flasks > 0:
		flasks -= 1
		hp = minf(hp + tuning.flask_heal, tuning.hp_max)


func _die(dir: Vector3) -> void:
	_cancel_swap()
	_crit_victim_end()
	crit_open_until = -1.0
	if state == State.ACTION:
		_end_action(0.0)
	state = State.DEAD
	_dead_t = 0.0
	# Input isn't read while dead: a roll button held now would complete a
	# tap (a roll) on the first tick after respawn (Playtest 12b).
	roll_button.cancel()
	presses.resolve(_sprint_entry, InputHistory.Outcome.CLEARED, "death")
	_sprint_entry = {}
	_hold_was = false
	guarding = false
	guard_weight = 0.0
	slots.set_layer("guard", 0.0, 0.0)
	sprinting = false
	_set_lock(null)
	velocity = Vector3.ZERO
	loco.set_velocity(Vector3.ZERO)
	airborne = false
	_air_hit = null
	collision_layer = 0
	ragdoll.start(dir * tuning.ragdoll_push)
	_log_defense("YOU DIED")
	died.emit()


## Back at the start, full HP, flasks and stamina.
func respawn() -> void:
	ragdoll.stop()
	global_transform = _spawn
	velocity = Vector3.ZERO
	loco = Locomotion.new(tuning, _spawn.basis.get_euler().y)
	rotation.y = loco.yaw
	collision_layer = _body_layer
	hp = tuning.hp_max
	flasks = tuning.flask_count
	stamina.value = tuning.stamina_max
	poise.reset()
	combo_hits = 0
	if buffer.has():
		_resolve_press(InputHistory.Outcome.CLEARED, "respawn")
	buffer.clear()
	_cancel_swap()
	airborne = false
	_air_hit = null
	_off_floor = 0.0
	state = State.LOCO
	slots.to_locomotion(0.0)
	respawned.emit()


# --- loadout and stance (Phase 14) ---------------------------------------------

## A weapon swap is playing on the upper body.
func swapping() -> bool:
	return upper.is_running()


## Changes everything it carries and wears (F8), standing or moving only;
## false if it can't now.
func set_loadout(lo: Loadout) -> bool:
	if state != State.LOCO or airborne or swapping():
		return false
	gear.set_loadout(lo)
	loadout = gear.loadout
	_update_armor()
	set_stance(loadout.stance())
	return true


## Wears these pieces and nothing else ([] = bare), and their stats
## (ArmorRules): absorb, poise (base + armor), the load tier.
func set_armor(pieces: Array[ArmorData]) -> void:
	gear.set_armor(pieces)
	_update_armor()


## The armor's stats and the poise they give (also after an F4 edit).
func _update_armor() -> void:
	gear.update_stats()
	poise.regen_delay = armor_tuning.poise_regen_delay
	poise.set_max(armor_tuning.player_poise_base + armor_stats.poise)


## Stamina cost of moving (roll, backstep, sprint) ×: the held guard (the
## shield in hand) and the armor's load tier.
func move_cost_scale() -> float:
	return guard_data().move_cost_scale * armor_stats.move_cost_scale


## F1 line: what the armor adds up to.
func armor_readout() -> String:
	if loadout.armor.is_empty():
		return ""
	var s := armor_stats
	return "armor  absorb %2d%%  poise %3d / %3d  load %4.1f / %2d (%3d%%, %s)%s" % [
		roundi(s.absorb * 100.0), ceili(poise.value), roundi(poise.max_value), s.weight,
		roundi(armor_tuning.equip_load_max), roundi(s.load * 100.0), s.tier_name(),
		"" if s.can_roll() else ": no roll"]


## Starts swapping `hand` to its next slot: draw_<side> if the hand takes an
## item, stow_<side> if it ends empty.
func _start_swap(hand: WeaponData.Hand) -> void:
	var side := "left" if hand == WeaponData.Hand.LEFT else "right"
	var id := StringName(("stow_" if loadout.peek(hand) == null else "draw_") + side)
	var a: ActionData = actions.get(id)
	if a == null:
		return
	var anim: Animation = anim_tree.get_animation(a.clip) if anim_tree.has_animation(a.clip) else null
	upper.start(a, anim)
	_swap_hand = hand
	_swap_done = false
	slots.set_layer_clip("swap", a.clip)
	slots.set_layer_filters("swap", upper_body_tracks(model.skeleton,
		&"clavicle_l" if hand == WeaponData.Hand.LEFT else &"clavicle_r"))
	action_started.emit(id)


func _step_swap(delta: float) -> void:
	var a := upper.action
	upper.step(delta)
	if not _swap_done and upper.t >= a.effect_at:
		_swap_done = true
		_switch(_swap_hand)
	if upper.finished():
		upper.stop()


## The swap's switch point: the hand takes its next item, the old one goes on
## the back, and the stance follows.
func _switch(hand: WeaponData.Hand) -> void:
	gear.cycle(hand)
	set_stance(loadout.stance())


## A roll, a hit or death stops the swap; before its switch point the hands
## keep what they held.
func _cancel_swap() -> void:
	if upper.is_running():
		upper.stop()


## Changes the stance: the guard pose and values at once (the guard is down
## during a swap), the idle and the arm layer cross-fading over stance_blend.
func set_stance(s: StanceData, fade := true) -> void:
	if s == null or s == stance:
		return
	stance = s
	var sk := model.skeleton
	slots.set_layer_clip("guard", s.guard_clip)
	slots.set_layer_filters("guard", upper_body_tracks(sk, s.guard_from))
	_guard_t = s.guard_hold_time
	if s.arm_clip != &"":
		slots.set_layer_clip("arm", s.arm_clip)
		slots.set_layer_filters("arm", upper_body_tracks(sk, s.arm_from))
	if s.tuck_clip != &"":
		slots.set_layer_clip("tuck", s.tuck_clip)
		slots.set_layer_filters("tuck", upper_body_tracks(sk, s.arm_from))
	if s.grip_clip != &"":
		slots.set_layer_clip("grip", s.grip_clip)
		slots.set_layer_filters("grip", upper_body_tracks(sk, s.grip_from))
	loco_blend.stance = s
	strafe_blend.stance = s
	_idle_slot = "b" if _idle_slot == "a" else "a"
	for idle in [loco_blend.idle, strafe_blend.idle]:
		IdleMix.set_clip(idle, _idle_slot, s, anim_tree)
	if not fade:
		_idle_mix = 1.0 if _idle_slot == "b" else 0.0


## The right-hand weapon's carry bend (MEL-mcgf): the action's `carry`, or in
## locomotion `carry_run` scaled by the pace up to run speed.
func _update_carry(delta: float) -> void:
	var w: WeaponData = model.right_weapon
	var goal := 0.0
	var bend := w.carry_wrist if w != null else Vector3.ZERO
	if state == State.ACTION and runner.action.carry_wrist != Vector3.ZERO:
		bend = runner.action.carry_wrist
	if w != null and bend != Vector3.ZERO:
		if state == State.ACTION:
			goal = runner.action.carry
		elif state == State.LOCO:
			goal = w.carry_run * clampf(anim_speed / tuning.run_speed, 0.0, 1.0)
	var fade := w.carry_fade if w != null else 0.1
	carry_weight = move_toward(carry_weight, goal, delta / fade)
	# The bend eases to a new rotation while it shows, holds while it fades.
	if carry_weight <= 0.0:
		_carry_wrist = bend
	elif goal > 0.0:
		_carry_wrist = _carry_wrist.move_toward(bend, 180.0 * delta / fade)
	model.hand_grip.wrist = _carry_wrist
	model.hand_grip.wrist_weight = carry_weight


## Arm, tuck and grip layers (the stance's arm, eased by the action's
## arm_hold / arm_tuck; the shield hand's fist), swap
## layer and idle cross-fade, once per tick.
func _update_stance_layers(delta: float) -> void:
	var rate := delta / maxf(tuning.stance_blend, 0.001)
	var goal := 0.0
	if stance.arm_clip != &"" and state != State.DEAD:
		goal = stance.arm_weight * (runner.action.arm_hold if state == State.ACTION else 1.0)
	arm_weight = move_toward(arm_weight, goal, rate)
	slots.set_layer("arm", arm_weight, stance.arm_time)
	var tuck_goal := 0.0
	if stance.tuck_clip != &"" and state == State.ACTION:
		tuck_goal = runner.action.arm_tuck
	tuck_weight = move_toward(tuck_weight, tuck_goal, delta / stance.tuck_fade)
	slots.set_layer("tuck", tuck_weight, stance.tuck_time)
	_update_carry(delta)
	grip_weight = move_toward(grip_weight,
		1.0 if stance.grip_clip != &"" and state != State.DEAD else 0.0, rate)
	slots.set_layer("grip", grip_weight, stance.grip_time)
	if upper.is_running():
		var a := upper.action
		swap_weight = clampf(minf(upper.t / maxf(a.blend_in, 0.001),
			(a.duration - upper.t) / maxf(a.blend_out, 0.001)), 0.0, 1.0)
		_swap_t = upper.clip_time_at(upper.t)
	else:
		swap_weight = move_toward(swap_weight, 0.0, delta / 0.1)
	slots.set_layer("swap", swap_weight, _swap_t)
	_idle_mix = move_toward(_idle_mix, 1.0 if _idle_slot == "b" else 0.0, rate)
	for p in [loco_blend.param, strafe_blend.param]:
		anim_tree.set(p + "/idle/mix/blend_amount", _idle_mix)
