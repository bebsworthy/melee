## Fits the sword handle into the posed right fist using the real skinned hand
## mesh: maximises the smallest gap between hand vertices and the handle
## (elliptical cross-section, sword local x = edge, y = flat, z = toward pommel).
## Debug/tooling only; the result is baked into character_model.tscn.
class_name GripFit
extends RefCounted

## Handle cross-section half-extents (m), measured from the old (RetroFleshed) sword; assets/weapons/arming_sword.glb
## (tools/make_sword.gd) keeps them, cord ridges included:
## tapers from the crossguard end to the pommel end.
const HANDLE_HALF_GUARD := Vector2(0.0158, 0.0104)
const HANDLE_HALF_POMMEL := Vector2(0.0135, 0.0089)
## Grip span along sword local z: crossguard face → pommel face (m).
const HANDLE_Z := Vector2(-0.047, 0.048)
## Vertices further than this from the handle surface can't touch it; skipped.
const NEAR := 0.03
## Each finger's joint chain (01→02→03→leaf) must sweep at least this angle
## around the handle axis, so the fit can't escape the fist (rad).
const MIN_WRAP := deg_to_rad(200.0)
## Score penalty per radian of missing wrap (m/rad).
const WRAP_PENALTY := 0.02
## Search bounds around the initial guess: offset (m), tilt and roll (rad).
const MAX_OFFSET := 0.025
const MAX_TILT := 0.5
const MAX_ROLL := 0.6


## Signed radial gap from a sword-local point to the handle surface (m);
## negative = inside the handle.
static func radial_gap(p: Vector3) -> float:
	var v := Vector2(p.x, p.y)
	var r := v.length()
	if r < 1e-6:
		return -HANDLE_HALF_POMMEL.y
	var half := HANDLE_HALF_GUARD.lerp(HANDLE_HALF_POMMEL,
			clampf(inverse_lerp(HANDLE_Z.x, HANDLE_Z.y, p.z), 0.0, 1.0))
	var a := half.x
	var b := half.y
	var c := v.x / r
	var s := v.y / r
	return r - a * b / sqrt(b * b * c * c + a * a * s * s)


## Hand-local positions of every vertex skinned mostly to the hand or its
## fingers, under `poses` (skeleton-space bone poses, e.g. captured inside
## SkeletonModifier3D.modification_processed). `labels` receives each vertex's
## dominant bone name.
static func hand_vertices(sk: Skeleton3D, poses: Array[Transform3D], labels: PackedStringArray,
		side := "r") -> PackedVector3Array:
	var hand := sk.find_bone("hand_" + side)
	var in_hand := {}
	for i in sk.get_bone_count():
		var p := i
		while p >= 0 and p != hand:
			p = sk.get_bone_parent(p)
		if p == hand:
			in_hand[i] = true
	var to_hand := poses[hand].affine_inverse()
	var out := PackedVector3Array()
	for node in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null or mi.mesh == null:
			continue
		var bind_bone: Array[int] = []
		var bind_xf: Array[Transform3D] = []
		for b in mi.skin.get_bind_count():
			var bi := mi.skin.get_bind_bone(b)
			if bi < 0:
				bi = sk.find_bone(mi.skin.get_bind_name(b))
			bind_bone.append(bi)
			bind_xf.append(poses[bi] * mi.skin.get_bind_pose(b))
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty() or bones.is_empty():
				continue
			var n := bones.size() / verts.size()
			for v in verts.size():
				var hand_w := 0.0
				var top_w := 0.0
				var top_bone := -1
				var pos := Vector3.ZERO
				for k in n:
					var w := weights[v * n + k]
					if w <= 0.0:
						continue
					var bind := bones[v * n + k]
					pos += w * (bind_xf[bind] * verts[v])
					if in_hand.has(bind_bone[bind]):
						hand_w += w
					if w > top_w:
						top_w = w
						top_bone = bind_bone[bind]
				if hand_w > 0.5:
					out.append(to_hand * pos)
					labels.append(sk.get_bone_name(top_bone))
	return out


## Worst penetration-free margin of a hand-local sword transform (m):
## min over nearby vertices of the radial gap (inside the grip span) and of the
## distance to the crossguard/pommel faces (for vertices within the handle's
## cross-section footprint). Also returns the index of the limiting vertex.
static func score(verts: PackedVector3Array, xf: Transform3D, chains: Array = []) -> Array:
	var inv := xf.affine_inverse()
	var worst := INF
	var at := -1
	for chain in chains:
		var short: float = MIN_WRAP - wrap_angle(chain, inv)
		if short > 0.0 and -short * WRAP_PENALTY < worst:
			worst = -short * WRAP_PENALTY
			at = -2
	for i in verts.size():
		var p := inv * verts[i]
		var g := radial_gap(p)
		if g > NEAR:
			continue
		var m := g
		if p.z < HANDLE_Z.x or p.z > HANDLE_Z.y:
			# Past the grip: only matters if it's inside the guard/pommel footprint.
			m = maxf(g, 0.0) if g >= 0.0 else -minf(-g, minf(absf(p.z - HANDLE_Z.x), absf(p.z - HANDLE_Z.y)))
		if m < worst:
			worst = m
			at = i
	return [worst, at]


## Angle (rad) a joint chain sweeps around the handle axis.
static func wrap_angle(chain: PackedVector3Array, inv: Transform3D) -> float:
	var total := 0.0
	var prev := inv * chain[0]
	for i in range(1, chain.size()):
		var q := inv * chain[i]
		total += angle_difference(Vector2(prev.x, prev.y).angle(), Vector2(q.x, q.y).angle())
		prev = q
	return absf(total)


## Random search with shrinking steps around `guess` (deterministic seed),
## restarted a few times from the best point so far.
## Returns {xf: Transform3D, gap: float, at: int}.
static func fit(verts: PackedVector3Array, chains: Array, guess: Transform3D, rounds := 4, iters := 2500) -> Dictionary:
	var near := PackedVector3Array()
	var inv := guess.affine_inverse()
	for v in verts:
		if radial_gap(inv * v) < NEAR + MAX_OFFSET * 2.0:
			near.append(v)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var best := PackedFloat32Array([0, 0, 0, 0, 0, 0])  # ox oy oz, rx ry rz
	var best_s: float = score(near, _apply(guess, best), chains)[0]
	for r in rounds:
		var step_o := 0.008
		var step_r := 0.2
		for i in iters:
			if i > 0 and i % 400 == 0:
				step_o *= 0.6
				step_r *= 0.6
			var c := best.duplicate()
			for k in 3:
				c[k] = clampf(c[k] + rng.randfn(0.0, step_o), -MAX_OFFSET, MAX_OFFSET)
			c[3] = clampf(c[3] + rng.randfn(0.0, step_r), -MAX_TILT, MAX_TILT)
			c[4] = clampf(c[4] + rng.randfn(0.0, step_r), -MAX_TILT, MAX_TILT)
			c[5] = clampf(c[5] + rng.randfn(0.0, step_r), -MAX_ROLL, MAX_ROLL)
			var s: float = score(near, _apply(guess, c), chains)[0]
			if s > best_s:
				best_s = s
				best = c
	var xf := _apply(guess, best)
	var res := score(verts, xf, chains)
	var wraps: Array[float] = []
	for chain in chains:
		wraps.append(rad_to_deg(wrap_angle(chain, xf.affine_inverse())))
	return {"xf": xf, "gap": res[0], "at": res[1], "wraps": wraps}


static func _apply(guess: Transform3D, c: PackedFloat32Array) -> Transform3D:
	return guess * Transform3D(Basis.from_euler(Vector3(c[3], c[4], c[5])), Vector3(c[0], c[1], c[2]))
