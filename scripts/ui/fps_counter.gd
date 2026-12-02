extends Label
## Shows FPS, frame time and internal render resolution.
## F2 cycles render scale (FSR quality). F3 hides/shows this counter.

const PRESETS := [
	{"name": "FSR Quality", "scale": 0.67},
	{"name": "FSR Balanced", "scale": 0.59},
	{"name": "FSR Performance", "scale": 0.5},
	{"name": "FSR Ultra Perf", "scale": 0.33},
	{"name": "Native (no FSR)", "scale": 1.0},
]
var preset_index := 2  # Performance: 4K output -> 1080p internal (changed at start for smaller screens)
var timer := 0.0


func _ready() -> void:
	# On a 1080p (or smaller) screen, render at "Quality" so the image stays sharp.
	if DisplayServer.screen_get_size().y <= 1440:
		preset_index = 0
	_apply_preset()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F2:
			preset_index = (preset_index + 1) % PRESETS.size()
			_apply_preset()
		elif event.physical_keycode == KEY_F3:
			visible = not visible


func _apply_preset() -> void:
	var vp := get_viewport()
	var p: Dictionary = PRESETS[preset_index]
	if p.scale >= 1.0:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = p.scale


func _process(delta: float) -> void:
	timer += delta
	if timer < 0.25:
		return
	timer = 0.0
	var fps := Engine.get_frames_per_second()
	var out_size := get_viewport().get_visible_rect().size
	var win := DisplayServer.window_get_size()
	var scale: float = PRESETS[preset_index].scale
	var internal := Vector2i(int(win.x * scale), int(win.y * scale))
	var gfx: String = ["Low", "Medium", "High"][Game.gfx_level]
	text = "FPS: %d  (%.1f ms)\n%s  %dx%d -> %dx%d\nGraphics: %s\nF2: render scale   F6: graphics   F3: hide" % [
		fps, 1000.0 / max(fps, 1), PRESETS[preset_index].name,
		internal.x, internal.y, win.x, win.y, gfx]
	if fps >= 58:
		add_theme_color_override("font_color", Color.LIME)
	elif fps >= 45:
		add_theme_color_override("font_color", Color.YELLOW)
	else:
		add_theme_color_override("font_color", Color.RED)
