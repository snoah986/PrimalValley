extends Node3D
## Root of the Animal Life mode: starts the simulation, builds the world adapter,
## spawns or restores the player's animal and the other animals, and handles the
## player's eat, drink, death and respawn.

const PLAYER_SPECIES := preload("res://data/animals/deinonychus.tres")
const HUMAN_SPECIES := preload("res://data/animals/human.tres")
const PACHY_SPECIES := preload("res://data/animals/pachycephalosaurus.tres")
const TREX_SPECIES := preload("res://data/animals/tyrannosaurus.tres")
const TRIKE_SPECIES := preload("res://data/animals/triceratops.tres")
const STEGO_SPECIES := preload("res://data/animals/stegosaurus.tres")
const SPECIES_DIR := "res://data/animals/"
const DEN_POS := Vector3(0, 0, 0)

@onready var agents_root: Node3D = $Agents
@onready var rig: AnimalCameraRig = $CameraRig
@onready var hud: AnimalHUD = $HUD

var adapter: ValleyWorldAdapter
var player_agent: Agent
var crowd: Array[Agent] = []
var carcasses: Array[Carcass] = []
var tribe: Array[Agent] = []
var camp := Vector3.ZERO
var den := Vector3.ZERO
var _respawning := false
var _carcass_timer := 0.0
var _eat_cooldown := 0.0
var _attack_cd := 0.0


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
	Sim.events.listen(_on_sim_event)
	Sim.start(adapter, randi())
	var pending := AnimalSave.pending_load
	AnimalSave.pending_load = {}
	if pending.is_empty():
		_build_default_world()
	else:
		_restore_world(pending)
	_spawn_shared_tribe()
	add_child(AIDebug.new())
	Game.notify("You are a Deinonychus. E eats, E drinks, H changes the HUD, F9 shows AI.")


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
	# Herbivores graze; more raptors hunt them. Both use the same AI brain.
	for i in 5:
		var cz := rng.randf_range(-120.0, 240.0)
		var cx := ValleyTerrain.river_x(cz) + rng.randf_range(-70.0, 70.0)
		var a := _spawn_agent(PACHY_SPECIES, _ground(cx, cz), rng.randf_range(0.75, 1.0), "ai")
		a.brain = AIBrain.new(a.uid + 5)
		crowd.append(a)
	for i in 4:
		var cz := rng.randf_range(-120.0, 240.0)
		var cx := ValleyTerrain.river_x(cz) + rng.randf_range(-70.0, 70.0)
		var a := _spawn_agent(PLAYER_SPECIES, _ground(cx, cz), rng.randf_range(0.7, 1.0), "ai")
		a.brain = AIBrain.new(a.uid + 3)
		crowd.append(a)
	# The big animals: one king and small herds of armoured herbivores.
	for spec in [TREX_SPECIES, TRIKE_SPECIES, TRIKE_SPECIES, STEGO_SPECIES, STEGO_SPECIES]:
		var cz2 := rng.randf_range(-150.0, 260.0)
		var cx2 := ValleyTerrain.river_x(cz2) + rng.randf_range(-90.0, 90.0)
		var big := _spawn_agent(spec, _ground(cx2, cz2), rng.randf_range(0.85, 1.0), "ai")
		big.brain = AIBrain.new(big.uid + 11)
		crowd.append(big)
	# Two old kills so the first hunt is not the only way to eat.
	_spawn_carcass(_ground(x + 8.0, z - 4.0), 18.0)
	_spawn_carcass(_ground(x - 14.0, z + 12.0), 12.0)


## The human tribe lives in this same world. Its size and camp come from the human
## save; without one, a small default tribe lives at the river camp.
func _spawn_shared_tribe() -> void:
	if not tribe.is_empty():
		return
	# A loaded save already contains the tribe: do not spawn a second one.
	for uid in Sim.agents:
		var existing: Agent = Sim.agents[uid]
		if existing.species != null and existing.species.id == "human":
			tribe.append(existing)
			camp = existing.home if camp == Vector3.ZERO else camp
	if not tribe.is_empty():
		return
	var save := SharedWorld.human_save()
	camp = SharedWorld.camp_position(save)
	if Game.terrain != null:
		camp.y = Game.terrain.get_height(camp.x, camp.z)
	Game.camp_pos = camp
	Game.has_camp = true
	var fire: Node3D = Recipes.make_structure("campfire")
	if fire != null:
		fire.position = camp
		fire.set("lit", true)
		if fire.get("fuel") != null:
			fire.set("fuel", 400.0)
		add_child(fire)
	var names := SharedWorld.tribe_people(save)
	var people := clampi(SharedWorld.tribe_size(save) - 1, 1, 10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1771
	for i in people:
		var pos := camp + Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		pos.y = Game.terrain.get_height(pos.x, pos.z)
		var a := _spawn_agent(HUMAN_SPECIES, pos, 1.0, "ai")
		a.shared_name = str(names[i]) if i < names.size() else ""
		a.home = camp
		var brain := AIBrain.new(a.uid + 11)
		brain.role = "tribe"
		a.brain = brain
		tribe.append(a)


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
			Sim.set_player_uid(a.uid)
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
	var c := Sim.spawn_carcass(pos, meat)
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
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if player_agent == null:
		return
	if Input.is_action_just_pressed("al_interact") and _eat_cooldown <= 0.0:
		player_interact()
	if Input.is_action_pressed("al_lock"):
		_soft_lock()
	if Input.is_action_just_pressed("al_light"):
		player_attack(false)
	elif Input.is_action_just_pressed("al_heavy"):
		player_attack(true)
	elif Input.is_action_just_pressed("al_dodge"):
		player_dodge()
	# Carcasses rot and disappear when eaten out.
	_carcass_timer -= delta
	if _carcass_timer <= 0.0:
		_carcass_timer = 1.0
		for c in carcasses.duplicate():
			if not is_instance_valid(c):
				carcasses.erase(c)
				continue
			if c.update(1.0, 24.0 if Game.is_dry_season() else 18.0) or c.meat_kg <= 0.01:
				carcasses.erase(c)
				Sim.carcasses.erase(c.uid)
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


## Bites the nearest animal in front. Heavy bites hurt more but are slower.
func player_attack(heavy := false) -> Dictionary:
	if player_agent == null or not player_agent.alive or _attack_cd > 0.0:
		return {}
	var attacks: Array = player_agent.species.attacks
	var attack := {}
	for a in attacks:
		if str(a.get("input", "")) == ("heavy" if heavy else "light"):
			attack = a
			break
	if attack.is_empty():
		return {}
	_attack_cd = float(attack.get("cooldown_s", 1.0))
	var reach := float(attack.get("reach_m", 1.5))
	var target := _attack_target(reach + 0.6)
	if target == null:
		Sfx.play_at("whoosh", player_agent.body.pos, -6.0)
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = Sim.tick_count + player_agent.uid
	var result := CombatSystem.resolve_attack(player_agent, target, attack, rng)
	if bool(result.get("hit", false)):
		Sfx.play_at("hit", target.body.pos, 0.0, randf_range(0.9, 1.1))
		Game.notify("You bite the %s (%s) for %d." % [target.species.display_name, str(result.zone), int(float(result.damage))])
		if bool(result.get("killed", false)):
			Game.notify("%s goes down. Food." % target.species.display_name)
	else:
		Sfx.play_at("whoosh", player_agent.body.pos, -6.0)
	return result


## Holding the middle mouse keeps the nearest animal in a 40 degree cone in view.
func _soft_lock() -> void:
	if player_agent == null or not player_agent.alive:
		return
	var target := CombatSystem.nearest_in_cone(player_agent.body.pos, player_agent.body.forward(), Sim.agents.values(), 40.0, 40.0)
	if target != null:
		player_agent.brain.target_uid = target.uid
		var to := target.body.pos - player_agent.body.pos
		player_agent.body.heading = atan2(-to.x, -to.z)


func player_dodge() -> void:
	if player_agent == null or not player_agent.alive:
		return
	var side := 1.0 if randf() < 0.5 else -1.0
	player_agent.body.velocity += Vector3(cos(player_agent.body.heading + side * PI * 0.5), 0, -sin(player_agent.body.heading + side * PI * 0.5)) * 5.0
	player_agent.invuln = 0.35


func _attack_target(reach: float) -> Agent:
	var best: Agent = null
	var best_d := reach
	for uid in Sim.agents:
		var a: Agent = Sim.agents[uid]
		if a == player_agent or not a.alive:
			continue
		var to := a.body.pos - player_agent.body.pos
		to.y = 0.0
		var d := to.length()
		if d > best_d or d < 0.01:
			continue
		if rad_to_deg(player_agent.body.forward().angle_to(to.normalized())) > 55.0:
			continue
		best_d = d
		best = a
	return best


func _exit_tree() -> void:
	Sim.events.unlisten(_on_sim_event)


## The simulation tells the scene what happened; the scene makes the picture and sound.
func _on_sim_event(e: Dictionary) -> void:
	if str(e.get("type", "")) != "Died":
		return
	var data: Dictionary = e.get("data", {})
	var raw: Variant = Sim.agents.get(int(data.get("uid", 0)))
	if raw == null or not is_instance_valid(raw):
		return
	var a = raw
	if a.species == null:
		return
	if a.species.id == "human":
		# The same person must be gone when the owner next plays the human side.
		if SharedWorld.human_died(a.shared_name):
			Game.notify("%s is dead. The tribe has one fewer." % a.shared_name)
		Sim.raise_alarm("human", a.body.pos)
		for mate in tribe:
			if is_instance_valid(mate) and mate.alive and mate.brain is AIBrain:
				(mate.brain as AIBrain).beliefs.remember("danger", a.body.pos, Sim.sim_time, 2.0)
		return
	if a.species.id == PLAYER_SPECIES.id:
		return
	var pos: Vector3 = data.get("pos", a.body.pos)
	_spawn_carcass(pos, clampf(a.body.mass_kg * 0.05, 3.0, 40.0))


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
