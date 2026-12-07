## Perfect-guard (deflect) timing, pure and unit-tested. Each guard press opens
## a window of `window` s; a press within `spam_reset` s of the previous one
## shrinks the next window by `spam_step` (down to `floor_window`), so mashing
## guard doesn't deflect everything. Times are in seconds on any clock.
class_name PerfectGuard
extends RefCounted

var base_window := 0.2
var floor_window := 0.067
var spam_step := 0.045
var spam_reset := 0.5
## Window opened by the last press (s).
var window := 0.0
var _pressed_at := -INF
var _spam := 0


func configure(t: PlayerTuning) -> void:
	base_window = t.perfect_guard_window
	floor_window = t.perfect_guard_floor
	spam_step = t.perfect_guard_spam_step
	spam_reset = t.perfect_guard_spam_reset


## A guard press at `now`. `scale`: the stance's window scale (a shield's
## parry: 0.75), applied after the spam floor.
func press(now: float, scale := 1.0) -> void:
	_spam = _spam + 1 if now - _pressed_at < spam_reset else 0
	_pressed_at = now
	window = maxf(base_window - spam_step * _spam, floor_window) * scale


func is_active(now: float) -> bool:
	return now >= _pressed_at and now - _pressed_at < window


## Forgets the window (the guard dropped or the deflect was used).
func close() -> void:
	window = 0.0
