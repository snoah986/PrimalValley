extends Node
## Background sound: wind (louder at night and in the open), the river when you're near it,
## birds by day and insects by night.

var wind: AudioStreamPlayer
var river: AudioStreamPlayer3D
var crickets: AudioStreamPlayer
var _next_call := 3.0


func _ready() -> void:
	wind = AudioStreamPlayer.new()
	wind.stream = Sfx.sounds["wind"]
	wind.volume_db = -24.0
	add_child(wind)
	wind.play()
	river = AudioStreamPlayer3D.new()
	river.stream = Sfx.sounds["river"]
	river.max_distance = 45.0
	river.unit_size = 6.0
	river.volume_db = -4.0
	add_child(river)
	river.play()
	if Sfx.is_loop("crickets") and Sfx.sounds.has("crickets"):
		crickets = AudioStreamPlayer.new()
		crickets.stream = Sfx.sounds["crickets"]
		crickets.volume_db = -80.0
		add_child(crickets)
		crickets.play()


func _process(delta: float) -> void:
	var p = Game.player
	var t: ValleyTerrain = Game.terrain
	if p == null or t == null:
		return
	var pos: Vector3 = p.global_position
	river.global_position = Vector3(ValleyTerrain.river_x(pos.z), t.water_level(pos.z), pos.z)
	var night := Game.is_night()
	var amb := linear_to_db(maxf(Settings.ambience_volume, 0.0001))
	wind.volume_db = lerpf(wind.volume_db, (-18.0 if night else -22.0) + amb + Game.rain * 6.0, delta)
	river.volume_db = -6.0 + amb
	if crickets != null:
		var want := (-16.0 + amb - Game.rain * 20.0) if night else -80.0
		crickets.volume_db = move_toward(crickets.volume_db, want, delta * 8.0)
	_next_call -= delta
	if _next_call <= 0.0 and not (night and crickets != null):
		_next_call = randf_range(2.0, 7.0) if not night else randf_range(0.6, 2.0)
		var a := randf() * TAU
		var spot := pos + Vector3(cos(a), 0.0, sin(a)) * randf_range(12.0, 35.0) + Vector3.UP * (randf_range(3.0, 10.0) if not night else 0.3)
		Sfx.play_at("cricket" if night else "bird", spot, -10.0 + amb, randf_range(0.85, 1.2), 50.0)
