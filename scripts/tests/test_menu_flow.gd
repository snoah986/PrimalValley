extends RefCounted
## Main menu -> Animal Life -> species select -> start the game.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	var runner: Node = tree.current_scene
	var dummy := Node.new()
	dummy.name = "DummyScene"
	tree.root.add_child(dummy)
	tree.current_scene = dummy

	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn")
	t.check(menu_scene != null, "main menu loads")
	if menu_scene == null:
		return
	var menu: Node = menu_scene.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	await tree.process_frame
	var button := _find_button(menu, "Animal Life")
	t.check(button != null, "the main menu has an Animal Life button")
	if button == null:
		menu.queue_free()
		return
	button.pressed.emit()
	for i in 6:
		await tree.process_frame
	t.check(tree.current_scene != null and tree.current_scene.name == "SpeciesSelect",
		"the button opens species select (got %s)" % (tree.current_scene.name if tree.current_scene != null else "null"))
	if tree.current_scene != null and tree.current_scene.name == "SpeciesSelect":
		var start := tree.current_scene.find_child("StartButton", true, false)
		t.check(start != null, "species select has a start button")
		var human := tree.current_scene.find_child("HumanStartButton", true, false)
		t.check(human != null, "species select offers the human survivor")
		t.check(tree.current_scene.has_method("human_scene"), "species select knows the human scene")
		if tree.current_scene.has_method("human_scene"):
			t.check(ResourceLoader.exists(str(tree.current_scene.human_scene())), "the human scene exists")
		if start != null:
			(start as Button).pressed.emit()
			for i in 8:
				await tree.process_frame
			t.check(tree.current_scene != null and tree.current_scene.name == "AnimalLife",
				"start loads the Animal Life scene (got %s)" % (tree.current_scene.name if tree.current_scene != null else "null"))
	if tree.current_scene != null and tree.current_scene != runner:
		Sim.stop()
		Sim.agents.clear()
		tree.current_scene.queue_free()
		tree.current_scene = runner
	menu.queue_free()
	await tree.process_frame


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text.begins_with(text):
		return node as Button
	for c in node.get_children():
		var found := _find_button(c, text)
		if found != null:
			return found
	return null
