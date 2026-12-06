## Critical-attack geometry (Phase 9): whether a light press from here is a
## riposte, a backstab or nothing. Pure (unit tested): positions and flat
## facing vectors in, a Kind out. Line of sight is the Player's job (physics).
##
## Riposte: the victim is crit_open, the player stands within
## riposte_front_angle of its front and riposte_range. Backstab: the victim's
## back is exposed (`back_ok`: not tracking in an attack), the player stands
## within backstab_back_angle of its back and backstab_range. Both: the player
## faces the victim within facing_angle, and the heights differ by at most
## height_band. The riposte wins when both pass.
class_name CritRules
extends RefCounted

enum Kind { NONE, RIPOSTE, BACKSTAB }


static func check(att_pos: Vector3, att_fwd: Vector3, vic_pos: Vector3, vic_fwd: Vector3,
		crit_open: bool, back_ok: bool, t: CritTuning) -> Kind:
	var m := measure(att_pos, att_fwd, vic_pos, vic_fwd)
	if m.height > t.height_band or m.facing > t.facing_angle:
		return Kind.NONE
	if crit_open and m.dist <= t.riposte_range and m.front <= t.riposte_front_angle:
		return Kind.RIPOSTE
	if back_ok and m.dist <= t.backstab_range and 180.0 - m.front <= t.backstab_back_angle:
		return Kind.BACKSTAB
	return Kind.NONE


## {dist: flat distance (m), height: |Δy| (m), front: angle (deg) between the
## victim's front and the attacker (0 = right in front, 180 = right behind),
## facing: angle (deg) between the attacker's facing and the victim}.
static func measure(att_pos: Vector3, att_fwd: Vector3, vic_pos: Vector3, vic_fwd: Vector3) -> Dictionary:
	var to_att := _flat(att_pos - vic_pos)
	var f := _flat(vic_fwd).normalized()
	var a := _flat(att_fwd).normalized()
	var dist := to_att.length()
	var front := 0.0
	var facing := 0.0
	if dist > 0.01:
		front = rad_to_deg(f.angle_to(to_att))
		facing = rad_to_deg(a.angle_to(-to_att))
	return {"dist": dist, "height": absf(att_pos.y - vic_pos.y), "front": front, "facing": facing}


## Where the attacker stands for `kind`: `offset` m in front of the victim
## (riposte) or behind it (backstab), facing it. Returns [position, yaw].
static func sync_spot(kind: Kind, vic_pos: Vector3, vic_fwd: Vector3, offset: float) -> Array:
	var f := _flat(vic_fwd).normalized()
	var side := 1.0 if kind == Kind.RIPOSTE else -1.0
	var pos := vic_pos + f * offset * side
	var look := -f * side  # attacker → victim
	return [Vector3(pos.x, vic_pos.y, pos.z), atan2(look.x, look.z)]


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
