## What an actor carries (Phase 14): the weapons each hand cycles through
## (d-pad left / right) and which one is held. A null slot is an empty hand.
## Items not in a hand are worn (the shield on the back).
## The actor keeps its own copy (`duplicate()`), so cycling doesn't touch the
## data file.
class_name Loadout
extends Resource

## Shown on F1.
@export var id := &""
@export var right: Array[WeaponData] = []
@export var left: Array[WeaponData] = []
@export var right_index := 0
@export var left_index := 0
## Armor worn (MEL-wejt), at most one piece per slot; not cycled in game.
@export var armor: Array[ArmorData] = []


func held(hand: WeaponData.Hand) -> WeaponData:
	var slots := _slots(hand)
	return slots[_index(hand)] if not slots.is_empty() else null


## The item a cycle of `hand` would hold next (null = empty), or the held one
## if the hand has a single slot.
func peek(hand: WeaponData.Hand) -> WeaponData:
	var slots := _slots(hand)
	if slots.is_empty():
		return null
	return slots[(_index(hand) + 1) % slots.size()]


## A cycle would change what `hand` holds.
func can_cycle(hand: WeaponData.Hand) -> bool:
	return peek(hand) != held(hand)


## Moves `hand` to its next slot; returns what it now holds.
func cycle(hand: WeaponData.Hand) -> WeaponData:
	var slots := _slots(hand)
	if slots.is_empty():
		return null
	var i := (_index(hand) + 1) % slots.size()
	if hand == WeaponData.Hand.RIGHT:
		right_index = i
	else:
		left_index = i
	return slots[i]


## Every carried item not in a hand (worn on the body).
func worn() -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	for hand in [WeaponData.Hand.RIGHT, WeaponData.Hand.LEFT]:
		for w in _slots(hand):
			if w != null and w != held(hand) and not out.has(w):
				out.append(w)
	return out


## Type of what `hand` holds (&"" empty).
func held_type(hand: WeaponData.Hand) -> StringName:
	var w := held(hand)
	return w.type if w != null else &""


func stance() -> StanceData:
	return StanceData.pick(held_type(WeaponData.Hand.RIGHT), held_type(WeaponData.Hand.LEFT))


func _slots(hand: WeaponData.Hand) -> Array[WeaponData]:
	return right if hand == WeaponData.Hand.RIGHT else left


func _index(hand: WeaponData.Hand) -> int:
	var slots := _slots(hand)
	var i := right_index if hand == WeaponData.Hand.RIGHT else left_index
	return clampi(i, 0, slots.size() - 1)
