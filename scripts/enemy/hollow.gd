## The hollow (Phase 10): a sword enemy that fights back. Its body is the
## training dummy's (reactions, stance, criticals, hitstop, swings run by
## ActionRunner and swept like the player's) plus:
## - locomotion: Locomotion + LocoBlend (walk / run) and StrafeBlend (facing
##   the player) over its own PlayerTuning (`body_tuning`), driven by the
##   movement request HollowAI leaves in `want` each tick;
## - enemy tracking: fast while an attack's rotation is free, `track_speed`
##   until `track_until`, then none (ActionData);
## - a CHARGE window on its own attacks slows them (`charge_speed`): the
##   delayed heavy;
## - a warp that shortens a swing's approach so it stops at `strike_spacing`;
## - flinch poise: hits shrug off (damage and a jolt) until `poise_max` of
##   damage empties it (×`hyperarmor_poise_scale` during hyperarmor), then it
##   flinches and refills; it refills after `poise_regen_delay` s unhit;
## - a guard (the upper-body Sword_Block layer): front hits cost
##   damage × guard_cost_scale guard stamina and deal chip damage; running out
##   breaks it (stagger, crit_open: a riposte);
## - a home: it leashes back there, and dies there too: `respawn_time` s
##   after dying it is back at home with full HP;
## - (Phase 16, the knight) the stance's arm and grip layers (the shield
##   arm), delayed swings (`ActionData.delay_min/max`), roll catches, string
##   tracking falloff (`track_scale`) and its own riposte (`start_riposte`);
## - what it carries and wears (`loadout`, MEL-wzrk): any gear the player can
##   have. A shield blocks with its own numbers and makes blocked hits cost
##   stance; armor absorbs and adds poise. A knight or a paladin is this
##   class with other data: no subclass per enemy.
class_name Hollow
extends TrainingDummy

@export var body_tuning: PlayerTuning
@export var ai_data: HollowAIData
## Turn rate (deg/s) toward the player while a swing's rotation is free.
@export_range(30.0, 1440.0, 10.0) var fast_turn := 450.0
## Swings stop their approach this far from the player (m, centre to centre),
## plus what its weapon reaches beyond the arming sword.
@export_range(0.3, 3.0, 0.05) var strike_spacing := 1.1
@export_group("Poise")
## Its own; the armor's adds to it.
@export_range(0.0, 200.0, 1.0) var poise_max := 20.0
@export_range(0.0, 10.0, 0.1) var poise_regen_delay := 2.0
@export_range(0.0, 1.0, 0.05) var hyperarmor_poise_scale := 0.3
@export_group("Guard")
@export_range(1.0, 200.0, 1.0) var guard_max := 40.0
@export_range(0.0, 5.0, 0.1) var guard_cost_scale := 1.5
## Share of a blocked hit's damage the guard absorbs without a shield.
@export_range(0.0, 1.0, 0.05) var guard_absorb := 0.8
@export_range(0.0, 100.0, 1.0) var guard_regen := 15.0
@export_range(60.0, 360.0, 5.0) var guard_arc := 120.0
@export_range(0.2, 3.0, 0.05) var guard_break_time := 1.0
@export_range(0.01, 0.5, 0.01) var guard_fade := 0.12
## Guard stamina regained per second while guarding (the knight guards most
## of the time; the hollow regains none).
@export_range(0.0, 100.0, 1.0) var guard_regen_guarding := 0.0
## Riposte checks and sync (Phase 16: enemies that riposte the player).
@export var crit: CritTuning

## AI on (the arena turns it off for scripted runs until their hollow section).
var active := true
var ai: HollowAI
var home := Transform3D.IDENTITY
var loco: Locomotion
## Chosen by the weapons held (a sword alone: data/stances/sword.tres).
## (`stance` is the dummy's poise.)
var weapon_stance: StanceData
var loco_blend := LocoBlend.new()
var strafe_blend := StrafeBlend.new()
var strafe_weight := 0.0
var anim_speed := 0.0
## Movement request from the AI for this tick: {dir, walk, face} (world x, z).
var want := {}
var poise := Poise.new()
var guarding := false
var guard_weight := 0.0
var arm_weight := 0.0
var grip_weight := 0.0
var _arm_layers := false
## Game time (s), paused by hitstop.
var clock := 0.0
## This swing's tracking × (later hits of a string track less).
var track_scale := 1.0
## This swing's extra hold in its CHARGE window (s; delayed swings).
var swing_delay := 0.0
var _scale_last := 1.0
## Roll catch: real seconds left of the slowed wind-up, and whether this
## swing caught one.
var _catch_left := 0.0
var caught := false
var roll_catches := 0
## Its riposte (Phase 16): the victim, the sync slide and the landing.
var _rip_victim: Node3D
var _rip_from := Vector3.ZERO
var _rip_to := Vector3.ZERO
var _rip_from_yaw := 0.0
var _rip_to_yaw := 0.0
var _effect_done := false
var ripostes := 0
var guard_stamina := 40.0
var blocks := 0
var guard_breaks := 0
var parries_done := 0
## Shield bashes that bounced off its shield (GuardData.stops_bash).
var bounces := 0
## When the current string's lights landed (clock, s), oldest first.
var _lights: Array[float] = []
## When the last hits were blocked (clock, s), oldest first.
var _blocked: Array[float] = []
var counters := 0
var wake_rolls := 0
## Was on the floor and hasn't acted since (`take_wake`).
var _woke := false
var _roll_due := false
## Get-ups draw from their own generator (seeding `ai.rng` replays fights).
var wake_rng := RandomNumberGenerator.new()
var deaths := 0
var nav: NavigationAgent3D
var _gizmo: MeshInstance3D


func _ready() -> void:
	super._ready()
	_show_sword(true)
	home = global_transform
	loco = Locomotion.new(body_tuning, rotation.y)
	poise = Poise.new(poise_max + gear.stats.poise, poise_regen_delay, hyperarmor_poise_scale)
	guard_stamina = guard_max
	turn_speed = deg_to_rad(fast_turn)
	nav = get_node_or_null(^"Nav") as NavigationAgent3D
	ai = HollowAI.new(self, ai_data)
	_build_gizmo()


func set_target(p: Node3D) -> void:
	target = p
	ai.watch_player(p)


func _make_slots() -> AnimSlots:
	var mix := AnimationNodeBlendTree.new()
	mix.add_node("free", loco_blend.node)
	mix.add_node("strafe", strafe_blend.node)
	mix.add_node("mix", AnimationNodeBlend2.new())
	mix.connect_node("mix", 0, "free")
	mix.connect_node("mix", 1, "strafe")
	mix.connect_node("output", 0, "mix")
	loco_blend.param = "parameters/loco/free"
	strafe_blend.param = "parameters/loco/strafe"
	var s := AnimSlots.new(anim_tree, mix)
	weapon_stance = gear.loadout.stance()
	# The shield arm (Phase 16): the stance's arm pose and the fist on the grip.
	_arm_layers = weapon_stance.arm_clip != &"" and weapon_stance.grip_clip != &""
	if _arm_layers:
		s.add_layer("arm", weapon_stance.arm_clip, Player.upper_body_tracks(model.skeleton, weapon_stance.arm_from))
		s.add_layer("grip", weapon_stance.grip_clip,
			Player.upper_body_tracks(model.skeleton, weapon_stance.grip_from))
	s.add_layer("guard", weapon_stance.guard_clip,
		Player.upper_body_tracks(model.skeleton, weapon_stance.guard_from))
	loco_blend.stance = weapon_stance
	strafe_blend.stance = weapon_stance
	loco_blend.build(body_tuning, anim_tree, model.skeleton)
	strafe_blend.build(body_tuning, anim_tree, model.skeleton)
	return s


## The dummy's timer swings: the AI decides instead.
func _idle_attack(_delta: float) -> void:
	pass


func _target_ok() -> bool:
	return target != null and is_instance_valid(target) \
			and not (target.has_method(&"is_dead") and target.call(&"is_dead"))


# --- tick ----------------------------------------------------------------------------

func _brain(delta: float) -> void:
	clock += delta
	poise.tick(delta)
	guard_stamina = minf(guard_stamina + (guard_regen_guarding if guarding else guard_regen) * delta, guard_max)
	if active:
		ai.tick(delta)
	else:
		want = {}
		set_guard(false)


func _locomote(delta: float) -> Vector3:
	loco.yaw = rotation.y
	if reaction != &"" or not _steps.is_empty() or is_dead() or crit_lock:
		loco.halt()
		return Vector3.ZERO
	var hv := loco.step(want.get("dir", Vector2.ZERO), want.get("walk", true), false, delta,
		want.get("face", Vector2.ZERO))
	rotation.y = loco.yaw
	return hv


func _animate(delta: float) -> void:
	var real := get_real_velocity()
	anim_speed = minf(loco.speed, Vector2(real.x, real.z).length())
	loco_blend.update(anim_tree, 0.0, anim_speed, delta)
	var local := Basis(Vector3.UP, rotation.y).inverse() * Vector3(real.x, 0.0, real.z)
	strafe_blend.update(anim_tree, Vector2(local.x, local.z).limit_length(anim_speed), delta)
	var goal := 1.0 if want.get("face", Vector2.ZERO) != Vector2.ZERO else 0.0
	strafe_weight = lerpf(strafe_weight, goal, 1.0 - exp(-delta / maxf(body_tuning.strafe_fade, 0.001)))
	anim_tree.set("parameters/loco/mix/blend_amount", strafe_weight)
	guard_weight = move_toward(guard_weight, 1.0 if guarding else 0.0, delta / guard_fade)
	slots.set_layer("guard", guard_weight, weapon_stance.guard_hold_time)
	if _arm_layers:
		# The arm pose yields to the swing's arm_hold and to the thrown /
		# stance-broken clip (the shield knocked wide); none dead.
		var arm_goal := 0.0
		if not is_dead() and reaction not in [deflected_clip, stance_break_clip]:
			arm_goal = weapon_stance.arm_weight * (runner.action.arm_hold if runner.is_running() else 1.0)
		arm_weight = move_toward(arm_weight, arm_goal, delta / 0.15)
		slots.set_layer("arm", arm_weight, weapon_stance.arm_time)
		grip_weight = move_toward(grip_weight, 0.0 if is_dead() else 1.0, delta / 0.15)
		slots.set_layer("grip", grip_weight, weapon_stance.grip_time)
	_draw_gizmo()


# --- swings --------------------------------------------------------------------------

## Starts a swing (or the backstep) by id, replacing any running one.
## `p_track_scale`: × its tracking (later hits of a string).
func start_attack(id: StringName, p_track_scale := 1.0) -> bool:
	var a: ActionData = actions.get(id)
	if a == null or is_dead() or reaction != &"" or crit_lock:
		return false
	_rip_release()
	track_scale = p_track_scale
	swing_delay = ai.rng.randf_range(a.delay_min, a.delay_max) if a.delay_max > 0.0 else 0.0
	_scale_last = 1.0
	_catch_left = 0.0
	caught = false
	_effect_done = false
	var anim: Animation = anim_tree.get_animation(a.clip) if anim_tree.has_animation(a.clip) else null
	var rec: Animation = null
	if a.clip_rec != &"" and anim_tree.has_animation(a.clip_rec):
		rec = anim_tree.get_animation(a.clip_rec)
	sweep.end()
	runner.start(a, anim, rec)
	if a.hitbox_end > a.hitbox_start:
		swings += 1
		guarding = false
	slots.play_action(a.clip, a.blend_in, a.speed, a.clip_start)
	return true


func _step_attack(delta: float) -> Vector3:
	var a := runner.action
	_track(delta)
	var dt := _window_dt(a, delta)
	if _catch_left > 0.0:
		if runner.t < a.hitbox_start:
			dt = minf(dt, delta * ai_data.roll_catch_speed)
			_catch_left -= delta
		else:
			_catch_left = 0.0
	var scale := dt / delta
	if absf(scale - _scale_last) > 0.001:
		slots.set_action_speed(a.speed * scale)
		_scale_last = scale
	var t0 := runner.t
	var rm := runner.step(dt) * _warp(a)
	if _rip_victim != null and crit != null and t0 < crit.sync_time:
		_step_rip_sync()
		rm = Vector3.ZERO
	if a.effect_at > 0.0 and not _effect_done and runner.t >= a.effect_at:
		_effect_done = true
		_rip_land(a)
	if runner.rec_started:
		slots.play_action(a.clip_rec, 0.05, a.speed)
	if runner.finished():
		_stop_attack(a.blend_out)
		loco.halt()
		return Vector3.ZERO
	var hv := model.skeleton.global_basis * rm / delta
	hv.y = 0.0
	loco.set_velocity(hv)
	return hv


## Action time for `delta` s: the CHARGE window runs slow (charge_speed, or
## held swing_delay s longer: a delayed swing), split at its edges so a tick
## crossing one doesn't skip part of the hold.
func _window_dt(a: ActionData, delta: float) -> float:
	if a.charge_end <= a.charge_start:
		return delta
	var win := a.charge_end - a.charge_start
	var slow := win / (win + swing_delay) if swing_delay > 0.0 else a.charge_speed
	var t := runner.t
	var real := delta
	var out := 0.0
	if t < a.charge_start:
		if real <= a.charge_start - t:
			return real
		out += a.charge_start - t
		real -= a.charge_start - t
		t = a.charge_start
	if t < a.charge_end:
		var need := (a.charge_end - t) / slow
		if real <= need:
			return out + real * slow
		out += a.charge_end - t
		real -= need
	return out + real


## Fast while rotation is free, then track_speed (× ai_data.track_mult) until
## track_until, aimed where the player will be at the hit (ai_data.lead); then
## none, until ai_data.recover_turn late in the recovery.
func _track(delta: float) -> void:
	if not _target_ok():
		return
	var a := runner.action
	if _rip_victim != null:
		return
	# A roll catch turns fast to the landing until the hit.
	if runner.is_open(ActionData.Win.ROTATION_FREE) or (caught and runner.t < a.hitbox_start):
		_turn_at(fast_turn, delta, aim_to(to_hit(a)))
	elif runner.t < a.track_until and a.track_speed > 0.0:
		_turn_at(a.track_speed * track_scale * ai_data.track_mult, delta, aim_to(to_hit(a)))
	elif ai_data.recover_turn > 0.0 and a.hitbox_end > a.hitbox_start \
			and runner.t >= a.hitbox_end + ai_data.recover_turn_after:
		_turn_at(ai_data.recover_turn, delta)


## Seconds (real time) until `a`'s hitbox opens, with a delayed swing's hold.
func to_hit(a: ActionData) -> float:
	var left := maxf(a.hitbox_start - (runner.t if runner.action == a else 0.0), 0.0)
	if swing_delay > 0.0 and runner.action == a and runner.t < a.charge_end:
		left += swing_delay * (a.charge_end - maxf(runner.t, a.charge_start)) \
				/ maxf(a.charge_end - a.charge_start, 0.001)
	return left


## Flat offset to where the target will be in `ahead` s (ai_data.lead × its
## velocity, at most lead_max s ahead); where it is now with lead 0.
func aim_to(ahead: float) -> Vector3:
	var dd := _flat_to_target()
	if ai_data.lead <= 0.0 or ahead <= 0.0:
		return dd
	var v: Variant = target.get(&"velocity")
	if not v is Vector3:
		return dd
	var p := dd + Vector3(v.x, 0.0, v.z) * minf(ahead, ai_data.lead_max) * ai_data.lead
	return p if p.length() > 0.3 else dd


func _turn_at(deg_per_s: float, delta: float, dd := Vector3.INF) -> void:
	if dd == Vector3.INF:
		dd = _flat_to_target()
	if dd.length() < 0.05:
		return
	var step := deg_to_rad(deg_per_s) * delta
	rotation.y += clampf(angle_difference(rotation.y, atan2(dd.x, dd.z)), -step, step)


## Root-motion scale before the hitbox (or the action's warp_until: the bash's
## dash): the approach stops at strike_spacing, or the action's lock_spacing
## (never stretched).
func _warp(a: ActionData) -> float:
	var until := a.warp_until if a.warp_until > 0.0 else a.hitbox_start
	if not _target_ok() or a.hitbox_end <= a.hitbox_start or runner.t >= until:
		return 1.0
	var rem := (runner.travel_at(until) - runner.travel_at(runner.t)).length() * runner.motion_scale()
	if rem < 0.02:
		return 1.0
	var spacing := a.lock_spacing if a.lock_spacing > 0.0 else strike_spacing
	return clampf((_flat_to_target().length() - spacing - model.extra_reach(a)) / rem, 0.0,
		ai_data.roll_catch_stretch if caught else 1.0)


## The player rolled or backstepped during this swing's wind-up: hold it
## (once per swing) so the release lands after the roll.
func roll_catch() -> bool:
	if caught or not runner.is_running() or ai_data.roll_catch_hold <= 0.0:
		return false
	var a := runner.action
	if a.hitbox_end <= a.hitbox_start or runner.t >= a.hitbox_start:
		return false
	caught = true
	roll_catches += 1
	_catch_left = ai_data.roll_catch_hold / maxf(1.0 - ai_data.roll_catch_speed, 0.05)
	return true


func _stop_attack(fade: float) -> void:
	super._stop_attack(fade)
	_rip_release()


# --- its riposte (Phase 16) -------------------------------------------------------------

## Starts ai_data.riposte on `v` (crit-open, checked by the caller): it
## slides to the riposte spot over crit.sync_time, and the stab lands at the
## action's effect_at.
func start_riposte(v: Node3D) -> bool:
	if crit == null or ai_data.riposte == &"" or not start_attack(ai_data.riposte):
		return false
	var a := runner.action
	_rip_victim = v
	_rip_from = global_position
	_rip_from_yaw = rotation.y
	var lead := (runner.travel_at(a.effect_at) - runner.travel_at(crit.sync_time)).length() * runner.motion_scale()
	var spot := CritRules.sync_spot(CritRules.Kind.RIPOSTE, v.global_position, v.global_basis.z,
		crit.riposte_offset + lead)
	_rip_to = spot[0]
	_rip_to.y = global_position.y
	_rip_to_yaw = spot[1]
	if v is PhysicsBody3D:
		add_collision_exception_with(v)
	v.call(&"crit_start", CritRules.Kind.RIPOSTE, self)
	return true


func _step_rip_sync() -> void:
	var k := clampf(runner.t / maxf(crit.sync_time, 0.001), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var p := _rip_from.lerp(_rip_to, k)
	global_position = Vector3(p.x, global_position.y, p.z)
	rotation.y = lerp_angle(_rip_from_yaw, _rip_to_yaw, k)
	loco.yaw = rotation.y


func _rip_land(a: ActionData) -> void:
	var v := _rip_victim
	if v == null or not is_instance_valid(v):
		return
	var ev := HitEvent.from_attack(self, a, model.right_weapon)
	ev.victim = v
	ev.position = v.call(&"lock_point") if v.has_method(&"lock_point") else v.global_position + Vector3.UP * 1.2
	var to := _flat_to_target() if v == target else Vector3(v.global_position.x - global_position.x, 0.0,
		v.global_position.z - global_position.z)
	ev.direction = to.normalized() if to.length() > 0.01 else global_basis.z
	v.call(&"crit_hit", ev)
	ripostes += 1
	ai._log("riposte landed: %.0f damage" % ev.damage)
	hit_landed.emit(ev)


func _rip_release() -> void:
	if _rip_victim != null and is_instance_valid(_rip_victim) and _rip_victim is PhysicsBody3D:
		remove_collision_exception_with(_rip_victim)
	_rip_victim = null


## Hurtbox: swings pass through while crit-locked or in its riposte's i-frames.
func is_invulnerable() -> bool:
	return crit_lock or runner.is_open(ActionData.Win.IFRAMES)


# --- getting up (MEL-wzrk) ------------------------------------------------------------

func _floor_time(base: float) -> float:
	if not active or ai_data.down_max <= 0.0:
		return base
	return wake_rng.randf_range(ai_data.down_min, maxf(ai_data.down_max, ai_data.down_min))


func _rise(clip: StringName) -> bool:
	_woke = active
	_roll_due = active and clip == knockdown_getup and _target_ok() and wake_rng.randf() < ai_data.wake_roll
	return _wake_roll()


## The roll drawn by _rise, once the player is on the side it faces (floored
## from behind: once it has turned, early in the get-up).
func _wake_roll() -> bool:
	if not _roll_due or not _target_ok() or _flat_to_target().dot(global_basis.z) <= 0.0:
		return false
	_roll_due = false
	_steps.clear()
	reaction = &""
	_step_len = 0.0
	getting_up = false
	if crit_lock:
		_crit_end()
	if not start_attack(ai_data.wake_action):
		return false
	wake_rolls += 1
	ai.on_wake_roll()
	return true


func rising() -> bool:
	return ai_data.wake_guard > 0.0 and active and getting_up and _step_t >= ai_data.wake_guard_from


## Knocked down, the blow first spins it toward the player (fall_turn, for
## fall_turn_time s): it falls away from them and lands facing them. Getting
## up, it turns to face the player (from wake_turn_from s, at wake_turn
## deg/s) once crouched (pelvis wake_turn_height m up), never lying flat:
## floored from behind, it comes up facing you (and its shield too).
func _reacting(delta: float) -> void:
	if not (active and _target_ok()):
		return
	if reaction == knockdown and not crit_lock and ai_data.fall_turn > 0.0 and _step_t < ai_data.fall_turn_time:
		_pivot_turn(ai_data.fall_turn, delta)
		return
	if not (getting_up and ai_data.wake_turn > 0.0 and _step_t >= ai_data.wake_turn_from):
		return
	if _roll_due and (_step_t > ai_data.wake_roll_by or _wake_roll()):
		_roll_due = false
		return
	if _pelvis_height() < ai_data.wake_turn_height:
		return
	_pivot_turn(ai_data.wake_turn, delta)


## Turns toward the player at up to `deg_per_s`, pivoting on the pelvis so the
## body doesn't slide.
func _pivot_turn(deg_per_s: float, delta: float) -> void:
	var dd := _flat_to_target()
	if dd.length() < 0.05:
		return
	var step := deg_to_rad(deg_per_s) * delta
	var turn := clampf(angle_difference(rotation.y, atan2(dd.x, dd.z)), -step, step)
	if absf(turn) < 0.0001:
		return
	var sk := model.skeleton
	var pelvis := sk.find_bone(&"pelvis")
	var pivot := global_position
	if pelvis >= 0:
		pivot = sk.global_transform * sk.get_bone_global_pose(pelvis).origin
		pivot.y = global_position.y
	rotation.y += turn
	loco.yaw = rotation.y
	global_position = pivot + (global_position - pivot).rotated(Vector3.UP, turn)


## The pelvis's height above the feet's ground (the animated pose): about 1 m
## standing, under 0.3 m lying.
func _pelvis_height() -> float:
	var sk := model.skeleton
	var pelvis := sk.find_bone(&"pelvis")
	if pelvis < 0:
		return INF
	return (sk.global_transform * sk.get_bone_global_pose(pelvis).origin).y - global_position.y


## True once after it was on the floor: the brain's first choice on its feet.
func take_wake() -> bool:
	var w := _woke
	_woke = false
	return w


# --- defense -------------------------------------------------------------------------

func set_guard(on: bool) -> void:
	guarding = on and (not is_attacking() or winding_up_guarded()) and (reaction == &"" or rising()) \
			and not is_dead()


## Mid-swing behind the shield (ai_data.guard_windup): until the hitbox opens.
func winding_up_guarded() -> bool:
	var a := runner.action
	return ai_data.guard_windup and runner.is_running() and a != null and not a.strike_shield \
			and a.hitbox_end > a.hitbox_start and to_hit(a) > 0.0


func take_hit(ev: HitEvent) -> void:
	if crit_lock or is_dead():
		super.take_hit(ev)
		return
	if ai_data.parry_hits > 0 and _parries(ev):
		_parry(ev)
		return
	_receive(ev)


## Past the parry: the guard, else the body.
func _receive(ev: HitEvent) -> void:
	if guarding and _in_guard_arc(ev.direction):
		if ev.action != null and ev.action.strike_shield and GuardData.held(model, weapon_stance).stops_bash:
			_bounce(ev)
		else:
			_block(ev)
		return
	var r0 := reaction
	super.take_hit(ev)
	# A reaction (flinch, stagger) clears its plans; any hit starts the fight.
	if active and (reaction != r0 or ai.state != HollowAI.State.BATTLE):
		ai.on_hit()


## The parry_hits-th light of a string landing at most parry_gap s apart
## (HollowRules.parry), while guarding and facing it.
func _parries(ev: HitEvent) -> bool:
	var light := ev.tier == ActionData.Tier.LIGHT and ev.action != null and not ev.action.strike_shield \
			and ev.action.hitbox_end > ev.action.hitbox_start
	if not light:
		_lights.clear()
		return false
	if guarding and not is_attacking() and _in_guard_arc(ev.direction) and ev.attacker != null \
			and ev.attacker.has_method(&"parried") \
			and HollowRules.parry(_lights, clock, ai_data, ai.rng.randf()):
		return true
	_lights.append(clock)
	if _lights.size() > 8:
		_lights.pop_front()
	return false


## Throws the attacker open (`parried`); the brain ripostes.
func _parry(ev: HitEvent) -> void:
	_lights.clear()
	parries_done += 1
	ev.result = HitEvent.Result.DEFLECTED
	ev.reaction = "parried"
	_mark_guard(ev)
	jolt.kick(ev.direction, jolt_light * 0.5)
	ai._log("PARRY (%s)" % (ev.action.id if ev.action != null else &"?"))
	ev.attacker.call(&"parried", self)
	ai.on_parry()
	_update_label()
	hit_taken.emit(ev)


## A shield bash into a shield that stops it (GuardData.stops_bash): it
## bounces off at no cost, the basher is thrown back (`bounced`) and, out of
## a swing, it answers with its guard counter.
func _bounce(ev: HitEvent) -> void:
	bounces += 1
	ev.result = HitEvent.Result.DEFLECTED
	ev.reaction = "bash bounced" + (" mid-swing" if is_attacking() else "")
	_mark_guard(ev)
	jolt.kick(ev.direction, jolt_light * 0.5)
	ai._log("BASH BOUNCED (%s)" % ev.action.id)
	if ev.attacker != null:
		var hook := &"bounced" if ev.attacker.has_method(&"bounced") else &"deflected"
		if ev.attacker.has_method(hook):
			ev.attacker.call(hook, self)
	if active and hp > 0.0 and not is_attacking() and ai_data.counter_action != &"" and ai.on_counter():
		counters += 1
		_blocked.clear()
	_update_label()
	hit_taken.emit(ev)


## The guard that stopped `ev`: its sounds, and sparks at the shield's face.
func _mark_guard(ev: HitEvent) -> void:
	ev.guard = GuardData.held(model, weapon_stance)
	ev.on_shield = GuardData.is_shield(model)
	if ev.on_shield:
		var face := model.shield_face()
		if face != Vector3.INF:
			ev.position = face


## A held shield blocks with its own absorb and stability, and a blocked hit
## also costs stance: when that breaks it, the hit goes through (staggered,
## open to a riposte). A sword blocks with `guard_absorb` and costs none.
func _block(ev: HitEvent) -> void:
	var shield := GuardData.is_shield(model)
	if shield:
		if ev.stance > 0.0 and stance - ev.stance <= 0.0:
			guarding = false
			_receive(ev)
			ev.reaction = "guard broken through: " + ev.reaction
			return
		_take_stance(ev.stance)
	# Stance damage counts when it's the bigger number (the shield bash: 15
	# stance on 8 damage, × its guard_pressure 2: one bash breaks the guard).
	var pressure := ev.action.guard_pressure if ev.action != null else 1.0
	_mark_guard(ev)
	var g := ev.guard
	guard_stamina -= maxf(ev.damage, ev.stance) * guard_cost_scale * pressure \
			* (1.0 - g.stability if shield else 1.0)
	_damage(ev.damage * (1.0 - (g.absorb if shield else guard_absorb)))
	hits += 1
	if is_dead():
		# The chip through the guard kills: it dies behind it.
		ev.result = HitEvent.Result.BLOCKED
		ev.reaction = "killed through the guard"
		guarding = false
		_stop_attack(0.0)
		jolt.kick(ev.direction, jolt_light)
		_play_death()
	elif guard_stamina > 0.0:
		ev.result = HitEvent.Result.BLOCKED
		ev.reaction = "blocked%s (guard %.0f)" % [" mid-swing" if is_attacking() else "", guard_stamina]
		blocks += 1
		jolt.kick(ev.direction, jolt_light * 0.5)
		_counter()
	else:
		ev.result = HitEvent.Result.GUARD_BREAK
		ev.reaction = "guard broken %.1f s" % guard_break_time
		guard_breaks += 1
		guarding = false
		guard_stamina = guard_max
		_stop_attack(0.0)
		jolt.kick(ev.direction, jolt_heavy)
		crit_open = guard_break_time
		_play_steps([{"clip": deflected_clip, "time": guard_break_time}], 0.05)
		ai.on_hit()
	_update_label()
	hit_taken.emit(ev)


## A hit was blocked: answers a quick run of them (HollowRules.guard_counter).
func _counter() -> void:
	if ai_data.counter_hits <= 0 or not active or hp <= 0.0 or is_attacking():
		return
	if HollowRules.guard_counter(_blocked, clock, ai_data, ai.rng.randf()) and ai.on_counter():
		counters += 1
		_blocked.clear()
		return
	_blocked.append(clock)
	if _blocked.size() > 8:
		_blocked.pop_front()


## Its last block is recent enough that another hit could bring the counter.
func blocked_lately() -> bool:
	return ai_data.counter_hits > 0 and not _blocked.is_empty() and clock - _blocked[-1] <= ai_data.counter_gap


func _in_guard_arc(dir: Vector3) -> bool:
	var f := global_basis.z
	return Vector2(-dir.x, -dir.z).normalized().dot(Vector2(f.x, f.z).normalized()) \
			>= cos(deg_to_rad(guard_arc * 0.5))


## Flinch poise: hits that don't empty it are shrugged off.
func _shrugs_off(ev: HitEvent, broke: bool) -> bool:
	if broke or _would_kill(ev.damage):
		return false
	return poise.hit(ev.damage, runner.is_open(ActionData.Win.HYPERARMOR))


## A riposte or backstab: it knows you're there from now on (it gets up
## fighting, turned toward you).
func crit_start(kind: CritRules.Kind, by: PhysicsBody3D) -> void:
	super.crit_start(kind, by)
	if active:
		ai.on_hit()


func deflected(by: Node3D) -> void:
	super.deflected(by)
	ai.on_hit()


func parried(by: Node3D) -> void:
	super.parried(by)
	ai.on_hit()


# --- body IK (Phase 12) -------------------------------------------------------------

## Foot IK weight goal (BodyIK): none while reacting (flinches, falls, getting
## up), dead or in a critical; the swing's foot_ik during one.
func ik_feet_goal() -> float:
	if is_dead() or reaction != &"" or crit_lock or not _steps.is_empty():
		return 0.0
	return runner.action.foot_ik if runner.is_running() else 1.0


## Head look-at target (BodyIK): its target while it fights and isn't swinging.
func ik_look_target() -> Node3D:
	if not active or ai.state != HollowAI.State.BATTLE or is_dead() or reaction != &"" or crit_lock \
			or runner.is_running() or not _target_ok():
		return null
	return target


# --- death and home ------------------------------------------------------------------

func _death_end_step(_face_down: bool) -> Dictionary:
	deaths += 1
	return {"clip": &"", "time": 0.0, "on_start": _respawn_home}


func _respawn_home() -> void:
	_steps.clear()
	reaction = &""
	_step_len = 0.0
	# Killed by a critical: its lock ends here (else it stays unhittable and
	# its brain stays off). The dummy's get-up does this; the hollow skips it.
	hitstop = 0.0
	crit_open = 0.0
	_slide_left = 0.0
	_crit_end()
	_drop_crit_exception()
	_rip_release()
	runner.stop()
	sweep.end()
	global_transform = home
	velocity = Vector3.ZERO
	loco = Locomotion.new(body_tuning, rotation.y)
	reset_physics_interpolation()
	at_home()
	slots.to_locomotion(0.0)
	ai.reset()


## Back home (respawn or leash): full HP, stance, poise and guard.
func at_home() -> void:
	_refill()
	poise.reset()
	guard_stamina = guard_max
	_lights.clear()
	_blocked.clear()
	_woke = false
	_roll_due = false
	getting_up = false


## Line of sight (eye to chest) to a node, through level geometry only.
func can_see(n: Node3D) -> bool:
	return can_see_point(n.global_position)


func can_see_point(p: Vector3) -> bool:
	var eye := global_position + Vector3.UP * ai_data.eye_height
	var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 1.2, Player.WORLD_LAYER)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func debug_meters() -> String:
	return "hp %3d  stance %3d  poise %3d  guard %3d%s" % [roundi(hp), ceili(stance), ceili(poise.value),
		ceili(guard_stamina), "  GUARDING" if guarding else ""]


func debug_state() -> String:
	return "%s, %s" % [super.debug_state(), ai.state_name()]


# --- gizmos (F1) -----------------------------------------------------------------------

## Sight cones (sharp and side), hearing rings (walk, jog) and leash rings
## round home, drawn while F1 is on.
var gizmos := false


func _build_gizmo() -> void:
	_gizmo = MeshInstance3D.new()
	_gizmo.mesh = ImmediateMesh.new()
	_gizmo.top_level = true
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	_gizmo.material_override = m
	add_child(_gizmo)


func _draw_gizmo() -> void:
	_gizmo.visible = gizmos
	if not gizmos:
		return
	var im := _gizmo.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var o := global_position + Vector3.UP * 0.1
	if ai.state == HollowAI.State.BATTLE:
		_cone(im, o, ai_data.battle_sight_range, ai_data.battle_sight_angle, Color(1.0, 0.3, 0.2))
	else:
		_cone(im, o, ai_data.sight_range, ai_data.sight_angle, Color(1.0, 0.85, 0.2))
		_cone(im, o, ai_data.peripheral_range, ai_data.peripheral_angle, Color(0.8, 0.65, 0.2))
		_ring(im, o, ai_data.hear_walk, Color(0.4, 0.7, 1.0))
		_ring(im, o, ai_data.hear_jog, Color(0.3, 0.5, 0.9))
	var h := home.origin + Vector3.UP * 0.1
	_ring(im, h, ai_data.leash_fight, Color(0.9, 0.5, 0.9))
	_ring(im, h, ai_data.leash_always, Color(0.6, 0.3, 0.6))
	im.surface_end()


func _cone(im: ImmediateMesh, o: Vector3, r: float, angle: float, col: Color) -> void:
	var half := deg_to_rad(angle * 0.5)
	var n := 24
	for i in n + 1:
		var a0 := rotation.y - half + 2.0 * half * i / n
		var p0 := o + Vector3(sin(a0), 0.0, cos(a0)) * r
		if i == 0 or i == n:
			_line(im, o, p0, col)
		if i < n:
			var a1 := rotation.y - half + 2.0 * half * (i + 1) / n
			_line(im, p0, o + Vector3(sin(a1), 0.0, cos(a1)) * r, col)


func _ring(im: ImmediateMesh, c: Vector3, r: float, col: Color) -> void:
	var n := 64
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		_line(im, c + Vector3(sin(a0), 0.0, cos(a0)) * r, c + Vector3(sin(a1), 0.0, cos(a1)) * r, col)


func _line(im: ImmediateMesh, a: Vector3, b: Vector3, col: Color) -> void:
	im.surface_set_color(col)
	im.surface_add_vertex(a)
	im.surface_set_color(col)
	im.surface_add_vertex(b)

