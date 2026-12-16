## Poses the arena's statues: the game's own body, armor and weapons (all CC0,
## docs/design/04-asset-notes.md) in a frame of a clip, skinned on the CPU and
## written as plain OBJ meshes for tools/blender/arena/make_props.py, which
## turns them into stone.
##   godot --headless --path . -s res://tools/pose_statues.gd -- --out=/abs/dir
extends SceneTree

## name: [armor set ("" = bare body), clip, time (share of its length), right
## hand, left hand, {bone subtree: [clip, share]} taken from other clips].
const STATUES := {
	"guard": ["paladin", &"ual2/Idle_Shield", 0.0, "longsword", "tower_shield", {&"clavicle_l": [&"pose/shield_carry", 0.0]}],
	"death": ["knight", &"ual1/Idle", 0.0, "longsword", "", {&"clavicle_r": [&"ual1/Sword_Attack", 0.2]}],
	"salute": ["knight", &"ual1/Idle", 0.0, "arming_sword", "heater_shield",
		{&"clavicle_r": [&"ual2/Sword_Heavy_A", 0.15], &"clavicle_l": [&"ual2/Idle_Shield", 0.0]}],
	"captain": ["paladin", &"ual1/Idle", 0.0, "longsword", "", {}],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	for id: String in STATUES:
		await _pose(id, STATUES[id], out.path_join("statue_%s.obj" % id))
	quit()


func _pose(id: String, s: Array, path: String) -> void:
	var model: CharacterModel = load("res://scenes/player/character_model.tscn").instantiate()
	model.right_weapon = null
	root.add_child(model)
	await process_frame
	if s[3] != "":
		model.equip(load("res://data/weapons/%s.tres" % s[3]), WeaponData.Hand.RIGHT)
	if s[4] != "":
		model.equip(load("res://data/weapons/%s.tres" % s[4]), WeaponData.Hand.LEFT)
	if s[0] != "":
		for piece in ["undersuit", "legs", "chest", "arms", "helm"]:
			model.dress_piece(load("res://data/armor/%s_%s.tres" % [s[0], piece]))
	var player := AnimationPlayer.new()
	model.add_child(player)
	model.setup_mixer(player)
	var sk := model.skeleton
	var poses := {}
	_sample(player, s[1], s[2])
	for b in sk.get_bone_count():
		poses[b] = [sk.get_bone_pose_position(b), sk.get_bone_pose_rotation(b)]
	for from: StringName in s[5]:
		_sample(player, s[5][from][0], s[5][from][1])
		var top := sk.find_bone(from)
		for b in sk.get_bone_count():
			var p := b
			while p >= 0 and p != top:
				p = sk.get_bone_parent(p)
			if p == top:
				poses[b] = [sk.get_bone_pose_position(b), sk.get_bone_pose_rotation(b)]
	player.active = false
	var rootb := sk.find_bone("root")
	for b: int in poses:
		sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin if b == rootb else poses[b][0])
		sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() if b == rootb else poses[b][1])
	# The finger curl is a modifier: its result only exists while it runs.
	var globals: Array[Transform3D] = []
	var grab := func() -> void:
		globals.clear()
		for b in sk.get_bone_count():
			globals.append(sk.global_transform * sk.get_bone_global_pose(b))
	model.hand_grip.modification_processed.connect(grab)
	await process_frame
	await process_frame
	if globals.is_empty():
		grab.call()
	var f := FileAccess.open(path, FileAccess.WRITE)
	var base := 1
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var fixed := mi.global_transform
		var held := mi.get_parent()
		while held != null and not held is BoneAttachment3D:
			held = held.get_parent()
		if held != null:
			var at := held as BoneAttachment3D
			fixed = globals[sk.find_bone(at.bone_name)] * at.global_transform.affine_inverse() * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var weights = arr[Mesh.ARRAY_WEIGHTS]
			f.store_line("o %s_%d" % [mi.name, si])
			var per := 0 if bones == null or mi.skin == null else int(bones.size() / vs.size())
			var mats: Array[Transform3D] = []
			if per > 0:
				for k in mi.skin.get_bind_count():
					var bn := mi.skin.get_bind_name(k)
					var bi := sk.find_bone(bn) if bn != &"" else mi.skin.get_bind_bone(k)
					mats.append(globals[bi] * mi.skin.get_bind_pose(k))
			for i in vs.size():
				var v := Vector3.ZERO
				if per > 0:
					for k in per:
						var w: float = weights[i * per + k]
						if w > 0.0:
							v += (mats[bones[i * per + k]] * vs[i]) * w
				else:
					v = fixed * vs[i]
				f.store_line("v %.5f %.5f %.5f" % [v.x, v.y, v.z])
			for i in range(0, idx.size(), 3):  # Godot winds clockwise
				f.store_line("f %d %d %d" % [base + idx[i], base + idx[i + 2], base + idx[i + 1]])
			base += vs.size()
	f.close()
	print("STATUE %s: %d vertices -> %s" % [id, base - 1, path])
	model.queue_free()
	await process_frame


func _sample(p: AnimationPlayer, clip: StringName, share: float) -> void:
	p.play(clip)
	p.seek(p.get_animation(clip).length * share, true)
	p.advance(0.0)
