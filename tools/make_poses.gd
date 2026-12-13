## Builds the arm poses no clip has (MEL-wzrk §4) into data/poses/*.tres, which
## `CharacterModel.setup_mixer` loads as the "pose" library ("pose/<name>").
##
##   godot --headless --path . -s res://tools/make_poses.gd
##
## shield_carry: the tower shield between blocks. Strapped along the forearm, it
## rides sideways when the arm hangs, so this one keeps the elbow at the side
## and the forearm forward, level: the board stands upright at the front left.
## Solved on the Idle_Shield body from where the board should face, through the
## shield's own fit (`WeaponData.grip`): rerun it after changing that.
##
## roll_back: the hollow's way off the floor, from lying on its back to its feet
## behind where it lay. Spliced (ROLL_BACK) from the kip-up's curl, the roll
## played backward and the end of a get-up.
##
## back_check_l / back_check_r: the paladin's answer to a player behind it
## (MEL-wzrk): the steps of a 180° turn, then a wide cut. The turn clip's own
## yaw is taken out (the last field of a piece): the action turns the body
## instead, toward the player, so the feet step through the turn.
extends SceneTree

const OUT := "res://data/poses"
const BODY := "ual2/Idle_Shield"
const BONES := ["clavicle_l", "upperarm_l", "lowerarm_l"]
## Model space: +Z the way the body faces, +X its left.
const ELBOW_DIR := Vector3(0.22, -1.0, -0.12)  # from the shoulder
const FACE := Vector3(0.85, 0.0, 0.53)
const UP := Vector3(-0.05, 1.0, 0.0)


## Pieces of clip, [clip, from, to, start, end(, flat)]: clip times, then when
## it plays in the new one; flat: the root keeps its rotation at `from` (the
## clip's yaw taken out). Overlapping pieces crossfade.
const ROLL_BACK := [
	["ual2/KipUp", 0.0, 0.29, 0.0, 0.26],
	["ual1/Roll", 0.62, 0.36, 0.16, 0.50],
	["ual2/LayToIdle", 1.02, 1.53, 0.40, 1.0],
]
## The turn: 180° of steps in 0.45 s (400°/s, the rate the action turns at).
const BACK_CHECK_L := [
	["ual2/Turn180_L", 0.0, 1.67, 0.0, 0.5, true],
	["ual2/Sword_Heavy_C", 0.0, 0.70, 0.3, 1.0],
]
const BACK_CHECK_R := [
	["ual2/Turn180_R", 0.0, 1.67, 0.0, 0.5, true],
	["ual2/Sword_Heavy_C", 0.0, 0.70, 0.3, 1.0],
]
const FPS := 30.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var model: CharacterModel = load("res://scenes/player/character_model.tscn").instantiate()
	root.add_child(model)
	var player := AnimationPlayer.new()
	model.add_child(player)
	model.setup_mixer(player)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var anim := _shield_carry(model, player.get_animation(BODY))
	var err := ResourceSaver.save(anim, OUT + "/shield_carry.tres")
	print("make_poses: shield_carry %s (%d tracks)" % ["OK" if err == OK else "error %d" % err, anim.get_track_count()])
	var roll := _splice(model, player, ROLL_BACK)
	var err2 := ResourceSaver.save(roll, OUT + "/roll_back.tres")
	print("make_poses: roll_back %s (%.2f s)" % ["OK" if err2 == OK else "error %d" % err2, roll.length])
	err = maxi(err, err2) as Error
	for pair: Array in [["back_check_l", BACK_CHECK_L], ["back_check_r", BACK_CHECK_R]]:
		var a := _splice(model, player, pair[1])
		var e := ResourceSaver.save(a, "%s/%s.tres" % [OUT, pair[0]])
		print("make_poses: %s %s (%.2f s)" % [pair[0], "OK" if e == OK else "error %d" % e, a.length])
		err = maxi(err, e) as Error
	quit(0 if err == OK else 1)


func _shield_carry(model: CharacterModel, body: Animation) -> Animation:
	var sk := model.skeleton
	var to_sk := (model.global_transform.affine_inverse() * sk.global_transform).affine_inverse().basis.orthonormalized()
	var g := ClipMirror.pose(body, sk, LocoBlend.bone_tracks(body, sk), 0.0)
	var up := sk.find_bone("upperarm_l")
	var low := sk.find_bone("lowerarm_l")
	var shoulder := g[up]
	# The forearm follows from the board.
	var z := (to_sk * FACE).normalized()
	var y := to_sk * UP
	y = (y - z * y.dot(z)).normalized()
	var w: WeaponData = load("res://data/weapons/tower_shield.tres")
	var low_b := Basis(y.cross(z), y, z) * w.grip.basis.orthonormalized().inverse()
	# The upper arm: aimed, then rolled to where the elbow twists least (its
	# bend against the clip's own).
	var along := (shoulder.basis.inverse() * (g[low].origin - shoulder.origin)).normalized()
	var aim := (to_sk * ELBOW_DIR).normalized()
	var up_b := Basis(Quaternion((shoulder.basis * along).normalized(), aim)) * shoulder.basis
	var hinge := _hinge(shoulder.basis.inverse() * g[low].basis, sk.get_bone_rest(low).basis)
	var best := up_b
	var best_d := INF
	for i in 360:
		var b := Basis(aim, deg_to_rad(i)) * up_b
		var local := b.inverse() * low_b
		var h := _hinge(local, sk.get_bone_rest(low).basis)
		var d := h.angle_to(hinge)
		if d < best_d:
			best_d = d
			best = b
	print("  elbow off its hinge by %.0f°" % rad_to_deg(best_d))
	var locals := {"upperarm_l": g[sk.get_bone_parent(up)].basis.inverse() * best, "lowerarm_l": best.inverse() * low_b}
	var out := Animation.new()
	out.length = 1.0
	for path in Player.upper_body_tracks(sk, "clavicle_l"):
		var bone := String(path).get_slice(":", 1)
		for type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			var src := body.find_track(path, type)
			if src < 0:
				continue
			var t := out.add_track(type)
			out.track_set_path(t, path)
			if type == Animation.TYPE_POSITION_3D:
				out.position_track_insert_key(t, 0.0, body.position_track_interpolate(src, 0.0))
			elif locals.has(bone):
				out.rotation_track_insert_key(t, 0.0, (locals[bone] as Basis).get_rotation_quaternion())
			else:
				out.rotation_track_insert_key(t, 0.0, body.rotation_track_interpolate(src, 0.0))
	return out


## One clip from pieces of others. The pelvis keeps each piece's own ground
## speed, and the root follows it, so the runner moves the body along.
func _splice(model: CharacterModel, player: AnimationPlayer, pieces: Array) -> Animation:
	var sk := model.skeleton
	var n := sk.get_bone_count()
	var rt := sk.find_bone("root")
	var pel := sk.find_bone("pelvis")
	var tracks: Array[Dictionary] = []
	for p: Array in pieces:
		tracks.append(LocoBlend.bone_tracks(player.get_animation(p[0]), sk))
	var length: float = pieces[-1][4]
	var frames := roundi(length * FPS)
	var out := Animation.new()
	out.length = length
	var base := String(ActionRunner.ROOT_TRACK).get_slice(":", 0)
	var rot := PackedInt32Array()
	for b in n:
		rot.append(out.add_track(Animation.TYPE_ROTATION_3D))
		out.track_set_path(rot[b], NodePath(base + ":" + sk.get_bone_name(b)))
	var root_pos := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(root_pos, NodePath(base + ":root"))
	var pel_pos := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pel_pos, NodePath(base + ":pelvis"))
	var first := 0.0
	var last := 0.0
	var at := 0.0
	var prev: Array = []
	prev.resize(pieces.size())
	var keys: Array[Dictionary] = []
	for f in frames + 1:
		var u := minf(f / FPS, length)
		var mix: Array[Quaternion] = []
		var pelvis := Vector3.ZERO
		var vel := 0.0
		for i in pieces.size():
			var p: Array = pieces[i]
			if u < p[3] - 0.001 or u > p[4] + 0.001:
				continue
			var t := lerpf(p[1], p[2], clampf(inverse_lerp(p[3], p[4], u), 0.0, 1.0))
			var g := ClipMirror.pose(player.get_animation(p[0]), sk, tracks[i], t)
			if p.size() > 5 and p[5]:
				# Flat: the whole pose turned back by the root's yaw since `from`.
				var g0 := ClipMirror.pose(player.get_animation(p[0]), sk, tracks[i], p[1])
				var undo := Transform3D(g0[rt].basis * g[rt].basis.inverse(), Vector3.ZERO)
				for b in n:
					g[b] = undo * g[b]
			var ahead := g[pel].origin.z - g[rt].origin.z
			if f == 0:
				first = ahead
			last = ahead
			var v: float = g[pel].origin.z - prev[i] if prev[i] != null else 0.0
			prev[i] = g[pel].origin.z
			var w := 1.0
			if not mix.is_empty():
				w = smoothstep(p[3], pieces[i - 1][4], u)
			for b in n:
				var pb := sk.get_bone_parent(b)
				var q := (g[pb].affine_inverse() * g[b] if pb >= 0 else g[b]).basis.get_rotation_quaternion()
				if mix.size() <= b:
					mix.append(q)
				else:
					mix[b] = mix[b].slerp(q, w)
			pelvis = pelvis.lerp(g[pel].origin - Vector3(0, g[rt].origin.y, g[rt].origin.z), w)
			vel = lerpf(vel, v, w)
		at += vel
		keys.append({"u": u, "mix": mix, "y": pelvis.y, "x": pelvis.x, "at": at})
	for k in keys:
		var u: float = k.u
		var ahead := lerpf(first, last, smoothstep(0.0, length, u))
		var z: float = first + k.at - ahead
		for b in n:
			out.rotation_track_insert_key(rot[b], u, k.mix[b])
		out.position_track_insert_key(root_pos, u, Vector3(0, 0, z))
		var root_b := Basis(k.mix[rt] as Quaternion)
		out.position_track_insert_key(pel_pos, u, root_b.inverse() * Vector3(k.x, k.y, ahead))
	print("  %.2f m back" % -out.position_track_interpolate(root_pos, length).z)
	return out


## The axis a local rotation turns about, from the bone's rest.
static func _hinge(local: Basis, rest: Basis) -> Vector3:
	return (rest.inverse() * local).get_rotation_quaternion().get_axis()
