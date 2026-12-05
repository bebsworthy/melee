## Which action a buffered press starts, given what is running. Pure (unit
## tested); the Player owns the state and the action table.
##
## Presses: &"roll", &"backstep", &"light", &"heavy", &"heal".
## Rolls need the CANCEL_TO_ROLL window; attacks need CHAIN and follow the
## running action's combo links (next_light / next_heavy), else start a chain.
## In locomotion (no action) or once an action has ended, anything goes, and
## an ended action's links still apply (a press in its last frames chains).
## Heal has no cancel: only from locomotion or once the action has ended.
class_name ActionRules
extends RefCounted

const LIGHT_START := &"light_a"
const HEAVY_START := &"heavy_a"


## `current`: the running or just-ended action (null in locomotion), `t` its
## action time, `ended` true once it has finished. Returns the action id to
## start, or &"" if the press has to wait.
static func pick(press: StringName, current: ActionData, t: float, ended := false) -> StringName:
	var free := current == null or ended
	match press:
		&"roll", &"backstep":
			if free or current.is_open(ActionData.Win.CANCEL_TO_ROLL, t):
				return press
		&"light", &"heavy":
			if free or current.is_open(ActionData.Win.CHAIN, t):
				var link := &""
				if current != null:
					link = current.next_light if press == &"light" else current.next_heavy
				if link != &"":
					return link
				return LIGHT_START if press == &"light" else HEAVY_START
		&"heal":
			if free:
				return press
	return &""
