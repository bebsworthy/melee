## Input bar (Phase 14b, F7 toggles, on by default): the last presses of the
## combat buttons, top right, newest on the right. Each chip shows the
## device's glyph and, under it, what the game did with the press. Grey: it
## fired (`+120ms`: it waited in the buffer). Yellow: waiting in the buffer.
## Red: rejected, with the reason (expired, replaced, hit, refused, not read).
## No chip at all: the press never reached the game (pad, OS, window focus).
class_name InputBar
extends CanvasLayer

const SHOWN := 6
const CHIP := Vector2(128, 36)
const GAP := 8.0
const MARGIN := Vector2(16, 12)
const GLYPH_SIZE := 20
const DETAIL_SIZE := 18
const LINE_H := 21.0
## Chips older than this (real s) fade.
const FADE_AFTER := 6.0
const GREY := Color(0.42, 0.43, 0.46)
const YELLOW := Color(0.86, 0.68, 0.16)
const RED := Color(0.78, 0.2, 0.17)

var player: Player
var _draw: Control


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_paint)
	add_child(_draw)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_inputs"):
		visible = not visible


func _process(_delta: float) -> void:
	if visible:
		_draw.queue_redraw()


static func color(outcome: InputHistory.Outcome) -> Color:
	match outcome:
		InputHistory.Outcome.FIRED: return GREY
		InputHistory.Outcome.PENDING: return YELLOW
	return RED


## Two short lines under the chip: what happened, then why / how long.
static func caption(e: Dictionary) -> PackedStringArray:
	var d: String = e.detail
	match e.outcome:
		InputHistory.Outcome.PENDING: return PackedStringArray(["waiting" if e.read else "…", ""])
		InputHistory.Outcome.EXPIRED: return PackedStringArray(["expired", d])
		InputHistory.Outcome.REPLACED: return PackedStringArray(["replaced", "by " + d.trim_prefix("→ ")])
		InputHistory.Outcome.CLEARED: return PackedStringArray(["lost", d])
		InputHistory.Outcome.UNREAD: return PackedStringArray(["not read", "" if d == "not read" else d])
		InputHistory.Outcome.REFUSED:
			if d.begins_with("sprint: "):
				return PackedStringArray(["no sprint", d.trim_prefix("sprint: ")])
			return PackedStringArray(["refused", d])
	# Fired: "light_b +183ms" → light_b / +183ms; "guard (late: no parry)" → guard / late: no parry
	for sep in [" +", " ("]:
		var i := d.find(sep)
		if i >= 0:
			return PackedStringArray([d.left(i), d.substr(i + 1).trim_prefix("(").trim_suffix(")")])
	return PackedStringArray([d, ""])


func _paint() -> void:
	if player == null or player.presses == null:
		return
	var font := ThemeDB.fallback_font
	var now := Time.get_ticks_msec()
	var shown := player.presses.last(SHOWN)
	var right := _draw.size.x - MARGIN.x
	for i in shown.size():
		var e: Dictionary = shown[shown.size() - 1 - i]  # newest first, from the right
		var pos := Vector2(right - (i + 1) * CHIP.x - i * GAP, MARGIN.y)
		var age := (now - int(e.ms)) / 1000.0
		var a := clampf(1.0 - (age - FADE_AFTER) / 4.0, 0.35, 1.0)
		var c := color(e.outcome)
		_draw.draw_rect(Rect2(pos, CHIP), Color(c, 0.9 * a))
		_draw.draw_rect(Rect2(pos, CHIP), Color(1, 1, 1, 0.25 * a), false, 1.0)
		var g: String = e.glyph
		var gw := font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_SIZE).x
		_draw.draw_string(font, pos + Vector2((CHIP.x - gw) / 2.0, CHIP.y * 0.5 + GLYPH_SIZE * 0.35),
			g, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_SIZE, Color(1, 1, 1, a))
		var cap := caption(e)
		_draw.draw_rect(Rect2(pos + Vector2(0, CHIP.y), Vector2(CHIP.x, LINE_H * 2.0 + 6.0)),
			Color(0, 0, 0, 0.55 * a))
		for l in 2:
			var text := _fit(font, cap[l], CHIP.x - 8.0)
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DETAIL_SIZE).x
			_draw.draw_string(font, pos + Vector2((CHIP.x - tw) / 2.0, CHIP.y + LINE_H * (l + 1)), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, DETAIL_SIZE, Color(c.lightened(0.55) if l == 0 else Color(0.92, 0.92, 0.92), a))


## `text` cut with an ellipsis to fit `width` px.
static func _fit(font: Font, text: String, width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, DETAIL_SIZE).x <= width:
		return text
	while text.length() > 1 and font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1,
			DETAIL_SIZE).x > width:
		text = text.left(-1)
	return text + "…"
