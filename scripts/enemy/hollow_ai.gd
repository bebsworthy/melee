## The hollow's brain (Phase 10), FromSoftware-shaped and low-tech: a top
## level state, and in battle a short queue of goals chosen by weighted acts
## per distance band (HollowRules), with cooldowns and interrupts on the
## player's state. Each tick it leaves a movement request in `body.want`
## ({dir, walk, face}: world ground directions) and starts swings through the
## body. Every decision goes to the combat log.
##
## States: IDLE (at home) → SUSPICIOUS (saw or heard something: turns, walks
## to it) → BATTLE (goals) → RETURN (leashed: walks home, refills). A hit
## always starts the battle. STAGGERED and DEAD are the body's reactions.
class_name HollowAI
extends RefCounted

enum State { IDLE, SUSPICIOUS, BATTLE, RETURN, DEAD }
enum Goal { APPROACH, STRAFE, ATTACK, BACKSTEP, GUARD, RIPOSTE }

const STATE_NAMES := ["IDLE", "SUSPICIOUS", "BATTLE", "RETURN", "DEAD"]
const GOAL_NAMES := ["approach", "strafe", "attack", "backstep", "guard", "riposte"]
const BACKSTEP := &"hollow_backstep"

var body: Hollow
var d: HollowAIData
var rng := RandomNumberGenerator.new()
## Idle glances draw from their own generator (seeding `rng` replays fights).
var _glance_rng := RandomNumberGenerator.new()
var state := State.IDLE
## Goals: {kind: Goal, life: s, id (attack), reach, chain, started}.
var goals: Array[Dictionary] = []
var cooldowns := {}
var history: Array[StringName] = []
## Last think(): band, weights (by act), roll and the act picked.
var last_band := HollowRules.Band.OUT
var last_weights := PackedFloat32Array()
var last_roll := 0.0
var last_pick := &""
## F6: the next think() picks this act.
var forced := &""
## Counters (smoke / overlay).
var swings := 0
var interrupts := {}
var homecomings := 0
## Awareness meter 0..1 (HollowRules.sight_rate / hear_rate, touch) and
## what filled it last ("saw", "heard", "touch", "hit").
var awareness := 0.0
var sensed := ""
var _glance_t := 0.0
var _glance := 0.0
var _glance_hold := 0.0
var _sus_t := 0.0
var _sus_point := Vector3.ZERO
var _watch := 0.0
var _repath := 0.0
var _strafe_side := 1.0
var _turtle := 0.0
var _flank := 0.0
## Back-checks started (the smoke test reads it).
var back_checks := 0
var _events: Array[StringName] = []
var _player_attack := false
var _player_hit := false


func _init(p_body: Hollow, p_data: HollowAIData) -> void:
	body = p_body
	d = p_data
	rng.randomize()
	_glance_rng.randomize()
	_glance_t = _glance_rng.randf_range(d.glance_min, d.glance_max)


## Listens to the player's actions and hits (whiffs, heals, attack starts).
func watch_player(p: Node) -> void:
	if p.has_signal(&"action_started"):
		p.connect(&"action_started", _on_player_action)
	if p.has_signal(&"hit_landed"):
		p.connect(&"hit_landed", _on_player_hit)


func reset() -> void:
	state = State.IDLE
	goals.clear()
	cooldowns.clear()
	history.clear()
	_events.clear()
	awareness = 0.0
	sensed = ""
	_watch = 0.0
	_glance = 0.0
	_glance_hold = 0.0
	_flank = 0.0
	_glance_t = _glance_rng.randf_range(d.glance_min, d.glance_max)
	AttackTokens.give(body)


## It parried the player (the knight): riposte while they are open.
func on_parry() -> void:
	goals = [{"kind": Goal.RIPOSTE, "life": 1.2}]
	if state != State.DEAD:
		_set_state(State.BATTLE, "parry")


## It blocked enough quick hits (the paladin): swings back at once, if no
## other enemy is attacking.
func on_counter() -> bool:
	if not AttackTokens.take(body) or not body.start_attack(d.counter_action):
		return false
	goals = [{"kind": Goal.ATTACK, "id": d.counter_action, "reach": INF, "chain": false, "life": d.reach_time,
		"started": true}, {"kind": Goal.STRAFE, "life": rng.randf_range(d.adjust_min, d.adjust_max)}]
	swings += 1
	_log("GUARD COUNTER %s" % d.counter_action)
	return true


## The player has stayed behind it (HollowRules.flanked) for flank_time s:
## it turns toward them and swings (the back-check), if no other enemy is
## attacking. True when it starts.
func _back_check(delta: float, dist: float) -> bool:
	if body.is_attacking():
		_flank = 0.0
		return false
	var to := _flat(body.target.global_position - body.global_position)
	var fwd := body.global_basis.z
	var off := rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(to.x, to.z)))
	if not HollowRules.flanked(absf(off), dist, d):
		_flank = 0.0
		return false
	_flank += delta
	if _flank < d.flank_time:
		return false
	# Its left is +X in its own frame: a positive angle from its front.
	var id := d.flank_left if (body.global_basis.inverse() * to).x > 0.0 else d.flank_right
	if not AttackTokens.take(body) or not body.start_attack(id):
		return false
	_flank = 0.0
	back_checks += 1
	goals = [{"kind": Goal.ATTACK, "id": id, "reach": INF, "chain": false, "life": d.reach_time,
		"started": true}, {"kind": Goal.STRAFE, "life": rng.randf_range(d.adjust_min, d.adjust_max)}]
	swings += 1
	_log("BACK-CHECK %s (%.0f° off, %.1f m)" % [id, absf(off), dist])
	return true


## It rolls away instead of getting up: nothing else until that ends.
func on_wake_roll() -> void:
	goals = [{"kind": Goal.BACKSTEP, "life": 2.0, "started": true}]
	_log("rolls away getting up")


## The body was hit (not blocked): fight back.
func on_hit() -> void:
	goals.clear()
	awareness = 1.0
	sensed = "hit"
	if state != State.DEAD:
		_set_state(State.BATTLE, "hit")


func tick(delta: float) -> void:
	HollowRules.tick_cooldowns(cooldowns, delta)
	body.want = {}
	var events := _events.duplicate()
	_events.clear()
	if body.is_dead():
		if state != State.DEAD:
			goals.clear()
			_set_state(State.DEAD)
		AttackTokens.give(body)
		return
	if state == State.DEAD:
		_set_state(State.IDLE)
	var p := body.target
	var alive: bool = p != null and is_instance_valid(p) and not (p.has_method(&"is_dead") and p.call(&"is_dead"))
	var dist := _flat(p.global_position - body.global_position).length() if alive else INF
	if alive and _player_attack and p.has_method(&"current_action") and p.call(&"current_action") == null:
		_player_attack = false  # the attack ended without chaining into another
		if not _player_hit:
			events.append(&"whiff")
	match state:
		State.IDLE, State.SUSPICIOUS:
			_perceive(delta, dist, alive)
		State.BATTLE:
			if not alive:
				_go_home("player gone")
			else:
				_battle(delta, dist, events)
		State.RETURN:
			_return(delta, dist, alive)
	if not body.is_attacking() and not _attack_started():
		AttackTokens.give(body)
	body.set_guard(state == State.BATTLE and _wants_guard())


## Guard goals; with guard_moving (the knight) also strafing, walking in and
## an attack's walk-up, until its guard drop; with guard_windup (the paladin)
## its swings' wind-ups too.
func _wants_guard() -> bool:
	if body.rising():
		return true
	if goals.is_empty():
		return false
	var g: Dictionary = goals[0]
	match g.kind:
		Goal.GUARD:
			return true
		Goal.STRAFE:
			return d.guard_moving
		Goal.APPROACH:
			return d.guard_moving and not g.get("run", false)
		Goal.ATTACK:
			if g.get("started", false):
				return d.guard_windup  # body.set_guard keeps it to the wind-up
			return d.guard_moving and g.get("drop", 0.0) <= 0.0 and g.reach != INF
	return false


func state_name() -> String:
	if body.reaction != &"" and state != State.DEAD:
		return "STAGGERED" if state == State.BATTLE else STATE_NAMES[state] + " (hit)"
	return STATE_NAMES[state]


# --- perception ------------------------------------------------------------------

func _perceive(delta: float, dist: float, alive: bool) -> void:
	var p := body.target
	var fill := 0.0
	var why := ""
	if alive:
		if dist <= d.touch_range:
			fill += 1.0 / d.touch_time
			why = "touch"
		var hear := HollowRules.hear_rate(_noise(), dist, d)
		if hear > 0.0:
			fill += hear
			why = "heard"
		var sight := HollowRules.sight_rate(body.global_position, body.global_basis.z, p.global_position, d)
		if sight > 0.0 and body.can_see(p):
			fill += sight
			why = "saw"
	if fill > 0.0:
		awareness = minf(awareness + fill * delta, 1.0)
		sensed = why
		_sus_point = p.global_position
		_sus_t = 0.0
	else:
		awareness = maxf(awareness - d.awareness_drain * delta, 0.0)
	if awareness >= 1.0:
		_set_state(State.BATTLE, "%s the player (%.1f m)" % [sensed, dist])
		return
	if state == State.IDLE and awareness >= d.suspicious_at:
		_set_state(State.SUSPICIOUS, "%s something (%.1f m)" % [sensed, dist])
	if state == State.SUSPICIOUS:
		_sus_t += delta
		var to := _flat(_sus_point - body.global_position)
		var dir := Vector2(to.x, to.z)
		body.want = {"dir": dir.normalized() if dir.length() > 2.0 else Vector2.ZERO, "walk": true,
			"face": dir.normalized()}
		if _sus_t >= d.suspicious_time:
			_go_home("lost interest")
	elif state == State.IDLE:
		body.want = {"face": _idle_face(delta)}


## At home: faces its home direction, glancing aside now and then.
func _idle_face(delta: float) -> Vector2:
	if _glance_hold > 0.0:
		_glance_hold -= delta
		if _glance_hold <= 0.0:
			_glance = 0.0
			_glance_t = _glance_rng.randf_range(d.glance_min, d.glance_max)
	else:
		_glance_t -= delta
		if _glance_t <= 0.0 and d.glance_angle > 0.0:
			_glance = deg_to_rad(_glance_rng.randf_range(0.5, 1.0) * d.glance_angle) \
					* (-1.0 if _glance_rng.randf() < 0.5 else 1.0)
			_glance_hold = d.glance_hold
	var f := body.home.basis.z.rotated(Vector3.UP, _glance)
	return Vector2(f.x, f.z)


## Fighting or going home: the wide battle sight (no meter).
func _sees(dist: float) -> bool:
	if dist > d.battle_sight_range:
		return false
	return HollowRules.in_cone(body.global_position, body.global_basis.z, body.target.global_position,
			d.battle_sight_range, d.battle_sight_angle) and body.can_see(body.target)


## The player's noise: &"action" (roll, backstep, jump, landing, attack), &"sprint", &"jog",
## &"walk" or &"" (standing still).
func _noise() -> StringName:
	var p := body.target
	var a: ActionData = p.call(&"current_action") if p.has_method(&"current_action") else null
	if a != null and (a.id in [&"roll", &"backstep", &"jump", &"jump_land", &"jump_land_long"]
			or a.hitbox_end > a.hitbox_start):
		return &"action"
	if p.get(&"sprinting"):
		return &"sprint"
	var loco: Locomotion = p.get(&"loco")
	if loco == null or loco.speed < 0.2:
		return &""
	return &"jog" if loco.jogging else &"walk"


func _on_player_action(id: StringName) -> void:
	if _player_attack and not _player_hit:
		_events.append(&"whiff")
	var a: ActionData = body.actions.get(id)
	if id in [&"roll", &"backstep"] and d.roll_catch_hold > 0.0 and state == State.BATTLE and body.roll_catch():
		_log("roll catch: %s during the wind-up of %s" % [id, body.runner.action.id])
	_player_attack = a != null and a.hitbox_end > a.hitbox_start and id not in [&"riposte", &"backstab"]
	_player_hit = false
	if id == &"heal":
		_events.append(&"heal")
	elif _player_attack:
		_events.append(&"attack_start")


func _on_player_hit(ev: HitEvent) -> void:
	if ev.victim == body:
		_player_hit = true


# --- battle ------------------------------------------------------------------------

func _battle(delta: float, dist: float, events: Array) -> void:
	var home_dist := _flat(body.home.origin - body.global_position).length()
	if HollowRules.leash(home_dist, dist, d):
		_go_home("leash (%.1f m from home)" % home_dist)
		return
	if dist > d.battle_sight_range:
		_go_home("lost the player (%.1f m)" % dist)
		return
	var p := body.target
	_turtle = _turtle + delta if p.get(&"guarding") else 0.0
	if body.reaction != &"" or body.crit_lock:
		goals.clear()  # staggered: think again once it recovers
		return
	# The player is open (parried, guard broken): riposte.
	if d.riposte != &"" and not body.is_attacking() and p.has_method(&"is_crit_open") and p.call(&"is_crit_open") \
			and (goals.is_empty() or goals[0].kind != Goal.RIPOSTE):
		goals = [{"kind": Goal.RIPOSTE, "life": 1.2}]
		_log("player open at %.1f m → riposte" % dist)
	if not body.is_attacking():
		for ev in events:
			var k := HollowRules.interrupt(ev, dist, d, rng.randf())
			if k != &"":
				_interrupt(k, ev, dist)
				break
	if _back_check(delta, dist):
		return
	if body.take_wake() and d.wake_guard > 0.0 and goals.is_empty():
		goals = [{"kind": Goal.GUARD, "life": d.wake_guard}]
		_log("up → guard")
	if goals.is_empty():
		_think(dist)
	_run_goal(delta, dist)


func _think(dist: float) -> void:
	last_band = HollowRules.band(dist, d)
	if last_band == HollowRules.Band.OUT:
		goals = [{"kind": Goal.APPROACH, "life": 4.0}]
		last_pick = &"approach"
		_log("think %.1f m (out): approach" % dist)
		return
	var mods := {}
	if _turtle >= d.turtle_time:
		mods[d.turtle_act] = d.turtle_mult
	last_weights = HollowRules.weights(d.acts, last_band, cooldowns, history, mods)
	var i := -1
	if forced != &"":
		i = d.acts.find(d.act(forced))
		forced = &""
		last_roll = -1.0
	if i < 0:
		last_roll = rng.randf()
		i = HollowRules.pick(last_weights, last_roll)
	if i < 0:
		goals = [{"kind": Goal.STRAFE, "life": 1.0}]
		last_pick = &"strafe"
		return
	var act := d.acts[i]
	last_pick = act.id
	history.append(act.id)
	if history.size() > 4:
		history.pop_front()
	if act.cooldown > 0.0:
		cooldowns[act.id] = act.cooldown
	_expand(act)
	_log("think %.1f m (%s) %s roll %.2f → %s%s" % [dist, HollowRules.BAND_NAMES[last_band],
		_weights_text(), last_roll, act.id, " (turtle)" if not mods.is_empty() else ""])


func _expand(act: HollowAct, adjust := true) -> void:
	goals.clear()
	match act.kind:
		HollowAct.Kind.STRAFE:
			_strafe_side = -1.0 if rng.randf() < 0.5 else 1.0
			goals.append({"kind": Goal.STRAFE, "life": rng.randf_range(d.strafe_min, d.strafe_max)})
		HollowAct.Kind.APPROACH:
			goals.append({"kind": Goal.APPROACH, "life": 3.0})
		HollowAct.Kind.ATTACK:
			var seq := act.actions.duplicate()
			if not act.lengths.is_empty():
				seq = seq.slice(0, HollowRules.string_length(act.lengths, seq.size(), rng.randf()))
			if act.alt != &"" and not seq.is_empty() and rng.randf() < act.alt_chance:
				seq[0] = act.alt
			if act.extra != &"" and rng.randf() < act.extra_chance:
				seq.append(act.extra)
			for j in seq.size():
				goals.append({"kind": Goal.ATTACK, "id": seq[j], "reach": act.reach if j == 0 else INF,
					"chain": j < seq.size() - 1, "life": d.reach_time, "track": pow(act.track_falloff, j)})
			if adjust:
				if rng.randf() < d.backstep_chance:
					goals.append({"kind": Goal.BACKSTEP, "life": 2.0})
				else:
					_strafe_side = -1.0 if rng.randf() < 0.5 else 1.0
					goals.append({"kind": Goal.STRAFE, "life": rng.randf_range(d.adjust_min, d.adjust_max)})


func _interrupt(kind: StringName, event: StringName, dist: float) -> void:
	interrupts[kind] = interrupts.get(kind, 0) + 1
	if kind == &"guard":
		goals = [{"kind": Goal.GUARD, "life": d.guard_time}]
	else:
		var act := d.act(d.punish_close if dist < d.close_range + 0.5 else d.punish_far)
		if act == null:
			return
		_expand(act)
	_log("interrupt: player %s at %.1f m → %s" % [event, dist, kind])


func _run_goal(delta: float, dist: float) -> void:
	var g: Dictionary = goals[0]
	g.life -= delta
	var to := _flat(body.target.global_position - body.global_position)
	var to2 := Vector2(to.x, to.z).normalized()
	match g.kind:
		Goal.ATTACK:
			if not g.get("started", false):
				if dist > g.reach + body.model.extra_reach(body.actions[g.id]) and g.life > 0.0:
					body.want = {"dir": _path_dir(body.target.global_position, dist, delta), "walk": true, "face": to2}
					return
				# Faces the player before it swings. Aiming ahead (d.lead), it
				# swings once the wind-up's tracking can turn to where they
				# will be at the hit.
				var sa: ActionData = body.actions[g.id]
				var aim3: Vector3 = body.aim_to(sa.hitbox_start)
				var aim := Vector2(aim3.x, aim3.z).normalized()
				var fwd := Vector2(body.global_basis.z.x, body.global_basis.z.z)
				var face := d.swing_face_angle
				if d.lead > 0.0:
					face += sa.track_speed * d.track_mult * minf(sa.track_until, sa.hitbox_start) * g.get("track", 1.0)
				if rad_to_deg(absf(fwd.angle_to(aim))) > face and g.life > 0.0:
					body.want = {"face": aim}
					return
				if not AttackTokens.take(body):
					goals = [{"kind": Goal.STRAFE, "life": 1.0}]
					return
				# Just blocked a hit: the shield stays up for the next one (the
				# guard counter's second).
				if g.get("drop", 0.0) <= 0.0 and g.life > 0.0 and g.reach != INF and body.blocked_lately():
					body.want = {"face": aim}
					return
				# The guard drops before a first swing (a visible opening).
				if d.guard_moving and g.reach != INF and g.get("drop", 0.0) < d.guard_drop:
					g.drop = g.get("drop", 0.0) + delta
					body.want = {"face": aim}
					return
				if body.start_attack(g.id, g.get("track", 1.0)):
					g.started = true
					swings += 1
					_log("swing %s at %.1f m%s" % [g.id, dist, (" (delay %.2f s)" % body.swing_delay)
						if body.swing_delay > 0.0 else ""])
				else:
					goals.pop_front()
				return
			var a := body.runner.action
			var chained: bool = g.chain and a != null and a.id == g.id and a.chain_end > a.chain_start \
					and body.runner.t >= a.chain_start
			if not body.is_attacking() or chained:
				goals.pop_front()
		Goal.APPROACH:
			var run := dist > d.far_range
			g.run = run
			body.want = {"dir": _path_dir(body.target.global_position, dist, delta), "walk": not run,
				"face": Vector2.ZERO if run else to2}
			if dist <= d.mid_range or g.life <= 0.0:
				goals.pop_front()
		Goal.STRAFE, Goal.GUARD:
			body.want = {"dir": _strafe_dir(dist, to2) * (0.5 if g.kind == Goal.GUARD else 1.0),
				"walk": true, "face": to2}
			if g.life <= 0.0:
				goals.pop_front()
		Goal.RIPOSTE:
			var p := body.target
			if g.get("started", false):
				if not body.is_attacking():
					goals.pop_front()
				return
			var open: bool = p.has_method(&"is_crit_open") and p.call(&"is_crit_open")
			var kind := CritRules.check(body.global_position, body.global_basis.z, p.global_position,
				p.global_basis.z, open, false, body.crit) if body.crit != null else CritRules.Kind.NONE
			if kind == CritRules.Kind.RIPOSTE:
				if body.start_riposte(p):
					g.started = true
					_log("riposte at %.1f m" % dist)
				else:
					goals.pop_front()
			elif not open or g.life <= 0.0:
				goals.pop_front()
			else:
				body.want = {"dir": to2 if dist > 1.2 else Vector2.ZERO, "walk": true, "face": to2}
		Goal.BACKSTEP:
			if not g.get("started", false):
				g.started = true
				if not body.start_attack(BACKSTEP):
					goals.pop_front()
			elif not body.is_attacking() or g.life <= 0.0:
				goals.pop_front()


## Circles the player (tangent) while holding hold_min..hold_max m; turns
## round when it runs into something.
func _strafe_dir(dist: float, to: Vector2) -> Vector2:
	if body.is_on_wall() and body.get_real_velocity().length() < 0.3:
		_strafe_side = -_strafe_side
	var tangent := Vector2(-to.y, to.x) * _strafe_side
	var radial := 0.0
	if dist < d.hold_min:
		radial = -clampf((d.hold_min - dist) * 1.5, 0.0, 0.9)
	elif dist > d.hold_max:
		radial = clampf((dist - d.hold_max) * 1.5, 0.0, 0.9)
	return (tangent + to * radial).normalized()


## Straight at `goal` inside steer_range with line of sight; else along the
## navmesh path (straight if there is none).
func _path_dir(goal: Vector3, dist: float, delta: float) -> Vector2:
	var straight := _flat(goal - body.global_position)
	var s2 := Vector2(straight.x, straight.z).normalized()
	if body.nav == null or (dist <= d.steer_range and body.can_see_point(goal)):
		return s2
	_repath -= delta
	if _repath <= 0.0 or body.nav.target_position.distance_to(goal) > 1.0:
		_repath = d.repath_time
		body.nav.target_position = goal
	body.nav.get_next_path_position()  # updates the path
	var dir := HollowRules.steer(body.global_position, body.nav.get_current_navigation_path(),
		body.nav.path_desired_distance)
	return dir if dir != Vector2.ZERO else s2


func _attack_started() -> bool:
	for g in goals:
		if g.kind == Goal.ATTACK and g.get("started", false):
			return true
	return false


# --- home ----------------------------------------------------------------------------

func _go_home(why: String) -> void:
	goals.clear()
	_watch = 0.0
	awareness = 0.0
	_set_state(State.RETURN, why)


func _return(delta: float, dist: float, alive: bool) -> void:
	if alive and dist <= d.reengage_range and _sees(dist):
		_set_state(State.BATTLE, "re-engaged (%.1f m)" % dist)
		return
	var to := _flat(body.target.global_position - body.global_position) if alive else Vector3.ZERO
	if alive and dist <= d.watch_range and _watch < d.watch_time:
		_watch += delta
		body.want = {"face": Vector2(to.x, to.z).normalized()}
		return
	var home := _flat(body.home.origin - body.global_position)
	if home.length() < 0.4:
		homecomings += 1
		body.at_home()
		_set_state(State.IDLE, "home")
		return
	body.want = {"dir": _path_dir(body.home.origin, home.length(), delta), "walk": true}


# --- helpers ---------------------------------------------------------------------------

func _set_state(s: State, why := "") -> void:
	if s == state:
		return
	_log("%s → %s%s" % [STATE_NAMES[state], STATE_NAMES[s], (": " + why) if why != "" else ""])
	state = s
	if s != State.BATTLE:
		goals.clear()


func _weights_text() -> String:
	var parts := PackedStringArray()
	for j in d.acts.size():
		if j < last_weights.size():
			parts.append("%s %3.0f" % [d.acts[j].id, last_weights[j]])
	return " ".join(parts)


## F1 lines: state, band, goals with lifetimes, last weights and roll, cooldowns.
func readout() -> PackedStringArray:
	var gs := PackedStringArray()
	for g in goals:
		var s: String = GOAL_NAMES[g.kind]
		if g.kind == Goal.ATTACK:
			s += " " + String(g.id) + ("*" if g.get("started", false) else "")
		gs.append("%s %4.1fs" % [s, maxf(g.life, 0.0)])
	var cds := PackedStringArray()
	for k in cooldowns:
		cds.append("%s %4.1f" % [k, cooldowns[k]])
	var dist := INF
	if body.target != null and is_instance_valid(body.target):
		dist = _flat(body.target.global_position - body.global_position).length()
	return PackedStringArray([
		"%s %s  aware %4.2f%s  %5.1f m (%s)  goals: %s   token %s   forced (F6): %s" % [
			String(body.name).to_upper(), state_name(),
			awareness, (" (" + sensed + ")") if sensed != "" else "", dist,
			HollowRules.BAND_NAMES[HollowRules.band(dist, d)], " > ".join(gs) if not gs.is_empty() else "-",
			"yes" if AttackTokens.holds(body) else "-", forced if forced != &"" else "-"],
		"  last think: %s  roll %4.2f → %s   cooldowns: %s   %s" % [_weights_text(), last_roll, last_pick,
			", ".join(cds) if not cds.is_empty() else "-", body.debug_meters()],
	])


func _log(text: String) -> void:
	var p := body.target
	if p != null and is_instance_valid(p) and p.get(&"combat_log") != null:
		(p.get(&"combat_log") as CombatLog).note("%s: %s" % [String(body.name).to_lower(), text])


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
