## A flame for a brazier or a torch: the flame quad, a light that flickers and
## a few embers. Built in code, so the scene only holds its place and size.
class_name ArenaFire
extends Node3D

const FLAME := "res://assets/arena/materials/flame.tres"  # not preloaded: it would leak at exit

## Flame width and height (m).
@export var size := Vector2(0.75, 1.25)
@export var color := Color(1.0, 0.62, 0.32)
@export_range(0.0, 20.0, 0.1) var energy := 3.2
@export_range(0.5, 20.0, 0.1) var light_range := 7.0
@export_range(0, 64, 1) var embers := 12

var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	_t = randf() * 100.0
	if size.x > 0.0:
		var quad := QuadMesh.new()
		quad.size = size
		quad.center_offset = Vector3(0.0, size.y * 0.5, 0.0)
		for i in 2:  # two, out of step: the flame has some body
			var m := MeshInstance3D.new()
			m.mesh = quad
			m.material_override = load(FLAME)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_instance_shader_parameter(&"phase", randf() * 10.0)
			m.position = Vector3(0.0, -0.04, 0.0)
			m.scale = Vector3.ONE * (1.0 if i == 0 else 0.72)
			add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = light_range
	_light.omni_attenuation = 1.4
	_light.light_volumetric_fog_energy = 0.6
	_light.position.y = size.y * 0.45
	add_child(_light)
	if embers > 0:
		add_child(_embers())


func _process(delta: float) -> void:
	_t += delta
	var f := 0.86 + 0.10 * sin(_t * 9.1) * sin(_t * 5.3 + 1.0) + 0.07 * sin(_t * 17.7 + 0.6)
	_light.light_energy = energy * f


func _embers() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = embers
	p.lifetime = 2.2
	p.randomness = 0.7
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 4.5, 3))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = size.x * 0.22
	m.direction = Vector3.UP
	m.spread = 14.0
	m.initial_velocity_min = 0.6
	m.initial_velocity_max = 1.5
	m.gravity = Vector3(0.25, 0.35, 0.15)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.9
	m.turbulence_noise_scale = 2.5
	m.scale_min = 0.5
	m.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.75, 0.35, 1.0))
	fade.set_color(1, Color(0.9, 0.15, 0.02, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	p.process_material = m
	var quad := QuadMesh.new()
	quad.size = Vector2(0.018, 0.018)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(4.0, 4.0, 4.0)
	quad.material = mat
	p.draw_pass_1 = quad
	p.position.y = size.y * 0.25
	return p
