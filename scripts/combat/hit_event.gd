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
## Stance damage carried (the attack's stance_damage).
var stance := 0.0
## The victim's stance broke on this hit (set in take_hit).
var stance_break := false
## The guard that met it (set in take_hit when blocked, deflected or broken;
## null on a hit): its sounds (`block_sfx`, `perfect_sfx`) and whether the
## perfect guard was a parry.
var guard: GuardData
## That guard was a held shield: the sparks come from its face.
var on_shield := false
