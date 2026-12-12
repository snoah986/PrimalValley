extends RefCounted
## The Animal Life simulation reads the real valley through ValleyWorldAdapter.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var tree: SceneTree = Engine.get_main_loop()
	var terrain := ValleyTerrain.new()
	tree.root.add_child(terrain)
	await tree.process_frame
	await tree.process_frame
	var adapter := ValleyWorldAdapter.new(terrain)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var max_diff := 0.0
	for i in 100:
		var x := rng.randf_range(-150.0, 150.0)
		var z := rng.randf_range(-250.0, 250.0)
		max_diff = maxf(max_diff, absf(adapter.height_at(x, z) - terrain.get_height(x, z)))
	t.check(max_diff < 0.0001, "adapter height matches the terrain on 100 points (max diff %f)" % max_diff)
	t.check(adapter.in_bounds(0, 0), "the valley centre is in bounds")
	t.check(not adapter.in_bounds(2000, 2000), "far outside is out of bounds")
	t.check(adapter.cover_at(0, -200) >= 0.8, "forest gives cover")
	t.check(adapter.ground_type_at(0, 200) in ["grass", "dirt", "sand"], "plains report a ground type")
	t.check(adapter.water_depth_at(ValleyTerrain.river_x(0), 0) > 0.1, "the river has water depth")
	t.check(not adapter.is_water_at(ValleyTerrain.river_x(0) + 30.0, 0), "dry ground is not water")
	terrain.queue_free()
	await tree.process_frame
