extends RefCounted
## The human tribe and the animals live in one world. The tribe roster comes from
## the human save without changing its format.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	t.eq(SharedWorld.tribe_size({}), SharedWorld.DEFAULT_TRIBE, "no save means the default tribe size")
	var fake := {
		"version": 1,
		"player": {"name": "You"},
		"humans": [{"tribe": true}, {"tribe": true}, {"tribe": false}],
		"game": {"has_camp": true, "camp_pos": [1.0, 2.0, 3.0], "day": 4},
	}
	t.eq(SharedWorld.tribe_size(fake), 3, "the tribe counts the player and tribe members, not strangers")
	t.eq(SharedWorld.camp_position(fake), Vector3(1.0, 2.0, 3.0), "the camp position comes from the save")
	t.eq(SharedWorld.saved_day(fake), 4, "the day comes from the save")
	var scene: PackedScene = load("res://scenes/animal/animal_life.tscn")
	var main: Node = scene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame
	var humans := 0
	for uid in Sim.agents:
		var a: Agent = Sim.agents[uid]
		if a.species != null and a.species.id == "human":
			humans += 1
	t.check(humans >= 1, "the tribe lives in the Animal Life world (%d people)" % humans)
	t.check(main.get("camp") != Vector3.ZERO, "a camp position is set")
	var fire := false
	for c in main.get_children():
		if c is Campfire:
			fire = true
	t.check(fire, "the campfire stands at the camp")
	main.queue_free()
	await tree.process_frame
	Sim.stop()
	Sim.agents.clear()
	Sim.grid.clear()
