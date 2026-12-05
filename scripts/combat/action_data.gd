## One committed action (roll, backstep, sprint stop; attacks in Phase 4): the
## Souls "TAE" equivalent. Everything here is feel data, edited live in the
## tuning panel (F4) and saved to data/actions/*.tres.
##
## Time: windows and `duration` are in seconds of ACTION time (0 = the action
## started, scaled only by the player's local time scale), so they match the
## real-time numbers in docs/design/01-minimum-moveset.md whatever the clip's
## playback `speed`. The clip plays from `clip_start` at `speed`.
##
## A window is open while start <= t < end; end <= start means never.
class_name ActionData
extends Resource

enum Motion {
	ROOT_MOTION,  ## velocity from the clip's root track (scaled to `distance`)
	BRAKE,  ## keep the entry velocity and brake at `brake_decel` (skids)
}

enum Win { IFRAMES, CANCEL_TO_ROLL, CANCEL_TO_MOVE, ROTATION_FREE }

const WINDOW_NAMES := ["iframes", "cancel_roll", "cancel_move", "rotation_free"]

@export var id := &""

@export_group("Clip")
## Empty = no clip (locomotion keeps playing).
@export var clip := &""
@export_range(0.0, 3.0, 0.01) var clip_start := 0.0
## Playback rate of the clip.
@export_range(0.1, 3.0, 0.05) var speed := 1.0
@export_range(0.0, 0.5, 0.01) var blend_in := 0.08
@export_range(0.0, 0.8, 0.01) var blend_out := 0.2

@export_group("Timing")
## The action ends (back to locomotion) at this action time (s).
@export_range(0.05, 3.0, 0.01) var duration := 0.7

@export_group("Motion")
@export var motion := Motion.ROOT_MOTION
## ROOT_MOTION: if > 0, root motion is scaled so the action travels this far
## (m) by `duration`; else `root_motion_scale` is used as is.
@export_range(0.0, 10.0, 0.05) var distance := 0.0
@export_range(0.0, 3.0, 0.01) var root_motion_scale := 1.0
## BRAKE: deceleration (m/s²).
@export_range(0.0, 60.0, 0.5) var brake_decel := 18.0
## Snap facing to the input direction at start (roll); otherwise keep facing.
@export var face_input := true

@export_group("Stamina")
@export_range(0.0, 100.0, 1.0) var stamina_cost := 0.0
## No stamina regen while the action runs.
@export var regen_block := true

@export_group("Windows (s from action start)")
@export_range(0.0, 3.0, 0.01) var iframes_start := 0.0
@export_range(0.0, 3.0, 0.01) var iframes_end := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_roll_start := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_roll_end := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_move_start := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_move_end := 0.0
@export_range(0.0, 3.0, 0.01) var rotation_free_start := 0.0
@export_range(0.0, 3.0, 0.01) var rotation_free_end := 0.0


func window(w: Win) -> Vector2:
	var n: String = WINDOW_NAMES[w]
	return Vector2(get(n + "_start"), get(n + "_end"))


func is_open(w: Win, t: float) -> bool:
	var r := window(w)
	return r.y > r.x and t >= r.x and t < r.y
