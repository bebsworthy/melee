## Armor stats from the pieces worn (MEL-wejt, docs/design/08-armor-spec.md
## §6). Pure: absorption multiplies (1 − Π(1 − absorbᵢ), diminishing returns),
## poise and weight add up, the load picks a tier from `ArmorTuning`.
class_name ArmorRules
extends RefCounted

enum Tier { LIGHT, MEDIUM, HEAVY, OVERLOADED }


## What a set of pieces adds up to.
class Stats:
	extends RefCounted
	var absorb := 0.0
	var poise := 0.0
	var weight := 0.0
	var load := 0.0
	var tier := Tier.LIGHT
	var regen_scale := 1.0
	var move_cost_scale := 1.0
	var roll_speed := 1.0

	func can_roll() -> bool:
		return tier != Tier.OVERLOADED

	func tier_name() -> String:
		return String(Tier.keys()[tier]).to_lower()


static func absorb(pieces: Array) -> float:
	var through := 1.0
	for a in pieces:
		if a != null:
			through *= 1.0 - clampf((a as ArmorData).absorb, 0.0, 1.0)
	return 1.0 - through


static func poise(pieces: Array) -> float:
	var p := 0.0
	for a in pieces:
		if a != null:
			p += (a as ArmorData).poise
	return p


static func weight(pieces: Array) -> float:
	var w := 0.0
	for a in pieces:
		if a != null:
			w += (a as ArmorData).weight
	return w


static func tier(load: float, t: ArmorTuning) -> Tier:
	if load < t.light_below:
		return Tier.LIGHT
	if load < t.medium_below:
		return Tier.MEDIUM
	if load < t.heavy_below:
		return Tier.HEAVY
	return Tier.OVERLOADED


static func stats(pieces: Array, t: ArmorTuning) -> Stats:
	var s := Stats.new()
	s.absorb = absorb(pieces)
	s.poise = poise(pieces)
	s.weight = weight(pieces)
	s.load = s.weight / maxf(t.equip_load_max, 0.001)
	s.tier = tier(s.load, t)
	s.regen_scale = _at(t.regen_scale, s.tier)
	s.move_cost_scale = _at(t.move_cost_scale, s.tier)
	s.roll_speed = _at(t.roll_speed, s.tier)
	return s


static func _at(a: PackedFloat32Array, i: int) -> float:
	return a[mini(i, a.size() - 1)] if not a.is_empty() else 1.0


## How long a forced stagger (`ActionData.stagger`, the shield bash) holds on
## an actor wearing `poise` of armor: shorter the heavier the armor, shorter
## still in hyperarmor; 0 under `stagger_min` (it is an ordinary hit then).
static func stagger(base: float, poise: float, hyper: bool, t: ArmorTuning) -> float:
	if base <= 0.0:
		return 0.0
	var s := base * clampf(1.0 - poise / maxf(t.stagger_poise, 0.001), 0.0, 1.0)
	if hyper:
		s *= t.stagger_hyper_scale
	return s if s >= t.stagger_min else 0.0
