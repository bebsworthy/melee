## Builds the arming sword (ours, CC0) and writes assets/weapons/arming_sword.glb.
##
##   godot --headless --path . -s res://tools/make_sword.gd
##
## Sword space (as the hand's grip fit expects): the grip point at the origin,
## the blade along -Z, the edges along X, the flats facing ±Y. Measurements
## match the sword it replaces (blade 0.53 → 0.38 dm wide, tip at 0.873 m,
## crossguard 0.166 m, grip 0.098 m, wheel pommel 0.052 m), so the grip fit
## and every attack's hit timing carry over.
##
## Nodes: Sword (MeshInstance3D: blade, fittings, grip surfaces) with the
## markers Socket_Grip, Socket_Tip, Socket_Edge_Start, Socket_Edge_End.
extends SceneTree

const OUT := "res://assets/weapons/arming_sword.glb"

# Blade (z < 0 toward the tip).
const BLADE_ROOT := -0.071
const TIP := -0.873
const POINT_START := -0.758  # where the point's taper begins
const HALF_WIDTH_BASE := 0.0265
const HALF_WIDTH_POINT := 0.019
const HALF_THICK_BASE := 0.0031
const HALF_THICK_POINT := 0.0016
const FULLER_END := -0.56
const FULLER_HALF_WIDTH := 0.0062
const FULLER_DEPTH := 0.0013
# Crossguard: z from GUARD_TOP (grip side) to BLADE_ROOT, along X.
const GUARD_TOP := -0.047
const GUARD_HALF_SPAN := 0.083
# Grip: z from GUARD_TOP to GRIP_END; then the pommel.
const GRIP_END := 0.051
const POMMEL_CENTER := 0.075
const POMMEL_RADIUS := 0.026
const POMMEL_HALF_THICK := 0.0155

var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _leather: StandardMaterial3D


func _initialize() -> void:
	_steel = _mat("Steel", Color(0.78, 0.79, 0.8), 0.85, 0.3)
	_dark = _mat("Fittings", Color(0.55, 0.53, 0.5), 0.8, 0.4)
	_leather = _mat("Leather", Color(0.3, 0.17, 0.095), 0.0, 0.72)
	var mesh := ArrayMesh.new()
	_commit(mesh, _blade(), _steel)
	var fit := SurfaceTool.new()
	fit.begin(Mesh.PRIMITIVE_TRIANGLES)
	_guard(fit)
	_ring(fit, GUARD_TOP, GUARD_TOP + 0.006, 0.0172, 0.0122)
	_ring(fit, GRIP_END - 0.006, GRIP_END, 0.0160, 0.0112)
	_pommel(fit)
	_commit(mesh, fit, _dark)
	_commit(mesh, _grip(), _leather)

	var root := Node3D.new()
	root.name = "arming_sword"
	var mi := MeshInstance3D.new()
	mi.name = "Sword"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	for s in [["Socket_Grip", Vector3.ZERO], ["Socket_Tip", Vector3(0, 0, TIP)],
			["Socket_Edge_Start", Vector3(_half_width(-0.098), 0, -0.098)],
			["Socket_Edge_End", Vector3(_half_width(POINT_START), 0, POINT_START)]]:
		var m := Node3D.new()
		m.name = s[0]
		m.position = s[1]
		mi.add_child(m)
		m.owner = root
	get_root().add_child(root)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT))
	print("make_sword: %s %s (%d triangles)" % [OUT, "OK" if err == OK else "error %d" % err,
		_triangles(mesh)])
	quit(0 if err == OK else 1)


# --- blade --------------------------------------------------------------------------

func _half_width(z: float) -> float:
	if z >= POINT_START:
		var u := clampf((z - BLADE_ROOT) / (POINT_START - BLADE_ROOT), 0.0, 1.0)
		return lerpf(HALF_WIDTH_BASE, HALF_WIDTH_POINT, u)
	# The point: a slightly convex taper to the tip.
	var s := clampf((z - POINT_START) / (TIP - POINT_START), 0.0, 1.0)
	return HALF_WIDTH_POINT * (1.0 - pow(s, 1.7))


func _half_thick(z: float) -> float:
	if z >= POINT_START:
		var u := clampf((z - BLADE_ROOT) / (POINT_START - BLADE_ROOT), 0.0, 1.0)
		return lerpf(HALF_THICK_BASE, HALF_THICK_POINT, u)
	var s := clampf((z - POINT_START) / (TIP - POINT_START), 0.0, 1.0)
	return HALF_THICK_POINT * (1.0 - 0.75 * s)


## Cross-section: edges at ±x, a flat plateau with a fuller groove, beveled
## to the edges (12 points, counter-clockwise seen from the tip).
func _blade_section(z: float) -> PackedVector2Array:
	var hw := maxf(_half_width(z), 0.0004)
	var t := _half_thick(z)
	var pw := hw * 0.48
	var f := 0.0
	if z < BLADE_ROOT - 0.012 and z > FULLER_END:
		# The fuller fades in below the guard and out toward its end.
		var a := smoothstep(BLADE_ROOT - 0.012, BLADE_ROOT - 0.03, z)
		var b := smoothstep(FULLER_END, FULLER_END + 0.06, z)
		f = a * b
	var fw := minf(FULLER_HALF_WIDTH * f, pw * 0.8)
	var fd := FULLER_DEPTH * f
	return PackedVector2Array([
		Vector2(hw, 0), Vector2(pw, t), Vector2(fw, t), Vector2(0, t - fd), Vector2(-fw, t),
		Vector2(-pw, t), Vector2(-hw, 0), Vector2(-pw, -t), Vector2(-fw, -t), Vector2(0, -(t - fd)),
		Vector2(fw, -t), Vector2(pw, -t),
	])


func _blade() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs: Array[float] = []
	var n := 48
	for i in n + 1:
		zs.append(lerpf(BLADE_ROOT + 0.004, POINT_START, float(i) / n))
	for i in range(1, 13):
		zs.append(lerpf(POINT_START, TIP, float(i) / 12.0))
	var prev := _blade_section(zs[0])
	# Root cap (hidden in the guard, but closes the mesh).
	_fan(st, prev, zs[0], Vector3(0, 0, 1))
	for k in range(1, zs.size()):
		var cur := _blade_section(zs[k])
		_loft(st, prev, zs[k - 1], cur, zs[k], false)
		prev = cur
	return st


# --- fittings -----------------------------------------------------------------------

## Crossguard: an octagonal bar along X, thicker at the centre block, the arms
## tapering then swelling into small end knobs, dipping slightly toward the blade.
func _guard(st: SurfaceTool) -> void:
	var zc := (GUARD_TOP + BLADE_ROOT) * 0.5
	var xs := [0.0, 0.012, 0.016, 0.03, 0.055, 0.07, 0.074, 0.079, 0.083]
	# Half height (along z) and half thickness (along y) at each x.
	var hz := [0.0125, 0.0125, 0.0095, 0.0085, 0.0075, 0.0072, 0.0085, 0.0085, 0.006]
	var hy := [0.0108, 0.0108, 0.0082, 0.0074, 0.0066, 0.0064, 0.0078, 0.0078, 0.0055]
	for side in [-1.0, 1.0]:
		var rings: Array[PackedVector3Array] = []
		for i in xs.size():
			var x: float = xs[i] * side
			var dip := -0.004 * pow(xs[i] / GUARD_HALF_SPAN, 2.0)
			rings.append(_octagon_x(x, zc + dip, hz[i], hy[i]))
		for i in range(1, rings.size()):
			if side > 0.0:
				_quads(st, rings[i - 1], rings[i], true)
			else:
				_quads(st, rings[i], rings[i - 1], true)
		_cap(st, rings[-1], Vector3(side, 0, 0), true)


func _octagon_x(x: float, zc: float, hz: float, hy: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c := 0.35  # chamfer share
	for p in [Vector2(1, c), Vector2(c, 1), Vector2(-c, 1), Vector2(-1, c), Vector2(-1, -c),
			Vector2(-c, -1), Vector2(c, -1), Vector2(1, -c)]:
		out.append(Vector3(x, p.y * hy, zc + p.x * hz))
	return out


## A metal band around the grip between z0 and z1 (elliptical, rx by ry).
func _ring(st: SurfaceTool, z0: float, z1: float, rx: float, ry: float) -> void:
	var a := _ellipse(z0, rx * 0.97, ry * 0.97)
	var b := _ellipse(lerpf(z0, z1, 0.25), rx, ry)
	var c := _ellipse(lerpf(z0, z1, 0.75), rx, ry)
	var d := _ellipse(z1, rx * 0.97, ry * 0.97)
	_quads(st, a, b, false, true)
	_quads(st, b, c, false, true)
	_quads(st, c, d, false, true)


## Wheel pommel: a disc around the Y axis with a raised centre boss and
## bevelled rim, plus a short neck onto the grip and the peened tang button.
func _pommel(st: SurfaceTool) -> void:
	var r := POMMEL_RADIUS
	var t := POMMEL_HALF_THICK
	# Profile (radius, y) from the top centre around the rim to the bottom.
	var prof := [Vector2(0.0, t * 1.08), Vector2(0.008, t * 1.08), Vector2(0.0105, t * 0.92),
		Vector2(0.0125, t * 0.82), Vector2(r * 0.86, t * 0.62), Vector2(r, t * 0.32),
		Vector2(r, -t * 0.32), Vector2(r * 0.86, -t * 0.62), Vector2(0.0125, -t * 0.82),
		Vector2(0.0105, -t * 0.92), Vector2(0.008, -t * 1.08), Vector2(0.0, -t * 1.08)]
	var seg := 40
	var center := Vector3(0, 0, POMMEL_CENTER)
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in prof:
		var row := PackedVector3Array()
		for k in seg:
			var a := TAU * k / seg
			row.append(center + Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
		rows.append(row)
	for i in range(1, rows.size()):
		_quads(st, rows[i - 1], rows[i], false, true, i <= 3 or i >= rows.size() - 3, center)
	# Neck: from the grip's end to the wheel's rim.
	var n0 := _ellipse(GRIP_END - 0.001, 0.0118, 0.0095)
	var n1 := _ellipse(POMMEL_CENTER - r + 0.004, 0.0098, 0.0098)
	_quads(st, n0, n1, false, true)
	# Tang button on top of the wheel.
	var b0 := _ellipse(POMMEL_CENTER + r - 0.002, 0.0062, 0.0062)
	var b1 := _ellipse(POMMEL_CENTER + r + 0.0035, 0.0052, 0.0052)
	_quads(st, b0, b1, false, true)
	_cap(st, b1, Vector3(0, 0, 1), false)


# --- grip ---------------------------------------------------------------------------

## Leather over a cord wrap: an elliptical grip, slightly swelled in the
## middle, with a helical ridge from the cord underneath.
func _grip() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z0 := GUARD_TOP + 0.0055
	var z1 := GRIP_END - 0.0055
	var rows: Array[PackedVector3Array] = []
	var n := 110
	var seg := 28
	var pitch := 0.0075
	for i in n + 1:
		var u := float(i) / n
		var z := lerpf(z0, z1, u)
		var swell := 1.0 + 0.06 * sin(PI * u)
		var row := PackedVector3Array()
		for k in seg:
			var a := TAU * k / seg
			var phase := TAU * (z / pitch) - a
			var ridge := 1.0 + 0.045 * pow(0.5 + 0.5 * cos(phase), 4.0)
			var rx := lerpf(0.0150, 0.0130, u) * swell * ridge
			var ry := lerpf(0.0099, 0.0085, u) * swell * ridge
			row.append(Vector3(cos(a) * rx, sin(a) * ry, z))
		rows.append(row)
	for i in range(1, rows.size()):
		_quads(st, rows[i - 1], rows[i], false, true)
	return st


# --- helpers ------------------------------------------------------------------------

func _ellipse(z: float, rx: float, ry: float, seg := 28) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in seg:
		var a := TAU * k / seg
		out.append(Vector3(cos(a) * rx, sin(a) * ry, z))
	return out


## Lofts two closed 2D sections (x, y) at z0 and z1, flat shaded.
func _loft(st: SurfaceTool, a: PackedVector2Array, z0: float, b: PackedVector2Array, z1: float,
		smooth: bool) -> void:
	var ra := PackedVector3Array()
	var rb := PackedVector3Array()
	for p in a:
		ra.append(Vector3(p.x, p.y, z0))
	for p in b:
		rb.append(Vector3(p.x, p.y, z1))
	_quads(st, ra, rb, false, smooth)


## Quads between two closed rings of the same size. Each face's normal is
## made to point away from the rings' centre line (outward).
func _quads(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, _along_x: bool,
		smooth := false, flat_override := false, from: Variant = null) -> void:
	var n := a.size()
	var ca := _centroid(a)
	var cb := _centroid(b)
	for i in n:
		var j := (i + 1) % n
		var p := [a[i], a[j], b[j], b[i]]
		var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
		# Outward: from the rings' centre line, or from `from` (a solid's centre,
		# for faces that turn to face along the axis, like a disc's flats).
		var axis_pt: Vector3 = (ca + cb) * 0.5 if from == null else from
		var out := mid - axis_pt
		if smooth and not flat_override:
			_tri_n(st, [p[0], p[1], p[2]], [_ring_normal(a, ca, i), _ring_normal(a, ca, j), _ring_normal(b, cb, j)], out)
			_tri_n(st, [p[0], p[2], p[3]], [_ring_normal(a, ca, i), _ring_normal(b, cb, j), _ring_normal(b, cb, i)], out)
		else:
			_tri(st, p[0], p[1], p[2], out)
			_tri(st, p[0], p[2], p[3], out)


## A smooth vertex normal on a ring: away from the ring's centre, in the
## ring's plane, from the neighbouring points (so ellipses shade right).
func _ring_normal(r: PackedVector3Array, c: Vector3, i: int) -> Vector3:
	var n := r.size()
	var t: Vector3 = r[(i + 1) % n] - r[(i - 1 + n) % n]
	var radial: Vector3 = r[i] - c
	var plane_n := t.cross(radial).normalized()
	var nrm := t.cross(plane_n).normalized()
	if nrm.dot(radial) < 0.0:
		nrm = -nrm
	return nrm


func _centroid(r: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in r:
		c += p
	return c / r.size()


func _cap(st: SurfaceTool, r: PackedVector3Array, out: Vector3, _flat: bool) -> void:
	var c := _centroid(r)
	for i in r.size():
		_tri(st, c, r[i], r[(i + 1) % r.size()], out)


func _fan(st: SurfaceTool, sec: PackedVector2Array, z: float, out: Vector3) -> void:
	var r := PackedVector3Array()
	for p in sec:
		r.append(Vector3(p.x, p.y, z))
	_cap(st, r, out, true)


## A flat triangle facing `out` (Godot's front faces wind clockwise).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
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


func _tri_n(st: SurfaceTool, v: Array, nrm: Array, out: Vector3) -> void:
	var n: Vector3 = (v[2] - v[0]).cross(v[1] - v[0])
	if n.length_squared() < 1e-14:
		return
	var order := [0, 1, 2] if n.dot(out) >= 0.0 else [0, 2, 1]
	for k in order:
		st.set_normal(nrm[k])
		st.add_vertex(v[k])


func _commit(mesh: ArrayMesh, st: SurfaceTool, mat: StandardMaterial3D) -> void:
	st.index()
	st.set_material(mat)
	st.commit(mesh)
	mesh.surface_set_name(mesh.get_surface_count() - 1, mat.resource_name)


func _mat(id: String, col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = id
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


func _triangles(mesh: ArrayMesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var idx: PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
		n += idx.size() / 3
	return n
