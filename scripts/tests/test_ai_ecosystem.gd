extends RefCounted
## P5.4 gate: a seeded 10-minute simulation with the big animals. The predator must
## feed, and no animal may stand still for a minute while it wants to move.

const MINUTES := 10
const TICKS_PER_MINUTE := 1200


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var trex: AnimalSpecies = load("res://data/animals/tyrannosaurus.tres")
	var pachy: AnimalSpecies = load("res://data/animals/pachycephalosaurus.tres")
	var trike: AnimalSpecies = load("res://data/animals/triceratops.tres")
	var stego: AnimalSpecies = load("res://data/animals/stegosaurus.tres")

	Scenario.begin(3)
	var kills := [0]
	Sim.events.listen(func(e: Dictionary) -> void:
		if str(e.get("type", "")) == "Died":
			kills[0] += 1
	)

	var hunter := Scenario.spawn(trex, Vector3.ZERO)
	hunter.needs.hunger = 0.9
	# One animal that does not run, so a kill is certain to be possible.
	var asleep := Scenario.spawn(pachy, Vector3(8, 0, -6))
	asleep.brain = NullBrain.new()
	asleep.home = Vector3(8, 0, -6)
	var herd: Array = []
	for p in [Vector3(-55, 0, -40), Vector3(-70, 0, -30), Vector3(-48, 0, -52)]:
		var a := Scenario.spawn(pachy, p)
		herd.append(a)
	Scenario.spawn(trike, Vector3(260, 0, 0))
	Scenario.spawn(stego, Vector3(-260, 0, 80))

	var stuck: Array = []
	var before := {}
	for minute in MINUTES:
		for a in Sim.agent_list:
			before[a.uid] = a.body.pos
		for i in TICKS_PER_MINUTE:
			Sim.tick()
		for raw in Sim.agent_list:
			var a: Agent = raw
			if not a.alive or a.brain_type == "player":
				continue
			var moved: float = (a.body.pos - before.get(a.uid, a.body.pos)).length()
			var wants: bool = a.command != null and a.command.move.length() > 0.1
			if wants and moved < 0.5 and not stuck.has(a.uid):
				stuck.append(a.uid)

	var alive := 0
	for a in Sim.agent_list:
		if a.alive:
			alive += 1
	print("ECOSYSTEM 10 min: kills=%d alive=%d stuck=%d hunter_action=%s" % [kills[0], alive, stuck.size(), hunter.brain.action])
	t.check(kills[0] >= 1, "a predator kills in a 10-minute simulation (%d kills)" % kills[0])
	t.check(alive >= 3, "most animals survive the simulation (%d alive)" % alive)
	t.check(stuck.is_empty(), "no animal is stuck for a minute while it wants to move (%d stuck)" % stuck.size())
	t.check(hunter.brain != null and hunter.brain.action != "", "the predator kept making decisions")
	Scenario.stop()
