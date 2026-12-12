extends RefCounted
## The fixed 20 Hz clock and the spatial grid.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	Sim.start(FlatWorld.new(), 99)
	Sim.tick_count = 0
	for i in 300:
		await tree.physics_frame
	t.check(Sim.tick_count >= 95, "about 100 ticks happen in 5 s (%d)" % Sim.tick_count)
	t.check(Sim.tick_count <= 105, "not too many ticks in 5 s (%d)" % Sim.tick_count)
	t.near(Sim.sim_time, Sim.tick_count * SimWorld.SIM_DT, 0.001, "sim time matches the tick count")
	Sim.stop()
	Sim.running = false

	# The grid must return exactly the same uids as a brute force loop.
	var grid := SpatialGrid.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var positions := {}
	for i in 600:
		var p := Vector3(rng.randf_range(-500, 500), 0, rng.randf_range(-500, 500))
		positions[i + 1] = p
		grid.insert(i + 1, p)
	var out: Array = []
	var mismatches := 0
	for q in 500:
		var c := Vector3(rng.randf_range(-500, 500), 0, rng.randf_range(-500, 500))
		var r := rng.randf_range(5.0, 120.0)
		grid.query_radius(c, r, out)
		var brute := {}
		for uid in positions:
			var p: Vector3 = positions[uid]
			if Vector2(p.x - c.x, p.z - c.z).length() <= r:
				brute[uid] = true
		if out.size() != brute.size():
			mismatches += 1
			continue
		for uid in out:
			if not brute.has(uid):
				mismatches += 1
				break
	t.eq(mismatches, 0, "grid query matches brute force on 500 random points")

	# Moving an agent between cells must keep the grid correct.
	grid.move(1, Vector3(900, 0, -900))
	grid.query_radius(Vector3(900, 0, -900), 2.0, out)
	t.check(out.has(1), "a moved uid is found at its new place")
	grid.query_radius(Vector3(0, 0, 0), 2.0, out)
	t.check(not out.has(1) or positions[1].distance_to(Vector3(0, 0, 0)) < 2.0, "the old cell no longer lists it")
