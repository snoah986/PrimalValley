extends RefCounted
## Senses must obey the rules: a hill blocks sight, rain shortens hearing, and
## smell only travels downwind.


class RidgeWorld extends WorldState:
	var ridge_height := 12.0

	func height_at(x: float, z: float) -> float:
		if absf(x) < 3.0:
			return ridge_height
		return 0.0


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	Sim.start(FlatWorld.new(), 8)
	var observer := Agent.new()
	observer.setup(sp, Sim.world, 1.0)
	observer.body.pos = Vector3.ZERO
	observer.body.heading = -PI * 0.5   # faces +X

	var target := Agent.new()
	target.setup(sp, Sim.world, 1.0)
	target.body.pos = Vector3(20, 0, 0)

	t.check(Perception.can_see(observer, target, Sim.world), "a target in front is seen")
	target.body.pos = Vector3(-20, 0, 0)
	t.check(not Perception.can_see(observer, target, Sim.world), "a target behind is not seen")

	target.body.pos = Vector3(30, 0, 0)
	t.check(Perception.can_see(observer, target, Sim.world), "30 m is inside sight range")
	target.body.pos = Vector3(120, 0, 0)
	t.check(not Perception.can_see(observer, target, Sim.world), "120 m is outside sight range")

	# A ridge between them blocks the line of sight.
	var ridge := RidgeWorld.new()
	target.body.pos = Vector3(20, 0, 0)
	t.check(not Perception.can_see(observer, target, ridge), "a hill blocks sight")
	ridge.ridge_height = 0.0
	t.check(Perception.can_see(observer, target, ridge), "with the hill gone the target is seen again")

	# Line of sight itself.
	ridge.ridge_height = 12.0
	t.check(Perception.line_of_sight(Sim.world, Vector3(0, 1, 0), Vector3(50, 1, 0)), "flat ground has clear line of sight")
	t.check(not Perception.line_of_sight(ridge, Vector3(0, 1, 0), Vector3(50, 1, 0)), "the ridge blocks the line of sight helper")

	# Hearing: loud sounds travel further, rain shortens the range.
	var noise_at := Vector3(50, 0, 0)
	t.check(Perception.hears(observer, noise_at, 1.0, 0.0), "a loud call at 50 m is heard")
	t.check(not Perception.hears(observer, noise_at, 0.2, 0.0), "a quiet step at 50 m is not heard")
	t.check(not Perception.hears(observer, noise_at, 1.0, 1.0), "heavy rain shortens hearing")

	# Smell: only downwind of the target.
	var target_pos := Vector3(40, 0, 0)
	# Wind blows toward -X, so scent from the target at +X reaches the observer.
	t.check(Perception.smells(observer, target_pos, Vector3(-1, 0, 0), 0.0, false), "a target downwind is smelt")
	t.check(not Perception.smells(observer, target_pos, Vector3(1, 0, 0), 0.0, false), "a target upwind is not smelt")
	t.check(not Perception.smells(observer, target_pos, Vector3(-1, 0, 0), 1.0, false), "rain washes the smell away")
	t.check(not Perception.smells(observer, Vector3(120, 0, 0), Vector3(-1, 0, 0), 0.0, false), "smell has a range")

	# Scan returns beliefs only for sensed animals, with certainty.
	target.body.pos = Vector3(20, 0, 0)
	var beliefs := Perception.scan(observer, [observer, target], Sim.world, 0.0, Vector3(1, 0, 0))
	t.eq(beliefs.size(), 1, "scan skips itself and reports one sensed animal")
	if not beliefs.is_empty():
		t.eq(int(beliefs[0].uid), target.uid, "the belief names the right animal")
		t.near(float(beliefs[0].certainty), 1.0, 0.001, "a seen animal has full certainty")
		t.check(bool(beliefs[0].seen), "the belief says it was seen")
	Sim.stop()
	Sim.agents.clear()
