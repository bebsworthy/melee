## Player movement, stamina and locomotion-animation feel values.
## Defaults come from docs/design/01-minimum-moveset.md §4; the live copy is
## data/tuning/player_tuning.tres (edited in-game with the tuning panel, F4 / Menu).
class_name PlayerTuning
extends Resource

@export_group("Movement")
## Ground speeds (m/s).
@export_range(0.5, 4.0, 0.05) var walk_speed := 1.8
@export_range(2.0, 8.0, 0.05) var run_speed := 5.0
@export_range(3.0, 10.0, 0.05) var sprint_speed := 7.0
## Stick tilt below this walks; above it runs.
@export_range(0.1, 0.9, 0.01) var walk_threshold := 0.5
## Seconds from standstill to run speed / from run speed to standstill.
@export_range(0.01, 1.0, 0.01) var accel_time := 0.2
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

@export_group("Animation")
@export var idle_clip := &"ual2/Idle_Shield"
@export var walk_clip := &"ual1/Walk"
@export var run_clip := &"ual1/Jog_Fwd"
@export var sprint_clip := &"ual1/Sprint"
## Banked jog clips, blended in by turn rate at run speed and above.
@export var run_lean_left_clip := &"ual1/Jog_Fwd_LeanL"
@export var run_lean_right_clip := &"ual1/Jog_Fwd_LeanR"
## Turn rate (rad/s) that gives full lean.
@export_range(0.5, 10.0, 0.1) var lean_turn_rate := 3.0
## Lean smoothing time constant (s): larger = lazier, longer lean.
@export_range(0.01, 0.5, 0.01) var lean_smoothing := 0.12
## Cross-fade into locomotion after an action (s).
@export_range(0.0, 0.5, 0.01) var loco_fade := 0.2
