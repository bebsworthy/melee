## How a guard blocks and what holding it costs (Phase 15). A shield carries
## its own (`WeaponData.guard`: each shield its numbers); a stance carries the
## guard of a hand with no shield (`StanceData.guard`: the sword's, the
## defaults here). `held()` picks the one in use. The pose that holds it
## (clips, arc) stays on the stance.
class_name GuardData
extends Resource

@export_group("Block")
## Share of a blocked hit's damage stopped (the rest is chip damage).
@export_range(0.0, 1.0, 0.05) var absorb := 0.7
## Share of a block's stamina cost saved: a block costs the attack's
## `block_stamina` × (1 − stability).
@export_range(0.0, 0.9, 0.05) var stability := 0.0
## Push back on a block (m/s, braked at the flinch rate).
@export_range(0.0, 6.0, 0.1) var push := 1.6
## A shield bash (ActionData.strike_shield) into it from the front bounces
## off: no stance or stamina lost, the basher thrown back (`bounced`).
@export var stops_bash := false

@export_group("Perfect guard")
## The perfect guard is a parry (the attacker's `parried`: thrown open for a
## riposte), not a deflect (`deflected`: a stagger).
@export var parry := false
## Perfect-guard window × this (after the spam floor).
@export_range(0.25, 1.5, 0.05) var window_scale := 1.0

@export_group("Weight")
## What holding it costs, while in the hand only (stowed, it weighs nothing).
## Stamina regen out of guard × this.
@export_range(0.5, 1.5, 0.05) var stamina_regen_scale := 1.0
## Stamina cost of moving (actions with `ActionData.weight_cost`: roll,
## backstep; and the sprint's drain) × this.
@export_range(0.5, 2.0, 0.05) var move_cost_scale := 1.0

@export_group("Sound")
@export var block_sfx := &"block"
@export var perfect_sfx := &"deflect"

static var _default: GuardData


## The guard in use: the shield's in the left hand if it has one, else the
## stance's, else the defaults (a sword's).
static func held(model: CharacterModel, stance: StanceData) -> GuardData:
	if model != null and model.shield != null and model.left_weapon != null and model.left_weapon.guard != null:
		return model.left_weapon.guard
	if stance != null and stance.guard != null:
		return stance.guard
	if _default == null:
		_default = GuardData.new()
	return _default


## The guard comes from a held shield (its sounds, sparks at its face).
static func is_shield(model: CharacterModel) -> bool:
	return model != null and model.shield != null and model.left_weapon != null and model.left_weapon.guard != null
