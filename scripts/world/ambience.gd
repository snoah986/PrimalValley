extends Node
## Background sound: wind (louder at night and in the open), the river when you're near it,
## birds by day and insects by night.

var wind: AudioStreamPlayer
var river: AudioStreamPlayer3D
var _next_call := 3.0


func _ready() -> void:
	wind = AudioStreamPlayer.new()
	wind.stream = Sfx.sounds["wind"]
	wind.volume_db = -20.0
	add_child(wind)
	wind.play()
	river = AudioStreamPlayer3D.new()
	river.stream = Sfx.sounds["river"]
	river.max_distance = 45.0
	river.unit_size = 6.0
	river.volume_db = -4.0
	add_child(river)
	river.play()


func _process(delta: float) -> void:
	var p = Game.player
	var t: ValleyTerrain = Game.terrain
	if p == null or t == null:
		return
	var pos: Vector3 = p.global_position
	river.global_position = Vector3(ValleyTerrain.river_x(pos.z), t.water_level(pos.z), pos.z)
	var night := Game.is_night()
	var amb := linear_to_db(maxf(Settings.ambience_volume, 0.0001))
	wind.volume_db = lerpf(wind.volume_db, (-14.0 if night else -19.0) + amb, delta)
	river.volume_db = -4.0 + amb
	_next_call -= delta
	if _next_call <= 0.0:
		_next_call = randf_range(2.0, 7.0) if not night else randf_range(0.6, 2.0)
		var a := randf() * TAU
		var spot := pos + Vector3(cos(a), 0.0, sin(a)) * randf_range(12.0, 35.0) + Vector3.UP * (randf_range(3.0, 10.0) if not night else 0.3)
		Sfx.play_at("cricket" if night else "bird", spot, -10.0 + amb, randf_range(0.85, 1.2), 50.0)
