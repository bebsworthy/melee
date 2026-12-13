## What a character carries and wears (MEL-wzrk, docs/design/09-paladin-spec.md
## §2): puts its loadout's weapons in the hands, the rest on the back and its
## armor on the model, and adds up the armor's stats. The player and every
## enemy have one, so any gear works on any of them.
class_name Equipment
extends RefCounted

var model: CharacterModel
## The actor's own copy (cycling and `set_armor` don't touch the data file).
var loadout := Loadout.new()
## What the worn armor adds up to.
var stats := ArmorRules.Stats.new()
var tuning: ArmorTuning


func setup(m: CharacterModel, lo: Loadout, t: ArmorTuning) -> void:
	model = m
	tuning = t
	set_loadout(lo)


## Takes off everything carried and puts on `lo` (null = nothing at all).
func set_loadout(lo: Loadout) -> void:
	for w in loadout.worn():
		model.wear(w, false)
	loadout = lo.duplicate() if lo != null else Loadout.new()
	for hand: WeaponData.Hand in [WeaponData.Hand.RIGHT, WeaponData.Hand.LEFT]:
		var w := loadout.held(hand)
		if w != (model.right_weapon if hand == WeaponData.Hand.RIGHT else model.left_weapon):
			model.equip(w, hand)
	for w in loadout.worn():
		model.wear(w)
	set_armor(loadout.armor)


## Wears these pieces and nothing else ([] = bare).
func set_armor(pieces: Array[ArmorData]) -> void:
	for slot: StringName in model.armor.keys():
		model.undress(slot)
	loadout.armor = pieces.duplicate()
	for a in loadout.armor:
		if a != null and a.scene != null:
			model.dress_piece(a)
	update_stats()


## The worn pieces' stats with the current ArmorTuning (also after an F4 edit).
func update_stats() -> void:
	stats = ArmorRules.stats(loadout.armor, tuning)


## `hand` takes its next item; the old one goes on the back.
func cycle(hand: WeaponData.Hand) -> void:
	var old := loadout.held(hand)
	var now := loadout.cycle(hand)
	model.equip(now, hand)
	model.wear(old)
	model.wear(now, false)


## What gets through the armor of a hit's damage (after the guard).
func through(damage: float) -> float:
	return damage * (1.0 - stats.absorb)


## A forced stagger of `base` s, after the armor (ArmorRules.stagger); 0 = none.
func stagger(base: float, hyper: bool) -> float:
	return ArmorRules.stagger(base, stats.poise, hyper, tuning)
