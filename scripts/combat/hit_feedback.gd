## Turns a HitEvent into feel: hitstop on attacker and victim (per actor, not
## global), camera shake, pad rumble, a spark at the contact point and a
## placeholder impact sound (generated, no asset). Values by tier from
## FeedbackTuning; blocks and deflects (ev.result) have their own.
class_name HitFeedback
extends Node3D

@export var tuning: FeedbackTuning = preload("res://data/tuning/feedback_tuning.tres")
var rig: CameraRig
## Hits played (smoke tests).
var played := 0

var _sound := _make_sound()


func play(ev: HitEvent) -> void:
	played += 1
	var t := tuning
	var heavy := ev.tier == ActionData.Tier.HEAVY or ev.result == HitEvent.Result.GUARD_BREAK
	var stop := t.heavy_hitstop if heavy else t.light_hitstop
	var shake := t.heavy_shake if heavy else t.light_shake
	var sparks := t.heavy_spark_count if heavy else t.light_spark_count
	var pitch := t.heavy_pitch if heavy else t.light_pitch
	match ev.result:
		HitEvent.Result.BLOCKED:
			stop = t.block_hitstop
			shake = 0.0
			sparks = t.block_spark_count
			pitch = t.block_pitch
		HitEvent.Result.DEFLECTED:
			stop = t.deflect_hitstop
			shake = t.deflect_shake
			sparks = t.deflect_spark_count
			pitch = t.deflect_pitch
	stop = minf(stop, t.hitstop_cap)
	for actor in [ev.attacker, ev.victim]:
		if actor != null and actor.has_method("apply_hitstop"):
			actor.apply_hitstop(stop)
	if rig != null and shake > 0.0:
		rig.shake(shake, t.shake_time, t.shake_frequency)
	var weak := t.heavy_rumble_weak if heavy else t.light_rumble_weak
	var strong := t.heavy_rumble_strong if heavy else t.light_rumble_strong
	var dur := t.heavy_rumble_time if heavy else t.light_rumble_time
	# No rumble from scripted runs (smoke tests, headless or with --shots):
	# quitting mid-rumble can leave the motor on.
	if (weak > 0.0 or strong > 0.0) and dur > 0.0 and not "--smoke" in OS.get_cmdline_user_args():
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, weak, strong, dur)
	_spark(ev.position, ev.direction, int(sparks))
	_play_sound(ev.position, pitch)


## Never leave a pad rumbling when the scene ends or the game quits.
func _exit_tree() -> void:
	for pad in Input.get_connected_joypads():
		Input.stop_joy_vibration(pad)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		for pad in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad)


func _spark(at: Vector3, dir: Vector3, count: int) -> void:
	if count <= 0:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.22
	p.direction = -dir if dir != Vector3.ZERO else Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = tuning.spark_speed * 0.5
	p.initial_velocity_max = tuning.spark_speed
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.015, 0.015, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4)
	mesh.material = mat
	p.mesh = mesh
	p.particle_flag_align_y = true
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _play_sound(at: Vector3, pitch: float) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = _sound
	s.volume_db = tuning.sfx_volume_db
	s.pitch_scale = pitch
	add_child(s)
	s.global_position = at
	s.play()
	s.finished.connect(s.queue_free)


## Placeholder impact: a noise crack over a low thump, 0.18 s.
static func _make_sound() -> AudioStreamWAV:
	const RATE := 22050
	var n := int(RATE * 0.18)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var t := float(i) / RATE
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 45.0)
		var thump := sin(TAU * 90.0 * t) * exp(-t * 18.0)
		var v := clampf(crack * 0.6 + thump * 0.7, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
