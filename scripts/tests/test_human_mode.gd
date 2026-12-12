extends RefCounted
## Human Survival mode must still load and play. This runs at the end of every phase.
## It saves a copy of the real save file and puts it back afterwards.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	var save_path := "user://save.json"
	var had_save := FileAccess.file_exists(save_path)
	var backup := FileAccess.get_file_as_string(save_path) if had_save else ""

	Game.pending_load = null
	Game.reset()
	var scene: PackedScene = load("res://scenes/main.tscn")
	t.check(scene != null, "main.tscn loads")
	if scene == null:
		_restore(save_path, had_save, backup)
		return
	var main: Node = scene.instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame

	t.check(Game.player != null, "player exists")
	t.check(Game.terrain != null, "terrain exists")
	if Game.player != null:
		t.check(Game.player.alive, "player is alive")
	t.check(Game.creatures.size() > 10, "creatures are in the world (%d)" % Game.creatures.size())

	var states := {}
	for c in Game.creatures:
		states[c] = c.get("state")

	for i in 600:
		await tree.physics_frame
	t.check(Game.player != null and Game.player.alive, "player is alive after 10 s")
	var changed := false
	for c in Game.creatures:
		if states.has(c) and c.get("state") != states[c]:
			changed = true
			break
	t.check(changed, "at least one dinosaur changed state")

	Game.time_scale = 30.0
	for i in 1200:
		await tree.physics_frame
	t.check(Game.player != null and Game.player.alive, "player is alive after 30x time")
	t.check(Game.creatures.size() > 5, "world still has creatures after 30x time (%d)" % Game.creatures.size())

	# Save, read, save again: the two files must match.
	var first_ok: bool = SaveGame.save()
	t.check(first_ok, "human save works")
	var first := FileAccess.get_file_as_string(save_path)
	var data = SaveGame.read()
	t.check(typeof(data) == TYPE_DICTIONARY, "saved file reads back as a dictionary")
	t.check(SaveGame.save(), "second save works")
	var second := FileAccess.get_file_as_string(save_path)
	t.eq(second, first, "save, read, save gives the same file")

	main.queue_free()
	await tree.process_frame
	_restore(save_path, had_save, backup)
	Game.reset()
	Game.time_scale = 1.0


func _restore(path: String, had: bool, text: String) -> void:
	if had:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(text)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
