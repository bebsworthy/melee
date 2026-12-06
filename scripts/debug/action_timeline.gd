## Overlay bar for the running action: one row per window over the action's
## duration, and a cursor at the current action time. Empty when no action
## runs; rows with no window in the current action are dimmed.
class_name ActionTimeline
extends Control

const ROWS := [
	[ActionData.Win.IFRAMES, "i-frames", Color(1.0, 0.85, 0.2)],
	[ActionData.Win.CANCEL_TO_ROLL, "→roll", Color(0.35, 0.65, 1.0)],
	[ActionData.Win.CANCEL_TO_MOVE, "→move", Color(0.4, 0.95, 0.5)],
	[ActionData.Win.ROTATION_FREE, "rotate", Color(0.85, 0.5, 1.0)],
	[ActionData.Win.HITBOX, "hitbox", Color(1.0, 0.3, 0.25)],
	[ActionData.Win.CHAIN, "chain", Color(0.3, 0.95, 0.95)],
	[ActionData.Win.HYPERARMOR, "armor", Color(1.0, 0.6, 0.2)],
	[ActionData.Win.ATTACK_CANCEL, "→attack", Color(1.0, 0.45, 0.75)],
	[ActionData.Win.CHARGE, "charge", Color(1.0, 0.9, 0.55)],
]
const LABEL_W := 110.0
const ROW_H := 20.0
const FONT_SIZE := 18

var action: ActionData
var t := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(LABEL_W + 320.0, ROW_H * ROWS.size() + 4.0)


func _draw() -> void:
	var w := size.x - LABEL_W
	var font := get_theme_default_font()
	for i in ROWS.size():
		var y := i * ROW_H
		var row: Array = ROWS[i]
		draw_string(font, Vector2(0, y + ROW_H - 2), row[1], HORIZONTAL_ALIGNMENT_LEFT, LABEL_W,
				FONT_SIZE, Color(1, 1, 1, 0.8))
		draw_rect(Rect2(LABEL_W, y + 1, w, ROW_H - 2), Color(0, 0, 0, 0.45))
		if action == null or action.duration <= 0.0:
			continue
		var r := action.window(row[0])
		if r.y > r.x:
			var x0 := LABEL_W + w * clampf(r.x / action.duration, 0.0, 1.0)
			var x1 := LABEL_W + w * clampf(r.y / action.duration, 0.0, 1.0)
			var c: Color = row[2]
			if not action.is_open(row[0], t):
				c.a = 0.45
			draw_rect(Rect2(x0, y + 1, maxf(x1 - x0, 1.0), ROW_H - 2), c)
	if action != null and action.duration > 0.0:
		var x := LABEL_W + w * clampf(t / action.duration, 0.0, 1.0)
		draw_line(Vector2(x, 0), Vector2(x, ROW_H * ROWS.size()), Color.WHITE, 2.0)
