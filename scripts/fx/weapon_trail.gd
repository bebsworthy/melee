## Ribbon weapon trail (Phase 11): a top-level ImmediateMesh triangle strip
## between the blade's base and tip, sampled each physics tick into a buffer
## and smoothed with Catmull-Rom. Samples age only while the owner isn't in
## hitstop, so the trail freezes on contact. Alpha fades from `alpha` to 0
## over `life` s.
class_name WeaponTrail
extends MeshInstance3D

var color := Color(0.92, 0.95, 1.0)
var subdiv := 4
## Alpha at the blade's base, as a share of the tip's: the arc reads from
## the tip.
var base_alpha := 0.15
## Samples: {a: base, b: tip, age: s}, newest last.
var samples: Array[Dictionary] = []
var _im := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	material_override = m
	global_transform = Transform3D.IDENTITY


## One tick: ages samples by `age_delta` (0 in hitstop), drops those older
## than `life`, adds the blade (a → b) if `emitting`, and rebuilds the mesh.
func tick(age_delta: float, emitting: bool, a: Vector3, b: Vector3, life: float, alpha: float) -> void:
	for s in samples:
		s.age += age_delta
	while not samples.is_empty() and samples[0].age > life:
		samples.pop_front()
	if emitting:
		samples.append({"a": a, "b": b, "age": 0.0})
	_build(life, alpha)


func clear() -> void:
	samples.clear()
	_im.clear_surfaces()


func _build(life: float, alpha: float) -> void:
	_im.clear_surfaces()
	var n := samples.size()
	if n < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n - 1:
		var s0: Dictionary = samples[maxi(i - 1, 0)]
		var s1: Dictionary = samples[i]
		var s2: Dictionary = samples[i + 1]
		var s3: Dictionary = samples[mini(i + 2, n - 1)]
		var steps := subdiv if i < n - 2 else subdiv + 1
		for k in steps:
			var t := float(k) / subdiv
			var age := lerpf(s1.age, s2.age, t)
			var c := Color(color, alpha * clampf(1.0 - age / life, 0.0, 1.0))
			_im.surface_set_color(Color(c, c.a * base_alpha))
			_im.surface_add_vertex(_cr(s0.a, s1.a, s2.a, s3.a, t))
			_im.surface_set_color(c)
			_im.surface_add_vertex(_cr(s0.b, s1.b, s2.b, s3.b, t))
	_im.surface_end()


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
