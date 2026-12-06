## Combat effects (Phase 11, data/tuning/vfx_tuning.tres): pooled particle
## bursts by outcome, the deflect star and light, rings, dust and the weapon
## trail. Never a flash on the body.
class_name VfxTuning
extends Resource

@export_group("Blood (flesh hits)")
## Dark-red droplets along the hit; heavies × blood_heavy_mult.
@export_range(0, 64, 1) var blood_count := 16
@export_range(1.0, 4.0, 0.1) var blood_heavy_mult := 2.0
@export_range(0.05, 1.5, 0.05) var blood_life := 0.4
@export_range(0.0, 10.0, 0.1) var blood_speed := 2.5
@export var blood_color := Color(0.32, 0.02, 0.03)

@export_group("Sparks")
@export_range(0, 64, 1) var block_sparks := 9
@export_range(0.05, 1.0, 0.01) var block_spark_life := 0.2
@export_range(0, 96, 1) var deflect_sparks := 32
@export_range(0.05, 1.0, 0.01) var deflect_spark_life := 0.3
@export_range(0.5, 15.0, 0.1) var spark_speed := 5.0

@export_group("Deflect star and light")
## A star billboard growing star_from → star_to m over star_grow s, then
## fading over star_fade s; an omni light pulse.
@export_range(0.1, 3.0, 0.05) var star_from := 0.5
@export_range(0.1, 4.0, 0.05) var star_to := 1.2
@export_range(0.01, 0.5, 0.01) var star_grow := 0.08
@export_range(0.01, 0.5, 0.01) var star_fade := 0.12
@export_range(0.0, 10.0, 0.5) var light_range := 3.0
@export_range(0.0, 20.0, 0.5) var light_energy := 6.0
@export_range(0.01, 0.5, 0.01) var light_time := 0.1
@export var deflect_color := Color(1.0, 0.86, 0.55)

@export_group("Guard break")
## A ring at the chest growing ring_from → ring_to m over ring_time s, dust.
@export_range(0.05, 2.0, 0.05) var ring_from := 0.3
@export_range(0.1, 4.0, 0.05) var ring_to := 1.6
@export_range(0.05, 1.0, 0.01) var ring_time := 0.25
@export_range(0, 64, 1) var guard_break_dust := 14

@export_group("Dust")
@export_range(0, 32, 1) var step_dust := 3
@export_range(0, 48, 1) var roll_dust := 10
@export_range(0, 64, 1) var fall_dust := 18
## A ground ring on body falls (m, s).
@export_range(0.1, 4.0, 0.05) var fall_ring := 1.4
@export_range(0.05, 1.0, 0.01) var fall_ring_time := 0.3
@export var dust_color := Color(0.62, 0.6, 0.56, 0.55)

@export_group("Heal")
@export_range(0, 64, 1) var heal_motes := 24
@export var heal_color := Color(0.85, 1.0, 0.7, 0.8)

@export_group("Weapon trail")
## Ribbon from blade base to tip: lifetime by tier (s), starting alpha,
## Catmull-Rom subdivisions per sample, and how early before the hitbox
## (action time, s) it starts.
@export_range(0.02, 0.5, 0.01) var trail_light := 0.12
@export_range(0.02, 0.5, 0.01) var trail_heavy := 0.2
@export_range(0.0, 1.0, 0.05) var trail_alpha := 0.45
## The base edge's alpha as a share of the tip's.
@export_range(0.0, 1.0, 0.05) var trail_base_alpha := 0.15
@export_range(1, 8, 1) var trail_subdiv := 4
@export_range(0.0, 0.3, 0.01) var trail_lead := 0.08
@export var trail_color := Color(0.92, 0.95, 1.0)
