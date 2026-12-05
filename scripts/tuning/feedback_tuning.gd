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

@export_group("Spark and sound")
@export_range(0.0, 64.0, 1.0) var light_spark_count := 14.0
@export_range(0.0, 64.0, 1.0) var heavy_spark_count := 28.0
@export_range(0.5, 10.0, 0.1) var spark_speed := 4.0
@export_range(-40.0, 6.0, 0.5) var sfx_volume_db := -6.0
@export_range(0.3, 2.0, 0.05) var light_pitch := 1.25
@export_range(0.3, 2.0, 0.05) var heavy_pitch := 0.8

@export_group("Guard (block / deflect)")
## Blocks and deflects freeze both sides too; a guard break plays as a heavy hit.
@export_range(0.0, 0.4, 0.005) var block_hitstop := 0.06
@export_range(0.0, 0.4, 0.005) var deflect_hitstop := 0.12
@export_range(0.0, 64.0, 1.0) var block_spark_count := 18.0
@export_range(0.0, 96.0, 1.0) var deflect_spark_count := 48.0
## Metal-on-metal: a higher pitch than flesh hits, highest for a deflect.
@export_range(0.3, 4.0, 0.05) var block_pitch := 1.8
@export_range(0.3, 4.0, 0.05) var deflect_pitch := 2.6
@export_range(0.0, 0.3, 0.005) var deflect_shake := 0.03
