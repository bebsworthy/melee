## One armor piece (MEL-wejt, docs/design/08-armor-spec.md): its model and
## slot. Characters put it on through `CharacterModel.dress`, from their
## `Loadout.armor`. Stats add up through `ArmorRules`; body regions come later.
class_name ArmorData
extends Resource

## UNDER is the undersuit (worn under the four slots of the spec).
enum Slot { HEAD, CHEST, ARMS, LEGS, UNDER }

@export var id := &""
@export var slot := Slot.CHEST
## The model (a .glb from tools/blender/armor_export.py): a skeleton plus one
## skinned mesh "Skinned".
@export var scene: PackedScene
## Hides the whole body mesh (stands in for BodyRegions until they exist).
@export var hides_body := false

@export_group("Stats")
## Physical damage it stops, 0–1; pieces multiply (`ArmorRules.absorb`).
@export_range(0.0, 0.9, 0.01) var absorb := 0.0
## Added to the wearer's flinch poise.
@export_range(0.0, 100.0, 1.0) var poise := 0.0
## Added to the equip load (÷ `ArmorTuning.equip_load_max`).
@export_range(0.0, 50.0, 0.5) var weight := 0.0
