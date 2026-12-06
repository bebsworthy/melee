## Player movement, stamina and locomotion-animation feel values.
## Defaults come from docs/design/01-minimum-moveset.md §4; the live copy is
## data/tuning/player_tuning.tres (edited in-game with the tuning panel, F4 / Menu).
class_name PlayerTuning
extends Resource

@export_group("Movement")
## Ground speeds (m/s).
@export_range(0.5, 4.0, 0.05) var walk_speed := 1.8
@export_range(2.0, 8.0, 0.05) var run_speed := 4.2
@export_range(3.0, 10.0, 0.05) var sprint_speed := 7.0
## Stick tilt (after the dead zone) below this walks; above it runs. High, so
## most of the stick's travel is walking and the jog sits near full tilt.
@export_range(0.1, 0.98, 0.01) var walk_threshold := 0.8
## Once jogging, tilt must drop this far below the threshold to walk again
## (stops flicker at the boundary).
@export_range(0.0, 0.2, 0.01) var walk_hysteresis := 0.06
## Seconds from standstill to run speed.
@export_range(0.01, 1.0, 0.01) var accel_time := 0.2
## Seconds from run speed to standstill when the stick is let go, also the rate
## for dropping a tier (sprint → run, run → walk) along the same heading.
## Slower than decel_time so stops have weight.
@export_range(0.01, 1.0, 0.01) var stop_time := 0.3
## Grip when changing heading (turns, reversals): seconds per run speed of
## velocity change. Short = responsive cuts.
@export_range(0.01, 1.0, 0.01) var decel_time := 0.1
## Facing smoothing time constant (s): smaller turns snappier.
@export_range(0.01, 0.5, 0.005) var turn_time := 0.07
@export_range(1.0, 60.0, 0.5) var gravity := 20.0

@export_group("Input")
@export_range(0.0, 0.5, 0.01) var move_inner_deadzone := 0.15
@export_range(0.5, 1.0, 0.01) var move_outer_deadzone := 0.95
## Holding roll/sprint longer than this sprints; a shorter press (on release) rolls.
@export_range(0.05, 0.6, 0.01) var sprint_hold_time := 0.2
## A press made during an action fires when the action allows it, if it is no
## older than this (s). One slot, last press wins.
@export_range(0.0, 1.0, 0.01) var buffer_max_age := 0.25

@export_group("Stamina")
@export_range(10.0, 300.0, 1.0) var stamina_max := 100.0
@export_range(0.0, 200.0, 1.0) var stamina_regen := 45.0
@export_range(0.0, 2.0, 0.05) var stamina_regen_delay := 0.4
## Lowest stamina after a one-off cost, as a fraction of max (negative = debt).
@export_range(-1.0, 0.0, 0.05) var stamina_floor := -0.6
## Sprint drain per second.
@export_range(0.0, 60.0, 0.5) var sprint_cost := 10.0

@export_group("Sprint stop")
## Letting go of the stick above (run + sprint) / 2 starts the sprint_stop
## action (data/actions/sprint_stop.tres: skid clip, braking, cancel windows).
## Letting go within this long (s) after the sprint ended (button released
## first) still skids.
@export_range(0.0, 0.6, 0.01) var sprint_stop_grace := 0.25

@export_group("Context attacks")
## A light / heavy press while sprinting above (run + sprint) / 2 is a
## running attack (run_light / run_heavy). A press within this long (s) after
## the sprint ended still counts; 0 = the sprint must be held (Elden Ring).
@export_range(0.0, 0.3, 0.01) var run_attack_grace := 0.0
## Locked on, a running attack also needs the sprint heading within this
## angle (deg) of the target; otherwise it's a plain light / heavy (no
## circling sprint into a lunge at the target).
@export_range(0.0, 180.0, 1.0) var run_attack_lock_cone := 45.0
## A block or a deflect opens the guard counter for this long (s): a heavy
## press is guard_counter (a light is a normal light).
@export_range(0.0, 2.0, 0.05) var guard_counter_window := 0.6

@export_group("Lock-on")
## Targets within this range (m) and this angle of the view (deg) can be
## locked; the lock breaks beyond the release range or when the target dies.
@export_range(3.0, 40.0, 0.5) var lock_range := 15.0
@export_range(3.0, 50.0, 0.5) var lock_release_range := 20.0
@export_range(10.0, 180.0, 1.0) var lock_max_angle := 75.0
## Locked-on movement (facing the target, strafing): walk and jog speeds (m/s).
## Sprinting while locked runs free (faces the stick).
@export_range(0.5, 4.0, 0.05) var lock_walk_speed := 1.4
@export_range(1.0, 8.0, 0.05) var lock_run_speed := 3.36
## Right-stick flick to switch target: tilt past `on`, re-armed below `off`.
@export_range(0.3, 1.0, 0.01) var switch_flick_on := 0.7
@export_range(0.0, 0.6, 0.01) var switch_flick_off := 0.3
## Mouse flick to switch: horizontal pixels within 0.2 s.
@export_range(10.0, 600.0, 5.0) var switch_mouse_px := 120.0
## Attack warp while locked: during startup, root motion is scaled so the
## swing arrives this far (m, centre to centre) from the target, by at most
## `lock_warp_max` × (never pushing in closer).
@export_range(0.5, 3.0, 0.05) var lock_attack_spacing := 1.1
@export_range(1.0, 4.0, 0.05) var lock_warp_max := 1.8

@export_group("Defense")
@export_range(10.0, 1000.0, 5.0) var hp_max := 100.0
## Guard (hold): blocks hits from within this arc in front (deg, total).
@export_range(30.0, 360.0, 5.0) var guard_arc := 140.0
## Stamina regen multiplier while guarding.
@export_range(0.0, 1.0, 0.05) var guard_regen_scale := 0.2
## Share of a blocked hit's damage the guard stops (the rest is chip damage).
@export_range(0.0, 1.0, 0.05) var block_absorb := 0.7
## Push back on a block (m/s, braked at the flinch rate).
@export_range(0.0, 6.0, 0.1) var block_push := 1.6
## Perfect guard (deflect): a hit within `window` s of the guard press is
## deflected (no damage, no stamina, the attacker staggers). Each press within
## `spam_reset` s of the last shrinks the window by `spam_step`, to `floor`.
@export_range(0.0, 0.5, 0.005) var perfect_guard_window := 0.2
@export_range(0.0, 0.3, 0.005) var perfect_guard_floor := 0.067
@export_range(0.0, 0.2, 0.005) var perfect_guard_spam_step := 0.045
@export_range(0.0, 2.0, 0.05) var perfect_guard_spam_reset := 0.5
## Getting hit: light hits flinch (data/actions/flinch.tres), heavy ones knock
## down (knockdown.tres). Push on a flinch (m/s, braked by the action).
@export_range(0.0, 6.0, 0.1) var flinch_push := 2.0
## Combo escape: the Nth hit in a row (each landing during the previous hit
## reaction) makes its reaction invulnerable, so no string locks you forever.
@export_range(2, 10, 1) var combo_escape_hits := 3
## Flasks per life and HP each restores (heal.tres times the drink).
@export_range(0, 20, 1) var flask_count := 4
@export_range(0.0, 500.0, 5.0) var flask_heal := 45.0
## Death: ragdoll push along the killing blow (m/s on the torso), then
## respawn at the start after `respawn_time` s.
@export_range(0.0, 10.0, 0.1) var ragdoll_push := 3.0
@export_range(0.5, 15.0, 0.5) var respawn_time := 4.0

@export_group("Animation")
@export var idle_clip := &"ual2/Idle_Shield"
@export var walk_clip := &"ual1/Walk"
## Softened jog (half the bounce, 1.75 m steps; see 05-ual-source-catalog.md).
@export var run_clip := &"custom/Jog_Fwd_Soft"
@export var sprint_clip := &"ual1/Sprint"
## Banked jog clips, blended in by turn rate at run speed and above.
@export var run_lean_left_clip := &"custom/Jog_Fwd_LeanL_Soft"
@export var run_lean_right_clip := &"custom/Jog_Fwd_LeanR_Soft"
## Turn rate (rad/s) that gives full lean.
@export_range(0.5, 10.0, 0.1) var lean_turn_rate := 3.0
## Lean smoothing time constant (s): larger = lazier, longer lean.
@export_range(0.01, 0.5, 0.01) var lean_smoothing := 0.12
## Locked-on strafe rings (8 directions each; blend points are placed by each
## clip's measured root direction, so the order doesn't matter).
@export var lock_walk_clips: Array[StringName] = [&"ual2/Walk_Fwd", &"ual2/Walk_Fwd_L",
	&"ual2/Walk_L", &"ual2/Walk_Bwd_L", &"ual2/Walk_Bwd", &"ual2/Walk_Bwd_R", &"ual2/Walk_R",
	&"ual2/Walk_Fwd_R"]
@export var lock_jog_clips: Array[StringName] = [&"custom/Jog_Fwd_Soft", &"ual1/Jog_Fwd_L",
	&"ual1/Jog_Left", &"ual1/Jog_Bwd_L", &"ual1/Jog_Bwd", &"ual1/Jog_Bwd_R", &"ual1/Jog_Right",
	&"ual1/Jog_Fwd_R"]
## Guard pose: `guard_clip` held at `guard_hold_time` (clip time) on the
## upper body (spine_02 up), raised by playing the clip from `guard_raise_from`
## at `guard_raise_speed`. A block knocks it to `guard_recoil_time` and it
## plays back to the hold.
@export var guard_clip := &"ual2/Sword_Block"
@export_range(0.0, 1.2, 0.01) var guard_hold_time := 0.22
@export_range(0.0, 1.2, 0.01) var guard_raise_from := 0.0
@export_range(0.0, 1.2, 0.01) var guard_recoil_time := 0.4
@export_range(0.2, 5.0, 0.1) var guard_raise_speed := 2.0
## Guard layer fade in / out (s).
@export_range(0.01, 0.5, 0.01) var guard_fade := 0.08
## Cross-fade between free and strafe locomotion (time constant, s).
@export_range(0.01, 0.5, 0.01) var strafe_fade := 0.12
## Cross-fade into locomotion after an action (s).
@export_range(0.0, 0.5, 0.01) var loco_fade := 0.2
