## The arena's air: dust in the sun, and sand blown low across the floor. Built
## in code: the same nodes saved in a scene leak a shader at exit (Godot 4.7.2).
class_name ArenaAir
extends Node3D


func _ready() -> void:
	var motes := GPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 260
	motes.lifetime = 12.0
	motes.preprocess = 12.0
	motes.position = Vector3(0, 3.0, 0)
	motes.visibility_aabb = AABB(Vector3(-19, -4, -14), Vector3(38, 9, 28))
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(17, 3.0, 12)
	m.gravity = Vector3.ZERO
	m.direction = Vector3(0.8, 0.1, 0.5)
	m.spread = 40.0
	m.initial_velocity_min = 0.05
	m.initial_velocity_max = 0.30
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.25
	m.turbulence_noise_scale = 5.0
	m.scale_min = 0.5
	m.scale_max = 1.6
	m.color_ramp = _ramp([Color(1, 0.93, 0.8, 0), Color(1, 0.93, 0.8, 0.75), Color(1, 0.93, 0.8, 0)])
	motes.process_material = m
	motes.draw_pass_1 = _puff(Vector2(0.022, 0.022), Color(1, 0.95, 0.85), false)
	add_child(motes)
	var blown := GPUParticles3D.new()
	blown.name = "BlownSand"
	blown.amount = 26
	blown.lifetime = 5.0
	blown.preprocess = 5.0
	blown.position = Vector3(-2, 0.25, 0)
	blown.visibility_aabb = AABB(Vector3(-20, -1, -15), Vector3(44, 4, 30))
	blown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := ParticleProcessMaterial.new()
	s.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(13, 0.05, 9)
	s.gravity = Vector3(0, 0.02, 0)
	s.direction = Vector3(0.85, 0.02, 0.45)
	s.spread = 8.0
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.5
	s.angle_min = -180.0
	s.angle_max = 180.0
	s.scale_min = 0.7
	s.scale_max = 1.7
	s.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	blown.process_material = s
	blown.draw_pass_1 = _puff(Vector2(2.2, 1.1), Color(0.86, 0.70, 0.50, 0.10), true)
	add_child(blown)


func _ramp(colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _puff(size: Vector2, color: Color, soft: bool) -> QuadMesh:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.albedo_texture = t
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	if soft:  # no hard line where a puff meets the floor
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 0.5
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	return q
