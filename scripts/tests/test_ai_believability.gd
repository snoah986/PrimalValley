extends RefCounted
## The behaviours that stop the valley looking mechanical. Each scenario runs with
## three fixed seeds and must pass with at least two.


class CoverWorld extends WorldState:
	## Open ground, with a band of dense bush on the +X side.
	func height_at(_x: float, _z: float) -> float:
		return 0.0

	func cover_at(x: float, _z: float) -> float:
		return 0.8 if x > 18.0 else 0.05


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var raptor: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	var pachy: AnimalSpecies = load("res://data/animals/pachycephalosaurus.tres")
	var trex: AnimalSpecies = load("res://data/animals/tyrannosaurus.tres")
	var trike: AnimalSpecies = load("res://data/animals/triceratops.tres")
	var human: AnimalSpecies = load("res://data/animals/human.tres")

	# 1. Stalking: far away the hunter crouches and walks, it does not charge.
	var stalk_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(raptor, Vector3.ZERO)
		pred.needs.hunger = 0.95
		pred.body.heading = 0.0
		var prey := Scenario.spawn(pachy, Vector3(0, 0, -45))
		prey.brain = NullBrain.new()
		prey.home = Vector3(0, 0, -45)
		Scenario.run(2.0)
		var b = pred.brain
		return b.action == "hunt" and b.stalking and pred.command.gait <= Command.Gait.WALK
	)
	t.check(stalk_passes >= 2, "a predator stalks at a crouch instead of charging (%d of 3 seeds)" % stalk_passes)

	# 2. A chase can fail: a healthy herbivore with a head start gets away.
	var escape_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(raptor, Vector3(0, 0, 40))
		pred.needs.hunger = 0.95
		pred.body.heading = 0.0
		var prey := Scenario.spawn(pachy, Vector3.ZERO)
		prey.needs.hunger = 0.2
		prey.needs.energy = 0.9
		Scenario.run(60.0)
		var got_away: bool = pred.body.pos.distance_to(prey.body.pos) > 20.0
		return prey.alive and prey.needs.health > 0.6 and (got_away or pred.brain.action != "hunt")
	)
	t.check(escape_passes >= 2, "a chase can fail when the prey has a head start (%d of 3 seeds)" % escape_passes)

	# 3. Scavenging: a hungry animal eats a carcass it can smell.
	var scavenge_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(raptor, Vector3.ZERO)
		pred.needs.hunger = 0.9
		var c := Carcass.new()
		c.uid = Sim.next_uid()
		c.setup("pachycephalosaurus", 30.0, Vector3(0, 0, -12))
		Sim.carcasses[c.uid] = c
		Scenario.run(6.0)
		var ate: bool = Sim.ai_stats.carcass_kg > 0.0 and c.meat_kg < 30.0
		c.free()
		return ate
	)
	t.check(scavenge_passes >= 2, "a hungry animal eats an existing carcass (%d of 3 seeds)" % scavenge_passes)

	# 4. Herd alarm: one animal's fright reaches the others.
	var alarm_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var prey: Array = []
		for p in [Vector3(0, 0, 0), Vector3(9, 0, 6), Vector3(-8, 0, 7)]:
			var a := Scenario.spawn(pachy, p)
			a.needs.hunger = 0.2
			a.needs.thirst = 0.2
			prey.append(a)
		var pred := Scenario.spawn(raptor, Vector3(0, 0, -10))
		pred.brain = NullBrain.new()
		pred.home = Vector3(0, 0, -10)
		Scenario.run(3.0)
		var fleeing := 0
		for a in prey:
			if a.alive and a.brain.action == "flee":
				fleeing += 1
		return fleeing >= 2
	)
	t.check(alarm_passes >= 2, "one animal's alarm spreads to the herd (%d of 3 seeds)" % alarm_passes)

	# 5. Herd cohesion: grazing animals stay near each other.
	var herd_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var herd: Array = []
		for i in 4:
			var a := Scenario.spawn(pachy, Vector3(i * 6.0, 0, 0))
			a.needs.hunger = 0.3
			herd.append(a)
		Scenario.run(30.0)
		var lead: Agent = herd[0]
		var worst := 0.0
		for a in herd:
			worst = maxf(worst, lead.body.pos.distance_to(a.body.pos))
		return worst < 45.0
	)
	t.check(herd_passes >= 2, "a herd stays loosely together (%d of 3 seeds)" % herd_passes)

	# 6. Shade: at midday an animal moves out of the open into cover.
	var shade_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var old_hour := Game.time_of_day
		Game.time_of_day = 13.0
		Sim.stop()
		var cover := CoverWorld.new()
		Sim.start(cover, seed)
		var a := Scenario.spawn(pachy, Vector3.ZERO)
		a.needs.hunger = 0.2
		a.needs.thirst = 0.2
		a.needs.energy = 0.9
		Scenario.run(30.0)
		var in_cover: bool = cover.cover_at(a.body.pos.x, a.body.pos.z) > 0.3
		Game.time_of_day = old_hour
		return in_cover
	)
	t.check(shade_passes >= 2, "an animal leaves the midday sun for cover (%d of 3 seeds)" % shade_passes)

	# 7. Fight expected value: a hurt predator does not start on a healthy Triceratops.
	var value_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var pred := Scenario.spawn(trex, Vector3.ZERO)
		pred.needs.hunger = 0.95
		pred.needs.health = 0.35
		pred.body.heading = 0.0
		var prey := Scenario.spawn(trike, Vector3(0, 0, -18))
		prey.brain = NullBrain.new()
		prey.home = Vector3(0, 0, -18)
		Scenario.run(3.0)
		return pred.brain.action != "hunt"
	)
	t.check(value_passes >= 2, "a hurt predator does not attack a healthy armoured herbivore (%d of 3 seeds)" % value_passes)

	# Probe used by the report; it also guards that a close hunt really lands a bite.
	Scenario.begin(1)
	var probe := Scenario.spawn(trex, Vector3.ZERO)
	probe.needs.hunger = 0.95
	probe.body.heading = 0.0
	var victim := Scenario.spawn(pachy, Vector3(0, 0, -6))
	victim.brain = NullBrain.new()
	victim.home = Vector3(0, 0, -6)
	Scenario.run(6.0)
	print("KILLPROBE hp=%.2f action=%s d=%.1f beliefs=%d target=%d" % [victim.needs.health, probe.brain.action, probe.body.pos.distance_to(victim.body.pos), probe.brain.beliefs.count(), probe.brain.target_uid])
	t.check(victim.needs.health < 0.99, "a close hunt lands a bite (hp %.2f)" % victim.needs.health)

	# 8. Tribe: they run from a predator, and gather at the fire at night.
	var tribe_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var home := Vector3(0, 0, 0)
		var woman := Scenario.spawn(human, home)
		woman.home = home
		var brain := AIBrain.new(5)
		brain.role = "tribe"
		woman.brain = brain
		woman.needs.hunger = 0.2
		woman.needs.thirst = 0.2
		var pred := Scenario.spawn(trex, Vector3(0, 0, -22))
		pred.brain = NullBrain.new()
		pred.home = Vector3(0, 0, -22)
		Scenario.run(2.0)
		var fled: bool = brain.action == "flee"
		return fled
	)
	t.check(tribe_passes >= 2, "a tribesman runs from a predator (%d of 3 seeds)" % tribe_passes)

	var gather_passes := Scenario.passes(func(seed: int) -> bool:
		Scenario.begin(seed)
		var old_hour := Game.time_of_day
		Game.time_of_day = 22.0
		var home := Vector3(0, 0, 0)
		var woman := Scenario.spawn(human, Vector3(25, 0, 12))
		woman.home = home
		var brain := AIBrain.new(5)
		brain.role = "tribe"
		woman.brain = brain
		woman.needs.energy = 0.9
		Scenario.run(6.0)
		var near: bool = woman.body.pos.distance_to(home) < 24.0
		Game.time_of_day = old_hour
		return near
	)
	t.check(gather_passes >= 2, "the tribe gathers at the fire at night (%d of 3 seeds)" % gather_passes)
