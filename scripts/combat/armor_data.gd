## One armor piece (MEL-wejt, docs/design/08-armor-spec.md): its model and
## slot. Characters put it on through `CharacterModel.dress`, from their
## `Loadout.armor`. Stats (absorb, poise, weight) and body regions come later.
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
