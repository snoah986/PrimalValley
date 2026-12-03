class_name Fear
extends Node
## The terror system. Seeing (or hearing) big dinosaurs up close builds fear.
## The first face-to-face sight of a big species freezes you: slowdown, trembling,
## heartbeat, heavy breathing, tunnel vision and blur. High fear hurts aim and stamina,
## and your panicked breathing makes noise. Fear fades slowly when you are safe.
## Familiarity with a species slowly reduces the fear it causes (up to 40%).

const RANGE := 120.0

var fear := 0.0              # 0..1, shown on the HUD
var target_fear := 0.0
var freeze_time := 0.0
var pulse := 0.0             # 0..1 heartbeat pulse for the screen effect
var _scan := 0.0
var _beat := 0.0
var _breath := 0.0
var _spike_cooldown := 0.0
var _player: Node3D


var _breath_player: AudioStreamPlayer


func _ready() -> void:
	_player = get_parent()
	if Sfx.is_loop("breath") and Sfx.sounds.has("breath"):
		_breath_player = AudioStreamPlayer.new()
		_breath_player.stream = Sfx.sounds["breath"]
		_breath_player.volume_db = -80.0
		add_child(_breath_player)


func reset() -> void:
	fear = 0.0
	target_fear = 0.0
	freeze_time = 0.0


func add(amount: float) -> void:
	fear = clampf(fear + amount, 0.0, 1.0)


## How strong the screen effects (tunnel vision, blur) should be: only real danger.
func screen_effect() -> float:
	return smoothstep(0.3, 1.0, fear)


## Extra noise from panicked breathing (added to the player's noise level).
func panic_noise() -> float:
	return maxf(fear - 0.4, 0.0) * 0.8


func _process(delta: float) -> void:
	if not _player.alive:
		return
	_scan -= delta
	_spike_cooldown -= delta
	if _scan <= 0.0:
		_scan = 0.2
		target_fear = _evaluate()
	var safe := Game.fire_near(_player.global_position, 8.0) or Game.in_safe_zone(_player.global_position)
	var prev := fear
	if target_fear > fear:
		fear = move_toward(fear, target_fear, 0.9 * delta)
	else:
		fear = move_toward(fear, target_fear, (0.1 if safe else 0.035) * delta)
	# A sudden jump in fear (something huge appears) causes a short freeze too.
	if fear - prev > 0.0 and fear > 0.75 and _spike_cooldown <= 0.0 and freeze_time <= 0.0:
		_spike_cooldown = 25.0
		freeze_time = 0.6
	freeze_time = maxf(freeze_time - delta, 0.0)
	_effects(delta)


func _evaluate() -> float:
	var cam: Camera3D = _player.camera
	var eye := cam.global_position
	var look := -cam.global_basis.z
	var space := _player.get_world_3d().direct_space_state
	var total := 0.0
	var strongest := 0.0
	for c in Game.creatures:
		if not (c is Dino) or not c.alive:
			continue
		var sp: Species = c.species
		var hunting_me: bool = c.target == _player and c.state in [Dino.S.STALK, Dino.S.CHASE, Dino.S.ATTACK, Dino.S.DEFEND]
		if sp.terror <= 0.0 and not hunting_me:
			continue
		var center: Vector3 = c.global_position + Vector3.UP * (sp.hip_height + sp.length * 0.1)
		var d := eye.distance_to(center)
		# Plant-eaters minding their own business are only scary up close.
		var calm_herbivore: bool = sp.diet == "herbivore" and not hunting_me
		var reach := 35.0 if calm_herbivore else RANGE
		if d > reach:
			continue
		var los := false
		if look.dot((center - eye).normalized()) > 0.45:
			var q := PhysicsRayQueryParameters3D.create(eye, center, Game.L_WORLD)
			los = space.intersect_ray(q).is_empty()
		var prox := pow(1.0 - d / reach, 1.4)
		var size_f := clampf(sp.length / 12.0, 0.25, 1.0)
		var terror := maxf(sp.terror, 0.35 if hunting_me else 0.0)
		var v := terror * size_f * prox * (1.0 if los else 0.35) * (1.6 if hunting_me else 1.0)
		if calm_herbivore:
			v *= 0.6
		var fam: float = Game.familiarity.get(sp.display_name, 0.0)
		v *= 1.0 - 0.4 * fam
		total += v * 1.8
		strongest = maxf(strongest, v * 1.8)
		if los:
			Game.familiarity[sp.display_name] = minf(fam + 0.2 * 0.0015, 1.0)
			_first_sight(c, d)
	# The scariest animal counts fully; others add a little (a herd isn't 6x scarier).
	return clampf(strongest + (total - strongest) * 0.25, 0.0, 1.0)


func _first_sight(c: Dino, d: float) -> void:
	var sp := c.species
	if sp.display_name == "Tyrannosaurus" and d < 45.0:
		Game.complete("face_king")
	if Game.seen_species.has(sp.display_name) or sp.terror < 0.5 or d > 75.0:
		return
	Game.seen_species[sp.display_name] = true
	var strength := clampf(sp.terror * (1.0 - d / 90.0) * 1.5, 0.4, 1.0)
	freeze_time = 1.0 + 1.6 * strength
	fear = maxf(fear, 0.55 + 0.45 * strength)
	_player.add_shake(0.3 * strength)
	if _breath_player == null:
		Sfx.play_ui("breath", 0.0, 1.1)
	var article := "An" if sp.display_name[0] in "AEIOU" else "A"
	Game.notify("%s %s. Your legs won't move..." % [article, sp.display_name])


func _effects(delta: float) -> void:
	pulse = maxf(pulse - delta * 3.0, 0.0)
	if fear < 0.15:
		if _breath_player != null and _breath_player.playing:
			_breath_player.stop()
		return
	_beat -= delta
	if _beat <= 0.0:
		_beat = lerpf(1.1, 0.38, fear)
		pulse = 1.0
		Sfx.play_ui("heartbeat", lerpf(-22.0, 2.0, fear), lerpf(0.9, 1.15, fear))
	if _breath_player != null:
		# panicked breathing fades in with fear
		var want := lerpf(-30.0, -2.0, clampf((fear - 0.4) / 0.6, 0.0, 1.0)) if fear > 0.4 else -80.0
		_breath_player.volume_db = move_toward(_breath_player.volume_db, want, delta * 30.0)
		_breath_player.pitch_scale = lerpf(1.0, 1.2, fear)
		if want > -79.0 and not _breath_player.playing:
			_breath_player.play()
		elif _breath_player.volume_db <= -79.0 and _breath_player.playing:
			_breath_player.stop()
	elif fear > 0.45:
		_breath -= delta
		if _breath <= 0.0:
			_breath = lerpf(2.0, 1.1, fear)
			Sfx.play_ui("breath", lerpf(-20.0, -2.0, fear), lerpf(1.0, 1.35, fear))
