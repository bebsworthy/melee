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
extends SceneTree

const OUT := "res://data/poses"
const BODY := "ual2/Idle_Shield"
const BONES := ["clavicle_l", "upperarm_l", "lowerarm_l"]
## Model space: +Z the way the body faces, +X its left.
const ELBOW_DIR := Vector3(0.22, -1.0, -0.12)  # from the shoulder
const FACE := Vector3(0.85, 0.0, 0.53)
const UP := Vector3(-0.05, 1.0, 0.0)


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


## The axis a local rotation turns about, from the bone's rest.
static func _hinge(local: Basis, rest: Basis) -> Vector3:
	return (rest.inverse() * local).get_rotation_quaternion().get_axis()
