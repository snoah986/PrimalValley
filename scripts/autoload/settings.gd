extends Node
## Player settings, stored in user://settings.cfg and applied at start-up.
## Autoloaded as "Settings".

signal changed

const PATH := "user://settings.cfg"
const RENDER_PRESETS := [
	{"name": "FSR Quality", "scale": 0.67},
	{"name": "FSR Balanced", "scale": 0.59},
	{"name": "FSR Performance", "scale": 0.5},
	{"name": "FSR Ultra Performance", "scale": 0.33},
	{"name": "Native (no FSR)", "scale": 1.0},
]
const GRAPHICS_NAMES := ["Low", "Medium", "High"]

var mouse_sensitivity := 0.002
var invert_y := false
var fov := 80.0
var master_volume := 0.8
var ambience_volume := 0.7
var graphics := 1
var render_preset := -1      # -1 = pick automatically from the screen size
var fullscreen := true
var vsync := true
var show_fps := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	if render_preset < 0:
		# Sharp image on 1080p/1440p screens; 4K screens render at ~1080p and upscale.
		render_preset = 0 if DisplayServer.screen_get_size().y <= 1440 else 2
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in _keys():
		set(key, cfg.get_value("settings", key, get(key)))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in _keys():
		cfg.set_value("settings", key, get(key))
	cfg.save(PATH)


func _keys() -> Array:
	return ["mouse_sensitivity", "invert_y", "fov", "master_volume", "ambience_volume",
		"graphics", "render_preset", "fullscreen", "vsync", "show_fps"]


## Apply everything that isn't read live by other scripts.
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	apply_render_scale()
	Game.gfx_level = graphics
	changed.emit()


func apply_render_scale() -> void:
	var vp := get_viewport()
	var p: Dictionary = RENDER_PRESETS[clampi(render_preset, 0, RENDER_PRESETS.size() - 1)]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if p.scale >= 1.0 else Viewport.SCALING_3D_MODE_FSR2
	vp.scaling_3d_scale = p.scale


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	apply()
	save_settings()
