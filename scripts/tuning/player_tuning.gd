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
## Holding roll/sprint longer than this sprints; a shorter press is a roll (Phase 3).
@export_range(0.05, 0.6, 0.01) var sprint_hold_time := 0.2

@export_group("Stamina")
@export_range(10.0, 300.0, 1.0) var stamina_max := 100.0
@export_range(0.0, 200.0, 1.0) var stamina_regen := 45.0
@export_range(0.0, 2.0, 0.05) var stamina_regen_delay := 0.4
## Lowest stamina after a one-off cost, as a fraction of max (negative = debt).
@export_range(-1.0, 0.0, 0.05) var stamina_floor := -0.6
## Sprint drain per second.
@export_range(0.0, 60.0, 0.5) var sprint_cost := 10.0

@export_group("Sprint stop")
## Letting go of the stick above (run + sprint) / 2 skids: braking at this rate
## (m/s²) while this clip plays (empty = no clip, braking only).
@export var sprint_stop_clip := &"ual1/Sprint_Exit"
@export_range(2.0, 60.0, 0.5) var sprint_stop_decel := 18.0
## Letting go of the stick within this long (s) after the sprint ended (button
## released first) still skids.
@export_range(0.0, 0.6, 0.01) var sprint_stop_grace := 0.25
## Playback rate of the stop clip.
@export_range(0.5, 2.0, 0.05) var sprint_stop_clip_speed := 1.3
## The stick can cancel the skid back into movement after this long (s).
@export_range(0.0, 1.5, 0.01) var sprint_stop_cancel_time := 0.4
## Without input, the skid returns to idle after this long (s).
@export_range(0.2, 2.0, 0.01) var sprint_stop_length := 1.1
@export_range(0.0, 0.5, 0.01) var sprint_stop_fade_in := 0.1
@export_range(0.0, 0.8, 0.01) var sprint_stop_fade_out := 0.25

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
## Cross-fade into locomotion after an action (s).
@export_range(0.0, 0.5, 0.01) var loco_fade := 0.2
