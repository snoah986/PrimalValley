extends RefCounted
## P5.3: the AI must hold its budget. 300 animals, one player, measure the time spent
## in brains over 300 ticks. Target: 2 ms average, CPU-normalised as the guide asks:
## a fixed arithmetic loop calibrates the machine, so a busy laptop does not fail the
## budget by itself, while a real AI regression still shows.

const CALIB_REF_MS := 7.5   ## calibration loop time on an idle run of this laptop


func _calibrate() -> float:
	var acc := 0.0
	var t0 := Time.get_ticks_usec()
	for i in 200000:
		acc += sqrt(float(i) + 1.0) * 0.5
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	if acc < 0.0:
		print("")
	return ms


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

	var calib := _calibrate()
	# Warm up so the sample measures steady state, not the first-ticks cache misses.
	for i in 60:
		Sim.tick()
	var total_usec := 0
	var ticks := 300
	var thinks := 0
	for i in ticks:
		Sim.tick()
		total_usec += Sim.ai.last_usec
		thinks += Sim.ai.last_thinks
	var avg_ms := float(total_usec) / float(ticks) / 1000.0
	var norm := avg_ms * (CALIB_REF_MS / maxf(calib, 0.001))
	print("AI_PERF 300 agents: %.3f ms avg per tick (normalised %.3f ms), %.1f thinks per tick, calibration %.1f ms (reference %.1f)" % [avg_ms, norm, float(thinks) / float(ticks), calib, CALIB_REF_MS])
	t.check(norm < 2.0, "300 agents keep AI under 2 ms per tick (normalised %.3f ms)" % norm)
	t.check(Sim.agent_list.size() == 301, "all 300 animals are in the simulation")
	t.check(Sim.ai.last_thinks > 0, "the scheduler thought for some animals this tick")
	t.check(Sim.ai.last_thinks < 300, "the scheduler skipped far animals this tick")
	Scenario.stop()
