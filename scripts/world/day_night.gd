extends Node
## Moves the sun and moon, and changes sky, clouds, light and fog through the day.
## Dry season: fewer clouds, hazier warmer air, yellower plants.

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_env: WorldEnvironment

var _sky_timer := 0.0
var _cloud_offset := Vector2.ZERO
var _dry := 0.0


func _process(delta: float) -> void:
	var t := Game.time_of_day
	var sun_angle := (t - 6.0) / 12.0 * PI          # 0 at 6:00, PI at 18:00
	var elevation := sin(sun_angle)
	var day := clampf(elevation * 2.2 + 0.55, 0.0, 1.0)   # includes a gentle twilight
	sun.rotation = Vector3(-sun_angle, deg_to_rad(-35.0), 0.0)
	sun.light_energy = clampf(elevation * 4.0 + 0.1, 0.0, 1.0) * 1.35 * (1.0 - 0.6 * Game.cloud)
	sun.visible = elevation > -0.03
	var warm := clampf(elevation * 2.5, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.58, 0.32).lerp(Color(1.0, 0.96, 0.88), warm)
	moon.rotation = Vector3(-(sun_angle + PI), deg_to_rad(-35.0), 0.0)
	moon.light_energy = (1.0 - day) * 0.3
	moon.visible = day < 0.99

	# seasons fade in over a few seconds instead of snapping
	_dry = move_toward(_dry, 1.0 if Game.is_dry_season() else 0.0, delta * 0.2)
	RenderingServer.global_shader_parameter_set("dryness", _dry * 0.8)
	var gust := 0.8 + 0.35 * sin(Time.get_ticks_msec() * 0.0004) + 0.15 * sin(Time.get_ticks_msec() * 0.0013)
	RenderingServer.global_shader_parameter_set("wind_strength", gust + Game.rain * 0.8 + (0.8 if Game.weather == "storm" else 0.0))

	var env := world_env.environment
	env.ambient_light_energy = lerpf(0.6, 1.0, day)
	env.background_energy_multiplier = lerpf(0.5, 1.0, day)
	var fog_day := Color(0.74, 0.72, 0.64).lerp(Color(0.62, 0.7, 0.8), 1.0 - _dry)
	env.fog_light_color = Color(0.05, 0.07, 0.11).lerp(fog_day, day)
	env.fog_density = lerpf(0.0012, 0.002, _dry) + Game.rain * 0.006
	env.ambient_light_energy *= 1.0 - 0.25 * Game.cloud
	# Updating the sky is expensive, so do it about once a second.
	_sky_timer -= delta
	_cloud_offset += Vector2(Game.wind_dir.x, Game.wind_dir.z) * delta * (0.0015 + Game.rain * 0.004)
	if _sky_timer <= 0.0:
		_sky_timer = 1.0
		var mat := env.sky.sky_material as ShaderMaterial
		var top_day := Color(0.22, 0.42, 0.78).lerp(Color(0.38, 0.5, 0.7), _dry)
		var hor_day := Color(0.68, 0.76, 0.86).lerp(Color(0.84, 0.78, 0.64), _dry)
		var dusk := Color(0.95, 0.5, 0.28)
		var hor := hor_day.lerp(dusk, (1.0 - warm) * day)
		var grey := Color(0.45, 0.48, 0.52)
		top_day = top_day.lerp(grey, Game.cloud * 0.8)
		hor = hor.lerp(grey.lightened(0.15), Game.cloud * 0.7)
		mat.set_shader_parameter("top_color", Color(0.02, 0.035, 0.08).lerp(top_day, day))
		mat.set_shader_parameter("horizon_color", Color(0.06, 0.08, 0.13).lerp(hor, day))
		mat.set_shader_parameter("ground_color", Color(0.02, 0.02, 0.02).lerp(Color(0.22, 0.2, 0.16), day))
		mat.set_shader_parameter("cloud_cover", lerpf(lerpf(0.5, 0.28, _dry), 0.97, Game.cloud))
		mat.set_shader_parameter("cloud_color", Color(0.05, 0.06, 0.08).lerp(Color(1.0, 0.97, 0.94).lerp(Color(0.5, 0.52, 0.55), Game.cloud), day))
		mat.set_shader_parameter("cloud_offset", _cloud_offset)
