## Puts the arena together from assets/arena/ (built in Blender by
## tools/blender/arena/export_arena.py) and writes scenes/trial/colosseum.tscn:
## the architecture, the props on its slots, fires, collision, gates, sun, sky
## and air.
##   godot --headless --path . -s res://tools/make_colosseum.gd
## Edit this script rather than the scene: it is written over.
extends SceneTree

const OUT := "res://scenes/trial/colosseum.tscn"
const ASSETS := "res://assets/arena/"
const A := 18.0
const B := 13.0
## The wall's collision: its face this far inside the ellipse (the plinth), in
## this many boxes, tall enough that the camera never gets over it.
const WALL_IN := 0.24
const WALL_SEGMENTS := 64
const WALL_H := 9.0
const GATE_HALF := 1.75    # the opening
const GATE_SPRING := 2.1   # where its arch starts
const GATEHOUSE := 3.3
const TUNNEL_END := 6.6
## Toward the sun (Godot axes): from the south-west, through the breach.
const SUN_AZIMUTH := 213.0
const SUN_ELEVATION := 33.0

var scene: Node3D


func _initialize() -> void:
	scene = Node3D.new()
	scene.name = "Colosseum"
	scene.set_script(load("res://scripts/trial/colosseum.gd"))
	var arch: Node3D = load(ASSETS + "colosseum.glb").instantiate()
	arch.name = "Architecture"
	_add(scene, arch)
	_light()
	_props(arch)
	_collision()
	_gates()
	_air()
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, OUT)
	print("%s %s: %d nodes" % ["WROTE" if err == OK else "ERROR: could not write", OUT,
			scene.find_children("*", "", true, true).size()])
	scene.free()
	quit(0 if err == OK else 1)


func _add(parent: Node, n: Node) -> void:
	parent.add_child(n)
	n.owner = scene


func _group(title: String) -> Node3D:
	var n := Node3D.new()
	n.name = title
	_add(scene, n)
	return n


# --- props ------------------------------------------------------------------------

func _props(arch: Node3D) -> void:
	var props := _group("Props")
	var fires := _group("Fires")
	var count := {}
	for n in arch.find_children("SLOT_*", "", true, false):
		var slot := n as Node3D
		var kind := slot.name.trim_prefix("SLOT_").rstrip("0123456789").trim_suffix("_")
		var i: int = count.get(kind, 0)
		count[kind] = i + 1
		var at := slot.transform
		match kind:
			"brazier":
				_prop(props, "brazier", at, "Brazier%d" % i)
				_fire(fires, at * Vector3(0, 1.08, 0), Vector2(0.85, 1.35), 4.5, 9.0, 14)
			"torch":
				_prop(props, "torch", at, "Torch%d" % i)
				_fire(fires, at * Vector3(0, 0.28, 0.215), Vector2(0.28, 0.50), 2.4, 6.0, 5)
			"glow":  # firelight in the gallery, its source out of sight
				_fire(fires, at.origin, Vector2.ZERO, 2.6, 5.5, 0)
			"banner", "banner_purple":
				var b := _prop(props, "banner", at, kind.to_pascal_case() + str(i))
				if kind == "banner_purple":
					scene.set_editable_instance(b, true)
					var mesh := b.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
					for s in mesh.mesh.get_surface_count():
						var purple := load(ASSETS + "materials/%s.tres" % ("banner_purple" if s == 0 else "purple"))
						mesh.set_surface_override_material(s, purple)
			"statue_niche":
				_prop(props, "statue_niche" if i % 2 == 0 else "statue_salute", at, "Statue%d" % i)
			"cell", "gate":
				pass
			_:
				_prop(props, kind, at, kind.to_pascal_case() + str(i))
	print("slots: ", count)


func _prop(parent: Node, id: String, at: Transform3D, title: String) -> Node3D:
	var p: Node3D = load(ASSETS + "props/%s.glb" % id).instantiate()
	p.name = title
	p.transform = at
	_add(parent, p)
	return p


func _fire(parent: Node, at: Vector3, size: Vector2, energy: float, reach: float, embers: int) -> void:
	var f := ArenaFire.new()
	f.name = "Fire%d" % parent.get_child_count()
	f.position = at
	f.size = size
	f.energy = energy
	f.light_range = reach
	f.embers = embers
	_add(parent, f)


# --- collision ----------------------------------------------------------------------

func _collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(scene, body)
	_box(body, "Floor", Vector3(64, 1, 46), Vector3(0, -0.5, 0))
	# The wall: boxes on the chords of the ellipse, left out at the gates.
	var step := TAU / WALL_SEGMENTS
	for i in WALL_SEGMENTS:
		var pts: Array[Vector3] = []
		for t: float in [i * step, (i + 1) * step]:
			var n := Vector2(cos(t) / A, sin(t) / B).normalized()
			pts.append(Vector3(A * cos(t) - n.x * WALL_IN, 0, B * sin(t) - n.y * WALL_IN))
		var mid := (pts[0] + pts[1]) * 0.5
		if absf(mid.z) < GATEHOUSE - 0.6:
			continue
		var along := (pts[1] - pts[0]).normalized()
		var out := Vector3(along.z, 0, -along.x)
		if out.dot(mid) < 0.0:
			out = -out
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		_box(body, "Wall%02d" % i, Vector3((pts[1] - pts[0]).length() + 0.05, WALL_H, 1.0),
				mid + out * 0.5 + Vector3.UP * WALL_H * 0.5, basis)
	# The emperor's box stands out of the wall.
	_box(body, "ImperialBox", Vector3(7.3, WALL_H, 1.6), Vector3(0, WALL_H * 0.5, -(B + 0.80 - 0.86)))
	for s: float in [-1.0, 1.0]:
		var tag := "Death" if s > 0.0 else "Life"
		# Gatehouse front and tunnel walls in one, either side of the opening.
		for side: float in [-1.0, 1.0]:
			var w := GATEHOUSE - GATE_HALF
			_box(body, "%sSide%s" % [tag, "N" if side < 0.0 else "S"], Vector3(TUNNEL_END + 0.82, WALL_H, w),
					Vector3(s * (A - 0.82 + (TUNNEL_END + 0.82) * 0.5), WALL_H * 0.5, side * (GATE_HALF + w * 0.5)))
			_box(body, "%sColumn%s" % [tag, "N" if side < 0.0 else "S"], Vector3(0.86, WALL_H, 0.82),
					Vector3(s * (A - 1.27), WALL_H * 0.5, side * 2.62))
			# The arch's haunches: slabs along the tunnel, on the chords of the vault.
			for k: int in [0, 1]:
				var a0 := deg_to_rad(k * 35.0)
				var a1 := deg_to_rad((k + 1) * 35.0)
				var p0 := Vector2(cos(a0), sin(a0)) * GATE_HALF
				var p1 := Vector2(cos(a1), sin(a1)) * GATE_HALF
				var m := (p0 + p1) * 0.5
				var tilt := atan2(p1.y - p0.y, p1.x - p0.x)
				var dir := Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
				m += dir * 0.2
				_box(body, "%sVault%s%d" % [tag, "N" if side < 0.0 else "S", k],
						Vector3(TUNNEL_END + 0.82, 0.4, (p1 - p0).length() + 0.1),
						Vector3(s * (A - 0.82 + (TUNNEL_END + 0.82) * 0.5), GATE_SPRING + m.y, side * m.x),
						Basis(Vector3.RIGHT, -tilt * side))
		_box(body, tag + "Lintel", Vector3(TUNNEL_END + 0.82, WALL_H - GATE_SPRING - GATE_HALF, GATE_HALF * 2.0),
				Vector3(s * (A - 0.82 + (TUNNEL_END + 0.82) * 0.5), (WALL_H + GATE_SPRING + GATE_HALF) * 0.5, 0))
		_box(body, tag + "End", Vector3(0.6, 5, GATE_HALF * 2.0), Vector3(s * (A + TUNNEL_END + 0.25), 2.5, 0))


func _box(body: Node, title: String, size: Vector3, at: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.name = title
	c.shape = shape
	c.transform = Transform3D(basis, at)
	_add(body, c)


func _gates() -> void:
	for s: float in [-1.0, 1.0]:
		var g := Portcullis.new()
		g.name = "GateOfDeath" if s > 0.0 else "GateOfLife"
		g.collision_layer = 1
		g.collision_mask = 0
		g.position = Vector3(s * (A + 0.30), 0, 0)
		g.rotation.y = -s * PI / 2.0
		_add(scene, g)
		var m: Node3D = load(ASSETS + "props/gate.glb").instantiate()
		m.name = "Model"
		_add(g, m)
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.7, 4.1, 0.2)
		var c := CollisionShape3D.new()
		c.name = "Shape"
		c.shape = shape
		c.position.y = 2.05
		_add(g, c)


# --- light and air --------------------------------------------------------------------

func _light() -> void:
	var az := deg_to_rad(SUN_AZIMUTH)
	var el := deg_to_rad(SUN_ELEVATION)
	var to_sun := Vector3(cos(az) * cos(el), sin(el), -sin(az) * cos(el))
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(-to_sun)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 2.9
	sun.light_angular_distance = 0.5
	sun.light_volumetric_fog_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_blur = 0.8
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 75.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.24
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	_add(scene, sun)

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load(ASSETS + "materials/sky.gdshader")
	sky_mat.set_shader_parameter(&"noise_tex", load(ASSETS + "textures/clouds_arh.jpg"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.4
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.tonemap_white = 8.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = false
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0045
	env.volumetric_fog_albedo = Color(1.0, 0.94, 0.86)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.04
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	_add(scene, we)

	# What armor and blades mirror: the arena, not just the sky.
	var probe := ReflectionProbe.new()
	probe.name = "Reflections"
	probe.size = Vector3(42, 24, 32)
	probe.position = Vector3(0, 11.5, 0)
	probe.origin_offset = Vector3(0, -8.5, 0)
	probe.box_projection = true
	probe.max_distance = 60.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	_add(scene, probe)


## Dust in the sun, and sand blown low across the floor.
func _air() -> void:
	var air := ArenaAir.new()
	air.name = "Air"
	_add(scene, air)
