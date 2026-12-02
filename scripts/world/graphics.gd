extends Node
## Graphics quality presets. F6 cycles Low / Medium / High.
## Changes ambient occlusion, glow, shadow distance and how far plants are drawn.

const NAMES := ["Low", "Medium", "High"]

@export var world_env: WorldEnvironment
@export var sun: DirectionalLight3D


func _ready() -> void:
	Game.gfx_level = Settings.graphics
	Settings.changed.connect(_on_settings_changed)
	apply.call_deferred()


func _on_settings_changed() -> void:
	if Game.gfx_level != Settings.graphics:
		Game.gfx_level = Settings.graphics
	apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
		Settings.set_value("graphics", (Settings.graphics + 1) % 3)
		Game.notify("Graphics: " + NAMES[Game.gfx_level])


func apply() -> void:
	var lvl := Game.gfx_level
	var env := world_env.environment
	env.ssao_enabled = lvl >= 1
	env.glow_enabled = lvl >= 1
	sun.directional_shadow_max_distance = [50.0, 80.0, 130.0][lvl]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if lvl < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096][lvl], true)
	if Game.foliage != null:
		Game.foliage.set_distance_scale([0.7, 1.0, 1.35][lvl], [0.6, 1.0, 1.5][lvl])
