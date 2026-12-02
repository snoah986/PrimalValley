class_name SettingsPanel
extends VBoxContainer
## The settings screen, used by both the main menu and the pause menu.
## Every change is applied and saved straight away.

signal back

const FONT := 18


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_title("Settings")
	_slider("Mouse sensitivity", "mouse_sensitivity", 0.0005, 0.006, 0.0001, func(v): return "%d%%" % int(v / 0.002 * 100.0))
	_check("Invert mouse Y", "invert_y")
	_slider("Field of view", "fov", 65.0, 100.0, 1.0, func(v): return "%d°" % int(v))
	_slider("Master volume", "master_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(v * 100.0))
	_slider("Ambience volume", "ambience_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(v * 100.0))
	_option("Graphics quality", "graphics", Settings.GRAPHICS_NAMES)
	_option("Render scale (FSR 2)", "render_preset", Settings.RENDER_PRESETS.map(func(p): return p.name))
	_check("Fullscreen", "fullscreen")
	_check("V-Sync (limits FPS to your screen)", "vsync")
	_check("Show FPS counter", "show_fps")
	var hint := Label.new()
	hint.text = "Tip: if FPS drops below 50, lower Graphics quality or Render scale."
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	add_child(hint)
	var b := Button.new()
	b.text = "Back"
	b.add_theme_font_size_override("font_size", FONT)
	b.pressed.connect(func(): back.emit())
	add_child(b)


func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	add_child(l)


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	l.add_theme_font_size_override("font_size", FONT)
	row.add_child(l)
	add_child(row)
	return row


func _slider(label: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	var row := _row(label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Settings.get(key)
	s.custom_minimum_size = Vector2(260, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value_label := Label.new()
	value_label.text = fmt.call(s.value)
	value_label.add_theme_font_size_override("font_size", FONT)
	s.value_changed.connect(func(v):
		Settings.set_value(key, v)
		value_label.text = fmt.call(v))
	row.add_child(s)
	row.add_child(value_label)


func _check(label: String, key: String) -> void:
	var row := _row(label)
	var c := CheckBox.new()
	c.button_pressed = Settings.get(key)
	c.toggled.connect(func(on): Settings.set_value(key, on))
	row.add_child(c)


func _option(label: String, key: String, names: Array) -> void:
	var row := _row(label)
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	o.selected = Settings.get(key)
	o.add_theme_font_size_override("font_size", FONT)
	o.item_selected.connect(func(i): Settings.set_value(key, i))
	row.add_child(o)
