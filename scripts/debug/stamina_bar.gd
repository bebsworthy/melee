## Overlay stamina bar. Stamina can go into debt (down to floor_ratio × max), so
## the bar spans floor → max with a white tick at 0: green above 0 (actions
## allowed), red below 0 (actions refused until it regens past 0).
class_name StaminaBar
extends Control

const FONT_SIZE := 18
const LABEL_W := 110.0

var stamina: Stamina


func _init() -> void:
	custom_minimum_size = Vector2(LABEL_W + 320.0, 24.0)


func _draw() -> void:
	if stamina == null:
		return
	var font := get_theme_default_font()
	var can := stamina.can_act()
	draw_string(font, Vector2(0, size.y - 5), "stamina", HORIZONTAL_ALIGNMENT_LEFT, LABEL_W,
			FONT_SIZE, Color(1, 1, 1, 0.85))
	var r := Rect2(LABEL_W, 2, size.x - LABEL_W, size.y - 4)
	draw_rect(r, Color(0, 0, 0, 0.45))
	var lo := stamina.max_value * stamina.floor_ratio
	var span := maxf(stamina.max_value - lo, 1.0)
	var x0 := r.position.x + r.size.x * (-lo / span)
	var xv := r.position.x + r.size.x * clampf((stamina.value - lo) / span, 0.0, 1.0)
	var fill := Color(0.45, 0.95, 0.5) if can else Color(0.95, 0.3, 0.25)
	draw_rect(Rect2(minf(x0, xv), r.position.y, absf(xv - x0), r.size.y), fill)
	draw_line(Vector2(x0, 0), Vector2(x0, size.y), Color.WHITE, 2.0)
	var text := "%d" % roundi(stamina.value)
	if not can:
		text += "  EMPTY: no actions"
	draw_string(font, Vector2(x0 + 6, size.y - 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color.WHITE if can else Color(1, 0.85, 0.8))
