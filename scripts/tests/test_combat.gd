extends RefCounted
## Attacks pick a body zone, armour stops damage, knockback scales with mass, and a
## pin works on a light target but fails on a heavy one.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	Sim.start(FlatWorld.new(), 3)
	var attacker := Agent.new()
	attacker.setup(sp, Sim.world, 1.0)
	attacker.body.pos = Vector3.ZERO
	attacker.body.heading = 0.0

	var prey_sp: AnimalSpecies = sp.duplicate()
	prey_sp.id = "dummy"
	var zones: Array[Dictionary] = [
		{"name": "head", "armor": 0.0, "damage_mult": 1.5, "effect": "stun"},
		{"name": "torso", "armor": 0.2, "damage_mult": 1.0, "effect": "bleed"},
		{"name": "tail", "armor": 0.0, "damage_mult": 0.6, "effect": ""},
		{"name": "legs_back", "armor": 0.0, "damage_mult": 0.8, "effect": "limp"},
	]
	prey_sp.hit_zones = zones
	var prey := Agent.new()
	prey.setup(prey_sp, Sim.world, 1.0)
	prey.body.pos = Vector3(0, 0, -1.2)   # in front of the attacker
	prey.body.heading = PI                # the prey faces the attacker, so its head is forward
	var bite: Dictionary = (sp.attacks as Array)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var r := CombatSystem.resolve_attack(attacker, prey, bite, rng)
	t.check(bool(r.hit), "the bite reaches the target in front")
	t.eq(str(r.zone), "head", "an attack from the front hits the head")
	t.check(float(r.damage) > 0.0, "the hit does damage")
	t.check(prey.needs.health < 1.0, "the target loses health")

	# Armour: hit the body from the side, torso has 0.2 armour.
	prey.needs.health = 1.0
	prey.body.pos = Vector3(1.2, 0, 0)
	prey.body.heading = 0.0
	attacker.body.heading = -PI * 0.5   # face east, toward the target
	var r2 := CombatSystem.resolve_attack(attacker, prey, bite, rng)
	t.eq(str(r2.zone), "torso", "an attack from the side hits the body")
	var plain := prey_sp.duplicate()
	var plain_zone: Array[Dictionary] = [{"name": "torso", "armor": 0.0, "damage_mult": 1.0, "effect": ""}]
	plain.hit_zones = plain_zone
	var armored := prey_sp.duplicate()
	var armored_zone: Array[Dictionary] = [{"name": "torso", "armor": 0.5, "damage_mult": 1.0, "effect": ""}]
	armored.hit_zones = armored_zone
	var d_plain := CombatSystem.resolve_attack(attacker, _dummy(plain), bite, rng)
	var d_armor := CombatSystem.resolve_attack(attacker, _dummy(armored), bite, rng)
	t.check(float(d_armor.damage) < float(d_plain.damage), "armour reduces damage")

	# Behind the target: tail hit and no arc problem.
	attacker.body.heading = 0.0
	attacker.body.pos = Vector3(0, 0, 2.0)
	var behind := _dummy(prey_sp)
	behind.body.pos = Vector3(0, 0, 0.8)
	var r3 := CombatSystem.resolve_attack(attacker, behind, bite, rng)
	t.check(str(r3.zone) in ["tail", "legs_back"], "an attack from behind hits the rear (got %s)" % str(r3.zone))

	# Out of reach: no hit.
	var far := _dummy(prey_sp)
	far.body.pos = Vector3(0, 0, -30.0)
	var r4 := CombatSystem.resolve_attack(attacker, far, bite, rng)
	t.check(not bool(r4.hit), "an attack out of reach misses")

	# Knockback scales with the target's mass.
	var heavy_sp := prey_sp.duplicate()
	heavy_sp.adult_mass_kg = 4000.0
	heavy_sp.adult_length = 9.0
	var light_target := _dummy(prey_sp)
	light_target.body.pos = Vector3(0, 0, -1.0)
	var heavy_target := _dummy(heavy_sp)
	heavy_target.body.pos = Vector3(0, 0, -1.0)
	attacker.body.pos = Vector3.ZERO
	var rl := CombatSystem.resolve_attack(attacker, light_target, bite, rng)
	var rh := CombatSystem.resolve_attack(attacker, heavy_target, bite, rng)
	t.check(light_target.body.velocity.length() > heavy_target.body.velocity.length(),
		"a light target is pushed further than a heavy one")

	# Pin: a 400 kg animal can be pinned, a 2000 kg animal throws the rider.
	var pin_holder := _dummy(sp)
	pin_holder.body.pos = Vector3.ZERO
	var pin_light := _dummy(prey_sp)
	pin_light.body.pos = Vector3(0, 0, -1.0)
	var link := CombatSystem.start_grab(pin_holder, pin_light, "pin")
	t.check(link != null, "a 75 kg raptor can grab a 75 kg animal")
	if link != null:
		for i in 10:
			link.update(0.05)
		t.check(link.active, "a light target is still pinned after half a second")

	var big_sp := prey_sp.duplicate()
	big_sp.adult_mass_kg = 2000.0
	var pin_big := _dummy(big_sp)
	pin_big.body.pos = Vector3(0, 0, -1.0)
	var holder2 := _dummy(sp)
	var link2 := CombatSystem.start_grab(holder2, pin_big, "pin")
	t.check(link2 != null, "the grab starts on a heavy target too")
	var threw := false
	if link2 != null:
		for i in 80:
			if link2.update(0.05):
				threw = true
				break
	t.check(threw, "a 2000 kg target throws the rider off within 4 s")

	# Soft lock-on: nearest animal inside the cone, not one behind you.
	var near := _dummy(prey_sp)
	near.body.pos = Vector3(0, 0, -8.0)
	var behind_me := _dummy(prey_sp)
	behind_me.body.pos = Vector3(0, 0, 6.0)
	var locked := CombatSystem.nearest_in_cone(Vector3.ZERO, Vector3(0, 0, -1), [behind_me, near], 40.0, 40.0)
	t.check(locked == near, "lock-on picks the animal in front, not the one behind")
	var none := CombatSystem.nearest_in_cone(Vector3.ZERO, Vector3(0, 0, 1), [near], 40.0, 20.0)
	t.check(none == null, "lock-on ignores animals outside the cone")

	# Difficulty presets scale damage taken, not the world.
	AnimalDifficulty.set_level(AnimalDifficulty.Level.EASY)
	var easy := AnimalDifficulty.damage_taken()
	AnimalDifficulty.set_level(AnimalDifficulty.Level.HARD)
	t.check(AnimalDifficulty.damage_taken() > easy, "hard mode does more damage than easy mode")
	AnimalDifficulty.set_level(AnimalDifficulty.Level.NORMAL)

	# A death emits a Died event and stops the agent.
	var events: Array = []
	var cb := func(e: Dictionary) -> void: events.append(e)
	Sim.events.listen(cb)
	var doome := _dummy(prey_sp)
	doome.needs.health = 0.01
	doome.body.pos = Vector3(0, 0, -1.0)
	attacker.body.pos = Vector3.ZERO
	CombatSystem.resolve_attack(attacker, doome, bite, rng)
	Sim.events.flush()
	t.check(not doome.alive, "a deadly hit kills the target")
	var died := false
	for e in events:
		if str(e.type) == "Died":
			died = true
	t.check(died, "a death posts an event for the presentation")
	Sim.events.unlisten(cb)
	Sim.stop()
	Sim.agents.clear()


func _dummy(sp: AnimalSpecies) -> Agent:
	var a := Agent.new()
	a.setup(sp, Sim.world, 1.0)
	a.needs.health = 1.0
	return a
