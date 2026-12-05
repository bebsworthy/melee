## Souls-style stamina: any action may start while stamina > 0 and can push it
## into debt (down to `floor_ratio * max_value`); regen waits `regen_delay`
## after the last spend. Pure logic; values come from PlayerTuning.
class_name Stamina
extends RefCounted

var max_value := 100.0
var regen_rate := 45.0
var regen_delay := 0.4
var floor_ratio := -0.6
var value := 100.0
var _delay := 0.0


func configure(t: PlayerTuning) -> void:
	max_value = t.stamina_max
	regen_rate = t.stamina_regen
	regen_delay = t.stamina_regen_delay
	floor_ratio = t.stamina_floor
	value = minf(value, max_value)


func can_act() -> bool:
	return value > 0.0


## One-off cost (roll, attack). Refused only when stamina is already ≤ 0.
func spend(cost: float) -> bool:
	if not can_act():
		return false
	value = maxf(value - cost, max_value * floor_ratio)
	_delay = regen_delay
	return true


## Continuous drain (sprint); never goes below 0. Returns false once empty.
func drain(rate: float, delta: float) -> bool:
	if value <= 0.0:
		return false
	value = maxf(value - rate * delta, 0.0)
	_delay = regen_delay
	return value > 0.0


## Guard damage: subtracts `cost` (never below 0, debt stays as it is) and
## restarts the regen delay. False when the guard couldn't hold (guard break):
## stamina would reach 0 or was already at or below it.
func absorb(cost: float) -> bool:
	var held := value - cost > 0.0
	value = maxf(value - cost, minf(value, 0.0))
	_delay = regen_delay
	return held


## Advances regen. `scale` < 1 slows it (e.g. 0.2 while guarding).
func tick(delta: float, scale := 1.0) -> void:
	if _delay > 0.0:
		_delay -= delta
		if _delay > 0.0:
			return
		delta = -_delay
		_delay = 0.0
	value = minf(value + regen_rate * scale * delta, max_value)


func ratio() -> float:
	return value / max_value
