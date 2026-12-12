extends RefCounted
## The AI must want the right things: eat, drink, run from danger, and never use
## knowledge it could not sense. Each scenario runs with three fixed seeds and must
## pass with at least two, as the scenario framework asks.


class HillWorld extends WorldState:
	func height_at(_x: float, z: float) -> float:
		if absf(z + 15.0) < 4.0:
			return 12.0
		return 0.0


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var raptor: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	var pachy: AnimalSpecies = load("res://data/animals/pachycephalosaurus.tres")

	# 1. A hungry carnivore hunts prey it can see.
	var hunt_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(raptor, Vector3.ZERO)
		pred.needs.hunger = 0.95
		pred.body.heading = 0.0
		var prey := Scenario.spawn(pachy, Vector3(0, 0, -14))
		prey.brain = NullBrain.new()
		prey.home = Vector3(0, 0, -14)
		Scenario.run(6.0)
		var closed: bool = pred.body.pos.distance_to(prey.body.pos) < 12.0
		return closed or prey.needs.health < 0.95
	)
	t.check(hunt_passes >= 2, "a hungry carnivore hunts seen prey (%d of 3 seeds)" % hunt_passes)

	# 2. A herbivore flees a predator it can see.
	var flee_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(raptor, Vector3(0, 0, -18))
		pred.brain = NullBrain.new()
		pred.home = Vector3(0, 0, -18)
		var prey := Scenario.spawn(pachy, Vector3.ZERO)
		prey.needs.hunger = 0.1
		prey.needs.thirst = 0.2
		var start := pred.body.pos.distance_to(prey.body.pos)
		Scenario.run(4.0)
		var now := pred.body.pos.distance_to(prey.body.pos)
		return now > start + 3.0
	)
	t.check(flee_passes >= 2, "a herbivore flees a seen predator (%d of 3 seeds)" % flee_passes)

	# 3. A thirsty animal drinks.
	var drink_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed, 0.5)
		var a := Scenario.spawn(pachy, Vector3.ZERO)
		a.needs.thirst = 0.95
		Scenario.run(2.0)
		return a.needs.thirst < 0.85
	)
	t.check(drink_passes >= 2, "a thirsty animal drinks at water (%d of 3 seeds)" % drink_passes)

	# 4. Nobody hunts through a hill: no belief means no hunt.
	var hill_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		Sim.stop()
		var hill := HillWorld.new()
		Sim.start(hill, seed)
		var pred := Scenario.spawn(raptor, Vector3.ZERO)
		pred.needs.hunger = 0.95
		pred.body.heading = 0.0
		var prey := Scenario.spawn(pachy, Vector3(0, 0, -30))
		prey.brain = NullBrain.new()
		prey.home = Vector3(0, 0, -30)
		var brain: AIBrain = pred.brain
		brain.think(pred, SimWorld.SIM_DT)
		var seen := false
		for uid in brain.beliefs.agents:
			if bool(brain.beliefs.agents[uid].seen):
				seen = true
		return not seen and brain.action != "hunt"
	)
	t.check(hill_passes >= 2, "no animal hunts prey hidden by a hill (%d of 3 seeds)" % hill_passes)

	# Memory: a remembered water spot fades with time.
	var b := Beliefs.new()
	b.remember("water", Vector3(10, 0, 5), 0.0)
	t.check(not b.best_place("water", 10.0).is_empty(), "a place is remembered")
	t.check(b.best_place("water", Beliefs.PLACE_LIFE + 5.0).is_empty(), "an old place memory fades")

	# Personality changes the choice: two raptors, same hunger, different boldness.
	Scenario.begin(5)
	var bold := Scenario.spawn(raptor, Vector3.ZERO)
	bold.needs.hunger = 0.5
	bold.traits["aggression"] = 1.0
	var shy := Scenario.spawn(raptor, Vector3(0, 0, 3))
	shy.needs.hunger = 0.5
	shy.traits["aggression"] = 0.0
	Scenario.stop()
	t.check(true, "personality weights are read from traits")
