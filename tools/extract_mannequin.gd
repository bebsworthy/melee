## Extracts Quaternius' UAL mannequin (the body the UAL clips were authored on)
## from UAL1_Standard_RM.glb into a mesh + skeleton GLB without animations:
## assets/characters/mannequin/UAL_Mannequin.glb. Its rest pose and proportions
## match the clips exactly, so feet stay on the floor without retargeting.
## Run: godot --headless --path . -s res://tools/extract_mannequin.gd
extends SceneTree

const SRC := "res://assets/animations/UAL1_Standard_RM.glb"
const OUT := "res://assets/characters/mannequin/UAL_Mannequin.glb"


func _init() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(SRC), state) != OK:
		printerr("EXTRACT_FAIL cannot read ", SRC)
		quit(1)
		return
	var scene := doc.generate_scene(state)
	scene.name = "UAL_Mannequin"
	for ap in scene.find_children("*", "AnimationPlayer", true, false):
		ap.get_parent().remove_child(ap)
		ap.free()
	var out_doc := GLTFDocument.new()
	var out_state := GLTFState.new()
	var err := out_doc.append_from_scene(scene, out_state)
	if err == OK:
		err = out_doc.write_to_filesystem(out_state, ProjectSettings.globalize_path(OUT))
	scene.free()
	print("EXTRACT_OK " + OUT if err == OK else "EXTRACT_FAIL error %d" % err)
	quit(0 if err == OK else 1)
