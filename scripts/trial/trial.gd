## The Trial of Arms (docs/design/10-trial-spec.md). Phase A: the colosseum with
## the player and one hollow, the gates on a key (G). The ladder, Favor and the
## rest come with phases B to D.
##
## Headless check: godot --headless --path . res://scenes/trial/trial.tscn -- --smoke
##   the wall holds all the way round, the camera stays inside it, the navmesh
##   covers the sand and reaches into the Gate of Death's tunnel, both gates
##   stop a body when down and let it through when up.
## Pictures (windowed): -- --shots=/abs/dir [--only=<view>,...] saves each view
##   in VIEWS; --fps prints the frame time in a few of them.
extends Node3D

@onready var colosseum: Colosseum = $Colosseum
@onready var player: Player = $Player
@onready var rig: CameraRig = $CameraRig
@onready var hollow: Hollow = $Hollow

var overlay: DebugOverlay
var input_bar: InputBar
var panel: TuningPanel
var feedback: HitFeedback
var hud: Hud
var _region: NavigationRegion3D

## Places to look from: [eye, look at]. "play" is the game's own camera.
const VIEWS := {
	"play": [],
	"east": [Vector3(-13.5, 2.6, 2.0), Vector3(12, 3.6, -1.0)],
	"west": [Vector3(12.5, 2.2, -2.5), Vector3(-14, 4.2, 2.5)],
	"box": [Vector3(3.5, 2.0, 6.5), Vector3(-1.0, 4.6, -13)],
	"south": [Vector3(-4, 2.2, -8.5), Vector3(4, 6.0, 13)],
	"death": [Vector3(9.5, 1.7, 1.6), Vector3(18, 2.9, -0.3)],
	"life": [Vector3(-8.5, 1.7, -2.4), Vector3(-18, 3.4, 0.3)],
	"tunnel": [Vector3(21.5, 1.7, 0.6), Vector3(8, 1.9, -1.0)],
	"wall": [Vector3(6.5, 1.5, 9.0), Vector3(10.2, 2.3, 12.5)],
	"sand": [Vector3(-5.5, 3.2, 0.6), Vector3(0.5, 0.0, 0.0)],
	"top": [Vector3(-19, 15.5, 13.5), Vector3(5, 2.0, -3)],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var scripted := "--smoke" in args or "--fps" in args or not _arg("--shots=").is_empty()
	overlay = DebugOverlay.new()
	overlay.player = player
	overlay.rig = rig
	overlay.enemies = [hollow]
	overlay.visible = not scripted
	add_child(overlay)
	input_bar = InputBar.new()
	input_bar.player = player
	input_bar.visible = not scripted
	add_child(input_bar)
	add_child(Sfx.new())
	add_child(Vfx.new())
	for a: Node in [player, hollow]:
		ActorFx.attach(a)
		BodyIK.attach(a)
	feedback = HitFeedback.new()
	feedback.rig = rig
	add_child(feedback)
	player.hit_landed.connect(feedback.play)
	hollow.hit_landed.connect(feedback.play)
	hollow.set_target(player)
	hollow.active = not scripted
	rig.auto_enabled = not scripted
	_bake_navmesh()
	hud = Hud.new()
	hud.player = player
	add_child(hud)
	panel = TuningPanel.new()
	panel.resources = [player.tuning, player.crit, player.armor_tuning, rig.tuning, feedback.tuning,
		Vfx.main.tuning, (player.get_node(^"IK") as BodyIK).tuning, Sfx.main.library, hollow.ai_data,
		hollow.body_tuning]
	add_child(panel)
	add_child(TimeControls.new())
	panel.opened_changed.connect(_on_panel_opened)
	if "--smoke" in args:
		_smoke()
	elif scripted:
		_pictures()


## The value of a "--name=value" argument ("" without it).
func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _on_panel_opened(open: bool) -> void:
	player.input_enabled = not open
	rig.input_enabled = not open
	if open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_gates"):
		colosseum.gate_of_life.toggle()
		colosseum.gate_of_death.toggle()
	if event.is_action_pressed(&"release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not panel.is_open \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


## Baked once from the static collision. The gates aren't part of it: a path
## leads through them, and they stop a body while they are down.
func _bake_navmesh() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nm.geometry_source_group_name = &"trial_nav_source"
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	nm.filter_baking_aabb = AABB(Vector3(-26, -1, -15), Vector3(52, 4, 30))
	colosseum.get_node(^"Collision").add_to_group(&"trial_nav_source")
	_region = NavigationRegion3D.new()
	_region.name = "Navigation"
	_region.navigation_mesh = nm
	add_child(_region)
	_region.bake_navigation_mesh(false)


# --- pictures -------------------------------------------------------------------------

func _pictures() -> void:
	var dir := _arg("--shots=")
	var only := _arg("--only=").split(",", false)
	hud.visible = "--hud" in OS.get_cmdline_user_args()
	var cam := Camera3D.new()
	cam.fov = rig.tuning.fov
	add_child(cam)
	hollow.get_node(^"HP").visible = false
	await _frames(40)
	for view: String in VIEWS:
		if not only.is_empty() and not view in only:
			continue
		var v: Array = VIEWS[view]
		if v.is_empty():
			rig.camera.make_current()
		else:
			cam.look_at_from_position(v[0], v[1])
			cam.make_current()
		if view == "tunnel":
			colosseum.gate_of_death.open()
			await get_tree().create_timer(2.2).timeout
		await _frames(24)
		if "--fps" in OS.get_cmdline_user_args():
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			await _frames(20)
			var t0 := Time.get_ticks_usec()
			await _frames(120)
			var ms := (Time.get_ticks_usec() - t0) / 120000.0
			print("FPS %s: %.2f ms a frame, %d draws, %dk primitives" % [view, ms,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		if dir != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("trial_%s.png" % view))
			print("SHOT ", view)
	await _quiet()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _quiet() -> void:
	Sfx.main.silence()
	await _frames(3)
	await get_tree().create_timer(0.1, true, false, true).timeout


# --- headless smoke ---------------------------------------------------------------------

func _smoke() -> void:
	var fails := PackedStringArray()
	await _wait(0.5)
	if not player.is_on_floor():
		fails.append("player not on the sand (y %.2f)" % player.global_position.y)
	var wall := _smoke_wall(fails)
	var cam := await _smoke_camera(fails)
	var nav := _smoke_navmesh(fails)
	var gates := await _smoke_gates(fails)
	var run := await _smoke_run(fails)
	var fight := await _smoke_enemy(fails)
	if fails.is_empty():
		print("SMOKE_OK trial: %s; %s; %s; %s; %s; %s" % [wall, cam, nav, gates, run, fight])
	else:
		print("SMOKE_FAIL trial: " + "; ".join(fails))
	await _quiet()
	get_tree().quit(0 if fails.is_empty() else 1)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


## How far a body's capsule gets along `dir` from `from` (m) before the world stops it.
func _cast(from: Vector3, dir: Vector3, reach := 30.0) -> float:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform.origin = from + Vector3.UP * 0.95
	q.motion = dir * reach
	q.collision_mask = 1
	return get_world_3d().direct_space_state.cast_motion(q)[0] * reach


## All the way round, a body from the middle is stopped by the wall: not
## through it, and not by something standing out in the sand.
func _smoke_wall(fails: PackedStringArray) -> String:
	var near := INF
	var far := 0.0
	for i in 72:
		var a := TAU * i / 72.0
		var dir := Vector3(cos(a), 0, sin(a))
		var gap := Colosseum.to_wall(dir * _cast(Vector3.ZERO, dir))
		near = minf(near, gap)
		far = maxf(far, gap)
		if gap < 0.0 and absf(sin(a)) > 0.1:
			fails.append("wall open at %d deg (%.2f m past it)" % [roundi(rad_to_deg(a)), -gap])
		elif gap > 2.4:
			fails.append("stopped %.2f m short of the wall at %d deg" % [gap, roundi(rad_to_deg(a))])
	return "wall stops a body %.2f..%.2f m from its line" % [near, far]


## Backed up against the wall and looking along and away from it, the camera
## stays on the sand's side.
func _smoke_camera(fails: PackedStringArray) -> String:
	var home := player.global_transform
	var worst := INF
	for i in 24:
		var a := TAU * i / 24.0
		var dir := Vector3(cos(a), 0, sin(a))
		player.global_position = dir * (_cast(Vector3.ZERO, dir) - 0.1)
		player.reset_physics_interpolation()
		# The rig follows the interpolated body: a teleport takes it a few ticks.
		for k in 4:
			await get_tree().physics_frame
		await get_tree().process_frame
		rig.snap()
		for look: Vector2 in [Vector2(0, -15), Vector2(0, -60), Vector2(0, 35), Vector2(80, -15), Vector2(-80, 10)]:
			rig.yaw = atan2(dir.x, dir.z) + deg_to_rad(look.x)
			rig.pitch = deg_to_rad(look.y)
			for k in 3:
				await get_tree().physics_frame
			await get_tree().process_frame
			var gap := Colosseum.to_wall(rig.camera.global_position)
			worst = minf(worst, gap)
			if gap < 0.0 and absf(rig.camera.global_position.z) > Colosseum.GATE_HALF:
				fails.append("camera %.2f m into the wall at %d deg, look %s" % [-gap, roundi(rad_to_deg(a)), look])
	player.global_transform = home
	player.reset_physics_interpolation()
	rig.snap()
	return "camera at least %.2f m inside" % worst


func _smoke_navmesh(fails: PackedStringArray) -> String:
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_force_update(map)
	var points := 0
	for x in range(-17, 18):
		for z in range(-12, 13):
			var p := Vector3(x, 0, z)
			if Colosseum.to_wall(p) < 2.0:
				continue
			points += 1
			var off := NavigationServer3D.map_get_closest_point(map, p) - p
			if Vector2(off.x, off.z).length() > 0.3:
				fails.append("no navmesh at %s" % p)
	var from := colosseum.enemy_start().origin
	var path := NavigationServer3D.map_get_path(map, from, Vector3.ZERO, true)
	if path.is_empty() or path[0].distance_to(from) > 1.0 or path[-1].length() > 0.6:
		fails.append("no path from the Gate of Death's tunnel to the middle (%s)" % path)
	return "navmesh over %d points and the tunnel" % points


## Each gate stops a body while it is down, not while it is up.
func _smoke_gates(fails: PackedStringArray) -> String:
	for g: Portcullis in [colosseum.gate_of_life, colosseum.gate_of_death]:
		var dir := Vector3(signf(g.position.x), 0, 0)
		var from := dir * 12.0
		var shut := _cast(from, dir, 10.0)
		g.open()
		await g.moved
		await get_tree().physics_frame
		var open := _cast(from, dir, 10.0)
		g.close()
		await g.moved
		await get_tree().physics_frame
		var again := _cast(from, dir, 10.0)
		if shut > 6.2 or absf(again - shut) > 0.05:
			fails.append("%s lets a body through when down (%.2f, %.2f m)" % [g.name, shut, again])
		if open < 9.9:
			fails.append("%s blocks when up (%.2f m)" % [g.name, open])
	return "gates open and shut"


## Sprinting into the wall and along it: never through, never off the floor.
func _smoke_run(fails: PackedStringArray) -> String:
	rig.yaw = PI
	player.input_override = {"move": Vector2(0, -1), "roll": true}  # +Z: the south wall
	await _wait(3.5)
	player.input_override = {"move": Vector2(1, -0.6), "roll": true}
	await _wait(2.0)
	player.input_override = {"move": Vector2.ZERO}
	var gap := Colosseum.to_wall(player.global_position)
	if gap < 0.3 or gap > 3.0 or absf(player.global_position.y) > 0.05:
		fails.append("sprint at the wall ended at %s (%.2f m from it)" % [player.global_position, gap])
	player.input_override = null
	return "sprint into the wall stops %.2f m from it" % gap


## An enemy in the tunnel behind the open Gate of Death comes out to the player.
func _smoke_enemy(fails: PackedStringArray) -> String:
	player.global_position = Vector3(9, 0, 0)
	player.reset_physics_interpolation()
	hollow.global_transform = colosseum.enemy_start()
	hollow.home = Transform3D(hollow.basis, Vector3.ZERO)
	hollow.reset_physics_interpolation()
	colosseum.gate_of_death.open()
	await colosseum.gate_of_death.moved
	hollow.active = true
	var t := 0.0
	while t < 12.0 and hollow.global_position.x > 14.0:
		await _wait(0.25)
		t += 0.25
	hollow.active = false
	if hollow.global_position.x > 14.0:
		fails.append("the hollow stayed in the tunnel (%s)" % hollow.global_position)
	return "a hollow walks out in %.1f s" % t
