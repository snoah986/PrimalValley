extends Node3D
## Root of the Animal Life mode: starts the simulation, builds the world adapter,
## spawns or restores the player's animal and the other animals, and handles the
## player's eat, drink, death and respawn.

const PLAYER_SPECIES := preload("res://data/animals/deinonychus.tres")
const SPECIES_DIR := "res://data/animals/"
const DEN_POS := Vector3(0, 0, 0)

@onready var agents_root: Node3D = $Agents
@onready var rig: AnimalCameraRig = $CameraRig
@onready var hud: AnimalHUD = $HUD

var adapter: ValleyWorldAdapter
var player_agent: Agent
var crowd: Array[Agent] = []
var carcasses: Array[Carcass] = []
var den := Vector3.ZERO
var _respawning := false
var _carcass_timer := 0.0
var _eat_cooldown := 0.0


func _enter_tree() -> void:
	Game.reset()
	Game.ui_open = false
	get_tree().paused = false


func _ready() -> void:
	AnimalInput.setup()
	Game.time_of_day = 8.0
	Game.day = 1
	adapter = ValleyWorldAdapter.new(Game.terrain)
	Sim.agents.clear()
	Sim.grid.clear()
	Sim.events.clear()
	Sim.start(adapter, randi())
	var pending := AnimalSave.pending_load
	AnimalSave.pending_load = {}
	if pending.is_empty():
		_build_default_world()
	else:
		_restore_world(pending)
	Game.notify("You are a Deinonychus. E eats, E drinks, H changes the HUD.")


func _build_default_world() -> void:
	var z := 150.0
	var x := ValleyTerrain.river_x(z) + 30.0
	den = _ground(x - 25.0, z - 25.0)
	player_agent = _spawn_agent(PLAYER_SPECIES, _ground(x, z), 0.75, "player")
	var brain := PlayerBrain.new()
	brain.camera = rig
	player_agent.brain = brain
	_bind_player(player_agent)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in 6:
		var cz := rng.randf_range(-120.0, 240.0)
		var cx := ValleyTerrain.river_x(cz) + rng.randf_range(-70.0, 70.0)
		var a := _spawn_agent(PLAYER_SPECIES, _ground(cx, cz), rng.randf_range(0.7, 1.0), "ai")
		var w := WanderBrain.new(a.uid + 3)
		w.radius = 35.0
		a.brain = w
		crowd.append(a)
	# Two old kills so the first hunt is not the only way to eat.
	_spawn_carcass(_ground(x + 8.0, z - 4.0), 18.0)
	_spawn_carcass(_ground(x - 14.0, z + 12.0), 12.0)


func _restore_world(data: Dictionary) -> void:
	var player_uid := int(data.get("player_uid", 0))
	for d in data.get("agents", []):
		var sp := _species_by_id(str(d.get("species", "deinonychus")))
		if sp == null:
			continue
		var a := Agent.from_dict(sp, adapter, d)
		a.position = a.body.pos
		a.home = a.body.pos
		agents_root.add_child(a)
		var view := AnimalView.new()
		a.add_child(view)
		view.setup(a)
		a.view = view
		Sim.add_agent(a)
		if a.uid == player_uid:
			var brain := PlayerBrain.new()
			brain.camera = rig
			a.brain = brain
			a.brain_type = "player"
			player_agent = a
			_bind_player(a)
		else:
			var w := WanderBrain.new(a.uid + 3)
			w.radius = 30.0
			a.brain = w
			crowd.append(a)
		den = a.home if player_agent == null else den
	if player_agent == null:
		_build_default_world()


func _bind_player(a: Agent) -> void:
	rig.target = a
	rig.yaw = PI * 0.5
	hud.set_player(a)
	Game.player_name = a.species.display_name


func _spawn_agent(sp: AnimalSpecies, pos: Vector3, growth: float, brain_kind: String) -> Agent:
	var a := Agent.new()
	a.position = pos
	a.home = pos
	agents_root.add_child(a)
	a.setup(sp, adapter, growth)
	a.brain_type = brain_kind
	var view := AnimalView.new()
	a.add_child(view)
	view.setup(a)
	a.view = view
	Sim.add_agent(a)
	return a


func _spawn_carcass(pos: Vector3, meat: float) -> Carcass:
	var c := Carcass.new()
	c.setup("pachycephalosaurus", meat, pos)
	add_child(c)
	carcasses.append(c)
	return c


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, Game.terrain.get_height(x, z), z)


func _species_by_id(id: String) -> AnimalSpecies:
	var path := SPECIES_DIR + id + ".tres"
	return load(path) if ResourceLoader.exists(path) else null


# --- player actions ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	_eat_cooldown = maxf(_eat_cooldown - delta, 0.0)
	if player_agent == null:
		return
	if Input.is_action_just_pressed("al_interact") and _eat_cooldown <= 0.0:
		player_interact()
	# Carcasses rot and disappear when eaten out.
	_carcass_timer -= delta
	if _carcass_timer <= 0.0:
		_carcass_timer = 1.0
		for c in carcasses.duplicate():
			if not is_instance_valid(c):
				carcasses.erase(c)
				continue
			if c.update(1.0, 24.0 if Game.is_dry_season() else 18.0):
				carcasses.erase(c)
				c.queue_free()
	_update_prompt()


## Eats from a carcass or drinks from water near the player. Returns a short message.
func player_interact() -> String:
	if player_agent == null or not player_agent.alive:
		return ""
	var pos := player_agent.body.pos
	var best: Carcass = null
	var best_d := 3.5
	for c in carcasses:
		if not is_instance_valid(c):
			continue
		var d := Vector2(c.position.x - pos.x, c.position.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = c
	if best != null:
		var take := best.eat(0.6)
		if take > 0.0:
			player_agent.needs.eat(take, player_agent.species.stomach_kg)
			_eat_cooldown = 0.5
			Sfx.play_at("eat", best.position, -2.0, randf_range(0.9, 1.1))
			if best.freshness < 0.35:
				player_agent.needs.hurt(5.0)
				Game.notify("Rotten meat. Your stomach turns.")
				return "rotten"
			Game.notify("You eat %.1f kg of meat." % take)
			return "eat"
		Game.notify("Nothing left on those bones.")
		return "empty"
	if adapter != null and adapter.water_depth_at(pos.x, pos.z) > 0.1:
		var got := player_agent.needs.drink(0.4)
		if got > 0.0:
			_eat_cooldown = 0.6
			Sfx.play_at("drink", pos, -3.0)
			Game.notify("You drink.")
			return "drink"
		Game.notify("You are not thirsty.")
		return "full"
	Game.notify("Nothing to eat or drink here. Find a carcass or the river.")
	return ""


func _update_prompt() -> void:
	if hud == null or player_agent == null:
		return
	var pos := player_agent.body.pos
	var text := ""
	for c in carcasses:
		if is_instance_valid(c) and Vector2(c.position.x - pos.x, c.position.z - pos.z).length() < 3.5:
			text = "E: eat (%0.1f kg left)" % c.meat_kg
			break
	if text == "" and adapter != null and adapter.water_depth_at(pos.x, pos.z) > 0.1:
		text = "E: drink"
	hud.prompt = text


func _process(_delta: float) -> void:
	if player_agent != null and not player_agent.alive and not _respawning:
		_respawning = true
		_respawn()


func _respawn() -> void:
	await get_tree().create_timer(2.5).timeout
	if player_agent != null and is_instance_valid(player_agent):
		player_agent.queue_free()
	var sp := PLAYER_SPECIES
	var a := _spawn_agent(sp, den + Vector3(0, 0, 0), 0.15, "player")
	var brain := PlayerBrain.new()
	brain.camera = rig
	a.brain = brain
	player_agent = a
	_bind_player(a)
	_respawning = false
	Game.notify("You wake as a new hatchling at the den. Your line goes on.")


func save_now() -> bool:
	if player_agent == null:
		return false
	return AnimalSave.save(0, AnimalSave.collect(player_agent.uid))
