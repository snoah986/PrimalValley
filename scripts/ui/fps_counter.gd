extends Label
## Shows FPS, frame time, internal render resolution and graphics level.
## F2 cycles render scale (FSR quality). F3 hides/shows this counter. Both are remembered.

var timer := 0.0


func _ready() -> void:
	visible = Settings.show_fps
	Settings.changed.connect(func(): visible = Settings.show_fps)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F2:
			Settings.set_value("render_preset", (Settings.render_preset + 1) % Settings.RENDER_PRESETS.size())
			Game.notify("Render scale: " + Settings.RENDER_PRESETS[Settings.render_preset].name)
		elif event.physical_keycode == KEY_F3:
			Settings.set_value("show_fps", not Settings.show_fps)
			visible = Settings.show_fps


func _process(delta: float) -> void:
	timer += delta
	if timer < 0.25:
		return
	timer = 0.0
	var fps := Engine.get_frames_per_second()
	var win := DisplayServer.window_get_size()
	var p: Dictionary = Settings.RENDER_PRESETS[Settings.render_preset]
	var internal := Vector2i(int(win.x * p.scale), int(win.y * p.scale))
	text = "FPS: %d  (%.1f ms)\n%s  %dx%d -> %dx%d\nGraphics: %s" % [
		fps, 1000.0 / max(fps, 1), p.name, internal.x, internal.y, win.x, win.y,
		Settings.GRAPHICS_NAMES[Game.gfx_level]]
	if fps >= 58:
		add_theme_color_override("font_color", Color.LIME)
	elif fps >= 45:
		add_theme_color_override("font_color", Color.YELLOW)
	else:
		add_theme_color_override("font_color", Color.RED)
