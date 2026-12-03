extends Node
## Sound effects. Real recordings (freesound.org, CC0) live in assets/sounds/ and are
## used when present; anything missing falls back to a sound synthesised in code.
## Autoloaded as "Sfx".

const RATE := 22050
const FILES := "res://assets/sounds/"
const RECORDED := ["roar", "growl", "bellow", "bark", "screech", "hiss", "ptero", "step", "breath",
	"scream", "hit", "chop", "eat", "drink", "whoosh", "wind", "river", "rain", "waterfall",
	"thunder", "bird", "crickets", "chime", "fire"]
const LOOPS := ["wind", "river", "rain", "waterfall", "crickets", "fire", "breath"]
const VARIANTS := {"roar": ["roar", "growl"]}   # pick one at random each time
var sounds := {}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool_ui: Array[AudioStreamPlayer] = []
var _lp := 0.0
var _lp2 := 0.0
var _phase := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sounds["heartbeat"] = _make(0.9, _heartbeat)
	sounds["breath"] = _make(1.6, _breath)
	sounds["step"] = _make(0.7, _step)
	sounds["roar"] = _make(2.6, _roar)
	sounds["screech"] = _make(0.7, _screech)
	sounds["bellow"] = _make(1.4, _bellow)
	sounds["scream"] = _make(0.9, _scream)
	sounds["hit"] = _make(0.15, _hit)
	sounds["chop"] = _make(0.2, _chop)
	sounds["chime"] = _make(0.9, _chime)
	sounds["eat"] = _make(0.6, _eat)
	sounds["drink"] = _make(0.6, _drink)
	sounds["whoosh"] = _make(0.3, _whoosh)
	sounds["wind"] = _make(6.0, _wind, true)
	sounds["river"] = _make(3.0, _river, true)
	sounds["bird"] = _make(0.6, _bird)
	sounds["cricket"] = _make(0.5, _cricket)
	sounds["rain"] = _make(4.0, _rain, true)
	sounds["waterfall"] = _make(4.0, _waterfall, true)
	sounds["thunder"] = _make(4.5, _thunder)
	_load_recordings()
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in 8:
		var u := AudioStreamPlayer.new()
		add_child(u)
		_pool_ui.append(u)


func _load_recordings() -> void:
	for key in RECORDED:
		var path: String = FILES + key + ".ogg"
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path)
		if stream is AudioStreamOggVorbis:
			stream.loop = key in LOOPS
		sounds[key] = stream


## Looping sounds must be played on their own player, never through the pools.
func is_loop(sound: String) -> bool:
	return sound in LOOPS


func _variant(sound: String) -> String:
	if VARIANTS.has(sound):
		var options: Array = VARIANTS[sound].filter(func(v): return sounds.has(v))
		if not options.is_empty():
			return options.pick_random()
	return sound


func play_at(sound: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, max_dist := 80.0) -> void:
	sound = _variant(sound)
	if not sounds.has(sound) or is_loop(sound):
		return
	for p in _pool3d:
		if not p.playing:
			p.stream = sounds[sound]
			p.global_position = pos
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.max_distance = max_dist
			p.unit_size = max_dist / 8.0
			p.play()
			return


func play_ui(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	sound = _variant(sound)
	if not sounds.has(sound) or is_loop(sound):
		return
	for p in _pool_ui:
		if not p.playing:
			p.stream = sounds[sound]
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return


func _make(length: float, gen: Callable, loop := false) -> AudioStreamWAV:
	_lp = 0.0
	_lp2 = 0.0
	_phase = 0.0
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var s: float = gen.call(t, length)
		if not loop:   # short fade in/out to avoid clicks
			s *= clampf(t * 200.0, 0.0, 1.0) * clampf((length - t) * 50.0, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


func _noise() -> float:
	return randf() * 2.0 - 1.0


func _lowpass(x: float, k: float) -> float:
	_lp += (x - _lp) * k
	return _lp


func _env(t: float, start: float, decay: float) -> float:
	return exp(-(t - start) * decay) if t >= start else 0.0


func _heartbeat(t: float, _l: float) -> float:
	var a := sin(TAU * 48.0 * t) * _env(t, 0.0, 16.0)
	var b := sin(TAU * 40.0 * t) * _env(t, 0.26, 18.0) * 0.75
	return (a + b) * 0.95


func _breath(t: float, _l: float) -> float:
	var n := _lowpass(_noise(), 0.12)
	var inhale := pow(maxf(sin(PI * t / 0.65), 0.0), 2.0) if t < 0.65 else 0.0
	var exhale := pow(maxf(sin(PI * (t - 0.75) / 0.8), 0.0), 2.0) if t > 0.75 else 0.0
	return n * (inhale * 0.9 + exhale * 1.2) * 1.5


func _step(t: float, _l: float) -> float:
	_phase += (34.0 - 14.0 * t) / RATE
	return sin(TAU * _phase) * _env(t, 0.0, 6.0) + _lowpass(_noise(), 0.05) * _env(t, 0.0, 14.0) * 2.0


func _roar(t: float, l: float) -> float:
	var f := 62.0 + 22.0 * sin(t * 2.6) + 10.0 * sin(t * 17.0)
	_phase += f / RATE
	var saw := 2.0 * fmod(_phase, 1.0) - 1.0
	var rough := 0.55 + 0.45 * sin(TAU * 13.0 * t)
	var env := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(l * 0.6, l, t))
	_lp2 += (saw - _lp2) * 0.15
	return (_lp2 * 0.9 + _lowpass(_noise(), 0.08) * 1.4) * rough * env


func _screech(t: float, l: float) -> float:
	var f := 950.0 - 400.0 * t / l + 90.0 * sin(t * 45.0)
	_phase += f / RATE
	var env := smoothstep(0.0, 0.05, t) * (1.0 - t / l)
	return (sin(TAU * _phase) * 0.5 + sin(TAU * _phase * 2.0) * 0.2 + _noise() * 0.25) * env


func _bellow(t: float, l: float) -> float:
	var f := 105.0 + 12.0 * sin(t * 5.0)
	_phase += f / RATE
	var env := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(l * 0.7, l, t))
	return (sin(TAU * _phase) * 0.6 + sin(TAU * _phase * 2.0) * 0.3 + sin(TAU * _phase * 3.0) * 0.15) * env


func _scream(t: float, l: float) -> float:
	var f := 520.0 + 180.0 * sin(t * 7.0) + 40.0 * sin(t * 60.0)
	_phase += f / RATE
	var env := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(l * 0.6, l, t))
	return (sin(TAU * _phase) * 0.45 + sin(TAU * _phase * 2.0) * 0.25 + sin(TAU * _phase * 3.0) * 0.12 + _noise() * 0.08) * env


func _hit(t: float, _l: float) -> float:
	return (_noise() * 0.7 + sin(TAU * 120.0 * t) * 0.5) * _env(t, 0.0, 35.0)


func _chop(t: float, _l: float) -> float:
	return _noise() * _env(t, 0.0, 30.0) * 0.6 + sin(TAU * 180.0 * t) * _env(t, 0.0, 22.0) * 0.7


func _chime(t: float, _l: float) -> float:
	return (sin(TAU * 660.0 * t) * _env(t, 0.0, 4.0) + sin(TAU * 990.0 * t) * _env(t, 0.15, 4.0)) * 0.35


func _eat(t: float, _l: float) -> float:
	var gate := 1.0 if fmod(t * 7.0, 1.0) < 0.35 else 0.0
	return _lowpass(_noise(), 0.4) * gate * 0.8


func _drink(t: float, _l: float) -> float:
	var g := fmod(t * 5.0, 1.0)
	return sin(TAU * (250.0 + 500.0 * g) * t) * exp(-g * 6.0) * 0.5


func _whoosh(t: float, l: float) -> float:
	return _lowpass(_noise(), 0.2) * sin(PI * t / l) * 1.2


func _wind(t: float, l: float) -> float:
	# gusts: amplitude follows slow sine waves that repeat exactly over the loop
	var gust := 0.55 + 0.3 * sin(TAU * t / l) + 0.15 * sin(TAU * 3.0 * t / l)
	_lp2 += (_noise() - _lp2) * 0.02
	return _lp2 * gust * 3.0


func _river(t: float, l: float) -> float:
	var n := _noise()
	_lp += (n - _lp) * 0.35
	var bubble := 0.8 + 0.2 * sin(TAU * 7.0 * t / l)
	return (n - _lp) * 0.5 * bubble


func _bird(t: float, l: float) -> float:
	var trill := fmod(t * 9.0, 1.0)
	var f := 2600.0 + 900.0 * sin(TAU * trill) + 400.0 * t / l
	_phase += f / RATE
	var env := sin(PI * trill) * (1.0 - t / l)
	return sin(TAU * _phase) * env * 0.35


func _cricket(t: float, _l: float) -> float:
	var pulse := 1.0 if fmod(t * 28.0, 1.0) < 0.5 and fmod(t * 2.5, 1.0) < 0.6 else 0.0
	return sin(TAU * 4800.0 * t) * pulse * 0.18


func _rain(t: float, _l: float) -> float:
	var n := _noise()
	_lp += (n - _lp) * 0.6
	var drip := 0.0
	if randf() < 0.0015:
		_lp2 = 1.0
	_lp2 *= 0.993
	drip = sin(t * 9000.0) * _lp2 * 0.25
	return (n - _lp) * 0.35 + drip


func _waterfall(t: float, l: float) -> float:
	var n := _noise()
	_lp += (n - _lp) * 0.08
	var swell := 0.85 + 0.15 * sin(TAU * 2.0 * t / l)
	return (_lp * 2.2 + n * 0.12) * swell


func _thunder(t: float, l: float) -> float:
	var crack := _noise() * _env(t, 0.0, 9.0) * 0.8
	_lp += (_noise() - _lp) * 0.015
	var rumble := _lp * 5.0 * (0.6 + 0.4 * sin(t * 7.0) * sin(t * 2.3)) * smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(l * 0.4, l, t))
	return crack + rumble
