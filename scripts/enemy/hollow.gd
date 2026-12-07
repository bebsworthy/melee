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
##   after dying it is back at home with full HP.
class_name Hollow
extends TrainingDummy

@export var body_tuning: PlayerTuning
@export var ai_data: HollowAIData
## Turn rate (deg/s) toward the player while a swing's rotation is free.
@export_range(30.0, 1440.0, 10.0) var fast_turn := 450.0
## Swings stop their approach this far from the player (m, centre to centre).
@export_range(0.3, 3.0, 0.05) var strike_spacing := 1.1
@export_group("Poise")
@export_range(1.0, 200.0, 1.0) var poise_max := 20.0
@export_range(0.0, 10.0, 0.1) var poise_regen_delay := 2.0
@export_range(0.0, 1.0, 0.05) var hyperarmor_poise_scale := 0.3
@export_group("Guard")
@export_range(1.0, 200.0, 1.0) var guard_max := 40.0
@export_range(0.0, 5.0, 0.1) var guard_cost_scale := 1.5
## Share of a blocked hit's damage the guard absorbs.
@export_range(0.0, 1.0, 0.05) var guard_absorb := 0.8
@export_range(0.0, 100.0, 1.0) var guard_regen := 15.0
@export_range(60.0, 360.0, 5.0) var guard_arc := 120.0
@export_range(0.2, 3.0, 0.05) var guard_break_time := 1.0
@export_range(0.01, 0.5, 0.01) var guard_fade := 0.12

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
var poise := 20.0
var _poise_idle := 0.0
var guarding := false
var guard_weight := 0.0
var guard_stamina := 40.0
var blocks := 0
var guard_breaks := 0
var deaths := 0
var nav: NavigationAgent3D
var _gizmo: MeshInstance3D


func _ready() -> void:
	super._ready()
	model.sword.visible = true
	home = global_transform
	loco = Locomotion.new(body_tuning, rotation.y)
	poise = poise_max
	guard_stamina = guard_max
	turn_speed = deg_to_rad(fast_turn)
	nav = get_node_or_null(^"Nav") as NavigationAgent3D
	ai = HollowAI.new(self, ai_data)
	_build_gizmo()


func set_target(p: Node3D) -> void:
	target = p
	ai.watch_player(p)


func _body_color() -> Color:
	return Color(0.2, 0.19, 0.18)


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
	weapon_stance = StanceData.pick(_type(model.right_weapon), _type(model.left_weapon))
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
	_poise_idle += delta
	if _poise_idle >= poise_regen_delay:
		poise = poise_max
	if not guarding:
		guard_stamina = minf(guard_stamina + guard_regen * delta, guard_max)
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
	_draw_gizmo()


# --- swings --------------------------------------------------------------------------

## Starts a swing (or the backstep) by id, replacing any running one.
func start_attack(id: StringName) -> bool:
	var a: ActionData = actions.get(id)
	if a == null or is_dead() or reaction != &"" or crit_lock:
		return false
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
	var scale := a.charge_speed if runner.is_open(ActionData.Win.CHARGE) else 1.0
	if a.charge_end > a.charge_start:
		slots.set_action_speed(a.speed * scale)
	var rm := runner.step(delta * scale) * _warp(a)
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


## Fast while rotation is free, then track_speed until track_until, then none.
func _track(delta: float) -> void:
	if not _target_ok():
		return
	var a := runner.action
	if runner.is_open(ActionData.Win.ROTATION_FREE):
		_turn_at(fast_turn, delta)
	elif runner.t < a.track_until and a.track_speed > 0.0:
		_turn_at(a.track_speed, delta)


func _turn_at(deg_per_s: float, delta: float) -> void:
	var dd := _flat_to_target()
	if dd.length() < 0.05:
		return
	var step := deg_to_rad(deg_per_s) * delta
	rotation.y += clampf(angle_difference(rotation.y, atan2(dd.x, dd.z)), -step, step)


## Root-motion scale before the hitbox: the approach stops at strike_spacing
## (never stretched).
func _warp(a: ActionData) -> float:
	if not _target_ok() or a.hitbox_end <= a.hitbox_start or runner.t >= a.hitbox_start:
		return 1.0
	var rem := (runner.travel_at(a.hitbox_start) - runner.travel_at(runner.t)).length() * runner.motion_scale()
	if rem < 0.02:
		return 1.0
	return clampf((_flat_to_target().length() - strike_spacing) / rem, 0.0, 1.0)


# --- defense -------------------------------------------------------------------------

func set_guard(on: bool) -> void:
	guarding = on and not is_attacking() and reaction == &"" and not is_dead()


func take_hit(ev: HitEvent) -> void:
	if crit_lock or is_dead():
		super.take_hit(ev)
		return
	if guarding and _in_guard_arc(ev.direction):
		_block(ev)
		return
	var r0 := reaction
	super.take_hit(ev)
	# A reaction (flinch, stagger) clears its plans; any hit starts the fight.
	if active and (reaction != r0 or ai.state != HollowAI.State.BATTLE):
		ai.on_hit()


func _block(ev: HitEvent) -> void:
	# Stance damage counts when it's the bigger number (the shield bash: 15
	# stance on 8 damage, × its guard_pressure 2: one bash breaks the guard).
	var pressure := ev.action.guard_pressure if ev.action != null else 1.0
	guard_stamina -= maxf(ev.damage, ev.stance) * guard_cost_scale * pressure
	ev.guard = GuardData.held(model, weapon_stance)
	ev.on_shield = GuardData.is_shield(model)
	hp = maxf(hp - ev.damage * (1.0 - guard_absorb), 0.0)
	hits += 1
	last_damage = ev.damage * (1.0 - guard_absorb)
	if guard_stamina > 0.0 or hp <= 0.0:
		ev.result = HitEvent.Result.BLOCKED
		blocks += 1
		jolt.kick(ev.direction, jolt_light * 0.5)
	else:
		ev.result = HitEvent.Result.GUARD_BREAK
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


func _in_guard_arc(dir: Vector3) -> bool:
	var f := global_basis.z
	return Vector2(-dir.x, -dir.z).normalized().dot(Vector2(f.x, f.z).normalized()) \
			>= cos(deg_to_rad(guard_arc * 0.5))


## Flinch poise: hits that don't empty it are shrugged off.
func _shrugs_off(ev: HitEvent, broke: bool) -> bool:
	if broke or hp - ev.damage <= 0.0:
		return false
	var hyper := runner.is_open(ActionData.Win.HYPERARMOR)
	poise -= ev.damage * (hyperarmor_poise_scale if hyper else 1.0)
	_poise_idle = 0.0
	if poise > 0.0:
		return true
	poise = poise_max
	return false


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
	poise = poise_max
	guard_stamina = guard_max


## Line of sight (eye to chest) to a node, through level geometry only.
func can_see(n: Node3D) -> bool:
	return can_see_point(n.global_position)


func can_see_point(p: Vector3) -> bool:
	var eye := global_position + Vector3.UP * ai_data.eye_height
	var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 1.2, Player.WORLD_LAYER)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func debug_meters() -> String:
	return "hp %3d  stance %3d  poise %3d  guard %3d%s" % [roundi(hp), ceili(stance), ceili(poise),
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


static func _type(w: WeaponData) -> StringName:
	return w.type if w != null else &""
