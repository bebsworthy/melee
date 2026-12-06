## A weapon or shield a character can hold (Phase 13): its model, which hand,
## and how it sits in that hand. Characters attach them through
## `CharacterModel.equip`; stances (Phase 14) are chosen by `type`.
class_name WeaponData
extends Resource

enum Hand { RIGHT, LEFT }

@export var id := &""
## sword, shield; later fists, greatsword, polearm, hammer (docs/design/07-m3-spec.md).
@export var type := &"sword"
@export var hand := Hand.RIGHT
## The model (a .glb from tools/make_*.gd).
@export var scene: PackedScene
## The mesh node inside `scene` that holds the Socket_* markers.
@export var node := ^"Sword"
## The bone it attaches to when held; empty = the hand's bone. The shield is
## strapped to the forearm (lowerarm_l), so a bending wrist can't push the
## arm through it.
@export var bone := &""
## The model's transform in that bone's space (the sword's is fitted to the
## fist with `anim_viewer.tscn -- --grip=...`, the shield's to the forearm
## with `--shield-grip`).
@export var grip := Transform3D.IDENTITY
## Where it sits when worn on the back (Phase 14), in `back_bone`'s space.
@export var back_bone := &"spine_03"
@export var back := Transform3D.IDENTITY


func hand_bone() -> StringName:
	if bone != &"":
		return bone
	return &"hand_r" if hand == Hand.RIGHT else &"hand_l"
