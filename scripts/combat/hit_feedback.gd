## Turns a HitEvent into feel: hitstop on attacker and victim (per actor, not
## global), camera shake and pad rumble (FeedbackTuning, by tier; blocks,
## deflects and guard breaks have their own), and one sound (Sfx) and one
## effect (Vfx) coded by outcome, on the hit-detection tick. Blocks and
## perfect guards play the guard's own sounds (`HitEvent.guard`: a shield's
## wood and rim).
class_name HitFeedback
extends Node3D

@export var tuning: FeedbackTuning = preload("res://data/tuning/feedback_tuning.tres")
var rig: CameraRig
## Hits played (smoke tests).
var played := 0


func play(ev: HitEvent) -> void:
	played += 1
	var t := tuning
	var heavy := ev.tier == ActionData.Tier.HEAVY or ev.result == HitEvent.Result.GUARD_BREAK
	var stop := t.heavy_hitstop if heavy else t.light_hitstop
	var shake := t.heavy_shake if heavy else t.light_shake
	match ev.result:
		HitEvent.Result.BLOCKED:
			stop = t.block_hitstop
			shake = 0.0
		HitEvent.Result.DEFLECTED:
			stop = t.deflect_hitstop
			shake = t.deflect_shake
		HitEvent.Result.GUARD_BREAK:
			shake = t.guard_break_shake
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
	_outcome(ev, heavy)


## The outcome's one sound and one effect.
func _outcome(ev: HitEvent, heavy: bool) -> void:
	var vfx := Vfx.main
	var at := ev.position
	match ev.result:
		HitEvent.Result.BLOCKED:
			Sfx.emit(ev.guard.block_sfx if ev.guard != null else &"block", at)
			if vfx != null:
				vfx.block(at, ev.direction)
		HitEvent.Result.DEFLECTED:
			Sfx.emit(ev.guard.perfect_sfx if ev.guard != null else &"deflect", at)
			if vfx != null:
				vfx.deflect(at, ev.direction)
		HitEvent.Result.GUARD_BREAK:
			Sfx.emit(&"guard_break", at)
			if vfx != null:
				var feet: Vector3 = ev.victim.global_position if ev.victim != null else at
				vfx.guard_break(at, ev.direction, feet)
		_:
			if ev.victim is Player:
				Sfx.emit(&"hurt", at, true)
			else:
				Sfx.emit(&"hit_heavy" if heavy else &"hit_flesh", at)
			if vfx != null:
				vfx.hit(at, ev.direction, heavy)


## Never leave a pad rumbling when the scene ends or the game quits.
func _exit_tree() -> void:
	for pad in Input.get_connected_joypads():
		Input.stop_joy_vibration(pad)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		for pad in Input.get_connected_joypads():
			Input.stop_joy_vibration(pad)
