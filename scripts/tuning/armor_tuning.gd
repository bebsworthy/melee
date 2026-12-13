## Armor stat values (MEL-wejt, docs/design/08-armor-spec.md §6): equip load
## tiers and the player's base poise. Live copy: data/tuning/armor_tuning.tres.
class_name ArmorTuning
extends Resource

@export_group("Equip load")
## Σ armor weight / this = the load (1.0 = 100%).
@export_range(10.0, 200.0, 1.0) var equip_load_max := 60.0
## Load below these is light / medium / heavy; at or over the last, overloaded.
@export_range(0.0, 1.0, 0.01) var light_below := 0.3
@export_range(0.0, 1.0, 0.01) var medium_below := 0.7
@export_range(0.0, 2.0, 0.01) var heavy_below := 1.0
## Per tier (light, medium, heavy, overloaded): stamina regen ×.
@export var regen_scale := PackedFloat32Array([1.05, 1.0, 0.9, 0.8])
## Stamina cost of moving (roll, backstep, sprint) ×.
@export var move_cost_scale := PackedFloat32Array([0.9, 1.0, 1.15, 1.3])
## Roll and backstep clock ×; overloaded can't roll (backstep only).
@export var roll_speed := PackedFloat32Array([1.0, 1.0, 0.85, 0.85])

@export_group("Poise")
## The player's poise with no armor (0: every unguarded hit reacts).
@export_range(0.0, 100.0, 1.0) var player_poise_base := 0.0
@export_range(0.0, 10.0, 0.1) var poise_regen_delay := 2.0

@export_group("Forced stagger")
## A forced stagger (ActionData.stagger: the shield bash) goes through poise,
## but armor shortens it: its time × (1 − armor poise / stagger_poise), none
## at all from this much poise up.
@export_range(1.0, 200.0, 1.0) var stagger_poise := 80.0
## × this during hyperarmor.
@export_range(0.0, 1.0, 0.05) var stagger_hyper_scale := 0.3
## Shorter than this (s), it doesn't stagger: an ordinary hit (poise, hyperarmor).
@export_range(0.0, 1.0, 0.05) var stagger_min := 0.2
