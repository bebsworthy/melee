## One button, two meanings (Souls B / Space): a short press is a tap (roll),
## holding past `hold_time` is a hold (sprint). The tap fires on release.
class_name HoldTap
extends RefCounted

var hold_time := 0.2
## Seconds the button has been down (0 when up).
var held := 0.0
## True while the button is down and has passed hold_time.
var holding := false
var _down := false


## Feed the button state once per tick. Returns true on the tick a tap completes.
func update(pressed: bool, delta: float) -> bool:
	if pressed:
		if _down:
			held += delta
		else:
			_down = true
			held = 0.0
		holding = held >= hold_time
		return false
	var tapped := _down and not holding
	_down = false
	held = 0.0
	holding = false
	return tapped
