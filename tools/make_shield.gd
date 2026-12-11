## Builds the heater shield (ours, CC0) and writes assets/weapons/heater_shield.glb.
##
##   godot --headless --path . -s res://tools/make_shield.gd
##
## Shield space: +Z out of the face, +Y up, X across (the wearer's left
## forearm runs along X on the back, hand toward -X: seen from the front, the
## elbow is on the right, as with the forearm held across the chest). The origin is the face's centre.
## A medium heater: 0.56 m wide, 0.72 m tall, a flat 12 mm board (CURVE_RADIUS
## 0; Playtest 12: a curved board came back into the hanging arm near the
## elbow), a steel rim with rivets, the face painted with a
## pale stripe, the back plain wood with a leather forearm strap and a grip.
##
## Nodes: Shield (MeshInstance3D) with the markers Socket_Grip (hand grip
## centre), Socket_Arm (the forearm's axis at the strap), Socket_Face (face centre,
## facing +Z), Socket_Back (back centre: where it sits when worn on the back).
extends SceneTree

const OUT := "res://assets/weapons/heater_shield.glb"

const HALF_WIDTH := 0.28
const TOP := 0.30
const TOP_ARCH := 0.015
## Sides drop straight to here, then arc to the point at BOTTOM.
const SHOULDER := 0.10
const BOTTOM := -0.42
## Board curvature across the width (m); 0 = flat.
const CURVE_RADIUS := 0.0
const THICK := 0.012
const STRIPE_HALF := 0.07
const RIM_IN := 0.016
const RIM_OUT := 0.004
const RIVET_STEP := 0.065
## Back fittings along X: the hand grip and the forearm strap.
const GRIP_X := -0.12
## The bar's centre is a little above the forearm's line, where the fist closes.
const GRIP_Y := 0.02
const ARM_X := 0.12
## How far behind the back the grip bar's centre and, at the strap, the
## forearm's axis sit (MEL-wzrk §4: room for plate arms, whose elbow stands
## 14 cm off the axis). The board is fitted tilted (`SHIELD_TILT` in
## scripts/debug/anim_viewer.gd), its elbow end further out than the hand's, so
## the strap is much longer than the grip's posts. The tower shield has the
## same numbers (tools/blender/weapons/make_tower_shield.py).
const GRIP_OFF := 0.116
const ARM_OFF := 0.12
## The strap's loop passes this far behind the axis (a bare forearm's radius).
const STRAP_SLACK := 0.043
## The leather pad between the board and the forearm.
const PAD_THICK := 0.028

var _arc_r := 0.0
var _arc_cx := 0.0


func _initialize() -> void:
	# The side arcs: tangent to the side at SHOULDER, through the bottom point.
	var drop := SHOULDER - BOTTOM
	_arc_r = (HALF_WIDTH * HALF_WIDTH + drop * drop) / (2.0 * HALF_WIDTH)
	_arc_cx = HALF_WIDTH - _arc_r
	var paint := MeshKit.mat("Paint", Color(0.33, 0.075, 0.055), 0.0, 0.62)
	var pale := MeshKit.mat("PaintPale", Color(0.72, 0.66, 0.52), 0.0, 0.62)
	var steel := MeshKit.mat("Fittings", Color(0.55, 0.53, 0.5), 0.8, 0.4)
	var wood := MeshKit.mat("Wood", Color(0.5, 0.36, 0.22), 0.0, 0.82)
	var leather := MeshKit.mat("Leather", Color(0.3, 0.17, 0.095), 0.0, 0.72)

	var outline := _outline()
	var mesh := ArrayMesh.new()
	MeshKit.commit(mesh, _board(outline, true), paint)
	MeshKit.commit(mesh, _stripe(), pale)
	var fit := SurfaceTool.new()
	fit.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rim(fit, outline)
	_rivets(fit, outline)
	MeshKit.commit(mesh, fit, steel)
	MeshKit.commit(mesh, _board(outline, false), wood)
	var straps := SurfaceTool.new()
	straps.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pad(straps, ARM_X)
	_strap(straps, ARM_X)
	_grip(straps, GRIP_X)
	MeshKit.commit(mesh, straps, leather)

	var root := Node3D.new()
	root.name = "heater_shield"
	var mi := MeshInstance3D.new()
	mi.name = "Shield"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	for s in [["Socket_Grip", Vector3(GRIP_X, GRIP_Y, _back_z(GRIP_X) - GRIP_OFF)],
			["Socket_Arm", Vector3(ARM_X, 0, _back_z(ARM_X) - ARM_OFF)],
			["Socket_Face", Vector3.ZERO], ["Socket_Back", Vector3(0, 0, _back_z(0.0))]]:
		var m := Node3D.new()
		m.name = s[0]
		m.position = s[1]
		mi.add_child(m)
		m.owner = root
	get_root().add_child(root)
	var err := MeshKit.export_glb(root, OUT)
	var size := mesh.get_aabb().size
	print("make_shield: %s %s (%d triangles, %.2f x %.2f x %.3f m)" % [OUT,
		"OK" if err == OK else "error %d" % err, MeshKit.triangles(mesh), size.x, size.y, size.z])
	quit(0 if err == OK else 1)


# --- shape --------------------------------------------------------------------------

## Face height (z) at x: the board curves back toward its sides.
func _face_z(x: float) -> float:
	if CURVE_RADIUS <= 0.0:
		return 0.0
	return -(CURVE_RADIUS - sqrt(CURVE_RADIUS * CURVE_RADIUS - x * x))


func _back_z(x: float) -> float:
	return _face_z(x) - THICK


func _face_normal(x: float) -> Vector3:
	if CURVE_RADIUS <= 0.0:
		return Vector3.BACK
	return Vector3(x / sqrt(CURVE_RADIUS * CURVE_RADIUS - x * x), 0, 1).normalized()


## The outline's half width at height y.
func _half_width_at(y: float) -> float:
	if y >= SHOULDER:
		return HALF_WIDTH
	var dy := y - SHOULDER
	return maxf(_arc_cx + sqrt(maxf(_arc_r * _arc_r - dy * dy, 0.0)), 0.0)


func _top_at(x: float) -> float:
	var u := x / HALF_WIDTH
	return TOP + TOP_ARCH * (1.0 - u * u)


## Closed outline (x, y), clockwise seen from the face, starting at the top centre.
func _outline() -> PackedVector2Array:
	var right := PackedVector2Array()
	for i in 14:
		var x := HALF_WIDTH * i / 14.0
		right.append(Vector2(x, _top_at(x)))
	for i in 10:
		right.append(Vector2(HALF_WIDTH, lerpf(TOP, SHOULDER, i / 10.0)))
	var a1 := atan2(BOTTOM - SHOULDER, -_arc_cx)
	for i in 34:
		var a := lerpf(0.0, a1, i / 34.0)
		right.append(Vector2(_arc_cx + cos(a) * _arc_r, SHOULDER + sin(a) * _arc_r))
	var out := right.duplicate()
	out.append(Vector2(0, BOTTOM))
	for i in range(right.size() - 1, 0, -1):
		out.append(Vector2(-right[i].x, right[i].y))
	return out


# --- board --------------------------------------------------------------------------

## The face (front = true) or the back, as rings shrinking toward a centre point.
func _board(outline: PackedVector2Array, front: bool) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2(0, -0.02)
	var scales := [0.0, 0.18, 0.36, 0.54, 0.7, 0.82, 0.91, 0.97, 1.0]
	var rows: Array[PackedVector3Array] = []
	for s: float in scales:
		var row := PackedVector3Array()
		for p in outline:
			var q := c.lerp(p, s)
			row.append(Vector3(q.x, q.y, _face_z(q.x) if front else _back_z(q.x)))
		rows.append(row)
	var n := outline.size()
	for r in range(1, rows.size()):
		for i in n:
			var j := (i + 1) % n
			var quad := [rows[r - 1][i], rows[r - 1][j], rows[r][j], rows[r][i]]
			for t in [[0, 1, 2], [0, 2, 3]]:
				var v := [quad[t[0]], quad[t[1]], quad[t[2]]]
				var nrm := []
				for p: Vector3 in v:
					nrm.append(_face_normal(p.x) * (1.0 if front else -1.0))
				MeshKit.tri_n(st, v, nrm, nrm[0])
	return st


## The pale stripe down the face, just proud of the paint.
func _stripe() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := 0.0012
	var inset := RIM_IN * 0.9
	var ys: Array[float] = []
	var y_end := BOTTOM + 0.02
	for i in 41:
		ys.append(lerpf(TOP + TOP_ARCH - inset, y_end, i / 40.0))
	var cols := 6
	for k in range(1, ys.size()):
		var rows := []
		for y: float in [ys[k - 1], ys[k]]:
			var hw := minf(STRIPE_HALF, _half_width_at(y) - inset)
			var row := []
			for c in cols + 1:
				var x := lerpf(-hw, hw, float(c) / cols)
				var top := _top_at(x) - inset
				var yy := minf(y, top)
				row.append(Vector3(x, yy, _face_z(x) + lift))
			rows.append(row)
		for c in cols:
			var quad := [rows[0][c], rows[0][c + 1], rows[1][c + 1], rows[1][c]]
			for t in [[0, 1, 2], [0, 2, 3]]:
				var v := [quad[t[0]], quad[t[1]], quad[t[2]]]
				var nrm := [_face_normal(v[0].x), _face_normal(v[1].x), _face_normal(v[2].x)]
				MeshKit.tri_n(st, v, nrm, nrm[0])
	return st


# --- rim and rivets -----------------------------------------------------------------

## A steel band clamped over the edge: a U section swept around the outline
## (mitred at the corners).
func _rim(st: SurfaceTool, outline: PackedVector2Array) -> void:
	var n := outline.size()
	var rings: Array[PackedVector3Array] = []
	for i in n:
		var p := outline[i]
		var o := _miter(outline, i)
		var zf := _face_z(p.x)
		var zb := _back_z(p.x)
		var ring := PackedVector3Array()
		for s: Vector2 in [Vector2(-RIM_IN, zf + 0.0025), Vector2(-0.004, zf + 0.0045),
				Vector2(RIM_OUT * 0.6, zf + 0.003), Vector2(RIM_OUT, (zf + zb) * 0.5),
				Vector2(RIM_OUT * 0.6, zb - 0.003), Vector2(-0.004, zb - 0.0045),
				Vector2(-RIM_IN, zb - 0.0025), Vector2(-RIM_IN, (zf + zb) * 0.5)]:
			var q := p + o * s.x
			ring.append(Vector3(q.x, q.y, s.y))
		rings.append(ring)
	for i in n:
		MeshKit.quads(st, rings[i], rings[(i + 1) % n], false)


## Outward offset direction at outline point i, scaled so the band keeps its
## width around corners.
func _miter(outline: PackedVector2Array, i: int) -> Vector2:
	var n := outline.size()
	var a := outline[(i - 1 + n) % n]
	var b := outline[i]
	var c := outline[(i + 1) % n]
	var n1 := _out_normal(b - a, b)
	var n2 := _out_normal(c - b, b)
	var m := (n1 + n2).normalized()
	return m / maxf(m.dot(n1), 0.45)


func _out_normal(t: Vector2, at: Vector2) -> Vector2:
	var o := Vector2(t.y, -t.x).normalized()
	if o.dot(at - Vector2(0, -0.02)) < 0.0:
		o = -o
	return o


## Domed rivets along the rim band, every RIVET_STEP m.
func _rivets(st: SurfaceTool, outline: PackedVector2Array) -> void:
	var n := outline.size()
	var walked := RIVET_STEP * 0.5
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var seg := a.distance_to(b)
		while walked <= seg:
			var p := a.lerp(b, walked / seg)
			var q := p - _out_normal(b - a, p) * (RIM_IN * 0.55)
			_dome(st, Vector3(q.x, q.y, _face_z(q.x) + 0.0042), _face_normal(q.x), 0.0042)
			walked += RIVET_STEP
		walked -= seg


func _dome(st: SurfaceTool, at: Vector3, up: Vector3, r: float) -> void:
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := up.cross(side)
	var rows: Array[PackedVector3Array] = []
	for k in 4:
		var el := PI * 0.5 * k / 3.0
		var row := PackedVector3Array()
		for s in 10:
			var az := TAU * s / 10.0
			row.append(at + (side * cos(az) + fwd * sin(az)) * cos(el) * r + up * sin(el) * r * 0.7)
		rows.append(row)
	for k in range(1, rows.size()):
		MeshKit.quads(st, rows[k - 1], rows[k], false, true, false, at - up * r)


# --- back fittings ------------------------------------------------------------------

## The forearm strap: a leather loop along Y at x, standing off the back.
func _strap(st: SurfaceTool, x: float) -> void:
	var zb := _back_z(x)
	var half := 0.075
	var reach := ARM_OFF + STRAP_SLACK
	var w := 0.019
	var t := 0.0025
	var rings: Array[PackedVector3Array] = []
	for i in 21:
		var th := PI * i / 20.0
		var y := half * cos(th)
		var z := zb - reach * pow(sin(th), 0.6)
		# Path tangent → the strap's thickness direction.
		var th2 := PI * minf(i + 1, 20) / 20.0
		var th1 := PI * maxf(i - 1, 0) / 20.0
		var d := Vector2(half * (cos(th2) - cos(th1)), -reach * (pow(sin(th2), 0.6) - pow(sin(th1), 0.6)))
		var nrm := Vector2(-d.y, d.x).normalized() * t
		var ring := PackedVector3Array()
		for corner: Vector2 in [Vector2(w, 1), Vector2(-w, 1), Vector2(-w, -1), Vector2(w, -1)]:
			ring.append(Vector3(x + corner.x, y + nrm.x * corner.y, z + nrm.y * corner.y))
		rings.append(ring)
	for i in range(1, rings.size()):
		MeshKit.quads(st, rings[i - 1], rings[i], false)


## The pad the forearm leans on: a leather cushion, its edges rolled.
func _pad(st: SurfaceTool, x: float) -> void:
	var zb := _back_z(x)
	var half := Vector2(0.05, 0.06)
	var rings: Array[PackedVector3Array] = []
	for k in 5:
		var a := PI * 0.5 * k / 4.0
		var inset := 0.02 * (1.0 - cos(a))
		var z := zb + 0.001 - PAD_THICK * sin(a)
		var ring := PackedVector3Array()
		for c in 24:
			# A rounded rectangle (superellipse).
			var t := -TAU * c / 24.0
			var p := Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.45), signf(sin(t)) * pow(absf(sin(t)), 0.45))
			ring.append(Vector3(x + p.x * (half.x - inset), p.y * (half.y - inset), z))
		rings.append(ring)
	for k in range(1, rings.size()):
		MeshKit.quads(st, rings[k - 1], rings[k], false, true, false, Vector3(x, 0, zb + 0.02))
	MeshKit.cap(st, rings[-1], Vector3(0, 0, -1), true)


## The hand grip: a leather-wrapped bar along Y at x on two posts.
func _grip(st: SurfaceTool, x: float) -> void:
	var zb := _back_z(x)
	var zc := zb - GRIP_OFF
	var r := 0.0135
	var rows: Array[PackedVector3Array] = []
	for i in 13:
		var y := GRIP_Y + lerpf(-0.06, 0.06, i / 12.0)
		var row := PackedVector3Array()
		for s in 14:
			var a := TAU * s / 14.0
			row.append(Vector3(x + cos(a) * r, y, zc + sin(a) * r))
		rows.append(row)
	for i in range(1, rows.size()):
		MeshKit.quads(st, rows[i - 1], rows[i], false, true)
	for y: float in [-0.06, 0.06]:
		var cap := rows[0] if y < 0.0 else rows[-1]
		MeshKit.cap(st, cap, Vector3(0, signf(y), 0), true)
		# A post from the bar end to the board.
		var post := []
		for z: float in [zc + r * 0.5, zb + 0.001]:
			var ring := PackedVector3Array()
			for c: Vector2 in [Vector2(0.012, 0.01), Vector2(-0.012, 0.01), Vector2(-0.012, -0.01),
					Vector2(0.012, -0.01)]:
				ring.append(Vector3(x + c.x, GRIP_Y + y + signf(y) * 0.004 + c.y, z))
			post.append(ring)
		MeshKit.quads(st, post[0], post[1], false)
