## One entry of the hollow's act table: what it can choose to do, how much it
## wants to by distance band, and how long before it may again.
class_name HollowAct
extends Resource

enum Kind { ATTACK, STRAFE, APPROACH }

@export var id := &""
@export var kind := Kind.ATTACK
## ATTACK: the swings in order (ActionData ids), each starting at the
## previous one's chain window.
@export var actions: Array[StringName] = []
## Chance to swap the first swing for `alt` (the delayed heavy).
@export var alt := &""
@export_range(0.0, 1.0, 0.05) var alt_chance := 0.0
## Chance to add `extra` at the end (the combo's third hit).
@export var extra := &""
@export_range(0.0, 1.0, 0.05) var extra_chance := 0.0
## String lengths (Phase 16): weights for 1, 2, 3… swings of `actions` (the
## string stops after the picked count). Empty = all of them.
@export var lengths: PackedFloat32Array = []
## Each later swing of the string tracks at this × the previous one's speed.
@export_range(0.0, 1.0, 0.05) var track_falloff := 1.0
## Weights by band: close, mid, far.
@export_range(0.0, 100.0, 1.0) var weight_close := 0.0
@export_range(0.0, 100.0, 1.0) var weight_mid := 0.0
@export_range(0.0, 100.0, 1.0) var weight_far := 0.0
@export_range(0.0, 30.0, 0.5) var cooldown := 0.0
## ATTACK: walks in until this close (m) before the first swing (at most
## `reach_time` s, then swings anyway), plus what its weapon reaches beyond
## the arming sword.
@export_range(0.5, 10.0, 0.1) var reach := 2.0


func weight(band: int) -> float:
	return [weight_close, weight_mid, weight_far, 0.0][clampi(band, 0, 3)]
