## Flinch poise (MEL-wejt, docs/design/08-armor-spec.md §6): hits are shrugged
## off (damage and a jolt only) until their damage empties it; the hit that
## empties it reacts and refills it. Refills after `regen_delay` s unhit.
## Shared by the player (base + armor) and the hollow. Pure logic.
class_name Poise
extends RefCounted

var max_value := 0.0
var regen_delay := 2.0
## Poise damage × this during hyperarmor.
var hyper_scale := 0.3
var value := 0.0
var _idle := 0.0


func _init(p_max := 0.0, p_regen_delay := 2.0, p_hyper_scale := 0.3) -> void:
	max_value = p_max
	regen_delay = p_regen_delay
	hyper_scale = p_hyper_scale
	value = p_max


## A new maximum (armor changed); keeps the same fraction.
func set_max(m: float) -> void:
	value = m if max_value <= 0.0 else value * m / max_value
	max_value = m


## Takes a hit of `damage`: true if it is shrugged off, false if it reacts
## (poise empty, or none at all), which refills it.
func hit(damage: float, hyper := false) -> bool:
	_idle = 0.0
	if max_value <= 0.0:
		return false
	value -= damage * (hyper_scale if hyper else 1.0)
	if value > 0.0:
		return true
	value = max_value
	return false


func tick(delta: float) -> void:
	_idle += delta
	if _idle >= regen_delay:
		value = max_value


func reset() -> void:
	value = max_value
	_idle = 0.0
