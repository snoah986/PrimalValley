extends Node3D
## Root of the Animal Life mode: starts the simulation, builds the world adapter,
## spawns the player raptor and a few pack mates, and wires the camera and HUD.

const PLAYER_SPECIES := preload("res://data/animals/deinonychus.tres")
const SPECIES_DIR := "res://data/animals/"

@onready var agents_root: Node3D = $Agents
@onready var rig: AnimalCameraRig = $CameraRig
@onready var hud: AnimalHUD = $HUD

var adapter: ValleyWorldAdapter
var player_agent: Agent
var crowd: Array[Agent] = []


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
	_spawn_player()
	_spawn_crowd()
	Game.notify("You are a Deinonychus. Hunt, eat and stay alive.")


func _spawn_player() -> void:
	var z := 150.0
	var x := ValleyTerrain.river_x(z) + 30.0
	var pos := Vector3(x, 0, z)
	pos.y = Game.terrain.get_height(x, z)
	player_agent = _spawn_agent(PLAYER_SPECIES, pos, 0.75, "player")
	var brain := PlayerBrain.new()
	brain.camera = rig
	player_agent.brain = brain
	rig.target = player_agent
	rig.yaw = PI * 0.5
	hud.set_player(player_agent)


func _spawn_crowd() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in 6:
		var z := rng.randf_range(-120.0, 240.0)
		var x := ValleyTerrain.river_x(z) + rng.randf_range(-70.0, 70.0)
		var pos := Vector3(x, 0, z)
		pos.y = Game.terrain.get_height(x, z)
		var a := _spawn_agent(PLAYER_SPECIES, pos, rng.randf_range(0.7, 1.0), "ai")
		var w := WanderBrain.new(a.uid + 3)
		w.radius = 35.0
		a.brain = w
		crowd.append(a)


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
