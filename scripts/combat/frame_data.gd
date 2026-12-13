## Frame data (balance): timing, cost and payoff of each ActionData, and the
## checks between them (can a light punish this swing? does a roll cover it?).
## Pure: tools/frame_data.gd loads the resources and prints the sheet.
##
## All times are real seconds. Player actions run at action time (an
## uncharged heavy). Enemy swings (`is_enemy`) run their CHARGE window slow
## (Hollow._window_dt): it lasts win / charge_speed, or win + delay for a
## delayed swing (`delay_min..delay_max`), so their startups are ranges.
class_name FrameData
extends RefCounted

const ENEMY_PREFIXES := ["hollow_", "knight_", "paladin_", "dummy_"]


static func is_enemy(a: ActionData) -> bool:
	for p in ENEMY_PREFIXES:
		if String(a.id).begins_with(p):
			return true
	return false


static func is_attack(a: ActionData) -> bool:
	return a.damage > 0.0 and a.hitbox_end > a.hitbox_start


## Extra real time an enemy swing holds in its CHARGE window, for a swing
## delay `delay` (0 = no delay: the window runs at charge_speed). 0 for the
## player (a charge is held only by choice) and for swings with no window.
static func hold(a: ActionData, delay := 0.0) -> float:
	if not is_enemy(a) or a.charge_end <= a.charge_start:
		return 0.0
	var win := a.charge_end - a.charge_start
	if delay > 0.0:
		return delay
	return win / maxf(a.charge_speed, 0.01) - win


## Real time at action time `t`.
static func real(a: ActionData, t: float, delay := 0.0) -> float:
	var h := hold(a, delay)
	if h == 0.0:
		return t
	var win := a.charge_end - a.charge_start
	return t + h * clampf((t - a.charge_start) / win, 0.0, 1.0)


## Shortest and longest delay a swing picks (Hollow.start_attack).
static func delays(a: ActionData) -> Vector2:
	return Vector2(a.delay_min, a.delay_max) if a.delay_max > 0.0 else Vector2.ZERO


## Time to the first active frame (s): (fastest, slowest).
static func startup(a: ActionData) -> Vector2:
	var d := delays(a)
	return Vector2(real(a, a.hitbox_start, d.x), real(a, a.hitbox_start, d.y))


static func active(a: ActionData) -> float:
	return a.hitbox_end - a.hitbox_start


## From the last active frame to the end of the action (s): the attacker is
## committed (a punish window, for an enemy).
static func recovery(a: ActionData) -> float:
	return a.duration - a.hitbox_end


## From the last active frame until a roll can cancel it (s): how long the
## player is stuck after swinging. The full recovery when it can't be rolled out of.
static func roll_out(a: ActionData) -> float:
	if a.cancel_roll_end > a.cancel_roll_start:
		return maxf(a.cancel_roll_start - a.hitbox_end, 0.0)
	return recovery(a)


## Time per swing when chaining (s): the next attack can start when CHAIN
## opens; the action's duration when it doesn't chain.
static func cycle(a: ActionData) -> float:
	if a.chain_end > a.chain_start and a.chain_start > 0.0:
		return a.chain_start
	return a.duration


static func dps(a: ActionData) -> float:
	return a.damage / maxf(cycle(a), 0.001)


static func per_stamina(a: ActionData) -> float:
	return a.damage / a.stamina_cost if a.stamina_cost > 0.0 else INF


## Hits to take `amount` to 0 (0 = never).
static func hits_to(amount: float, per_hit: float) -> int:
	return ceili(amount / per_hit - 0.0001) if per_hit > 0.0 else 0


## A chain from `start` (light_a → light_b → …) following `link`
## (&"next_light" / &"next_heavy") until it loops or ends.
## {ids, hits, damage, stance, stamina, time} with `time` the chained
## swings' cycles plus the last one's full duration.
static func chain(start: StringName, actions: Dictionary, link := &"next_light") -> Dictionary:
	var out := {"ids": [], "hits": 0, "damage": 0.0, "stance": 0.0, "stamina": 0.0, "time": 0.0}
	var id := start
	var last: ActionData = null
	while id != &"" and actions.has(id) and not (id in out.ids):
		var a: ActionData = actions[id]
		out.ids.append(id)
		out.hits += 1
		out.damage += a.damage
		out.stance += a.stance_damage
		out.stamina += a.stamina_cost
		out.time += cycle(a)
		last = a
		id = a.get(link)
	if last != null:
		out.time += last.duration - cycle(last)
	return out


## Seconds the player has to answer after an enemy swing's active frames:
## enemy recovery minus the player's startup. >= 0 = the punish lands.
static func punish(enemy: ActionData, with: ActionData) -> float:
	return recovery(enemy) - with.hitbox_start


## A roll that dodges `enemy` and attacks out of it. Rolled as late as the
## i-frames still cover the first active frame (the most time after), it
## attacks with the roll attack (`roll.context_light` in `attack_cancel`) or a
## light after the roll ends, whichever lands first.
## {covers: i-frames long enough for the active frames, leeway: how much
## earlier the roll may start and still cover them (s), margin: enemy end
## minus the counter's first active frame (>= 0 = it lands before the enemy
## can act)}.
static func roll_punish(enemy: ActionData, roll: ActionData, roll_attack: ActionData,
		light: ActionData) -> Dictionary:
	var iframes := roll.iframes_end - roll.iframes_start
	var act := active(enemy)
	var out := {"covers": iframes >= act, "leeway": iframes - act, "margin": -INF}
	if not out.covers:
		return out
	# Delays shift the swing as a whole: the slowest is as good as any.
	var hs := startup(enemy).x
	var r := hs - roll.iframes_start
	var hit := INF
	if roll_attack != null and roll.attack_cancel_end > roll.attack_cancel_start:
		hit = r + roll.attack_cancel_start + roll_attack.hitbox_start
	if light != null:
		hit = minf(hit, r + roll.duration + light.hitbox_start)
	out.margin = real(enemy, enemy.duration, delays(enemy).x) - hit
	return out


## Degrees a swing turns after the earliest roll that still dodges it (the
## i-frames ending on its last active frame): track_speed until track_until
## (Hollow._track; a string's later hits track less, ignored here). A late
## roll is never followed; this is the price of rolling early.
static func early_roll_turn(a: ActionData, roll: ActionData) -> float:
	var r := real(a, a.hitbox_end, delays(a).x) - roll.iframes_end
	var follow := real(a, maxf(a.track_until, a.rotation_free_end), delays(a).x) - r
	return a.track_speed * maxf(follow, 0.0)


## What blocking `a` costs: {chip: damage through, stamina}.
static func block(a: ActionData, g: GuardData) -> Dictionary:
	return {"chip": a.damage * (1.0 - g.absorb),
		"stamina": a.block_stamina * a.guard_pressure * (1.0 - g.stability)}
