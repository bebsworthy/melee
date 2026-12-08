## Which action a buffered press starts, given what is running. Pure (unit
## tested); the Player owns the state and the action table.
##
## Presses: &"roll", &"backstep", &"light", &"heavy", &"heal", &"skill".
## Rolls need the CANCEL_TO_ROLL window. Attacks:
## - in locomotion while sprinting: the running attacks (run_light / run_heavy);
## - in an ATTACK_CANCEL window: the action's context attack (roll →
##   roll_light), or the start of a chain if it has none;
## - in CHAIN: the running action's combo links (next_light / next_heavy),
##   else the start of a chain. `chain_broken` (stamina ran out) ignores the
##   links, so the chain starts over.
## In locomotion (no action) or once an action has ended, anything goes, and
## an ended action's links still apply (a press in its last frames chains), as
## do its context attacks if its ATTACK_CANCEL window runs to the end.
## Heal and the skill (the stance's: the shield bash) have no cancel: only
## from locomotion or once the action has ended.
## Weapon swaps (&"swap_left", &"swap_right") likewise wait for the action
## to end; the Player turns them into stow / draw on the upper body.
## `counter` (the guard-counter window after a block or deflect, in
## locomotion): a heavy is guard_counter; a light is a normal light.
## Jump (MEL-fmgw): &"jump" only from locomotion or once an action has ended.
## `air` (airborne, no action running): a light / heavy is the jump attack;
## everything else waits for the landing.
class_name ActionRules
extends RefCounted

const LIGHT_START := &"light_a"
const HEAVY_START := &"heavy_a"
const RUN_LIGHT := &"run_light"
const RUN_HEAVY := &"run_heavy"
const GUARD_COUNTER := &"guard_counter"
const JUMP_LIGHT := &"jump_light"
const JUMP_HEAVY := &"jump_heavy"


## `current`: the running or just-ended action (null in locomotion), `t` its
## action time, `ended` true once it has finished. `sprint`: the body is
## sprinting (locomotion only). Returns the action id to start, or &"" if the
## press has to wait.
static func pick(press: StringName, current: ActionData, t: float, ended := false,
		sprint := false, chain_broken := false, counter := false, air := false) -> StringName:
	var free := current == null or ended
	if air:
		if press == &"light":
			return JUMP_LIGHT
		if press == &"heavy":
			return JUMP_HEAVY
		return &""
	match press:
		&"roll", &"backstep":
			if free or current.is_open(ActionData.Win.CANCEL_TO_ROLL, t):
				return press
		&"light", &"heavy":
			var light := press == &"light"
			var start := LIGHT_START if light else HEAVY_START
			if free and counter and not light:
				return GUARD_COUNTER
			if free and sprint:
				return RUN_LIGHT if light else RUN_HEAVY
			if current != null and _context_open(current, t, ended):
				var c := current.context_light if light else current.context_heavy
				return c if c != &"" else start
			if free or current.is_open(ActionData.Win.CHAIN, t):
				var link := &""
				if current != null and not chain_broken:
					link = current.next_light if light else current.next_heavy
				return link if link != &"" else start
		&"heal", &"skill", &"swap_left", &"swap_right", &"jump":
			if free:
				return press
	return &""


static func _context_open(a: ActionData, t: float, ended: bool) -> bool:
	# Raw fields, not window(): its Vector2 is float32 (0.7 < 0.7 in doubles).
	if a.attack_cancel_end <= a.attack_cancel_start:
		return false
	if ended:
		return a.attack_cancel_end >= a.duration
	return a.is_open(ActionData.Win.ATTACK_CANCEL, t)
