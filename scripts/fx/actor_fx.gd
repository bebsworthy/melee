## A character's own sounds and effects (Phase 11), as a child of the player,
## a dummy or the hollow (anything with `model`, `runner`, `hitstop` and a
## `hit_landed` signal):
## - the weapon trail during an attack's swing (hitbox window, from
##   `trail_lead` s before it), frozen in hitstop;
## - the whoosh, timed to peak at the blade's fastest frame (taken as 35% into
##   the hitbox window), cut if the swing lands a hit within whoosh_skip s
##   of that peak;
## - footsteps from foot contact (a foot bone coming down near its lowest
##   height), with dust; roll and heal sounds and effects; body falls (the
##   pelvis dropping near the floor);
## - its voice (MEL-kpbc, `actor.voice`): a grunt on actions with a `vocal`,
##   a cry on hits that get through the guard, a longer one on the killing
##   hit. One at a time: a new one cuts the last.
class_name ActorFx
extends Node

## Foot contact: a foot that rose above low + STEP_UP m steps where its
## descent stops within STEP_NEAR m of `low` (its lowest height, followed
## slowly up). Running feet plant higher than standing ones (heel up).
const STEP_UP := 0.05
const STEP_NEAR := 0.09
## Descending faster than this (m per tick).
const STEP_FALL := 0.002
## Body fall: the pelvis dropping below this height (m over the feet).
const FALL_HEIGHT := 0.42
const FALL_COOLDOWN := 1.0
## Peak of the blade's speed, as a share of the hitbox window.
const PEAK_AT := 0.35

var actor: Node3D
var model: CharacterModel
var trail: WeaponTrail
## The player's own sounds pan less.
var own := false
## Counters (smoke): footsteps, body falls, whooshes played and cut.
var steps := 0
var falls := 0
## Jump and fall landings played (MEL-fmgw, smoke).
var landings_heard := 0
var whooshes := 0
var whooshes_cut := 0
## Vocals played, by kind (smoke).
var vocals := {}

var _action: ActionData
var _t_prev := 0.0
var _whoosh_voice := -1
var _whoosh_peak := -1.0
var _whoosh_done := false
var _vocal_done := true
var _vocal_voice := -1
var _vocal_id := &""
var _head := -1
var _feet: Array[Dictionary] = []
var _pelvis := -1
var _pelvis_prev := 1.0
var _fall_cd := 0.0
var _clock := 0.0


static func attach(a: Node3D) -> ActorFx:
	var fx := ActorFx.new()
	fx.name = "Fx"
	fx.actor = a
	fx.own = a is Player
	a.add_child(fx)
	return fx


func _ready() -> void:
	model = actor.get(&"model")
	trail = WeaponTrail.new()
	trail.name = "Trail"
	add_child(trail)
	var sk := model.skeleton
	for bone in [&"foot_l", &"foot_r"]:
		var i := sk.find_bone(bone)
		if i >= 0:
			_feet.append({"bone": i, "low": INF, "up": false, "prev": 0.0, "falling": false})
	_pelvis = sk.find_bone(&"pelvis")
	_head = sk.find_bone(&"head")
	if actor.has_signal(&"hit_landed"):
		actor.connect(&"hit_landed", _on_hit_landed)
	if actor.has_signal(&"landed"):
		actor.connect(&"landed", _on_landed)
	if actor.has_signal(&"hit_taken"):
		actor.connect(&"hit_taken", _on_hit_taken)


func _physics_process(delta: float) -> void:
	_clock += delta
	var frozen: bool = actor.get(&"hitstop") > 0.0
	var runner: ActionRunner = actor.get(&"runner")
	var a: ActionData = runner.action if runner.is_running() else null
	if a != null and (a != _action or runner.t < _t_prev - 1e-4):
		_on_action(a)
	_action = a
	_t_prev = runner.t if a != null else 0.0
	_swing(a, runner, frozen, delta)
	_grunt(a, runner)
	if not frozen:
		_footsteps(a, delta)
		_body_fall(delta)


# --- swings -------------------------------------------------------------------------

func _swing(a: ActionData, runner: ActionRunner, frozen: bool, delta: float) -> void:
	var t := Vfx.main.tuning if Vfx.main != null else null
	var attack := a != null and a.hitbox_end > a.hitbox_start
	if trail != null and t != null:
		var heavy := attack and a.tier == ActionData.Tier.HEAVY
		var on := attack and not a.strike_shield and runner.t >= a.hitbox_start - t.trail_lead and runner.t <= a.hitbox_end
		var seg := model.blade_segment()
		trail.color = t.trail_color
		trail.subdiv = t.trail_subdiv
		trail.base_alpha = t.trail_base_alpha
		trail.tick(0.0 if frozen else delta, on, seg[0], seg[1], t.trail_heavy if heavy else t.trail_light,
			t.trail_alpha)
	if not attack or _whoosh_done or Sfx.main == null:
		return
	var id := &"swing_heavy" if a.tier == ActionData.Tier.HEAVY else &"swing"
	var e := Sfx.main.event(id)
	if e == null:
		return
	var peak := a.hitbox_start + PEAK_AT * (a.hitbox_end - a.hitbox_start)
	if runner.t >= peak - e.peak:
		_whoosh_done = true
		_whoosh_voice = Sfx.main.play(id, _blade_mid(), own)
		_whoosh_peak = _clock + (peak - runner.t)
		if _whoosh_voice >= 0:
			whooshes += 1


## A hit near the whoosh's peak: the hit's sound replaces it.
func _on_hit_landed(_ev: HitEvent) -> void:
	if _whoosh_voice >= 0 and Sfx.main != null and absf(_clock - _whoosh_peak) <= Sfx.main.library.whoosh_skip:
		if Sfx.main.stop_voice(_whoosh_voice, [&"swing", &"swing_heavy"]):
			whooshes_cut += 1
	_whoosh_voice = -1


func _on_action(a: ActionData) -> void:
	_whoosh_done = false
	_whoosh_voice = -1
	_vocal_done = a.vocal == &""
	var feet := actor.global_position
	match a.id:
		&"roll":
			Sfx.emit(&"roll", feet, own)
			if Vfx.main != null:
				Vfx.main.dust(feet, &"roll")
		&"heal":
			Sfx.emit(&"heal", feet + Vector3.UP, own)
			if Vfx.main != null:
				Vfx.main.heal(feet)
		&"jump":  # the push-off (MEL-fmgw)
			Sfx.emit(&"footstep", feet, own)
			if Vfx.main != null:
				Vfx.main.dust(feet, &"step")


## Touchdown after a jump or a fall (MEL-fmgw): both feet, dust; a jump
## heavy (or a long fall) lands with a body-fall thud and ring.
func _on_landed(fall: float) -> void:
	var feet := actor.global_position
	landings_heard += 1
	Sfx.emit(&"footstep", feet, own)
	var runner: ActionRunner = actor.get(&"runner")
	var heavy := (runner.is_running() and runner.action.id == &"jump_heavy") or fall > 1.5
	if heavy:
		Sfx.emit(&"body_fall", feet, own)
	if Vfx.main != null:
		if heavy:
			Vfx.main.body_fall(feet)
		else:
			Vfx.main.dust(feet, &"roll")


# --- voice ---------------------------------------------------------------------------

## The action's grunt: its loudest moment at the blow, else at the start. A
## charge is held silent (the swing it releases grunts).
func _grunt(a: ActionData, runner: ActionRunner) -> void:
	if _vocal_done or a == null or Sfx.main == null:
		return
	var at := a.hitbox_start if a.hitbox_end > a.hitbox_start else a.effect_at
	if at > 0.0:
		var e := Sfx.main.event(_vocal_event(a.vocal))
		at = maxf(at - (e.peak if e != null else 0.0), a.charge_end)
	if runner.t >= at:
		_vocal_done = true
		vocal(a.vocal)


## Hurt (a hit that got past the guard, a broken guard, a critical) or dead.
func _on_hit_taken(ev: HitEvent) -> void:
	if actor.call(&"is_dead"):
		vocal(&"death")
	elif ev.result in [HitEvent.Result.HIT, HitEvent.Result.GUARD_BREAK]:
		vocal(&"hurt")


func _vocal_event(kind: StringName) -> StringName:
	return StringName("vox_%s_%s" % [actor.get(&"voice"), kind])


func vocal(kind: StringName) -> void:
	if Sfx.main == null or actor.get(&"voice") == &"":
		return
	Sfx.main.stop_voice(_vocal_voice, [_vocal_id])
	_vocal_id = _vocal_event(kind)
	var at := model.skeleton.global_transform * model.skeleton.get_bone_global_pose(_head).origin \
			if _head >= 0 else actor.global_position + Vector3.UP * 1.6
	_vocal_voice = Sfx.main.play(_vocal_id, at, own)
	if _vocal_voice >= 0:
		vocals[kind] = vocals.get(kind, 0) + 1


func _blade_mid() -> Vector3:
	var seg := model.blade_segment()
	return (seg[0] + seg[1]) * 0.5


# --- feet and falls -----------------------------------------------------------------

func _footsteps(a: ActionData, delta: float) -> void:
	var body := actor as CharacterBody3D
	if body == null or _feet.is_empty():
		return
	var v := body.get_real_velocity()
	var moving := Vector2(v.x, v.z).length() > 0.4 and body.is_on_floor()
	var rolling := a != null and a.id == &"roll"
	for f in _feet:
		var p := model.skeleton.global_transform * model.skeleton.get_bone_global_pose(f.bone).origin
		var y := p.y - actor.global_position.y
		var dy: float = y - f.prev
		f.low = minf(f.low, y) + 0.02 * delta
		if f.up and f.falling and dy > -STEP_FALL and y < f.low + STEP_NEAR:
			f.up = false
			if moving and not rolling:
				steps += 1
				Sfx.emit(&"footstep", p, own)
				if Vfx.main != null:
					Vfx.main.dust(Vector3(p.x, actor.global_position.y, p.z), &"step")
		f.falling = dy < -STEP_FALL
		if y > f.low + STEP_UP:
			f.up = true
		f.prev = y


func _body_fall(delta: float) -> void:
	_fall_cd -= delta
	if _pelvis < 0:
		return
	var p := model.skeleton.global_transform * model.skeleton.get_bone_global_pose(_pelvis).origin
	var y := p.y - actor.global_position.y
	if y < FALL_HEIGHT and _pelvis_prev >= FALL_HEIGHT and _fall_cd <= 0.0:
		_fall_cd = FALL_COOLDOWN
		falls += 1
		var at := Vector3(p.x, actor.global_position.y, p.z)
		Sfx.emit(&"body_fall", at, own)
		if Vfx.main != null:
			Vfx.main.body_fall(at)
	_pelvis_prev = y
