## A stance: how the body stands, guards and blocks with what its hands hold
## (Phase 14, docs/design/07-m3-spec.md §2). The weapon decides the stance:
## `pick(right, left)` finds data/stances/<right type>_<left type>.tres, else
## <right type>.tres (the free hand doesn't matter), else sword.tres. Adding a
## weapon style means adding a stance file, not code.
class_name StanceData
extends Resource

const DIR := "res://data/stances"
const FALLBACK := &"sword"

@export var id := &""

@export_group("Idle")
@export var idle_clip := &"ual2/Idle_Shield"
## Plays the idle forward then backward (for clips that aren't loops).
@export var idle_pingpong := false

@export_group("Arm layer")
## The upper-body pose held over locomotion and actions (the shield arm
## relaxed at the side), from `arm_from` down, frozen at `arm_time`. Empty = none: the
## clips' own arm swing.
@export var arm_clip := &""
@export_range(0.0, 3.0, 0.01) var arm_time := 0.0
@export var arm_from := &"clavicle_l"
@export_range(0.0, 1.0, 0.05) var arm_weight := 1.0
## The hand from `grip_from` down, held at `grip_clip`'s `grip_time` whenever
## the stance is on (over the arm and tuck layers): the fist the shield was
## fitted to, so no arm pose bends the hand through the board. Empty = none.
@export var grip_clip := &""
@export_range(0.0, 3.0, 0.01) var grip_time := 0.0
@export var grip_from := &"hand_l"
## The arm drawn in front (from `arm_from` down), for actions with
## `ActionData.arm_tuck` (the roll: the shield tucked rather than reaching for
## the ground). Empty = none.
@export var tuck_clip := &""
@export_range(0.0, 3.0, 0.01) var tuck_time := 0.0
## Tuck layer fade in / out (s).
@export_range(0.01, 0.5, 0.01) var tuck_fade := 0.08

@export_group("Guard pose")
## `guard_clip` held at `guard_hold_time` (clip time) on the bones from
## `guard_from` down, raised by playing the clip from `guard_raise_from` at
## `guard_raise_speed`. A block knocks it to `guard_recoil_time` and it plays
## back to the hold.
@export var guard_clip := &"ual2/Sword_Block"
@export var guard_from := &"spine_02"
@export_range(0.0, 1.2, 0.01) var guard_hold_time := 0.22
@export_range(0.0, 1.2, 0.01) var guard_raise_from := 0.0
@export_range(0.0, 1.2, 0.01) var guard_recoil_time := 0.4
@export_range(0.2, 5.0, 0.1) var guard_raise_speed := 2.0
## Guard layer fade in / out (s).
@export_range(0.01, 0.5, 0.01) var guard_fade := 0.08

@export_group("Guard values")
## Blocks hits from within this arc in front (deg, total).
@export_range(30.0, 360.0, 5.0) var guard_arc := 140.0
## Stamina regen multiplier while guarding.
@export_range(0.0, 1.0, 0.05) var guard_regen_scale := 0.2
## The guard of a hand with no shield (null: `GuardData`'s defaults, a
## sword's). A held shield's own `WeaponData.guard` replaces it
## (`GuardData.held`).
@export var guard: GuardData

@export_group("Actions")
## The stance's own version of an action, by id (the version keeps the id):
## with a shield in the left hand, the sword hand drinks (`heal` →
## data/actions/variants/heal_sword_hand.tres).
@export var actions: Dictionary[StringName, ActionData] = {}

static var _cache := {}


## The stance for a right / left weapon type pair (&"" = empty hand).
static func pick(right: StringName, left: StringName) -> StanceData:
	var names: Array[String] = []
	if left != &"":
		names.append("%s_%s" % [right, left])
	if right != &"":
		names.append(String(right))
	names.append(String(FALLBACK))
	for n in names:
		var s := load_id(n)
		if s != null:
			return s
	return null


## data/stances/<id>.tres, or null.
static func load_id(id: String) -> StanceData:
	if not _cache.has(id):
		var path := DIR.path_join(id + ".tres")
		_cache[id] = load(path) as StanceData if ResourceLoader.exists(path) else null
	return _cache[id]
