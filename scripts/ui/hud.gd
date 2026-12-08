## Always-on HUD: HP and stamina bars and flasks (bottom left), a callout for
## defense outcomes (DEFLECT / PARRY / BLOCK / GUARD BREAK) and death, and the
## attacking dummy's state (bottom right).
class_name Hud
extends CanvasLayer

const FONT_SIZE := 24
const CALLOUT_SIZE := 64
const BAR_W := 380.0
const BAR_H := 20.0
const CALLOUT_TIME := 0.9

var player: Player
## Dummy whose attack toggle is shown.
var dummy: TrainingDummy

var _draw: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)


func _process(_delta: float) -> void:
	_draw.queue_redraw()


func _on_draw() -> void:
	if player == null:
		return
	var font := _draw.get_theme_default_font()
	var vs := _draw.size
	var x := 24.0
	var y := vs.y - 120.0
	var t := player.tuning
	_bar(font, Vector2(x, y), "HP", player.hp / t.hp_max, Color(0.85, 0.2, 0.2),
			"%d / %d" % [roundi(player.hp), roundi(t.hp_max)])
	var s := player.stamina
	_bar(font, Vector2(x, y + BAR_H + 12), "ST", clampf(s.value / s.max_value, 0.0, 1.0),
			Color(0.35, 0.8, 0.4) if s.can_act() else Color(0.6, 0.45, 0.2), "%d" % roundi(s.value))
	var flask := "Flasks  %d / %d   (X / R)" % [player.flasks, t.flask_count]
	_text(font, Vector2(x, y + 2 * (BAR_H + 12) + FONT_SIZE), flask, FONT_SIZE, Color(1, 0.85, 0.5))
	if dummy != null:
		var d := "Dummy attacks: %s  (F5)" % ("ON" if dummy.attacks_enabled else "off")
		var w := font.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_text(font, Vector2(vs.x - w - 24, vs.y - 28), d, FONT_SIZE,
				Color(1, 0.6, 0.5) if dummy.attacks_enabled else Color(1, 1, 1, 0.7))
	# Callout: death stays up; defense outcomes fade.
	var callout := ""
	var alpha := 1.0
	var color := Color.WHITE
	if player.is_dead():
		callout = "YOU DIED"
		color = Color(0.8, 0.15, 0.15)
	else:
		var age := (Time.get_ticks_msec() - player.defense_log_ms) / 1000.0
		if player.defense_log != "" and age < CALLOUT_TIME and player.defense_log != "YOU DIED":
			callout = player.defense_log
			alpha = 1.0 - age / CALLOUT_TIME
			color = {"DEFLECT": Color(1, 0.95, 0.5), "PARRY": Color(1, 0.95, 0.5), "BLOCK": Color(0.75, 0.85, 1),
				"GUARD BREAK": Color(1, 0.5, 0.3), "STANCE BREAK": Color(1, 0.8, 0.35),
				"PARRIED": Color(1, 0.35, 0.3), "RIPOSTED": Color(1, 0.3, 0.25)}.get(callout, Color.WHITE)
	if callout != "":
		color.a = alpha
		var w := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, CALLOUT_SIZE).x
		_text(font, Vector2((vs.x - w) * 0.5, vs.y * 0.36), callout, CALLOUT_SIZE, color)


func _bar(font: Font, at: Vector2, label: String, ratio: float, fill: Color, value: String) -> void:
	_text(font, at + Vector2(0, BAR_H - 2), label, FONT_SIZE, Color(1, 1, 1, 0.9))
	var r := Rect2(at + Vector2(48, 0), Vector2(BAR_W, BAR_H))
	_draw.draw_rect(r.grow(2), Color(0, 0, 0, 0.55))
	_draw.draw_rect(Rect2(r.position, Vector2(BAR_W * clampf(ratio, 0.0, 1.0), BAR_H)), fill)
	_text(font, r.position + Vector2(BAR_W + 10, BAR_H - 2), value, FONT_SIZE, Color.WHITE)


func _text(font: Font, at: Vector2, text: String, size: int, color: Color) -> void:
	_draw.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6,
			Color(0, 0, 0, color.a))
	_draw.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
