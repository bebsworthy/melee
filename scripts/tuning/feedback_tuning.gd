## Hit feedback by tier (light / heavy): hitstop, camera shake, rumble, spark
## and sound. Defaults from docs/design/01-minimum-moveset.md §4; live copy
## data/tuning/feedback_tuning.tres (tuning panel, F4).
class_name FeedbackTuning
extends Resource

@export_group("Hitstop (attacker and victim freeze, s)")
@export_range(0.0, 0.4, 0.005) var light_hitstop := 0.05
@export_range(0.0, 0.4, 0.005) var heavy_hitstop := 0.1
@export_range(0.0, 0.5, 0.005) var hitstop_cap := 0.333

@export_group("Camera shake")
## Peak offset (m); 0 = none.
@export_range(0.0, 0.3, 0.005) var light_shake := 0.0
@export_range(0.0, 0.3, 0.005) var heavy_shake := 0.06
@export_range(0.0, 1.0, 0.01) var shake_time := 0.2
@export_range(5.0, 60.0, 1.0) var shake_frequency := 28.0

@export_group("Rumble (0..1 weak / strong motor, s)")
@export_range(0.0, 1.0, 0.05) var light_rumble_weak := 0.5
@export_range(0.0, 1.0, 0.05) var light_rumble_strong := 0.0
@export_range(0.0, 0.5, 0.01) var light_rumble_time := 0.06
@export_range(0.0, 1.0, 0.05) var heavy_rumble_weak := 0.6
@export_range(0.0, 1.0, 0.05) var heavy_rumble_strong := 1.0
@export_range(0.0, 0.5, 0.01) var heavy_rumble_time := 0.15

@export_group("Guard (block / deflect)")
## Blocks and deflects freeze both sides too; a guard break freezes as a heavy
## hit and shakes harder.
@export_range(0.0, 0.4, 0.005) var block_hitstop := 0.06
@export_range(0.0, 0.4, 0.005) var deflect_hitstop := 0.12
@export_range(0.0, 0.3, 0.005) var deflect_shake := 0.03
@export_range(0.0, 0.3, 0.005) var guard_break_shake := 0.1
