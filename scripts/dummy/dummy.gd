## Training dummy: the UAL mannequin standing idle, with a hurtbox, an HP
## readout above its head and hit reactions: flinch by side, a stagger on
## heavies, knockdown on knockdown attacks (charged heavy: stays down, then
## kips up), death (stays down, then gets up with
## full HP). Every hit also jolts the upper body (HitJolt, procedural): away
## from the blow when standing, a crunch when lying on its back, where hits
## deal damage without a new clip. Hits during a get-up interrupt it.
## Hitstop freezes it like the player (its AnimationTree is advanced manually,
## the jolt holds).
##
## Attacking (Phase 6, `attacks_enabled`): it draws its sword and, while
## `target` is within `aggro_range`, swings every `attack_interval` s, cycling
## `attack_ids` (ActionData in data/actions/, slow wind-ups to read and time),
## turning toward the target while the action's rotation is free. Its swings
## sweep hurtboxes like the player's and emit hit_landed. A hit interrupts the
## swing (except in hyperarmor); a deflect staggers it (`deflected_clip`).
##
## Stance (Phase 8): every hit takes the attack's stance damage off `stance`
## (not while down or staggered); at 0 the stance breaks: it staggers for
## `stance_break_time` (crit_open: a riposte opening, Phase 9) and refills.
## Stance regenerates at `stance_regen`/s once `stance_regen_delay` s have
## passed since the last stance damage.
##
## Criticals (Phase 9): a deflect (`deflected_time`) or a stance break
## (`stance_break_time`) sets `crit_open`; the next normal hit gets the
## open bonus and closes it. A riposte or backstab (Player) calls
## `crit_start`: the dummy is crit-locked (invulnerable, no collision with the
## attacker) and holds a pose (riposte: doubled over; backstab: unaware, idle)
## until `crit_hit` lands the damage, then goes down and gets up (riposte:
## knocked back, KipUp; backstab: buckles, falls on its face, Crawl_Exit). The
## lock ends when the get-up starts. A get-up step with "align" moves the body
## during its blend so the pelvis stays put (Death02 ends with the pelvis far
## from where Crawl_Exit starts it).
##
## Reactions are a short queue of steps {clip, time}: each clip plays for
## `time` s (a non-looping clip holds its last frame), then the next one; an
## empty clip keeps the current pose. Knockdown and Death01 both end on the
## back, the start pose of KipUp and LayToIdle.
class_name TrainingDummy
extends CharacterBody3D

signal hit_taken(ev: HitEvent)
## One of its swings hit something (fan out to HitFeedback).
signal hit_landed(ev: HitEvent)

@export_range(1.0, 1000.0, 1.0) var max_hp := 200.0
@export var idle_clip := &"ual1/Idle"
## Its voice: plays the vocal events `vox_<voice>_…` (MEL-kpbc, ActorFx);
## empty = silent.
@export var voice := &""
@export_group("Reactions")
## Flinches by the side the hit came from.
@export var flinch_front := &"ual1/Hit_Chest"
@export var flinch_left := &"ual1/Hit_Shoulder_L"
@export var flinch_right := &"ual1/Hit_Shoulder_R"
## Heavy hits stagger it on its feet (`heavy_stagger`, slowed to last
## `heavy_stagger_time`); knockdown attacks (ActionData.knockdown: the charged
## heavy) knock it down instead.
@export var heavy_stagger := &"ual1/Hit_Stomach"
@export_range(0.1, 2.0, 0.05) var heavy_stagger_speed := 0.6
@export_range(0.2, 3.0, 0.05) var heavy_stagger_time := 1.0
## Knocked down, it gets up with `knockdown_getup` after `down_time`.
@export var knockdown := &"ual2/Hit_Knockback"
@export var knockdown_getup := &"ual2/KipUp"
@export_range(0.5, 2.0, 0.05) var knockdown_getup_speed := 1.0
@export_range(0.0, 3.0, 0.05) var down_time := 0.6
@export var death := &"ual1/Death01"
## After `respawn_time` down, HP refills and it gets up with this.
@export var death_getup := &"ual2/LayToIdle"
@export_range(0.5, 10.0, 0.5) var respawn_time := 3.0
## Flinch blend-in (s); ~67 ms per the spec.
@export_range(0.0, 0.3, 0.005) var flinch_blend := 0.067
## Blend into a flinch from a get-up pose (further from standing than idle).
@export_range(0.0, 0.5, 0.01) var getup_interrupt_blend := 0.15
## Upper-body jolt per hit (rad): light / heavy, and the factor while lying.
@export_range(0.0, 1.0, 0.01) var jolt_light := 0.22
@export_range(0.0, 1.0, 0.01) var jolt_heavy := 0.4
@export_range(0.0, 3.0, 0.05) var jolt_lying := 1.2
## Blend between reaction steps and back to idle (s).
@export_range(0.0, 0.5, 0.01) var step_blend := 0.12
@export_range(1.0, 60.0, 0.5) var gravity := 20.0
@export_group("Attack")
@export var attacks_enabled := false:
	set(v):
		attacks_enabled = v
		if is_node_ready():
			_show_sword(v)
			if not v:
				_stop_attack(0.2)
@export var attack_ids: Array[StringName] = [&"dummy_light", &"dummy_heavy"]
@export_range(0.5, 10.0, 0.1) var attack_interval := 2.2
## Swings only while the target is this close (m, centre to centre).
@export_range(1.0, 10.0, 0.1) var aggro_range := 3.2
## Turn rate toward the target (rad/s): idle in range, and in rotation-free windows.
@export_range(0.0, 20.0, 0.5) var turn_speed := 5.0
## Stagger when its swing is deflected (plays for `deflected_time` s).
@export var deflected_clip := &"ual2/Idle_Shield_Break"
@export_range(0.2, 3.0, 0.05) var deflected_time := 1.0
## Thrown open by a shield parry (Phase 15): the same clip, held longer.
@export_range(0.2, 3.0, 0.05) var parried_time := 1.5
@export_group("Stance")
@export_range(1.0, 300.0, 1.0) var stance_max := 35.0
@export_range(0.0, 100.0, 0.5) var stance_regen := 13.0
@export_range(0.0, 10.0, 0.1) var stance_regen_delay := 3.8
@export var stance_break_clip := &"ual2/Idle_Shield_Break"
@export_range(0.5, 5.0, 0.1) var stance_break_time := 2.5
@export_group("Criticals")
## Riposte: held (slowed) until the stab lands, then the knockdown and KipUp.
@export var riposte_hold := &"ual1/Hit_Stomach"
@export_range(0.1, 2.0, 0.05) var riposte_hold_speed := 0.5
## Backstab: buckles and falls forward onto its face, lies there, crawls up.
@export var backstab_fall := &"ual1/Death02"
@export_range(0.1, 2.0, 0.05) var backstab_fall_speed := 0.8
@export_range(0.0, 3.0, 0.05) var backstab_down_time := 0.4
@export var backstab_getup := &"ual1/Crawl_Exit"
@export_range(0.5, 3.0, 0.05) var backstab_getup_speed := 1.3
@export_group("Gear")
## What it carries and wears: any loadout the player could have.
@export var loadout: Loadout
## Paints the mannequin (not the armor over it), so it doesn't read as a
## second player.
@export var body_color := Color(0.55, 0.58, 0.62)
var gear := Equipment.new()
## Who to swing at (the arena sets the player).
var target: Node3D

@onready var model: CharacterModel = $Model
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var label: Label3D = $HP

var hp := 0.0
var hits := 0
var last_damage := 0.0
## Remaining hitstop (s).
var hitstop := 0.0
## Clip of the current reaction step (&"" = idle).
var reaction := &""
var slots: AnimSlots
var _steps: Array[Dictionary] = []
var _step_t := 0.0
var _step_len := 0.0
## The running step is a get-up (`"rise"`: after a knockdown or a critical).
var getting_up := false
var _on_step := Callable()
var jolt: HitJolt
var _chest := -1
var runner := ActionRunner.new()
var sweep := WeaponSweep.new()
var actions := {}
## Swings started and deflects suffered (smoke / HUD).
var swings := 0
var deflects := 0
## Of those, parries (a shield's perfect guard).
var parries := 0
## Staggers forced by an attack's `stagger` (the shield bash).
var staggers := 0
var knockdowns := 0
var _attack_i := 0
var _attack_timer := 0.0
var stance := 35.0
## Seconds since the last stance damage (regen waits for stance_regen_delay).
var _stance_idle := 0.0
## Seconds left of a critical opening (stance break), 0 = closed.
var crit_open := 0.0
var stance_breaks := 0
## In a riposte / backstab (invulnerable until its get-up starts) and by whom.
var crit_lock := false
var crit_kind := CritRules.Kind.NONE
var _crit_by: PhysicsBody3D
var crits_taken := 0
## Body slide that keeps the pelvis in place through a get-up blend (world m, s).
var _slide := Vector3.ZERO
var _slide_left := 0.0
var _slide_time := 0.0


func _ready() -> void:
	model.setup_mixer(anim_tree)
	gear.setup(model, loadout, load("res://data/tuning/armor_tuning.tres"))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color
	mat.roughness = 0.8
	model.body_mesh().material_override = mat
	jolt = HitJolt.new()
	model.skeleton.add_child(jolt)
	actions = ActionData.load_dir()
	_show_sword(attacks_enabled)
	_attack_timer = attack_interval
	slots = _make_slots()
	add_to_group(&"lockable")
	_chest = model.skeleton.find_bone(&"spine_03")
	hp = max_hp
	stance = stance_max
	_update_label()


# --- hooks (Hollow overrides these) ---------------------------------------------

func _make_slots() -> AnimSlots:
	var s := AnimSlots.new(anim_tree)
	s.set_locomotion(idle_clip, 0.0)
	return s


## Decides what to do this tick (before the body moves). None for the dummy.
func _brain(_delta: float) -> void:
	pass


## Horizontal velocity when no swing runs (the dummy stands still).
func _locomote(_delta: float) -> Vector3:
	return Vector3.ZERO


## Animation parameters before the tree advances (locomotion blends).
func _animate(_delta: float) -> void:
	pass


## A hit it takes without reacting (damage and a jolt only): hyperarmor,
## unless the hit kills or breaks the stance.
func _shrugs_off(ev: HitEvent, broke: bool) -> bool:
	return not broke and runner.is_open(ActionData.Win.HYPERARMOR) and not _would_kill(ev.damage)


## Turning toward the target during a swing: while its rotation is free.
func _track(delta: float) -> void:
	if runner.is_open(ActionData.Win.ROTATION_FREE) and _target_ok():
		_turn_to_target(delta)


## The last step after dying: the dummy gets up where it lies with full HP
## (`face_down`: a backstab left it on its face).
func _death_end_step(face_down: bool) -> Dictionary:
	if face_down:
		var up := _crit_getup_step(backstab_getup, backstab_getup_speed)
		up["align"] = backstab_fall
		up["blend"] = 0.35
		up["on_start"] = _crit_end_refilled
		return up
	return _death_getup_step()


func is_dead() -> bool:
	return hp <= 0.0


func _show_sword(on: bool) -> void:
	if model.sword != null:
		model.sword.visible = on


## Every loss of HP, after the guard: the armor takes its share.
func _damage(amount: float) -> void:
	last_damage = gear.through(amount)
	hp = maxf(hp - last_damage, 0.0)


## A hit this strong, past the guard, would kill it.
func _would_kill(amount: float) -> bool:
	return hp - gear.through(amount) <= 0.0


## Lock-on: a dead dummy can't be locked (an existing lock breaks).
func can_lock() -> bool:
	return not is_dead()


## Lock-on aim point: the chest, following the animation (falls with it).
func lock_point() -> Vector3:
	if _chest < 0:
		return global_position + Vector3.UP * 1.3
	var sk := model.skeleton
	return sk.global_transform * sk.get_bone_global_pose(_chest).origin


## Lying down or getting up (knockdown or death): hits still deal damage but
## don't restart the reaction.
func is_down() -> bool:
	return reaction in [knockdown, knockdown_getup, death, death_getup] or is_dead()


## Getting up behind its guard (an enemy's `wake_guard`).
func rising() -> bool:
	return false


func is_crit_open() -> bool:
	return crit_open > 0.0 and not crit_lock


## Backstabbable: standing and not tracking its target in a swing (its back
## isn't honestly exposed while it turns to face you).
func can_be_backstabbed() -> bool:
	return not is_dead() and not is_down() and not crit_lock \
			and not runner.is_open(ActionData.Win.ROTATION_FREE)


## Hurtbox: swings pass through while crit-locked.
func is_invulnerable() -> bool:
	return crit_lock


## A riposte or backstab starts (same tick as the attacker's action).
func crit_start(kind: CritRules.Kind, by: PhysicsBody3D) -> void:
	_stop_attack(0.0)
	crit_lock = true
	crit_kind = kind
	crit_open = 0.0
	_crit_by = by
	if by != null:
		add_collision_exception_with(by)
	if kind == CritRules.Kind.RIPOSTE:
		_play_steps([{"clip": riposte_hold, "time": 3.0, "speed": riposte_hold_speed}], 0.1)
	else:  # unaware: keeps idling until the blade goes in
		_play_steps([{"clip": &"", "time": 3.0}], 0.1)


## The critical's damage lands (the attacker's stab).
func crit_hit(ev: HitEvent) -> void:
	crits_taken += 1
	hits += 1
	_damage(ev.damage)
	_stance_idle = 0.0
	jolt.kick(ev.direction, jolt_heavy)
	var dead := is_dead()
	if crit_kind == CritRules.Kind.RIPOSTE:
		stance = stance_max
		if dead:
			var up := _death_end_step(false)
			var refill: Callable = up.get("on_start", Callable())
			up["on_start"] = func() -> void:
				_crit_end()
				if refill.is_valid():
					refill.call()
			_play_steps([{"clip": knockdown, "time": _len(knockdown) + respawn_time}, up], 0.08)
		else:
			_play_steps([{"clip": knockdown, "time": _len(knockdown) + _floor_time(down_time)},
				_crit_getup_step(knockdown_getup, knockdown_getup_speed)], 0.08)
	else:
		var up := _crit_getup_step(backstab_getup, backstab_getup_speed)
		up["align"] = backstab_fall
		up["blend"] = 0.35
		if dead:
			up = _death_end_step(true)
		_play_steps([{"clip": backstab_fall, "speed": backstab_fall_speed,
			"time": _len(backstab_fall) / backstab_fall_speed + (respawn_time if dead else _floor_time(backstab_down_time))},
			up], 0.08)
	_update_label()
	hit_taken.emit(ev)


func _crit_getup_step(clip: StringName, speed: float) -> Dictionary:
	return {"clip": clip, "time": _len(clip) / speed, "speed": speed, "on_start": _crit_end, "rise": true}


## Seconds on the floor before getting up (an enemy varies them).
func _floor_time(base: float) -> float:
	return base


## Getting up with `clip` starts: true if it does something else instead (the
## hollow's roll).
func _rise(_clip: StringName) -> bool:
	return false


## Each tick of a reaction step (an enemy turns while it gets up).
func _reacting(_delta: float) -> void:
	pass


func _crit_end_refilled() -> void:
	_refill()
	_crit_end()


func _crit_end() -> void:
	crit_lock = false
	crit_kind = CritRules.Kind.NONE
	if _slide_left <= 0.0:  # else once the get-up slide is done (it may pass the attacker)
		_drop_crit_exception()


func _drop_crit_exception() -> void:
	if _crit_by != null and is_instance_valid(_crit_by):
		remove_collision_exception_with(_crit_by)
	_crit_by = null


func take_hit(ev: HitEvent) -> void:
	if crit_lock:
		return
	# A normal hit uses up a crit opening (the attacker added the open bonus).
	crit_open = 0.0
	var broke := _take_stance(ev.stance)
	# A staggering hit (the shield bash) goes through poise and hyperarmor,
	# shortened by armor (none from a heavy set in hyperarmor).
	var stagger := gear.stagger(ev.action.stagger, runner.is_open(ActionData.Win.HYPERARMOR)) \
			if ev.action != null else 0.0
	# Hyperarmor: damage and a jolt, the swing goes on (unless it kills or
	# breaks the stance).
	if stagger <= 0.0 and _shrugs_off(ev, broke):
		ev.reaction = "shrugged off (%s)" % ("hyperarmor" if runner.is_open(ActionData.Win.HYPERARMOR) else "poise")
		jolt.kick(ev.direction, jolt_light)
		hits += 1
		_damage(ev.damage)
		_update_label()
		hit_taken.emit(ev)
		return
	_stop_attack(0.0)
	var on_back := reaction == knockdown or reaction == death or is_dead()
	var angle := jolt_heavy if ev.tier == ActionData.Tier.HEAVY else jolt_light
	if on_back:
		jolt.kick(Vector3.UP, angle * jolt_lying)
	else:
		jolt.kick(ev.direction, angle)
	if is_dead():
		return
	hits += 1
	# On its back (knocked down, not yet getting up): hits keep it there (a
	# killing one too). Standing, flinching or mid get-up: a new reaction.
	var lying := reaction == knockdown
	var mid_getup := reaction == knockdown_getup or reaction == death_getup
	var blend := getup_interrupt_blend if mid_getup else flinch_blend
	_damage(ev.damage)
	if is_dead():
		ev.reaction = "killed"
		_play_death(lying)
	elif lying:
		ev.reaction = "on the floor"
	elif broke:
		ev.reaction = "stance broken %.1f s" % stance_break_time
		ev.stance_break = true
		stance_breaks += 1
		crit_open = stance_break_time
		_play_steps([{"clip": stance_break_clip, "time": stance_break_time}], blend)
	elif stagger > 0.0:
		ev.reaction = "stagger %.2f s" % stagger
		staggers += 1
		_play_steps([{"clip": heavy_stagger, "time": stagger, "speed": heavy_stagger_speed}], blend)
	elif ev.tier == ActionData.Tier.HEAVY and not (ev.action != null and ev.action.knockdown):
		ev.reaction = "stagger %.2f s" % heavy_stagger_time
		_play_steps([{"clip": heavy_stagger, "time": heavy_stagger_time,
			"speed": heavy_stagger_speed}], blend)
	elif ev.tier == ActionData.Tier.HEAVY:
		ev.reaction = "knockdown"
		knockdowns += 1
		_play_steps([{"clip": knockdown, "time": _len(knockdown) + _floor_time(down_time)},
			{"clip": knockdown_getup, "time": _len(knockdown_getup) / knockdown_getup_speed,
				"speed": knockdown_getup_speed, "rise": true}], blend)
	else:
		var clip := _flinch_for(ev.direction)
		ev.reaction = "flinch"
		_play_steps([{"clip": clip, "time": _len(clip) - 0.15}], blend)
	_update_label()
	hit_taken.emit(ev)


## Dies: the death clip (lying: stays down), then the respawn.
func _play_death(lying := false) -> void:
	if lying:
		_play_steps([{"clip": &"", "time": respawn_time}, _death_end_step(false)])
	else:
		_play_steps([{"clip": death, "time": _len(death) + respawn_time}, _death_end_step(false)], 0.1)


## Takes stance damage; true if the stance breaks (it refills at once). None
## while down, staggered or dead.
func _take_stance(amount: float) -> bool:
	if amount <= 0.0 or is_dead() or (is_down() and not rising()) or reaction == stance_break_clip:
		return false
	stance -= amount
	_stance_idle = 0.0
	if stance > 0.0:
		return false
	stance = stance_max
	return true


## One-line state for the combat log.
func debug_state() -> String:
	return "hp %d, stance %d, %s%s" % [roundi(hp), roundi(stance), reaction if reaction != &"" else &"idle",
		", hitstop" if hitstop > 0.0 else ""]


func apply_hitstop(seconds: float) -> void:
	hitstop = maxf(hitstop, seconds)


## Its swing was deflected: the attack stops and it staggers.
func deflected(_by: Node3D) -> void:
	_thrown(deflected_time)


## Its swing was parried by a shield (Phase 15): thrown open longer than by
## a deflect, for a riposte.
func parried(_by: Node3D) -> void:
	parries += 1
	_thrown(parried_time)


## Its shield bash bounced off a shield that stops it (GuardData.stops_bash):
## thrown back as by a deflect, but not open to a riposte.
func bounced(_by: Node3D) -> void:
	_thrown(deflected_time)
	crit_open = 0.0


func _thrown(time: float) -> void:
	deflects += 1
	_stop_attack(0.0)
	jolt.kick(-global_basis.z, jolt_heavy)
	_play_steps([{"clip": deflected_clip, "time": time}], 0.05)
	crit_open = time
	_attack_timer = attack_interval


func is_attacking() -> bool:
	return runner.is_running()


## Restores HP and returns to idle at once.
func reset() -> void:
	_stop_attack(0.0)
	_attack_timer = attack_interval
	_refill()
	_crit_end()
	_steps.clear()
	reaction = &""
	hitstop = 0.0
	slots.to_locomotion(0.3)


func _physics_process(delta: float) -> void:
	var frozen := hitstop > 0.0
	var hv := Vector3.ZERO
	if not frozen:
		_brain(delta)
		hv = _step_attack(delta) if runner.is_running() else _locomote(delta)
	if not frozen and _slide_left > 0.0:
		var dt := minf(delta, _slide_left)
		_slide_left -= dt
		hv += _slide / _slide_time * dt / delta
		if _slide_left <= 0.0 and not crit_lock:
			_drop_crit_exception()
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	jolt.paused = frozen
	if frozen:
		hitstop -= delta
		return
	crit_open = maxf(crit_open - delta, 0.0)
	_stance_idle += delta
	if _stance_idle >= stance_regen_delay and stance < stance_max:
		stance = minf(stance + stance_regen * delta, stance_max)
		_update_label()
	if reaction != &"" or not _steps.is_empty() or _step_len > 0.0:
		_step_t += delta
		_reacting(delta)
		if _step_t >= _step_len and (reaction != &"" or not _steps.is_empty() or _step_len > 0.0):
			_next_step(step_blend)
	elif not runner.is_running():
		_idle_attack(delta)
	_animate(delta)
	anim_tree.advance(delta)
	_update_sweep()


func _target_ok() -> bool:
	return attacks_enabled and target != null and is_instance_valid(target) \
			and not (target.has_method(&"is_dead") and target.call(&"is_dead")) \
			and _flat_to_target().length() <= aggro_range


func _flat_to_target() -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d


## Idle: face the target and swing on the timer.
func _idle_attack(delta: float) -> void:
	if is_dead() or not _target_ok():
		_attack_timer = maxf(_attack_timer, attack_interval * 0.5)
		return
	_turn_to_target(delta)
	_attack_timer -= delta
	if _attack_timer > 0.0 or attack_ids.is_empty():
		return
	_attack_timer = attack_interval
	var a: ActionData = actions.get(attack_ids[_attack_i % attack_ids.size()])
	_attack_i += 1
	if a == null:
		return
	var anim: Animation = anim_tree.get_animation(a.clip) if anim_tree.has_animation(a.clip) else null
	var rec: Animation = null
	if a.clip_rec != &"" and anim_tree.has_animation(a.clip_rec):
		rec = anim_tree.get_animation(a.clip_rec)
	runner.start(a, anim, rec)
	swings += 1
	slots.play_action(a.clip, a.blend_in, a.speed, a.clip_start)


func _turn_to_target(delta: float) -> void:
	var d := _flat_to_target()
	if d.length() < 0.05:
		return
	var want := atan2(d.x, d.z)
	rotation.y += clampf(angle_difference(rotation.y, want), -turn_speed * delta, turn_speed * delta)


## One tick of the running swing; returns the horizontal root-motion velocity.
func _step_attack(delta: float) -> Vector3:
	var a := runner.action
	_track(delta)
	var rm := runner.step(delta)
	if runner.rec_started:
		slots.play_action(a.clip_rec, 0.05, a.speed)
	if runner.finished():
		_stop_attack(a.blend_out)
		return Vector3.ZERO
	var hv := model.skeleton.global_basis * rm / delta
	hv.y = 0.0
	return hv


func _stop_attack(fade: float) -> void:
	if not runner.is_running():
		return
	runner.stop()
	sweep.end()
	if reaction == &"" and _steps.is_empty():
		slots.to_locomotion(fade)


## Casts its weapon line while the swing's HITBOX window is open (as the player).
func _update_sweep() -> void:
	if not runner.is_open(ActionData.Win.HITBOX):
		if sweep.active:
			sweep.end()
		return
	if not sweep.active:
		sweep.begin()
	var own: Array[RID] = [($Hurtbox as Hurtbox).get_rid()]
	for h in sweep.sweep(get_world_3d().direct_space_state, model.hit_line(runner.action), own):
		var ev := HitEvent.from_attack(self, runner.action, model.right_weapon)
		ev.position = h.position
		var to: Vector3 = (h.hurtbox as Node3D).global_position - global_position
		to.y = 0.0
		ev.direction = to.normalized() if to.length() > 0.01 else global_basis.z
		(h.hurtbox as Hurtbox).receive(ev)
		hit_landed.emit(ev)


func _death_getup_step() -> Dictionary:
	return {"clip": death_getup, "time": _len(death_getup), "on_start": _refill}


func _refill() -> void:
	hp = max_hp
	stance = stance_max
	crit_open = 0.0
	hits = 0
	last_damage = 0.0
	_update_label()


func _play_steps(steps: Array[Dictionary], blend := 0.12) -> void:
	_steps = steps
	_next_step(blend)


func _next_step(blend: float) -> void:
	getting_up = false
	if _steps.is_empty():
		reaction = &""
		_step_len = 0.0
		if crit_lock:  # safety: a critical whose stab never landed
			_crit_end()
		slots.to_locomotion(step_blend)
		return
	var step: Dictionary = _steps.pop_front()
	blend = step.get("blend", blend)
	if step.get("rise", false) and _rise(step.clip):
		return
	getting_up = step.get("rise", false)
	if step.has("align"):
		_align_pelvis(step.align, step.clip, blend)
	_step_t = 0.0
	_step_len = step.time
	var clip: StringName = step.clip
	if clip != &"":
		if not anim_tree.has_animation(clip):
			clip = flinch_front
		reaction = clip
		slots.play_action(clip, blend, step.get("speed", 1.0))
	if step.has("on_start"):
		(step.on_start as Callable).call()


## Moves the body over `blend` s so the pelvis stays where `from`'s last frame
## had it while the crossfade brings in `to`'s first frame. The root track is
## extracted (not posed), so the pelvis sits at root_rest * its local track.
func _align_pelvis(from: StringName, to: StringName, blend: float) -> void:
	if not (anim_tree.has_animation(from) and anim_tree.has_animation(to)):
		return
	var a := anim_tree.get_animation(from)
	var b := anim_tree.get_animation(to)
	var path := NodePath("Armature/Skeleton3D:pelvis")
	var ta := a.find_track(path, Animation.TYPE_POSITION_3D)
	var tb := b.find_track(path, Animation.TYPE_POSITION_3D)
	var sk := model.skeleton
	var root := sk.find_bone(&"root")
	if ta < 0 or tb < 0 or root < 0:
		return
	var d := a.position_track_interpolate(ta, a.length) - b.position_track_interpolate(tb, 0.0)
	var w := sk.global_basis * (sk.get_bone_rest(root).basis * d)
	w.y = 0.0
	_slide = w
	_slide_left = maxf(blend, 0.001)
	_slide_time = _slide_left


func _len(clip: StringName) -> float:
	return anim_tree.get_animation(clip).length if anim_tree.has_animation(clip) else 0.5


## Flinch clip by the side the hit came from: `dir` is attacker → dummy (world).
func _flinch_for(dir: Vector3) -> StringName:
	var local := global_basis.inverse() * dir
	# Facing +Z: a hit coming from the front pushes toward -Z; pushed toward +X
	# (its left) means struck on its right side.
	if absf(local.x) > absf(local.z):
		return flinch_right if local.x > 0.0 else flinch_left
	return flinch_front


func _update_label() -> void:
	if label == null:
		return
	var text := "HP %d / %d   Stance %d" % [roundi(hp), roundi(max_hp), ceili(stance)]
	if is_dead():
		text += "\nDOWN"
	elif last_damage > 0.0:
		text += "\n-%d  (%d hits)" % [roundi(last_damage), hits]
	label.text = text
