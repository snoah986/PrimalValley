extends Control
## Title screen: Continue, New game, Settings, Controls, Quit.

const GAME_SCENE := "res://scenes/main.tscn"

var box: VBoxContainer
var panel: PanelContainer
var status: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.09, 0.12, 0.09))
	g.set_color(1, Color(0.02, 0.025, 0.03))
	grad.gradient = g
	grad.fill_from = Vector2(0.5, 0.0)
	grad.fill_to = Vector2(0.5, 1.0)
	bg.texture = grad
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.0)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(560, 0)
	panel.add_child(box)
	_show_main()


func _clear() -> void:
	for c in box.get_children():
		c.queue_free()


func _label(t: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)
	return l


func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	box.add_child(b)
	return b


func _show_main() -> void:
	_clear()
	_label("PRIMAL VALLEY", 72, Color(0.95, 0.82, 0.5))
	_label("Survive. Build a tribe. Don't get eaten.", 20, Color(0.75, 0.75, 0.7))
	box.add_child(HSeparator.new())
	if SaveGame.has_save():
		var b := _button("Continue  (%s)" % SaveGame.save_info(), _continue)
		b.grab_focus()
	var n := _button("New game", _new_game)
	if not SaveGame.has_save():
		n.grab_focus()
	_button("Animal Life", _animal_life)
	_button("Settings", _show_settings)
	_button("Controls", _show_controls)
	_button("Quit", func(): get_tree().quit())
	status = _label("", 18, Color(0.8, 0.8, 0.8))


func _show_settings() -> void:
	_clear()
	var s := SettingsPanel.new()
	s.back.connect(_show_main)
	box.add_child(s)


func _show_controls() -> void:
	_clear()
	_label("Controls", 32, Color(0.95, 0.82, 0.5))
	var l := _label(HudText.CONTROLS, 17)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_button("Back", _show_main)


func _loading() -> void:
	_clear()
	_label("Entering the valley...", 32, Color(0.95, 0.82, 0.5))
	await get_tree().process_frame
	await get_tree().process_frame


func _continue() -> void:
	await _loading()
	if not SaveGame.load_game():
		_show_main()
		status.text = "That save couldn't be loaded."


func _animal_life() -> void:
	await _loading()
	get_tree().change_scene_to_file("res://scenes/animal/species_select.tscn")


func _new_game() -> void:
	await _loading()
	Game.pending_load = null
	get_tree().change_scene_to_file(GAME_SCENE)
