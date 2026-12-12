extends RefCounted
## P5.4/P5.5 gate: a seeded 10-minute simulation must have the shape of a living
## place, not one lucky event. Hunts start, some fail, kills feed something, the
## herd stays together, nothing sticks and nothing turns into NaN.

const MINUTES := 10
const TICKS_PER_MINUTE := 1200


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var trex: AnimalSpecies = load("res://data/animals/tyrannosaurus.tres")
	var pachy: AnimalSpecies = load("res://data/animals/pachycephalosaurus.tres")
	var trike: AnimalSpecies = load("res://data/animals/triceratops.tres")
	var stego: AnimalSpecies = load("res://data/animals/stegosaurus.tres")

	Scenario.begin(3)
	var deaths := [0, 0]   # all, by predation
	Sim.events.listen(func(e: Dictionary) -> void:
		if str(e.get("type", "")) != "Died":
			return
		deaths[0] += 1
		var raw = Sim.agents.get(int((e.get("data", {}) as Dictionary).get("uid", 0)))
		if raw != null and is_instance_valid(raw) and int(raw.killed_by) != 0:
			deaths[1] += 1
	)

	var hunter := Scenario.spawn(trex, Vector3.ZERO)
	hunter.needs.hunger = 0.85
	var asleep := Scenario.spawn(pachy, Vector3(0, 0, -6))
	asleep.brain = NullBrain.new()
	asleep.home = Vector3(0, 0, -6)
	var herd: Array = []
	for p in [Vector3(-55, 0, -40), Vector3(-70, 0, -30), Vector3(-48, 0, -52), Vector3(-62, 0, -50)]:
		herd.append(Scenario.spawn(pachy, p))
	# A carcass already on the ground, with a hungry animal that can smell it.
	Sim.spawn_carcass(Vector3(35, 0, 20), 30.0)
	var scavenger := Scenario.spawn(trex, Vector3(28, 0, 18))
	scavenger.needs.hunger = 0.85
	scavenger.needs.thirst = 0.1
	# A calm herd far from the hunt, to measure cohesion without a panic.
	var calm: Array = []
	for q in [Vector3(600, 0, 0), Vector3(612, 0, 8), Vector3(590, 0, 12)]:
		calm.append(Scenario.spawn(pachy, q))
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
	var nan := 0
	var lead: Agent = null
	var sum := Vector3.ZERO
	var counted := 0
	for raw in Sim.agent_list:
		var a: Agent = raw
		if not a.alive:
			continue
		alive += 1
		if not (is_finite(a.body.pos.x) and is_finite(a.body.pos.y) and is_finite(a.body.pos.z)
				and is_finite(a.needs.health) and is_finite(a.needs.hunger)):
			nan += 1
		if calm.has(a):
			if lead == null:
				lead = a
			sum += a.body.pos
			counted += 1
	var spread := 0.0
	if counted > 1:
		var centre := sum / float(counted)
		for raw in Sim.agent_list:
			var a: Agent = raw
			if a.alive and calm.has(a):
				spread = maxf(spread, a.body.pos.distance_to(centre))
	var stats: Dictionary = Sim.ai_stats
	print("ECOSYSTEM 10 min: hunts=%d failed=%d kills=%d eaten=%.1fkg deaths=%d predation=%d alive=%d spread=%.0fm stuck=%d nan=%d hunter=%s asleep_alive=%s asleep_hp=%.2f d=%.1f" % [
		int(stats.hunts), int(stats.failed), deaths[0], float(stats.carcass_kg), deaths[0], deaths[1], alive, spread, stuck.size(), nan, hunter.brain.action,
		str(asleep.alive), asleep.needs.health, hunter.body.pos.distance_to(asleep.body.pos)])

	t.check(int(stats.hunts) >= 1, "predators start hunts (%d)" % int(stats.hunts))
	t.check(int(stats.failed) >= 1, "some hunts fail (%d)" % int(stats.failed))
	t.check(deaths[0] >= 1, "at least one animal dies (%d)" % deaths[0])
	t.check(deaths[0] > 0 and deaths[1] == deaths[0], "every death is caused by predation (%d of %d)" % [deaths[1], deaths[0]])
	t.check(float(stats.carcass_kg) > 0.0, "a carcass is eaten (%.1f kg)" % float(stats.carcass_kg))
	t.check(spread < 120.0, "the herd stays loosely together (spread %.0f m)" % spread)
	t.check(stuck.is_empty(), "no animal is stuck for a minute while it wants to move (%d stuck)" % stuck.size())
	t.check(nan == 0, "no animal has a NaN position or need (%d bad)" % nan)
	t.check(alive >= 3, "most animals survive (%d alive)" % alive)
	for c in Sim.carcasses.values():
		if is_instance_valid(c):
			c.free()
	Scenario.stop()
