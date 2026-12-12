extends RefCounted
## Animal Life saves: agents survive a dictionary round trip and a save/load cycle.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var world := FlatWorld.new()
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	Sim.start(world, 7)
	Sim.tick_count = 0

	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var agents: Array[Agent] = []
	for i in 20:
		var a := Agent.new()
		a.setup(sp, world, rng.randf_range(0.05, 1.0))
		a.body.pos = Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100))
		a.body.heading = rng.randf_range(-PI, PI)
		a.body.velocity = Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
		a.needs.hunger = rng.randf()
		a.needs.health = rng.randf_range(0.4, 1.0)
		a.home = Vector3(10, 0, -5)
		a.global_position = a.body.pos
		agents.append(a)
		Sim.add_agent(a)

	var dicts: Array = []
	for a in agents:
		var d := a.to_dict()
		var back := Agent.from_dict(sp, world, d)
		var again := back.to_dict()
		t.eq(again["uid"], d["uid"], "agent uid survives a round trip")
		t.near(float(again["growth"]), float(d["growth"]), 0.0001, "growth survives")
		t.near(back.body.pos.x, a.body.pos.x, 0.001, "position x survives")
		t.near(back.body.pos.z, a.body.pos.z, 0.001, "position z survives")
		t.near(back.needs.hunger, a.needs.hunger, 0.0001, "hunger survives")
		t.near(back.body.mass_kg, a.body.mass_kg, 0.01, "mass is rebuilt from growth")
		dicts.append(d)

	var data := {"seed": 7, "player_uid": agents[0].uid, "agents": dicts}
	t.check(AnimalSave.save(3, data), "save writes a file")
	var loaded := AnimalSave.load_data(3)
	t.eq(int(loaded.get("version", 0)), 1, "save file has the current version")
	t.eq((loaded.get("agents", []) as Array).size(), 20, "all 20 agents are in the file")
	t.eq(int(loaded.get("player_uid", 0)), agents[0].uid, "player uid is saved")
	t.check(AnimalSave.has_slot(3), "slot 3 now exists")
	var rebuilt := Agent.from_dict(sp, world, (loaded["agents"] as Array)[5])
	t.near(rebuilt.body.pos.x, agents[5].body.pos.x, 0.01, "a loaded agent has the right position")

	AnimalSave.save(3, loaded)
	var second := AnimalSave.load_data(3)
	t.eq(JSON.stringify(second), JSON.stringify(loaded), "save, load, save gives the same data")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AnimalSave.path_for(3)))
	Sim.stop()
	Sim.agents.clear()
	Sim.grid.clear()
