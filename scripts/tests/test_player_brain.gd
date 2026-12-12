extends RefCounted
## Pressing movement keys must produce the right Command for the body.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	AnimalInput.setup()
	t.check(InputMap.has_action("al_forward"), "the al_ actions exist after setup")
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	Sim.start(FlatWorld.new(), 5)
	var agent := Agent.new()
	agent.setup(sp, Sim.world, 0.75)
	var brain := PlayerBrain.new()
	brain.camera_relative = false
	agent.brain = brain

	_press(KEY_W, true)
	await tree.process_frame
	var c := brain.think(agent, 0.05)
	t.check(c.move.y < -0.5, "W moves forward (-Z), got %s" % str(c.move))
	t.eq(c.gait, Command.Gait.RUN, "full stick/keys means running")
	_press(KEY_W, false)
	await tree.process_frame
	c = brain.think(agent, 0.05)
	t.eq(c.gait, Command.Gait.STILL, "no keys means standing still")
	t.eq(c.move.length(), 0.0, "no keys means no movement")

	_press(KEY_SHIFT, true)
	_press(KEY_A, true)
	await tree.process_frame
	c = brain.think(agent, 0.05)
	t.check(c.move.x < -0.5, "A moves left, got %s" % str(c.move))
	t.eq(c.gait, Command.Gait.SPRINT, "shift makes it sprint")
	_press(KEY_A, false)
	_press(KEY_SHIFT, false)

	_press(KEY_SPACE, true)
	await tree.process_frame
	c = brain.think(agent, 0.05)
	t.check(c.jump, "space jumps")
	_press(KEY_SPACE, false)

	agent.needs.stamina = 0.02
	_press(KEY_W, true)
	_press(KEY_SHIFT, true)
	await tree.process_frame
	c = brain.think(agent, 0.05)
	t.check(c.gait != Command.Gait.SPRINT, "a tired animal cannot sprint")
	_press(KEY_W, false)
	_press(KEY_SHIFT, false)

	# Camera-relative directions: with the camera turned 90 degrees, "forward" is east.
	var rig := AnimalCameraRig.new()
	tree.root.add_child(rig)
	await tree.process_frame
	rig.yaw = PI * 0.5
	var fwd := rig.relative_dir(Vector2(0, -1))
	t.near(fwd.x, -1.0, 0.01, "camera-relative forward points east when yaw is 90 degrees")
	t.near(fwd.y, 0.0, 0.01, "camera-relative forward has no other component")
	var right := rig.relative_dir(Vector2(1, 0))
	t.near(right.y, -1.0, 0.01, "camera-relative right is north when facing east")
	rig.queue_free()
	await tree.process_frame
	Sim.stop()
	Sim.agents.clear()


func _press(key: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)
