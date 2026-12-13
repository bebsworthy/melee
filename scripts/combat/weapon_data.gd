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

@export_group("Carry")
## The wrist bend (hand bone local, euler deg) that keeps the blade off the
## head and out of the floor in the roll (actions' `ActionData.carry` weight);
## locomotion bends it by carry_run at run speed and above (MEL-mcgf).
@export var carry_wrist := Vector3.ZERO
@export_range(0.0, 1.0, 0.05) var carry_run := 0.0
## Seconds to bend in or out.
@export_range(0.01, 0.5, 0.01) var carry_fade := 0.1

@export_group("Attack")
## What the weapon does to every attack made with it (not to a shield's
## strikes): × the action's `damage`, criticals too.
@export_range(0.2, 3.0, 0.05) var damage_scale := 1.0
## × its `stance_damage`, and the `block_stamina` a blocked hit costs.
@export_range(0.2, 3.0, 0.05) var impact_scale := 1.0
## × its `stamina_cost` (the player's; not rolls or jumps).
@export_range(0.2, 3.0, 0.05) var stamina_scale := 1.0

@export_group("Combat")
## A shield's guard (Phase 15): absorb, stability, parry, weight, sounds;
## replaces the stance's while it is in the hand. Null for weapons that
## don't guard on their own.
@export var guard: GuardData
## The action the skill button (L2 / E) starts while this is in the hand
## (the left hand's first: the shield bash); empty = none.
@export var skill := &""
## The line a shield strikes with (the bash), a polyline over its face: x
## across, y up from Socket_Face, m. Empty for weapons.
@export var strike_line := PackedVector2Array()


## Grip to tip of the arming sword (m): the length the attacks' distances
## (`lock_attack_spacing`, `strike_spacing`, `HollowAct.reach`) are tuned for.
const BASE_REACH := 0.873

var _reach := -1.0


## Grip to tip (m), measured once from the model's sockets: on `m`, an
## instance of `scene`, or on a temporary one. BASE_REACH without them.
func reach(m: Node3D = null) -> float:
	if _reach >= 0.0:
		return _reach
	_reach = BASE_REACH
	var root: Node3D = m if m != null else scene.instantiate()
	var n := root.get_node_or_null(node)
	if n != null and n.has_node(^"Socket_Grip") and n.has_node(^"Socket_Tip"):
		_reach = (n.get_node(^"Socket_Grip") as Node3D).position.distance_to(
			(n.get_node(^"Socket_Tip") as Node3D).position)
	if m == null:
		root.free()
	return _reach


## The action as made with this weapon: a copy with its scales in it (the
## frame-data sheet). Hits use the same numbers (`HitEvent.from_attack`).
func applied(a: ActionData) -> ActionData:
	var out: ActionData = a.duplicate()
	out.damage = a.damage * of(self, a, &"damage_scale")
	out.stance_damage = a.stance_damage * of(self, a, &"impact_scale")
	out.block_stamina = a.block_stamina * of(self, a, &"impact_scale")
	out.stamina_cost = a.stamina_cost * stamina_of(self, a)
	return out


## Scale `prop` of weapon `w` on action `a`: 1 with no weapon, and for a
## shield's strike.
static func of(w: WeaponData, a: ActionData, prop: StringName) -> float:
	return w.get(prop) if w != null and not a.strike_shield else 1.0


## × the action's stamina cost: attacks only.
static func stamina_of(w: WeaponData, a: ActionData) -> float:
	return of(w, a, &"stamina_scale") if a.hitbox_end > a.hitbox_start else 1.0


func hand_bone() -> StringName:
	if bone != &"":
		return bone
	return &"hand_r" if hand == Hand.RIGHT else &"hand_l"
