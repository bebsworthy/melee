## Debug combat log (logs/combat.log, git-ignored, rewritten each run).
## One numbered entry per attack, also shown on the overlay, so a swing that
## "went through" can be looked up: the start state (positions, distance,
## angle, dummy state), then at the end of the hitbox window either the hit or
## MISS with the blade's closest approach to each hurtbox capsule (geometry,
## independent of the physics rays). Closest approach <= 0 on a MISS means the
## blade did pass through the capsule and the ray sweep failed to see it.
## After each hit, what it did to the victim ("#12 light_a → Paladin: BLOCKED
## 0 damage, 5 stance, blocked (guard 38) (hp …)"); every hit the player takes
## ("took …", Player.take_hit) with its reaction and what the player was doing.
## Every line after the header starts with the game clock: "[ 123.45] ".
class_name CombatLog
extends RefCounted

const PATH := "res://logs/combat.log"
## Scripted runs (smoke, hit grid) log here so they never clobber a play log.
const SCRIPTED_PATH := "res://logs/combat_scripted.log"

var count := 0
## Last result line, for the overlay.
var last := ""
var _f: FileAccess
var _attack := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var scripted := "--smoke" in args or "--hitgrid" in args
	var abs_path := ProjectSettings.globalize_path(SCRIPTED_PATH if scripted else PATH)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	_f = FileAccess.open(abs_path, FileAccess.WRITE)
	_write("# combat log %s" % Time.get_datetime_string_from_system(), false)


func attack_started(player: Node3D, action: ActionData) -> void:
	count += 1
	_attack = {"n": count, "id": action.id, "closest": INF, "closest_t": 0.0, "closest_name": "",
		"hit": false, "samples": 0}
	var line := "#%d %s start  t=%.2fs  player %s yaw %.0f°" % [count, action.id,
		Time.get_ticks_msec() / 1000.0, _v(player.global_position), rad_to_deg(player.rotation.y)]
	for hb in _hurtboxes(player):
		var actor := hb.actor as Node3D
		var to := actor.global_position - player.global_position
		to.y = 0.0
		var fwd := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
		line += "  | %s at %s dist %.2f m angle %+.0f°" % [actor.name, _v(actor.global_position),
			to.length(), rad_to_deg(fwd.signed_angle_to(to, Vector3.UP))]
		if actor.has_method("debug_state"):
			line += " (%s)" % actor.debug_state()
	_write(line)
	last = "#%d %s ..." % [count, action.id]


## One hitbox tick: tracks the weapon line's closest approach (arm + blade
## polyline, see CharacterModel.weapon_line; the shield's face for the bash:
## "hand" is its second point, "tip" its last) to every other hurtbox.
func sample(player: Node3D, blade: PackedVector3Array, t: float) -> void:
	if _attack.is_empty():
		return
	_attack.samples += 1
	for hb in _hurtboxes(player):
		if hb.actor == player:  # its own capsule (the shield bash's line starts inside it)
			continue
		var d := _blade_to_capsule(blade, hb)
		if d < _attack.closest:
			_attack.closest = d
			_attack.closest_t = t
			_attack.closest_name = hb.actor.name
			var inv := player.global_transform.affine_inverse()
			_attack.closest_at = "player %s yaw %.0f°; hand local %s, tip local %s, target local %s" % [
				_v(player.global_position), rad_to_deg(player.rotation.y), _v(inv * blade[1]),
				_v(inv * blade[blade.size() - 1]), _v(inv * hb.actor.global_position)]


func hit(t: float, victim: Node, position: Vector3) -> void:
	if _attack.is_empty():
		return
	_attack.hit = true
	_write("#%d %s HIT %s at t=%.2f, contact %s" % [_attack.n, _attack.id, victim.name, t, _v(position)])
	last = "#%d %s HIT" % [_attack.n, _attack.id]


## What a landed hit did to `victim` (after its take_hit; `hp0` / `stance0`
## before): the result, HP and stance lost, its reaction (HitEvent.reaction)
## and its state after.
func outcome(ev: HitEvent, victim: Node, hp0: float, stance0: float) -> void:
	if victim == null or ev.action == null:
		return
	var hp1: Variant = victim.get(&"hp")
	var stance1: Variant = victim.get(&"stance")
	var line := "#%d %s → %s: %s" % [_attack.get("n", count), ev.action.id, victim.name,
		HitEvent.Result.keys()[ev.result]]
	if hp1 is float:
		line += " %.0f damage" % (hp0 - hp1)
	if stance1 is float:
		line += ", %.0f stance" % maxf(stance0 - stance1, 0.0)
	if ev.stance_break:
		line += ", STANCE BREAK"
	if ev.reaction != "":
		line += ", " + ev.reaction
	if victim.has_method(&"debug_state"):
		line += " (%s)" % victim.call(&"debug_state")
	_write(line)


## Hitbox window closed (or the action ended / was cancelled).
func window_closed(t: float) -> void:
	if _attack.is_empty() or _attack.hit:
		_attack = {}
		return
	if _attack.samples == 0:
		_write("#%d %s ended at t=%.2f before its hitbox opened" % [_attack.n, _attack.id, t])
		last = "#%d %s cancelled" % [_attack.n, _attack.id]
	else:
		var verdict := "blade passed THROUGH the capsule: sweep missed it" if _attack.closest <= 0.0 \
				else "out of reach"
		_write("#%d %s MISS (%d ticks): closest %.2f m to %s at t=%.2f (%s), %s" % [_attack.n,
			_attack.id, _attack.samples, _attack.closest, _attack.closest_name, _attack.closest_t,
			_attack.get("closest_at", ""), verdict])
		last = "#%d %s MISS (closest %.2f m)" % [_attack.n, _attack.id, _attack.closest]
	_attack = {}


func note(text: String) -> void:
	_write(text)


func _write(line: String, stamp := true) -> void:
	if _f != null:
		_f.store_line("[%7.2f] %s" % [Time.get_ticks_msec() / 1000.0, line] if stamp else line)
		_f.flush()


static func _hurtboxes(from: Node) -> Array[Hurtbox]:
	var out: Array[Hurtbox] = []
	for n in from.get_tree().get_nodes_in_group(&"hurtbox"):
		if n is Hurtbox and n.actor != null:
			out.append(n)
	return out


## Distance from the weapon polyline to a hurtbox's capsule surface (< 0 = inside).
static func _blade_to_capsule(line: PackedVector3Array, hb: Hurtbox) -> float:
	var best := INF
	for c in hb.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			var cs := c as CollisionShape3D
			var cap := cs.shape as CapsuleShape3D
			var half := cap.height * 0.5 - cap.radius
			var up := cs.global_basis.y.normalized()
			var a := cs.global_position - up * half
			var b := cs.global_position + up * half
			for i in line.size() - 1:
				var pts := Geometry3D.get_closest_points_between_segments(line[i], line[i + 1], a, b)
				best = minf(best, pts[0].distance_to(pts[1]) - cap.radius)
	return best


static func _v(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]
