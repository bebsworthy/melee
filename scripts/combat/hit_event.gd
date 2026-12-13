## One landed hit: who hit whom with what, and where. Fanned out to the victim
## (damage, flinch) and to HitFeedback (hitstop, shake, rumble, spark, sound).
class_name HitEvent
extends RefCounted

## What the victim made of it (set in take_hit, read by HitFeedback).
enum Result { HIT, BLOCKED, GUARD_BREAK, DEFLECTED }

var attacker: Node3D
var victim: Node3D
var action: ActionData
var damage := 0.0
var tier := ActionData.Tier.LIGHT
## Contact point (world).
var position := Vector3.ZERO
## Attacker → victim on the ground plane (world, normalized).
var direction := Vector3.FORWARD
var result := Result.HIT
## Stance damage carried (the attack's stance_damage × the weapon's impact).
var stance := 0.0
## Stamina it costs to block (before the guard's stability and the attack's
## guard_pressure).
var block_stamina := 0.0
## The victim's stance broke on this hit (set in take_hit).
var stance_break := false
## The guard that met it (set in take_hit when blocked, deflected or broken;
## null on a hit): its sounds (`block_sfx`, `perfect_sfx`) and whether the
## perfect guard was a parry.
var guard: GuardData
## That guard was a held shield: the sparks come from its face.
var on_shield := false
## What the victim did, for the combat log (set in take_hit): "flinch",
## "stagger 0.40 s", "shrugged off (poise)", "blocked (guard 38)", ...
var reaction := ""


## What attack `a` by `by` carries, made with weapon `w` (`WeaponData`'s
## scales; null = none): every hit and critical starts here, so receivers
## read the event, not the action's numbers.
static func from_attack(by: Node3D, a: ActionData, w: WeaponData) -> HitEvent:
	var ev := HitEvent.new()
	ev.attacker = by
	ev.action = a
	ev.tier = a.tier
	ev.damage = a.damage * WeaponData.of(w, a, &"damage_scale")
	ev.stance = a.stance_damage * WeaponData.of(w, a, &"impact_scale")
	ev.block_stamina = a.block_stamina * WeaponData.of(w, a, &"impact_scale")
	return ev
