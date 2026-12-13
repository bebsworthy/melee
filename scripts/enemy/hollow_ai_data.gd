## The hollow's AI values (Phase 10, data/enemy/hollow_ai.tres): perception,
## leash, distance bands, movement, the act table and the interrupts. All
## starting estimates from docs/design/06-m2-spec.md §4, tuned in F4.
class_name HollowAIData
extends Resource

@export_group("Perception")
## Awareness: a 0..1 meter filled by sight, sound and touch, drained when
## nothing is sensed. Half full: suspicious (turns, walks to the source);
## full: it fights. A hit of any kind fills it at once.
## Sharp sight: this range (m) and full cone (deg); fills the meter in
## notice_near s right in front of it, notice_far s at the edge of the range.
@export_range(1.0, 60.0, 0.5) var sight_range := 20.0
@export_range(10.0, 360.0, 5.0) var sight_angle := 90.0
@export_range(0.05, 5.0, 0.05) var notice_near := 0.3
@export_range(0.05, 10.0, 0.05) var notice_far := 1.5
## Side vision: a wider, shorter cone, peripheral_slow× slower.
@export_range(0.0, 60.0, 0.5) var peripheral_range := 10.0
@export_range(10.0, 360.0, 5.0) var peripheral_angle := 200.0
@export_range(1.0, 10.0, 0.1) var peripheral_slow := 3.0
## Hearing ranges (m) by the player's noise, and the meter fill per second
## while heard: walking is quiet (hear_rate_walk), the rest hear_rate.
@export_range(0.0, 30.0, 0.5) var hear_walk := 2.5
@export_range(0.0, 30.0, 0.5) var hear_jog := 6.0
@export_range(0.0, 30.0, 0.5) var hear_sprint := 12.0
## Rolls, backsteps and attacks.
@export_range(0.0, 30.0, 0.5) var hear_action := 10.0
@export_range(0.0, 5.0, 0.05) var hear_rate_walk := 0.4
@export_range(0.0, 5.0, 0.05) var hear_rate := 1.2
## Within touch_range m from any side, the meter fills in touch_time s.
@export_range(0.0, 5.0, 0.05) var touch_range := 1.2
@export_range(0.05, 5.0, 0.05) var touch_time := 0.6
## Meter drained per second with nothing sensed; suspicious from this level.
@export_range(0.0, 2.0, 0.05) var awareness_drain := 0.25
@export_range(0.05, 1.0, 0.05) var suspicious_at := 0.5
## Fighting it sees this far and wide.
@export_range(1.0, 60.0, 0.5) var battle_sight_range := 30.0
@export_range(10.0, 360.0, 5.0) var battle_sight_angle := 180.0
## Suspicious with nothing sensed for this long: back home.
@export_range(0.5, 20.0, 0.5) var suspicious_time := 4.0
@export_range(0.5, 2.5, 0.05) var eye_height := 1.6

@export_group("Idle glances")
## At home it glances aside every glance_min..glance_max s: turns up to
## glance_angle deg (at least half of it) for glance_hold s.
@export_range(0.5, 30.0, 0.5) var glance_min := 4.0
@export_range(0.5, 30.0, 0.5) var glance_max := 8.0
@export_range(0.0, 180.0, 5.0) var glance_angle := 60.0
@export_range(0.1, 10.0, 0.1) var glance_hold := 1.5

@export_group("Leash")
## Fighting: home beyond leash_fight m (unless the player is within
## reengage_range m), always beyond leash_always m.
@export_range(1.0, 100.0, 0.5) var leash_fight := 25.0
@export_range(1.0, 100.0, 0.5) var leash_always := 40.0
@export_range(0.0, 20.0, 0.5) var reengage_range := 6.0
## On the way home it stops to watch a player within watch_range for watch_time.
@export_range(0.0, 30.0, 0.5) var watch_range := 10.0
@export_range(0.0, 10.0, 0.5) var watch_time := 3.0

@export_group("Bands (m)")
@export_range(0.5, 5.0, 0.1) var close_range := 2.0
@export_range(1.0, 10.0, 0.1) var mid_range := 4.5
@export_range(2.0, 30.0, 0.5) var far_range := 12.0

@export_group("Movement")
## Strafe goals last strafe_min..strafe_max s and hold hold_min..hold_max m.
@export_range(0.1, 5.0, 0.1) var strafe_min := 1.0
@export_range(0.1, 5.0, 0.1) var strafe_max := 2.5
@export_range(0.5, 8.0, 0.1) var hold_min := 3.0
@export_range(0.5, 8.0, 0.1) var hold_max := 4.0
## Inside this range with line of sight it steers straight; beyond, it follows
## the navmesh path, re-pathing every repath_time s.
@export_range(0.0, 20.0, 0.5) var steer_range := 5.0
@export_range(0.05, 2.0, 0.05) var repath_time := 0.25
## Walks in for at most this long before an attack's first swing.
@export_range(0.0, 5.0, 0.1) var reach_time := 2.0
## A swing starts only once it faces the player within this angle (deg); it
## turns first (after a get-up with you behind it, say).
@export_range(5.0, 180.0, 5.0) var swing_face_angle := 30.0

@export_group("Aim")
## It aims its swings where the player will be at the hit: their velocity ×
## the time left to the hitbox (at most lead_max s) × lead (0 = where they
## are now). The swing also starts only once that spot is in front of it.
@export_range(0.0, 1.5, 0.05) var lead := 0.0
@export_range(0.0, 1.0, 0.05) var lead_max := 0.5
## × every swing's track_speed (its wind-up's turn to follow the player).
@export_range(0.25, 4.0, 0.05) var track_mult := 1.0
## Late in a swing's recovery, from recover_turn_after s after its hitbox, it
## turns to the player again at recover_turn deg/s (0 = not until the swing
## ends): the punish window stays, a free walk round to its back doesn't.
@export_range(0.0, 720.0, 10.0) var recover_turn := 0.0
@export_range(0.0, 1.5, 0.05) var recover_turn_after := 0.35

@export_group("After an attack")
## AdjustSpace: a backstep (this chance) or a short strafe.
@export_range(0.0, 1.0, 0.05) var backstep_chance := 0.4
@export_range(0.1, 3.0, 0.1) var adjust_min := 0.5
@export_range(0.1, 3.0, 0.1) var adjust_max := 1.0

@export_group("Getting up")
## Seconds on the floor after a knockdown or a critical, drawn each time: a
## charged heavy can't be timed on the get-up (down_max 0 = always the body's
## own `down_time`).
@export_range(0.0, 5.0, 0.05) var down_min := 0.3
@export_range(0.0, 5.0, 0.05) var down_max := 1.5
## It gets up behind its shield: guarding from wake_guard_from s into the
## get-up until wake_guard s after it stands (0 = doesn't).
@export_range(0.0, 3.0, 0.1) var wake_guard := 0.0
@export_range(0.0, 1.5, 0.05) var wake_guard_from := 0.3
## Chance to roll back out of reach (wake_action) instead of getting up in
## place, when the player is on the side it faces (floored from behind: once
## it has turned to them, if that is before wake_roll_by s into the get-up).
@export_range(0.0, 1.0, 0.05) var wake_roll := 0.0
@export var wake_action := &"hollow_wake_roll"
@export_range(0.0, 1.0, 0.05) var wake_roll_by := 0.35
## It turns to face the player while it gets up, from wake_turn_from s into
## the get-up at wake_turn deg/s (0 = doesn't), once its pelvis is
## wake_turn_height m up (crouched, never lying flat: MEL-wkhx): floored
## from behind, it comes up facing you, its shield too.
@export_range(0.0, 720.0, 10.0) var wake_turn := 480.0
@export_range(0.0, 1.5, 0.05) var wake_turn_from := 0.0
@export_range(0.0, 1.0, 0.05) var wake_turn_height := 0.5
## Knocked down, the blow spins it toward the player at fall_turn deg/s for
## the first fall_turn_time s of the fall, so it falls away from them and
## lands facing them (hit from behind, it used to fall back into the player
## and spin round on the floor). 0 = doesn't.
@export_range(0.0, 1440.0, 10.0) var fall_turn := 900.0
@export_range(0.0, 0.6, 0.05) var fall_turn_time := 0.25

@export_group("Flanked")
## The back-check: after flank_time s with the player at least flank_angle
## deg off its front and within flank_range m, it turns and swings,
## flank_left when the player is on its left, else flank_right (0 = never).
@export_range(0.0, 3.0, 0.05) var flank_time := 0.0
@export_range(30.0, 180.0, 5.0) var flank_angle := 100.0
@export_range(0.5, 5.0, 0.1) var flank_range := 2.5
@export var flank_left := &""
@export var flank_right := &""

@export_group("Interrupts")
@export_range(0.0, 15.0, 0.5) var heal_punish_range := 5.0
@export_range(0.0, 1.0, 0.05) var heal_punish_chance := 0.6
@export_range(0.0, 10.0, 0.1) var whiff_range := 2.5
@export_range(0.0, 1.0, 0.05) var whiff_chance := 0.4
## Guards when the player starts an attack this close.
@export_range(0.0, 10.0, 0.1) var guard_range := 3.0
@export_range(0.0, 1.0, 0.05) var guard_chance := 0.25
@export_range(0.1, 3.0, 0.05) var guard_time := 0.9
## A player guarding longer than turtle_time s: turtle_act's weight × turtle_mult.
@export_range(0.0, 5.0, 0.1) var turtle_time := 1.0
@export var turtle_act := &"heavy"
@export_range(1.0, 5.0, 0.1) var turtle_mult := 2.0
## Punishes and counters use these acts (close / not close).
@export var punish_close := &"light"
@export var punish_far := &"lunge"

@export_group("Knight (Phase 16)")
## Guard held while walking in and strafing (not running), dropped for
## guard_drop s before each first swing (a visible opening).
@export var guard_moving := false
@export_range(0.0, 2.0, 0.05) var guard_drop := 0.4
## The shield stays up through each swing's wind-up, until its hitbox opens
## (not a shield strike's): hits from the front are blocked mid-swing, so
## nothing interrupts it from there (the paladin; guard_drop 0 with it).
@export var guard_windup := false
## Parries the parry_hits-th light of a string whose hits land at most
## parry_gap s apart, parry_chance of the time, guarding and facing.
## 0 = never parries.
@export_range(0, 10, 1) var parry_hits := 0
@export_range(0.1, 3.0, 0.05) var parry_gap := 0.9
@export_range(0.0, 1.0, 0.05) var parry_chance := 0.6
## Ripostes a crit-open player (parried or guard broken) with this action
## (empty: never).
@export var riposte := &""
## The player rolls or backsteps during a wind-up: the swing holds up to
## roll_catch_hold s more (the clip at roll_catch_speed), turning fast to
## the landing. 0 = off.
@export_range(0.0, 1.0, 0.05) var roll_catch_hold := 0.0
@export_range(0.05, 1.0, 0.05) var roll_catch_speed := 0.25
## The swing's approach may stretch up to this × after a roll catch.
@export_range(1.0, 3.0, 0.05) var roll_catch_stretch := 1.6

@export_group("Guard counter (the paladin)")
## After blocking counter_hits hits at most counter_gap s apart it answers
## with counter_action, counter_chance of the time. 0 = never.
@export_range(0, 10, 1) var counter_hits := 0
@export_range(0.1, 3.0, 0.05) var counter_gap := 0.9
@export_range(0.0, 1.0, 0.05) var counter_chance := 0.7
@export var counter_action := &""

@export_group("Acts")
@export var acts: Array[HollowAct] = []


func act(id: StringName) -> HollowAct:
	for a in acts:
		if a.id == id:
			return a
	return null
