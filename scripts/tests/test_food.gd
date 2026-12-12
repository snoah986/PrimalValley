extends RefCounted
## Eating from a carcass, drinking from the river, and saving and loading the
## running Animal Life world.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	var scene: PackedScene = load("res://scenes/animal/animal_life.tscn")
	var main: Node = scene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame
	var player: Agent = main.get("player_agent")
	t.check(player != null, "player exists")
	if player == null:
		main.queue_free()
		return

	# A carcass next to the player: E fills the stomach.
	var c: Carcass = main.call("_spawn_carcass", player.body.pos, 10.0)
	t.check(c != null, "a carcass is created")
	player.needs.hunger = 0.8
	var before := player.needs.hunger
	var result = main.player_interact()
	t.check(result == "eat", "interact eats from the carcass (got %s)" % str(result))
	t.check(player.needs.hunger < before, "hunger drops after eating")
	t.check(c.meat_kg < 10.0, "the carcass loses meat")
	t.check(not FileAccess.file_exists("res://carcass_should_not_exist.txt"), "no stray files are written")

	# Water: stand in the river and drink.
	player.body.pos = Vector3(ValleyTerrain.river_x(150.0), 0.0, 150.0)
	player.needs.thirst = 0.9
	result = main.player_interact()
	t.check(result == "drink", "interact drinks at the river (got %s)" % str(result))
	t.check(player.needs.thirst < 0.9, "thirst drops after drinking")

	# Save and load the running world.
	player.body.pos = Vector3(ValleyTerrain.river_x(120.0) + 30.0, 0.0, 120.0)
	var count := Sim.agents.size()
	var where := player.body.pos
	t.check(main.call("save_now"), "the world saves")
	var data := AnimalSave.load_data(0)
	t.check(not data.is_empty(), "the save file reads back")
	main.queue_free()
	await tree.process_frame
	Sim.stop()
	Sim.agents.clear()
	Sim.grid.clear()

	AnimalSave.pending_load = data
	var main2: Node = scene.instantiate()
	tree.root.add_child(main2)
	await tree.process_frame
	await tree.process_frame
	var p2: Agent = main2.get("player_agent")
	t.check(p2 != null, "loading the save gives a player again")
	t.eq(Sim.agents.size(), count, "the same number of animals is restored")
	if p2 != null:
		var flat := Vector2(p2.body.pos.x - where.x, p2.body.pos.z - where.z).length()
		t.near(flat, 0.0, 1.0, "the player is where the save left it")
		t.check(p2.brain is PlayerBrain, "the loaded player is still player-controlled")
	main2.queue_free()
	await tree.process_frame
	if FileAccess.file_exists(AnimalSave.path_for(0)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AnimalSave.path_for(0)))
	Sim.stop()
	Sim.agents.clear()
	Sim.grid.clear()
