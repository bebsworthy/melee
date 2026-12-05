## Debug time controls: F2 toggles slow motion (Engine.time_scale), F3 pauses
## and resumes, "." steps one physics tick (pausing first if running).
## Physics keeps ticking at 60 Hz real time with a scaled delta, so slow-mo
## shows every gameplay frame; the per-actor time scale (hitstop) is separate.
class_name TimeControls
extends Node

@export_range(0.05, 1.0, 0.05) var slow_scale := 0.25

var _stepping := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_slowmo"):
		Engine.time_scale = slow_scale if Engine.time_scale == 1.0 else 1.0
	elif event.is_action_pressed(&"debug_pause"):
		get_tree().paused = not get_tree().paused
	elif event.is_action_pressed(&"debug_step", true):
		if not get_tree().paused:
			get_tree().paused = true
		else:
			step()


## Runs exactly the next physics tick, then pauses again.
func step() -> void:
	if _stepping:
		return
	_stepping = true
	get_tree().paused = false
	await get_tree().physics_frame
	# physics_frame fires before the tick's _physics_process; pause again once
	# the tick has run (process_frame comes after all physics of the frame).
	await get_tree().process_frame
	get_tree().paused = true
	_stepping = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
