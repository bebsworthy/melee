## In-game tuning panel (F4 / Menu): sliders for every ranged float and every
## bool exported by the given Resources (PlayerTuning, CameraTuning, ...).
## Changes apply live (`changed` is emitted); "Save" writes the .tres back so a
## good value survives the session and shows up in git diff.
## Pad: D-pad up/down to move, left/right to adjust, Menu to close.
class_name TuningPanel
extends CanvasLayer

signal opened_changed(is_open: bool)

const FONT_SIZE := 20

var resources: Array[Resource] = []
var is_open := false

var _panel: PanelContainer
var _list: VBoxContainer
var _status: Label
var _first_focus: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -560
	add_child(_panel)
	var outer := VBoxContainer.new()
	_panel.add_child(outer)
	var buttons := HBoxContainer.new()
	outer.add_child(buttons)
	var save := Button.new()
	save.text = "Save to data/"
	save.add_theme_font_size_override("font_size", FONT_SIZE)
	save.pressed.connect(_save)
	buttons.add_child(save)
	_status = _label("")
	buttons.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	scroll.follow_focus = true
	_build()
	_set_open(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tuning_panel"):
		_set_open(not is_open)
		get_viewport().set_input_as_handled()


func _set_open(v: bool) -> void:
	is_open = v
	visible = v
	if v and _first_focus != null:
		_first_focus.grab_focus()
	opened_changed.emit(v)


func _build() -> void:
	for c in _list.get_children():
		c.queue_free()
	_first_focus = null
	for res in resources:
		_list.add_child(_header(_title(res), 24))
		for prop in res.get_property_list():
			var usage: int = prop.usage
			if usage & PROPERTY_USAGE_GROUP:
				_list.add_child(_header(prop.name, FONT_SIZE))
				continue
			if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR):
				continue
			if prop.type == TYPE_FLOAT and prop.hint == PROPERTY_HINT_RANGE:
				_add_slider(res, prop.name, prop.hint_string)
			elif prop.type == TYPE_BOOL:
				_add_check(res, prop.name)


func _add_slider(res: Resource, prop: String, hint: String) -> void:
	var r := hint.split(",")
	var row := HBoxContainer.new()
	var title := _label(prop.capitalize())
	title.custom_minimum_size.x = 230
	row.add_child(title)
	var slider := HSlider.new()
	slider.min_value = float(r[0])
	slider.max_value = float(r[1])
	slider.step = float(r[2]) if r.size() > 2 else 0.01
	slider.value = res.get(prop)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 28
	var value := _label("%s" % res.get(prop))
	value.custom_minimum_size.x = 70
	slider.value_changed.connect(func(v: float) -> void:
		res.set(prop, v)
		res.emit_changed()
		value.text = "%s" % snappedf(v, slider.step)
		_status.text = "  unsaved")
	row.add_child(slider)
	row.add_child(value)
	_list.add_child(row)
	if _first_focus == null:
		_first_focus = slider


func _add_check(res: Resource, prop: String) -> void:
	var check := CheckBox.new()
	check.text = prop.capitalize()
	check.add_theme_font_size_override("font_size", FONT_SIZE)
	check.button_pressed = res.get(prop)
	check.toggled.connect(func(on: bool) -> void:
		res.set(prop, on)
		res.emit_changed()
		_status.text = "  unsaved")
	_list.add_child(check)


func _save() -> void:
	var failed := PackedStringArray()
	for res in resources:
		if "::" in res.resource_path:
			continue  # embedded in another listed file, saved with it
		if ResourceSaver.save(res, res.resource_path) != OK:
			failed.append(res.resource_path)
	_status.text = "  saved" if failed.is_empty() else "  FAILED: " + ", ".join(failed)


## The file name, or for a resource embedded in another file (the hollow's
## acts, sound events) that file's name and the resource's id.
static func _title(res: Resource) -> String:
	var path := res.resource_path
	if "::" in path:
		var id: Variant = res.get(&"id")
		return "%s / %s" % [path.get_slice("::", 0).get_file().get_basename(),
			String(id) if id != null else path.get_slice("::", 1)]
	return path.get_file().get_basename()


func _header(text: String, size: int) -> Label:
	var l := _label(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	return l


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	return l
