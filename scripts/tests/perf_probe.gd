extends Node
## Performance probe: loads a scene, runs it headless for N seconds and reports the
## CPU time per frame. GPU work is not measured headless (see 07_PHASES_AND_TESTS.md 4).
## Usage: godot --headless --path . res://scenes/tests/perf_probe.tscn -- --scene=res://scenes/main.tscn --seconds=20

var _scene_path := "res://scenes/main.tscn"
var _seconds := 20.0
var _main: Node


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.substr(8)
		elif arg.begins_with("--seconds="):
			_seconds = float(arg.substr(10))
	await get_tree().process_frame
	var scene: PackedScene = load(_scene_path)
	if scene == null:
		print("PERF FAIL: cannot load %s" % _scene_path)
		get_tree().quit(1)
		return
	var t0 := Time.get_ticks_msec()
	_main = scene.instantiate()
	get_tree().root.add_child(_main)
	var load_ms := Time.get_ticks_msec() - t0
	await get_tree().process_frame
	await get_tree().process_frame
	var frames := 0
	var process_ms: Array[float] = []
	var physics_ms: Array[float] = []
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(_seconds * 1000.0):
		await get_tree().process_frame
		frames += 1
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	var elapsed := maxf(float(Time.get_ticks_msec() - start) / 1000.0, 0.001)
	process_ms.sort()
	physics_ms.sort()
	var avg_p := _avg(process_ms)
	var avg_ph := _avg(physics_ms)
	var p95_p := _pct(process_ms, 0.95)
	var p95_ph := _pct(physics_ms, 0.95)
	var agents := 0
	if Sim != null and Sim.running:
		agents = Sim.agent_list.size()
	elif _main.get("creatures") != null:
		agents = (_main.get("creatures") as Array).size()
	elif Game.creatures != null:
		agents = Game.creatures.size()
	var summary := {
		"scene": _scene_path,
		"seconds": elapsed,
		"frames": frames,
		"fps_headless": frames / elapsed,
		"load_ms": load_ms,
		"process_avg_ms": avg_p,
		"process_p95_ms": p95_p,
		"physics_avg_ms": avg_ph,
		"physics_p95_ms": p95_ph,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"memory_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"agents": agents,
		"cpu": OS.get_processor_name(),
	}
	var name := _scene_path.get_file().get_basename()
	var f := FileAccess.open("user://perf_%s.json" % name, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(summary, "\t"))
	print("PERF %s: frames=%d fps=%.1f process_avg=%.2fms p95=%.2fms physics_avg=%.2fms nodes=%d mem=%.0fMB agents=%d cpu=%s" % [
		_scene_path, frames, summary.fps_headless, avg_p, p95_p, avg_ph,
		int(summary.nodes), summary.memory_mb, agents, summary.cpu])
	_main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)


func _avg(a: Array[float]) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()


func _pct(a: Array[float], p: float) -> float:
	if a.is_empty():
		return 0.0
	return a[clampi(int(a.size() * p), 0, a.size() - 1)]
