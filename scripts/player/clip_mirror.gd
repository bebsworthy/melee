## Mirrors a clip left ↔ right across the skeleton's X = 0 plane (the body's
## sagittal plane): the right arm's motion plays on the left arm and so on.
##
## Works on skeleton-space rotations relative to the rest pose, so it doesn't
## depend on how the left and right bones' local axes are rolled: for each
## bone b and its counterpart m (the `_l` / `_r` twin, or itself), the
## mirrored global rotation is S·(G_m·R_m⁻¹)·S·R_b, where G is the clip's
## global pose, R the global rest and S the X reflection. Locals come back
## from the mirrored globals. Sampled at `FPS`.
class_name ClipMirror
extends RefCounted

const FPS := 30.0
const S := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))


## The bone that mirrors `bone`: the `_l` / `_r` twin, else itself.
static func counterpart(bone: String) -> String:
	if bone.ends_with("_l"):
		return bone.left(-2) + "_r"
	if bone.ends_with("_r"):
		return bone.left(-2) + "_l"
	return bone


static func mirror(src: Animation, sk: Skeleton3D) -> Animation:
	var n := sk.get_bone_count()
	var tracks := LocoBlend.bone_tracks(src, sk)
	var mate := PackedInt32Array()
	var rest: Array[Basis] = []
	for i in n:
		var m := sk.find_bone(counterpart(sk.get_bone_name(i)))
		mate.append(m if m >= 0 else i)
		rest.append(sk.get_bone_global_rest(i).basis.orthonormalized())
	# A bone gets a track if it or its twin is animated.
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = src.loop_mode
	var path := String(src.track_get_path(0)).get_slice(":", 0) if src.get_track_count() > 0 \
			else "Armature/Skeleton3D"
	var rot_track := {}
	var pos_track := {}
	for b in n:
		var t: Array = tracks.get(b, [-1, -1])
		var tm: Array = tracks.get(mate[b], [-1, -1])
		if t[1] >= 0 or tm[1] >= 0:
			rot_track[b] = _add(out, Animation.TYPE_ROTATION_3D, path, sk.get_bone_name(b))
		if t[0] >= 0 or tm[0] >= 0:
			pos_track[b] = _add(out, Animation.TYPE_POSITION_3D, path, sk.get_bone_name(b))
	var frames := ceili(src.length * FPS)
	for f in frames + 1:
		var t := minf(f / FPS, src.length)
		var g := pose(src, sk, tracks, t)
		var gm: Array[Transform3D] = []
		for b in n:
			var m := mate[b]
			var d := g[m].basis.orthonormalized() * rest[m].inverse()
			var o := g[m].origin
			gm.append(Transform3D(S * d * S * rest[b], Vector3(-o.x, o.y, o.z)))
		for b in n:
			if not rot_track.has(b) and not pos_track.has(b):
				continue
			var p := sk.get_bone_parent(b)
			var local := gm[p].affine_inverse() * gm[b] if p >= 0 else gm[b]
			if rot_track.has(b):
				out.rotation_track_insert_key(rot_track[b], t, local.basis.get_rotation_quaternion())
			if pos_track.has(b):
				out.position_track_insert_key(pos_track[b], t, local.origin)
	return out


## Skeleton-space transforms of every bone at clip time `t` (the clip's
## tracks over the rest pose; `tracks` from LocoBlend.bone_tracks).
static func pose(anim: Animation, sk: Skeleton3D, tracks: Dictionary, t: float) -> Array[Transform3D]:
	var n := sk.get_bone_count()
	var g: Array[Transform3D] = []
	g.resize(n)
	var done := PackedByteArray()
	done.resize(n)
	for i in n:
		_resolve(anim, sk, tracks, t, i, g, done)
	return g


static func _resolve(anim: Animation, sk: Skeleton3D, tracks: Dictionary, t: float, b: int,
		g: Array[Transform3D], done: PackedByteArray) -> void:
	if done[b]:
		return
	var rest := sk.get_bone_rest(b)
	var pos := rest.origin
	var rot := rest.basis.get_rotation_quaternion()
	if tracks.has(b):
		if tracks[b][0] >= 0:
			pos = anim.position_track_interpolate(tracks[b][0], t)
		if tracks[b][1] >= 0:
			rot = anim.rotation_track_interpolate(tracks[b][1], t)
	var local := Transform3D(Basis(rot), pos)
	var p := sk.get_bone_parent(b)
	if p >= 0:
		_resolve(anim, sk, tracks, t, p, g, done)
		g[b] = g[p] * local
	else:
		g[b] = local
	done[b] = 1


static func _add(a: Animation, type: Animation.TrackType, path: String, bone: String) -> int:
	var i := a.add_track(type)
	a.track_set_path(i, NodePath(path + ":" + bone))
	return i
