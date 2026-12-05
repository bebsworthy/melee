## One-slot Souls input buffer: the last press wins, it expires after
## `max_age` seconds, it is cleared when hit, and it remembers the move
## direction captured at press time (so a roll goes where the stick was when
## the button was pressed, not where it is when the roll finally fires).
class_name InputBuffer
extends RefCounted

var max_age := 0.25
## Buffered action id (&"" = empty), its world ground direction and age (s).
var action := &""
var direction := Vector2.ZERO
var age := 0.0


func push(p_action: StringName, p_direction := Vector2.ZERO) -> void:
	action = p_action
	direction = p_direction
	age = 0.0


func tick(delta: float) -> void:
	if action == &"":
		return
	age += delta
	if age > max_age:
		clear()


func has(p_action := &"") -> bool:
	return action != &"" and (p_action == &"" or action == p_action)


## Returns {action, direction} and empties the slot.
func consume() -> Dictionary:
	var out := {"action": action, "direction": direction}
	clear()
	return out


func clear() -> void:
	action = &""
	direction = Vector2.ZERO
	age = 0.0
