## The knight (Phase 16, docs/design/07-m3-spec.md §4): a sword-and-shield
## hollow that punishes button mashing. Its brain is HollowAI over
## data/enemy/knight_ai.tres (guard held while moving and dropped before each
## swing, strings of 1–3, delayed overheads, roll catches, ripostes). The body
## adds:
## - blocks with its shield's GuardData (absorb, stability), and its stance
##   takes each blocked hit's stance damage: heavies and bashes break it;
## - the parry: the parry_hits-th light of a string landing at most
##   parry_gap s apart (HollowRules.parry), guarding and facing, throws the
##   attacker open (`parried`) and its brain ripostes.
class_name Knight
extends Hollow

var parries_done := 0
## When the current string's lights landed (clock, s), oldest first.
var _lights: Array[float] = []


func _body_color() -> Color:
	return Color(0.3, 0.32, 0.38)


func take_hit(ev: HitEvent) -> void:
	if crit_lock or is_dead():
		super.take_hit(ev)
		return
	var light := ev.tier == ActionData.Tier.LIGHT and ev.action != null and not ev.action.strike_shield \
			and ev.action.hitbox_end > ev.action.hitbox_start
	if not light:
		_lights.clear()
	elif guarding and _in_guard_arc(ev.direction) and ev.attacker != null and ev.attacker.has_method(&"parried") \
			and HollowRules.parry(_lights, clock, ai_data, ai.rng.randf()):
		_parry(ev)
		return
	if light:
		_lights.append(clock)
		if _lights.size() > 8:
			_lights.pop_front()
	super.take_hit(ev)


func _parry(ev: HitEvent) -> void:
	_lights.clear()
	parries_done += 1
	ev.result = HitEvent.Result.DEFLECTED
	ev.guard = GuardData.held(model, weapon_stance)
	ev.on_shield = GuardData.is_shield(model)
	if ev.on_shield:
		var face := model.shield_face()
		if face != Vector3.INF:
			ev.position = face
	jolt.kick(ev.direction, jolt_light * 0.5)
	ai._log("PARRY (%s)" % (ev.action.id if ev.action != null else &"?"))
	ev.attacker.call(&"parried", self)
	ai.on_parry()
	_update_label()
	hit_taken.emit(ev)


## A blocked hit also costs stance: when that breaks it, the hit goes
## through (the dummy's stance break: staggered, open to a riposte).
func _block(ev: HitEvent) -> void:
	if ev.stance > 0.0 and stance - ev.stance <= 0.0:
		guarding = false
		super.take_hit(ev)
		return
	_take_stance(ev.stance)
	super._block(ev)


func _guard_cost_scale(g: GuardData) -> float:
	return 1.0 - g.stability


func _guard_absorb(g: GuardData) -> float:
	return g.absorb
