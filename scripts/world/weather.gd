extends Node3D
## Weather: clear, cloudy, rain or storm, changing every few minutes.
## The wet season is rainy; the dry season is mostly clear.
## Rain: falling rain around you, wet ground, darker sky, rain sound, and
## dinosaurs hear and smell you less. Storms add lightning and thunder.

const DURATION := Vector2(100.0, 260.0)   # seconds each weather lasts
const CHANCES := {
	"wet": {"clear": 0.35, "cloudy": 0.3, "rain": 0.25, "storm": 0.1},
	"dry": {"clear": 0.7, "cloudy": 0.22, "rain": 0.06, "storm": 0.02},
}
const TARGETS := {   # [rain, cloud]
	"clear": [0.0, 0.0], "cloudy": [0.0, 0.6], "rain": [0.7, 0.85], "storm": [1.0, 1.0],
}

@export var world_env: WorldEnvironment

var rain_fx: GPUParticles3D
var rain_sound: AudioStreamPlayer
var flash: DirectionalLight3D
var _timer := 150.0
var _thunder := 10.0
var _flash := 0.0
var _wet := 0.0


func _ready() -> void:
	_build_rain()
	flash = DirectionalLight3D.new()
	flash.light_color = Color(0.8, 0.85, 1.0)
	flash.light_energy = 0.0
	flash.rotation = Vector3(-1.2, 0.4, 0)
	flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(flash)
	rain_sound = AudioStreamPlayer.new()
	rain_sound.stream = Sfx.sounds["rain"]
	rain_sound.volume_db = -80.0
	add_child(rain_sound)
	rain_sound.play()
	set_state(Game.weather, true)


func set_state(s: String, instant := false) -> void:
	Game.weather = s
	_timer = randf_range(DURATION.x, DURATION.y)
	if instant:
		Game.rain = TARGETS[s][0]
		Game.cloud = TARGETS[s][1]


func _next_state() -> void:
	var table: Dictionary = CHANCES["dry" if Game.is_dry_season() else "wet"]
	var r := randf()
	var pick := "clear"
	for k in table:
		r -= table[k]
		if r <= 0.0:
			pick = k
			break
	var old := Game.weather
	set_state(pick)
	if pick == old:
		return
	match pick:
		"rain": Game.notify("It's starting to rain. Dinosaurs will hear and smell you less.")
		"storm": Game.notify("A storm is rolling in...")
		"clear":
			if old in ["rain", "storm"]:
				Game.notify("The rain stops.")


func _process(delta: float) -> void:
	var p = Game.player
	_timer -= delta * Game.time_scale
	if _timer <= 0.0:
		_next_state()
	var t: Array = TARGETS[Game.weather]
	Game.rain = move_toward(Game.rain, t[0], delta * 0.08)
	Game.cloud = move_toward(Game.cloud, t[1], delta * 0.06)
	# the ground gets wet quickly and dries slowly
	_wet = move_toward(_wet, 1.0 if Game.rain > 0.15 else 0.0, delta * (0.08 if Game.rain > 0.15 else 0.008))
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	if p != null:
		var sheltered: bool = Game.terrain.is_in_cave(p.global_position, 0.0)
		rain_fx.global_position = p.global_position + Vector3(0, 14, 0)
		rain_fx.amount_ratio = 0.0 if sheltered else Game.rain
		rain_fx.emitting = Game.rain > 0.02 and not sheltered
		var vol := Game.rain * (0.4 if sheltered else 1.0)
		rain_sound.volume_db = linear_to_db(maxf(vol, 0.0001)) - 6.0 + linear_to_db(maxf(Settings.ambience_volume, 0.0001))
	# lightning and thunder
	_flash = maxf(_flash - delta * 6.0, 0.0)
	flash.light_energy = _flash * 2.5
	flash.visible = _flash > 0.0
	if Game.weather == "storm" and Game.rain > 0.6:
		_thunder -= delta
		if _thunder <= 0.0:
			_thunder = randf_range(8.0, 25.0)
			_strike()


func _strike() -> void:
	_flash = 1.0
	var p = Game.player
	if p == null:
		return
	var dist := randf_range(200.0, 1400.0)   # thunder arrives later from far strikes
	var a := randf() * TAU
	var pos: Vector3 = p.global_position + Vector3(cos(a), 0.3, sin(a)) * minf(dist, 300.0)
	await get_tree().create_timer(dist / 343.0).timeout
	Sfx.play_at("thunder", pos, 8.0 - dist / 200.0, randf_range(0.8, 1.1), 2000.0)
	if dist < 500.0:
		p.add_shake(0.15)
		for m in Game.tribe:   # thunder spooks the tribe a little
			if is_instance_valid(m):
				m.fear = minf(m.fear + 0.15, 1.0)


func _build_rain() -> void:
	rain_fx = GPUParticles3D.new()
	rain_fx.amount = 3000
	rain_fx.lifetime = 1.1
	rain_fx.local_coords = false
	rain_fx.visibility_aabb = AABB(Vector3(-25, -30, -25), Vector3(50, 40, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 1, 20)
	pm.direction = Vector3(0.1, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 15.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain_fx.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.5, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.8, 0.88, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = m
	rain_fx.draw_pass_1 = drop
	rain_fx.emitting = false
	add_child(rain_fx)
