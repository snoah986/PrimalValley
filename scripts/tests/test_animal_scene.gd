extends RefCounted
## The Animal Life scene loads, the player dinosaur exists, it moves, and the camera
## stays above the ground while walking.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	var scene: PackedScene = load("res://scenes/animal/animal_life.tscn")
	t.check(scene != null, "animal_life.tscn loads")
	if scene == null:
		return
	var main: Node = scene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame
	var player: Agent = main.get("player_agent")
	t.check(player != null, "the player agent exists")
	t.check(Sim.running, "the simulation is running")
	t.check(Sim.agents.size() >= 5, "pack mates are spawned (%d agents)" % Sim.agents.size())
	if player == null:
		main.queue_free()
		return
	t.check(player.brain is PlayerBrain, "the player uses the player brain")
	t.check(player.view != null, "the player has a visible body")
	var cam: Camera3D = main.rig.cam
	t.check(cam != null and cam.current, "the camera is active")
	t.check(player.body.pos.distance_to(Vector3.ZERO) > 10.0, "the player starts inside the valley")

	# Walk forward for 5 real seconds and check the camera never enters the ground.
	_press(KEY_W, true)
	await tree.process_frame
	var min_clearance := 999.0
	var start := player.body.pos
	for i in 300:
		await tree.physics_frame
		if i % 10 == 0:
			var ground: float = Game.terrain.get_height(cam.global_position.x, cam.global_position.z)
			min_clearance = minf(min_clearance, cam.global_position.y - ground)
	_press(KEY_W, false)
	await tree.process_frame
	t.check(min_clearance > -0.05, "the camera stays above the ground (lowest %.2f m)" % min_clearance)
	t.check(player.body.pos.distance_to(start) > 2.0, "the raptor walked")

	# Speed up time: 60 s of simulation in 2 s of frames.
	Game.time_scale = 30.0
	for i in 120:
		await tree.physics_frame
	t.check(Sim.sim_time > 45.0, "about a minute of simulation ran (%.1f s)" % Sim.sim_time)
	var bad := 0
	for uid in Sim.agents:
		var a: Agent = Sim.agents[uid]
		if not a.body.pos.is_finite():
			bad += 1
	t.eq(bad, 0, "no animal has a broken position")
	t.check(player.needs.hunger >= 0.0 and player.needs.hunger <= 1.0, "needs stay in range")

	Game.time_scale = 1.0
	Sim.stop()
	main.queue_free()
	await tree.process_frame
	Sim.agents.clear()
	Sim.grid.clear()


func _press(key: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)
