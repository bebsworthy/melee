## Weapon hit detection: while a HITBOX window is open, each physics tick casts
## rays from the previous to the current position of each point of the weapon
## line (arm + blade polyline), plus rays along the line itself, against
## hurtboxes. Each target is hit once per window (swing). A target in
## i-frames isn't hit (and the swing can still catch it once they end).
class_name WeaponSweep
extends RefCounted

var mask := Hurtbox.LAYER
var active := false
var _prev := PackedVector3Array()
var _hit := {}
var _dodged := {}


## Starts a swing: forgets previous points and targets.
func begin() -> void:
	active = true
	_prev.clear()
	_hit.clear()
	_dodged.clear()


func end() -> void:
	active = false
	_prev.clear()


## `line`: the weapon polyline in world space (same point count every tick).
## Returns new hits as [{hurtbox: Hurtbox, position: Vector3}].
func sweep(space: PhysicsDirectSpaceState3D, line: PackedVector3Array,
		exclude: Array[RID] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var q := PhysicsRayQueryParameters3D.new()
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.collision_mask = mask
	q.hit_from_inside = true
	q.exclude = exclude
	for i in line.size() - 1:
		_cast(space, q, line[i], line[i + 1], out)
	if _prev.size() == line.size():
		for i in line.size():
			_cast(space, q, _prev[i], line[i], out)
	_prev = line
	return out


func _cast(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, from: Vector3,
		to: Vector3, out: Array[Dictionary]) -> void:
	if from.distance_squared_to(to) < 1e-8:
		return
	q.from = from
	q.to = to
	var r := space.intersect_ray(q)
	if r.is_empty() or not r.collider is Hurtbox:
		return
	var hb := r.collider as Hurtbox
	var id: int = hb.get_instance_id()
	if _hit.has(id):
		return
	if not hb.can_be_hit():
		if not _dodged.has(id):
			_dodged[id] = true
			hb.dodged.emit()
		return
	_hit[id] = true
	out.append({"hurtbox": r.collider, "position": r.position})
