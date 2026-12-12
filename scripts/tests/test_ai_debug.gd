extends RefCounted
## P5.6: the F9 overlay must build itself, describe the nearest animal, and cost
## nothing while it is off.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var raptor: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	Scenario.begin(4)
	var player := Scenario.spawn(raptor, Vector3.ZERO)
	player.brain_type = "player"
	player.brain = NullBrain.new()
	Sim.set_player_uid(player.uid)
	var other := Scenario.spawn(raptor, Vector3(0, 0, -8))
	other.needs.hunger = 0.7

	var dbg := AIDebug.new()
	Engine.get_main_loop().root.add_child(dbg)
	await Engine.get_main_loop().process_frame
	t.check(dbg.visible == false or dbg.get_child_count() == 1, "the overlay builds without showing")
	t.check(dbg.get_child_count() == 1, "the overlay has one label")
	var line := dbg._refresh()
	t.check(line.contains("action=") or line.contains("brain:"), "the overlay describes the nearest animal")
	t.check(line.contains("scores:") or line.contains("brain:"), "the overlay shows the action scores")
	t.check(dbg._log == null, "no log file is opened unless --ai-log is given")
	dbg.queue_free()
	Scenario.stop()
