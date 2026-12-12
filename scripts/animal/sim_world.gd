class_name SimWorld
extends Node
## The simulation clock of Animal Life. It runs at a fixed 20 Hz and owns the uid
## counter, the seeded random generator, the spatial grid and the event bus.
## It does nothing at all while the human survival mode is running.

const SIM_DT := 0.05
const MAX_STEPS_PER_FRAME := 8

var rng := RandomNumberGenerator.new()
var grid := SpatialGrid.new()
var events := EventBus.new()
var ai := AIScheduler.new()
var world: WorldState
var running := false
var tick_count := 0
var sim_time := 0.0
var last_tick_ms := 0.0

var agents := {}       ## uid -> Agent
var agent_list: Array = []   ## the same agents, for cheap iteration
var player_uid := 0
var carcasses := {}
var alarms := {}       ## species id -> {pos, level, time}; one animal warns the herd
var ai_stats := {"hunts": 0, "failed": 0, "carcass_kg": 0.0}
var eggs := {}
var nests := {}
var fires := {}

var _query: Array = []
var _near_agents: Array = []
var _accum := 0.0
var _next_uid := 1
var _time_ms_accum := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func start(w: WorldState, seed_value := 12345) -> void:
	world = w
	alarms.clear()
	ai_stats = {"hunts": 0, "failed": 0, "carcass_kg": 0.0}
	rng.seed = seed_value
	_accum = 0.0
	tick_count = 0
	sim_time = 0.0
	running = true


func stop() -> void:
	running = false


func next_uid() -> int:
	_next_uid += 1
	return _next_uid - 1


func add_agent(a: Agent) -> void:
	agents[a.uid] = a
	if not agent_list.has(a):
		agent_list.append(a)
	if a.brain_type == "player":
		player_uid = a.uid
	grid.insert(a.uid, a.world_pos())


func remove_agent(a: Agent) -> void:
	agents.erase(a.uid)
	agent_list.erase(a)
	grid.remove(a.uid)


func agent(uid: int) -> Agent:
	return agents.get(uid)


## A dead body anyone can eat. The scene adds it to the tree; the simulation owns it.
func spawn_carcass(pos: Vector3, meat: float, species_id := "pachycephalosaurus") -> Carcass:
	var c := Carcass.new()
	c.uid = next_uid()
	c.setup(species_id, meat, pos)
	carcasses[c.uid] = c
	raise_alarm("deinonychus", pos)   # a free meal draws attention
	return c


## One animal's fright spreads to its herd mates nearby for a few seconds.
func raise_alarm(species_id: String, pos: Vector3) -> void:
	var cur: Dictionary = alarms.get(species_id, {})
	if not cur.is_empty() and sim_time - float(cur.time) < 3.0:
		return
	alarms[species_id] = {"pos": pos, "level": 0.6, "time": sim_time}


func alarm_for(species_id: String, pos: Vector3, radius: float) -> Dictionary:
	var a: Dictionary = alarms.get(species_id, {})
	if a.is_empty():
		return {}
	var age := sim_time - float(a.time)
	if age > 8.0 or pos.distance_to(a.pos) > radius:
		return {}
	return {"pos": a.pos, "level": float(a.level) * (1.0 - age / 8.0)}


## Who is near a point? Uses the spatial grid, never walks all agents.
## The returned array is reused, so read it before the next call.
func nearby(pos: Vector3, radius: float) -> Array:
	_near_agents.clear()
	for uid in grid.query_radius(pos, radius, _query):
		var a = agents.get(uid)
		if a != null and is_instance_valid(a):
			_near_agents.append(a)
	return _near_agents


## The agent the player controls, if any.
func player_agent() -> Agent:
	var a: Agent = agents.get(player_uid)
	return a if is_instance_valid(a) else null


func set_player_uid(uid: int) -> void:
	player_uid = uid


func _physics_process(delta: float) -> void:
	if not running or world == null:
		return
	_accum += delta * maxf(Game.time_scale, 0.0001) if Game != null else delta
	if _accum > SIM_DT * MAX_STEPS_PER_FRAME * 4.0:
		_accum = SIM_DT * MAX_STEPS_PER_FRAME
	var steps := 0
	while _accum >= SIM_DT and steps < MAX_STEPS_PER_FRAME:
		_accum -= SIM_DT
		tick()
		steps += 1


## One simulation tick. Presentation never changes anything here.
func tick() -> void:
	var t0 := Time.get_ticks_usec()
	tick_count += 1
	sim_time += SIM_DT
	ai.reset_tick()
	for uid in agents.keys():
		var a: Agent = agents[uid]
		if a == null or not is_instance_valid(a) or not a.alive:
			continue
		a.sim_tick(SIM_DT)
	events.flush()
	last_tick_ms = float(Time.get_ticks_usec() - t0) / 1000.0
