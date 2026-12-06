## Pooled combat effects (Phase 11), coded by outcome: pre-built
## CPUParticles3D bursts restarted in place (blood, sparks, dust, heal motes),
## the deflect star billboard and light pulse, and rings (guard break at the
## chest, body falls on the ground). `Vfx.main` is the arena's; without one
## the calls are no-ops. Values: VfxTuning (data/tuning/vfx_tuning.tres).
class_name Vfx
extends Node3D

static var main: Vfx

const POOL := 6

@export var tuning: VfxTuning = preload("res://data/tuning/vfx_tuning.tres")
## Effects played per event (smoke checks): hit, hit_heavy, block, deflect,
## guard_break, dust, body_fall, heal.
var counts := {}
var recent: Array[Dictionary] = []

var _bursts := {}
var _next := {}
var _stars: Array[Sprite3D] = []
var _rings: Array[Sprite3D] = []
var _lights: Array[OmniLight3D] = []
## Running sprite / light animations: {node, kind, t, ...}.
var _anims: Array[Dictionary] = []


func _enter_tree() -> void:
	main = self


func _exit_tree() -> void:
	if main == self:
		main = null


func _ready() -> void:
	var t := tuning
	_pool(&"blood", func() -> CPUParticles3D: return _droplets(t.blood_count, t.blood_life, t.blood_color))
	_pool(&"blood_heavy", func() -> CPUParticles3D:
		return _droplets(int(t.blood_count * t.blood_heavy_mult), t.blood_life * 1.2, t.blood_color))
	_pool(&"spark_block", func() -> CPUParticles3D:
		return _sparks(t.block_sparks, t.block_spark_life, Color(1.0, 0.75, 0.45)))
	_pool(&"spark_deflect", func() -> CPUParticles3D:
		return _sparks(t.deflect_sparks, t.deflect_spark_life, t.deflect_color, 1.6))
	_pool(&"dust_step", func() -> CPUParticles3D: return _dust(t.step_dust, 0.5, 0.25))
	_pool(&"dust_roll", func() -> CPUParticles3D: return _dust(t.roll_dust, 0.7, 0.4))
	_pool(&"dust_big", func() -> CPUParticles3D: return _dust(t.fall_dust, 0.9, 0.55))
	_pool(&"heal", func() -> CPUParticles3D: return _motes(t.heal_motes, t.heal_color))
	var star := _star_texture()
	var ring := _ring_texture()
	for i in 3:
		_stars.append(_sprite(star, true))
		_rings.append(_sprite(ring, true))
		_rings.append(_sprite(ring, false))
	for i in 2:
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		add_child(l)
		_lights.append(l)


# --- events ---------------------------------------------------------------------------

## A flesh hit: dark droplets thrown along the hit direction.
func hit(at: Vector3, dir: Vector3, heavy: bool) -> void:
	_burst(&"blood_heavy" if heavy else &"blood", at, dir)
	_count(&"hit_heavy" if heavy else &"hit")


func block(at: Vector3, dir: Vector3) -> void:
	_burst(&"spark_block", at, -dir)
	_count(&"block")


## Gold-white sparks, a growing star and a light pulse.
func deflect(at: Vector3, dir: Vector3) -> void:
	var t := tuning
	_burst(&"spark_deflect", at, -dir)
	var s: Sprite3D = _take(_stars)
	s.global_position = at
	s.reset_physics_interpolation()
	s.modulate = t.deflect_color
	_play_anim({"node": s, "kind": "grow", "from": t.star_from, "to": t.star_to, "grow": t.star_grow,
		"fade": t.star_fade})
	var l: OmniLight3D = _lights[0] if not _lights[0].visible else _lights[1]
	l.global_position = at
	l.reset_physics_interpolation()
	l.light_color = t.deflect_color
	l.omni_range = t.light_range
	_play_anim({"node": l, "kind": "light", "energy": t.light_energy, "time": t.light_time})
	_count(&"deflect")


## A ring at the chest and dust at the feet.
func guard_break(at: Vector3, dir: Vector3, feet: Vector3) -> void:
	var t := tuning
	_burst(&"spark_block", at, -dir)
	_ring(at, true, t.ring_from, t.ring_to, t.ring_time, Color(1.0, 0.8, 0.5, 0.9))
	_burst(&"dust_big", feet, Vector3.UP)
	_count(&"guard_break")


## Dust puffs at the feet: &"step", &"roll".
func dust(at: Vector3, kind: StringName) -> void:
	_burst(&"dust_roll" if kind == &"roll" else &"dust_step", at, Vector3.UP)
	_count(&"dust")


## A body hitting the ground: dust and a flat ring.
func body_fall(at: Vector3) -> void:
	var t := tuning
	_burst(&"dust_big", at, Vector3.UP)
	_ring(at + Vector3.UP * 0.03, false, 0.2, t.fall_ring, t.fall_ring_time, t.dust_color)
	_count(&"body_fall")


## A soft rising glow of motes round the body (no flash).
func heal(at: Vector3) -> void:
	_burst(&"heal", at, Vector3.UP)
	_count(&"heal")


# --- animation ----------------------------------------------------------------------

func _process(delta: float) -> void:
	for i in range(_anims.size() - 1, -1, -1):
		var a: Dictionary = _anims[i]
		a.t += delta
		var done := false
		match a.kind:
			"grow":
				var s: Sprite3D = a.node
				var k := clampf(a.t / a.grow, 0.0, 1.0)
				s.pixel_size = lerpf(a.from, a.to, k) / 128.0
				s.modulate.a = 1.0 - clampf((a.t - a.grow) / a.fade, 0.0, 1.0)
				done = a.t >= a.grow + a.fade
			"ring":
				var s: Sprite3D = a.node
				var k := clampf(a.t / a.time, 0.0, 1.0)
				s.pixel_size = lerpf(a.from, a.to, 1.0 - pow(1.0 - k, 2.0)) / 128.0
				s.modulate.a = a.alpha * (1.0 - k)
				done = k >= 1.0
			"light":
				var l: OmniLight3D = a.node
				l.light_energy = a.energy * (1.0 - clampf(a.t / a.time, 0.0, 1.0))
				done = a.t >= a.time
		if done:
			a.node.visible = false
			_anims.remove_at(i)


func _play_anim(a: Dictionary) -> void:
	for i in range(_anims.size() - 1, -1, -1):
		if _anims[i].node == a.node:
			_anims.remove_at(i)
	a.t = 0.0
	a.node.visible = true
	_anims.append(a)


func _ring(at: Vector3, chest: bool, from: float, to: float, time: float, col: Color) -> void:
	var pick: Array[Sprite3D] = []
	for r in _rings:
		if (r.billboard == BaseMaterial3D.BILLBOARD_ENABLED) == chest:
			pick.append(r)
	var s: Sprite3D = _take(pick)
	s.global_position = at
	s.reset_physics_interpolation()
	s.modulate = col
	_play_anim({"node": s, "kind": "ring", "from": from, "to": to, "time": time, "alpha": col.a})


## The first idle node of `list`, else the one shown longest.
func _take(list: Array) -> Node3D:
	for n in list:
		if not n.visible:
			return n
	for a in _anims:
		if a.node in list:
			return a.node
	return list[0]


func _count(kind: StringName) -> void:
	counts[kind] = counts.get(kind, 0) + 1
	recent.append({"frame": Engine.get_physics_frames(), "id": kind})
	if recent.size() > 64:
		recent.pop_front()


## Effects of `kind` on the current physics frame.
func played_now(kind: StringName) -> int:
	var n := 0
	var f := Engine.get_physics_frames()
	for r in recent:
		if r.frame == f and r.id == kind:
			n += 1
	return n


# --- pools --------------------------------------------------------------------------

func _pool(kind: StringName, make: Callable) -> void:
	var list: Array[CPUParticles3D] = []
	for i in POOL:
		var p: CPUParticles3D = make.call()
		p.one_shot = true
		p.emitting = false
		p.local_coords = false
		add_child(p)
		list.append(p)
	_bursts[kind] = list
	_next[kind] = 0


func _burst(kind: StringName, at: Vector3, dir: Vector3) -> void:
	var list: Array = _bursts[kind]
	var i: int = _next[kind]
	_next[kind] = (i + 1) % list.size()
	var p: CPUParticles3D = list[i]
	p.global_position = at
	p.reset_physics_interpolation()
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.restart()
	p.emitting = true


func _droplets(count: int, life: float, col: Color) -> CPUParticles3D:
	var p := _base(count, life)
	p.spread = 35.0
	p.initial_velocity_min = tuning.blood_speed * 0.4
	p.initial_velocity_max = tuning.blood_speed
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var m := SphereMesh.new()
	m.radius = 0.02
	m.height = 0.04
	m.radial_segments = 6
	m.rings = 3
	m.material = _unshaded(col)
	p.mesh = m
	return p


func _sparks(count: int, life: float, col: Color, speed_mult := 1.0) -> CPUParticles3D:
	var p := _base(count, life)
	p.spread = 75.0
	p.initial_velocity_min = tuning.spark_speed * 0.5 * speed_mult
	p.initial_velocity_max = tuning.spark_speed * speed_mult
	p.gravity = Vector3(0, -6.0, 0)
	p.particle_flag_align_y = true
	var m := BoxMesh.new()
	m.size = Vector3(0.012, 0.09, 0.012)
	m.material = _unshaded(col)
	p.mesh = m
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	return p


func _dust(count: int, life: float, size: float) -> CPUParticles3D:
	var p := _base(count, life)
	p.explosiveness = 0.9
	p.spread = 80.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.3, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	p.mesh = _billboard_quad(size, tuning.dust_color)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.scale_amount_curve = _curve_up()
	p.color_ramp = _fade_ramp(tuning.dust_color)
	return p


func _motes(count: int, col: Color) -> CPUParticles3D:
	var p := _base(count, 1.1)
	p.explosiveness = 0.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.45
	p.emission_ring_inner_radius = 0.25
	p.emission_ring_height = 1.4
	p.spread = 10.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 0.9
	p.gravity = Vector3.ZERO
	p.mesh = _billboard_quad(0.06, col)
	p.color_ramp = _fade_ramp(col)
	return p


func _base(count: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = maxi(count, 1)
	p.lifetime = life
	p.explosiveness = 1.0
	p.randomness = 0.3
	return p


func _unshaded(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


func _billboard_quad(size: float, col: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_dot()
	m.albedo_color = Color(1, 1, 1, col.a)
	q.material = m
	return q


func _fade_ramp(col: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(col, col.a))
	g.set_color(1, Color(col, 0.0))
	return g


func _curve_up() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.0))
	return c


func _sprite(tex: Texture2D, billboard: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.shaded = false
	s.no_depth_test = false
	s.transparent = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	if not billboard:
		s.rotation_degrees.x = -90.0
	s.visible = false
	s.top_level = true
	add_child(s)
	return s


# --- generated textures -------------------------------------------------------------

func _soft_dot() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - r, 0.0, 1.0) ** 1.5))
	return ImageTexture.create_from_image(img)


## Four long spikes and four short ones over a soft core.
func _star_texture() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r := p.length()
			var core := exp(-r * r * 40.0)
			var a := exp(-absf(p.x) * 40.0) * maxf(1.0 - absf(p.y), 0.0) + exp(-absf(p.y) * 40.0) * maxf(1.0 - absf(p.x), 0.0)
			var q := p.rotated(PI / 4.0)
			var b := 0.5 * (exp(-absf(q.x) * 50.0) * maxf(1.0 - absf(q.y) * 1.6, 0.0)
					+ exp(-absf(q.y) * 50.0) * maxf(1.0 - absf(q.x) * 1.6, 0.0))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(core + a + b, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _ring_texture() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			img.set_pixel(x, y, Color(1, 1, 1, exp(-pow((r - 0.85) / 0.07, 2.0))))
	return ImageTexture.create_from_image(img)
