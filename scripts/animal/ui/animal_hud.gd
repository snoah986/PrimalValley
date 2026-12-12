class_name AnimalHUD
extends CanvasLayer
## Small HUD for Animal Life. Three modes: Minimal (default), Full and None (H).
## Tab opens the status panel, Esc the pause menu.

enum Mode { MINIMAL, FULL, NONE }

var player: Agent
var mode := Mode.MINIMAL
var prompt := ""
var message := ""
var message_time := 0.0
var _root: Control
var _bars: VBoxContainer
var _minimal: VBoxContainer
var _message: Label
var _prompt: Label
var _status: PanelContainer
var _pause: PanelContainer
var _stat_labels := {}
var _t := 0.0
var _panel_mode := false


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_minimal = VBoxContainer.new()
	_minimal.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_minimal.offset_top = -150
	_minimal.offset_bottom = -18
	_minimal.alignment = BoxContainer.ALIGNMENT_END
	_minimal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_minimal)
	_build_bars()
	_message = Label.new()
	_message.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_message.offset_top = 24
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_font_size_override("font_size", 22)
	_message.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_root.add_child(_message)
	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -210
	_prompt.offset_left = -260
	_prompt.offset_right = 260
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	_root.add_child(_prompt)
	Game.message.connect(_on_message)
	_build_status()
	_build_pause()


func set_player(a: Agent) -> void:
	player = a


func _build_bars() -> void:
	for key in [["health", "Health", Color(0.75, 0.25, 0.2)], ["hunger", "Food", Color(0.85, 0.62, 0.25)],
			["thirst", "Water", Color(0.3, 0.55, 0.85)], ["stamina", "Stamina", Color(0.4, 0.75, 0.4)]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var l := Label.new()
		l.text = key[1] + ":"
		l.custom_minimum_size = Vector2(80, 0)
		l.add_theme_font_size_override("font_size", 15)
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(220, 14)
		bar.max_value = 1.0
		bar.show_percentage = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = key[2]
		bar.add_theme_stylebox_override("fill", sb)
		row.add_child(bar)
		_minimal.add_child(row)
		_stat_labels[key[0]] = bar


func _on_message(text: String) -> void:
	message = text
	message_time = 5.0


func _process(delta: float) -> void:
	_t += delta
	if message_time > 0.0:
		message_time -= delta
	_message.text = message if message_time > 0.0 else ""
	_prompt.text = prompt
	if player == null or player.needs == null:
		return
	var n := player.needs
	_set_bar("health", n.health)
	_set_bar("hunger", 1.0 - n.hunger)
	_set_bar("thirst", 1.0 - n.thirst)
	_set_bar("stamina", n.stamina)
	var show := mode == Mode.FULL or (mode == Mode.MINIMAL and _needs_attention())
	_minimal.visible = show or _panel_mode
	if _status != null:
		_status.visible = _panel_mode and mode != Mode.NONE
		if _status.visible:
			_fill_status()


func _needs_attention() -> bool:
	var n := player.needs
	return n.hunger > 0.55 or n.thirst > 0.55 or n.health < 0.65 or n.stamina < 0.35


func _set_bar(key: String, value: float) -> void:
	var bar: ProgressBar = _stat_labels.get(key)
	if bar != null:
		bar.value = value


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("al_hud"):
		mode = ((mode + 1) % 3) as Mode
		if mode == Mode.NONE:
			_panel_mode = false
	elif event.is_action_pressed("al_status"):
		_panel_mode = not _panel_mode
		Game.ui_open = _panel_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel_mode else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("al_pause"):
		_toggle_pause()


func _build_status() -> void:
	_status = PanelContainer.new()
	_status.set_anchors_preset(Control.PRESET_CENTER)
	_status.custom_minimum_size = Vector2(420, 320)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.07, 0.88)
	sb.set_corner_radius_all(6)
	_status.add_theme_stylebox_override("panel", sb)
	_status.visible = false
	_root.add_child(_status)


func _fill_status() -> void:
	for c in _status.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_status.add_child(box)
	var n := player.needs
	var title := Label.new()
	title.text = "%s  |  %s  |  %s" % [player.species.display_name, player.sex, player.stage]
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	for line in [
		"Growth: %d%%" % int(player.growth * 100.0),
		"Health: %d%%" % int(n.health * 100.0),
		"Food: %d%% full" % int((1.0 - n.hunger) * 100.0),
		"Water: %d%%" % int((1.0 - n.thirst) * 100.0),
		"Stamina: %d%%" % int(n.stamina * 100.0),
		"Energy: %d%%" % int(n.energy * 100.0),
		"Mass: %d kg" % int(player.mass()),
		"Speed: %.1f m/s" % player.body.speed(),
	]:
		var l := Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 16)
		box.add_child(l)
	var hint := Label.new()
	hint.text = "\nTab closes this panel.   H changes the HUD."
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	box.add_child(hint)


func _build_pause() -> void:
	_pause = PanelContainer.new()
	_pause.set_anchors_preset(Control.PRESET_CENTER)
	_pause.custom_minimum_size = Vector2(360, 300)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.06, 0.94)
	sb.set_corner_radius_all(6)
	_pause.add_theme_stylebox_override("panel", sb)
	_pause.visible = false
	_root.add_child(_pause)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_pause.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for item in [["Resume", _resume], ["Save", _save], ["Back to main menu", _to_menu]]:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(item[1])
		box.add_child(b)


func _toggle_pause() -> void:
	var p := not _pause.visible
	_pause.visible = p
	get_tree().paused = p
	Game.ui_open = p
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED


func _resume() -> void:
	_pause.visible = false
	get_tree().paused = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _save() -> void:
	if player != null:
		var ok := AnimalSave.save(0, AnimalSave.collect(player.uid))
		message = "Saved." if ok else "Could not save."
		message_time = 3.0


func _to_menu() -> void:
	get_tree().paused = false
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
