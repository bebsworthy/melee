## How far a worn arm reaches through the held shield's board (MEL-wzrk §4):
## the skin and armor of `upperarm_l` and below against the plane of the
## board's back, inside its outline. The arm's vertices are read once, so it
## can be sampled over a whole fight.
##
##   var c := ShieldClash.new(model)
##   c.sample()  -> {depth (m, worst), mesh, bone, at (board space), by: {mesh: depth}}
class_name ShieldClash
extends RefCounted

var model: CharacterModel
var back := 0.0  # board space z of the board's back (Socket_Back)
var verts := 0
var _outline := PackedVector2Array()
var _board: Node3D
## {name, pos: PackedVector3Array, bone: PackedInt32Array, w: PackedFloat32Array (4 each),
##  binds: Array[[bone, Transform3D]], top: PackedInt32Array}
var _parts: Array[Dictionary] = []


func _init(m: CharacterModel) -> void:
	model = m
	var board := m.shield as MeshInstance3D
	if board == null:
		board = m.shield.find_children("*", "MeshInstance3D", true, false)[0]
	_board = board
	back = (board.find_child("Socket_Back", true, false) as Node3D).position.z
	for v in board.mesh.get_faces():
		if v.z > back - 0.008:  # the board and rim, not the strap and grip behind it
			_outline.append(Vector2(v.x, v.y))
	_outline = Geometry2D.convex_hull(_outline)
	var sk := m.skeleton
	var root := sk.find_bone("upperarm_l")
	var in_arm := PackedByteArray()
	for b in sk.get_bone_count():
		var up := b
		while up >= 0 and up != root:
			up = sk.get_bone_parent(up)
		in_arm.append(1 if up == root else 0)
	for node in sk.find_children("*", "MeshInstance3D", true, false) + m.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.mesh == null or not mi.visible or _parts.any(func(p: Dictionary) -> bool: return p.mi == mi):
			continue
		_read(mi, in_arm)


func _read(mi: MeshInstance3D, in_arm: PackedByteArray) -> void:
	var sk := model.skeleton
	var name := String(mi.name)
	for id in model.armor:
		var piece: Node = model.armor[id] if model.armor[id] is Node else null
		if piece != null and (piece == mi or piece.is_ancestor_of(mi)):
			name = String(id)
	var binds := []
	for b in mi.skin.get_bind_count():
		var bi := mi.skin.get_bind_bone(b)
		if bi < 0:
			bi = sk.find_bone(mi.skin.get_bind_name(b))
		binds.append([bi, mi.skin.get_bind_pose(b)])
	var p := {"mi": mi, "name": name, "binds": binds, "pos": PackedVector3Array(), "bone": PackedInt32Array(),
		"w": PackedFloat32Array(), "top": PackedInt32Array()}
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if pos.is_empty() or bones.is_empty():
			continue
		var n := bones.size() / pos.size()
		for v in pos.size():
			var k_top := 0
			for k in n:
				if weights[v * n + k] > weights[v * n + k_top]:
					k_top = k
			var top: int = binds[bones[v * n + k_top]][0]
			if top < 0 or in_arm[top] == 0:
				continue
			p.pos.append(pos[v])
			p.top.append(top)
			for k in 4:
				p.bone.append(bones[v * n + k])
				p.w.append(weights[v * n + k])
	if not p.pos.is_empty():
		verts += p.pos.size()
		_parts.append(p)


func sample() -> Dictionary:
	var sk := model.skeleton
	var to_board := _board.global_transform.affine_inverse() * sk.global_transform
	var out := {"depth": 0.0, "mesh": "-", "bone": "-", "at": Vector3.ZERO, "inside": 0, "verts": verts, "by": {}}
	for p in _parts:
		var xf: Array[Transform3D] = []
		for b: Array in p.binds:
			xf.append(to_board * sk.get_bone_global_pose(b[0]) * b[1] if b[0] >= 0 else Transform3D())
		var worst := 0.0
		for v in p.pos.size():
			var q := Vector3.ZERO
			for k in 4:
				var w: float = p.w[v * 4 + k]
				if w > 0.0:
					q += w * (xf[p.bone[v * 4 + k]] * p.pos[v])
			if q.z <= back or not Geometry2D.is_point_in_polygon(Vector2(q.x, q.y), _outline):
				continue
			out.inside += 1
			worst = maxf(worst, q.z - back)
			if q.z - back > out.depth:
				out.depth = q.z - back
				out.mesh = p.name
				out.bone = String(sk.get_bone_name(p.top[v]))
				out.at = q
		if worst > 0.0:
			out.by[p.name] = worst
	return out
