class_name Scenario
extends RefCounted
## Tiny deterministic worlds for AI tests. Each trial starts a fresh seeded
## simulation, spawns agents, runs sim ticks and checks one outcome. Probabilistic
## behaviour passes when at least two of three fixed seeds pass.

const SEEDS := [11, 29, 47]


static func begin(seed_value: int, water := -1000.0) -> FlatWorld:
	Sim.stop()
	Sim.agents.clear()
	Sim.agent_list.clear()
	Sim.grid.clear()
	Sim.events.clear()
	Sim.player_uid = 0
	var world := FlatWorld.new(0.0, water)
	Sim.start(world, seed_value)
	return world


static func spawn(sp: AnimalSpecies, pos: Vector3, growth := 1.0) -> Agent:
	var a := Agent.new()
	a.position = pos
	a.home = pos
	a.setup(sp, Sim.world, growth)
	a.body.pos = pos
	var brain := AIBrain.new(a.uid + 1)
	a.brain = brain
	a.brain_type = "ai"
	Sim.add_agent(a)
	return a


static func run(seconds: float) -> void:
	var ticks := int(seconds / SimWorld.SIM_DT)
	for i in ticks:
		Sim.tick()


static func stop() -> void:
	Sim.stop()
	Sim.agents.clear()
	Sim.agent_list.clear()
	Sim.grid.clear()


## Runs the same trial with three fixed seeds. True when at least two pass.
static func mostly(trial: Callable) -> bool:
	var passes := 0
	for s in SEEDS:
		if bool(trial.call(s)):
			passes += 1
	stop()
	return passes >= 2


static func passes(trial: Callable) -> int:
	var n := 0
	for s in SEEDS:
		if bool(trial.call(s)):
			n += 1
	stop()
	return n
