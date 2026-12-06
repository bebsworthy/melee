## Mesh-building helpers for the weapon generators (tools/make_*.gd): rings,
## lofts and caps with outward-facing triangles (Godot's front faces wind
## clockwise), smooth ring normals, PBR materials and glTF export.
class_name MeshKit
extends RefCounted


static func ellipse(z: float, rx: float, ry: float, seg := 28) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in seg:
		var a := TAU * k / seg
		out.append(Vector3(cos(a) * rx, sin(a) * ry, z))
	return out


## Quads between two closed rings of the same size. Each face's normal is
## made to point away from the rings' centre line (outward).
static func quads(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, _along_x: bool,
		smooth := false, flat_override := false, from: Variant = null) -> void:
	var n := a.size()
	var ca := centroid(a)
	var cb := centroid(b)
	for i in n:
		var j := (i + 1) % n
		var p := [a[i], a[j], b[j], b[i]]
		var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
		# Outward: from the rings' centre line, or from `from` (a solid's centre,
		# for faces that turn to face along the axis, like a disc's flats).
		var axis_pt: Vector3 = (ca + cb) * 0.5 if from == null else from
		var out := mid - axis_pt
		if smooth and not flat_override:
			tri_n(st, [p[0], p[1], p[2]], [ring_normal(a, ca, i), ring_normal(a, ca, j), ring_normal(b, cb, j)], out)
			tri_n(st, [p[0], p[2], p[3]], [ring_normal(a, ca, i), ring_normal(b, cb, j), ring_normal(b, cb, i)], out)
		else:
			tri(st, p[0], p[1], p[2], out)
			tri(st, p[0], p[2], p[3], out)


## A smooth vertex normal on a ring: away from the ring's centre, in the
## ring's plane, from the neighbouring points (so ellipses shade right).
static func ring_normal(r: PackedVector3Array, c: Vector3, i: int) -> Vector3:
	var n := r.size()
	var t: Vector3 = r[(i + 1) % n] - r[(i - 1 + n) % n]
	var radial: Vector3 = r[i] - c
	var plane_n := t.cross(radial).normalized()
	var nrm := t.cross(plane_n).normalized()
	if nrm.dot(radial) < 0.0:
		nrm = -nrm
	return nrm


static func centroid(r: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in r:
		c += p
	return c / r.size()


static func cap(st: SurfaceTool, r: PackedVector3Array, out: Vector3, _flat: bool) -> void:
	var c := centroid(r)
	for i in r.size():
		tri(st, c, r[i], r[(i + 1) % r.size()], out)


## A flat triangle facing `out` (Godot's front faces wind clockwise).
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(out) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


static func tri_n(st: SurfaceTool, v: Array, nrm: Array, out: Vector3) -> void:
	var n: Vector3 = (v[2] - v[0]).cross(v[1] - v[0])
	if n.length_squared() < 1e-14:
		return
	var order := [0, 1, 2] if n.dot(out) >= 0.0 else [0, 2, 1]
	for k in order:
		st.set_normal(nrm[k])
		st.add_vertex(v[k])


static func commit(mesh: ArrayMesh, st: SurfaceTool, mat: StandardMaterial3D) -> void:
	st.index()
	st.set_material(mat)
	st.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count() - 1, mat.resource_name)


static func mat(id: String, col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = id
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


static func triangles(mesh: ArrayMesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		n += idx.size() / 3
	return n


## Writes `root` (and its owned children) as a .glb at `path` (res://).
static func export_glb(root: Node, path: String) -> Error:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(path))
	return err
