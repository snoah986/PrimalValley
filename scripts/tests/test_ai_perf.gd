extends RefCounted
## P5.3: the AI must hold its budget. 300 animals, one player, measure the time spent
## in brains over 120 ticks. Target: 2 ms average on the machine named in PROGRESS.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var raptor: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	var pachy: AnimalSpecies = load("res://data/animals/pachycephalosaurus.tres")
	Scenario.begin(7)

	var player := Scenario.spawn(pachy, Vector3.ZERO)
	player.brain_type = "player"
	player.brain = NullBrain.new()
	Sim.set_player_uid(player.uid)

	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 300:
		var sp: AnimalSpecies = raptor if i % 3 == 0 else pachy
		var pos := Vector3(rng.randf_range(-700.0, 700.0), 0.0, rng.randf_range(-700.0, 700.0))
		Scenario.spawn(sp, pos)

	var total_usec := 0
	var ticks := 300
	var thinks := 0
	for i in ticks:
		Sim.tick()
		total_usec += Sim.ai.last_usec
		thinks += Sim.ai.last_thinks
	var avg_ms := float(total_usec) / float(ticks) / 1000.0
	print("AI_PERF 300 agents: %.3f ms average per tick over %d ticks, %.1f thinks per tick" % [avg_ms, ticks, float(thinks) / float(ticks)])
	t.check(avg_ms < 2.0, "300 agents keep AI under 2 ms per tick (avg %.3f ms)" % avg_ms)
	t.check(Sim.agent_list.size() == 301, "all 300 animals are in the simulation")
	t.check(Sim.ai.last_thinks > 0, "the scheduler thought for some animals this tick")
	t.check(Sim.ai.last_thinks < 300, "the scheduler skipped far animals this tick")
	Scenario.stop()
