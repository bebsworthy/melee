## Prints what the imported assets actually contain (clip lengths, loop modes,
## root-motion displacement, node paths, weapon sockets).
## Run: godot --headless --path . -s res://tools/inspect_assets.gd
extends SceneTree

const LIBS := {
	"ual1": "res://assets/animations/UAL1_Standard_RM.glb",
	"ual2": "res://assets/animations/UAL2_Standard_RM.glb",
}
const CHARACTER := "res://assets/characters/ubc/Superhero_Male_FullBody.gltf"
const SWORD := "res://assets/_private/weapons/mw_arming_sword.glb"
const ROOT_TRACK := "Armature/Skeleton3D:root"


func _init() -> void:
	for lib_name in LIBS:
		var lib: AnimationLibrary = load(LIBS[lib_name])
		print("\n== library %s (%d clips)" % [lib_name, lib.get_animation_list().size()])
		for anim_name in lib.get_animation_list():
			var a := lib.get_animation(anim_name)
			var line := "  %-26s %5.2fs  loop=%d  tracks=%d" % [anim_name, a.length, a.loop_mode, a.get_track_count()]
			var ti := a.find_track(NodePath(ROOT_TRACK), Animation.TYPE_POSITION_3D)
			if ti >= 0:
				var p0 := a.position_track_interpolate(ti, 0.0)
				var p1 := a.position_track_interpolate(ti, a.length)
				var d := p1 - p0
				line += "  root Δ=(%+.2f, %+.2f, %+.2f) |xz|=%.2fm  %.2fm/s" % [
					d.x, d.y, d.z, Vector2(d.x, d.z).length(), Vector2(d.x, d.z).length() / a.length]
			else:
				line += "  (no root position track)"
			print(line)
		if lib_name == "ual1":
			var a0 := lib.get_animation(lib.get_animation_list()[0])
			print("  sample track paths: ", [a0.track_get_path(0), a0.track_get_path(1), a0.track_get_path(2)])

	print("\n== character")
	var ch := (load(CHARACTER) as PackedScene).instantiate()
	_print_tree(ch, "")
	ch.free()
	print("\n== sword")
	var sw := (load(SWORD) as PackedScene).instantiate()
	_print_tree(sw, "")
	sw.free()
	quit(0)


func _print_tree(n: Node, indent: String) -> void:
	var extra := ""
	if n is Node3D:
		extra = " pos=%s rot=%s" % [n.position, n.rotation_degrees]
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		extra += " bones=%d  hand_r=%d root=%d  hand_r global rest=%s" % [
			sk.get_bone_count(), sk.find_bone("hand_r"), sk.find_bone("root"),
			sk.get_bone_global_rest(sk.find_bone("hand_r"))]
	print("%s%s (%s)%s" % [indent, n.name, n.get_class(), extra])
	for c in n.get_children():
		_print_tree(c, indent + "  ")
