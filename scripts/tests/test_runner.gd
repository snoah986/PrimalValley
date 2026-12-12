extends Node
## Headless test runner. Finds every scripts/tests/test_*.gd, runs it and reports
## PASS/FAIL. Exit code 0 when every test passes. Use -- --only=<name> to run one.

const DIR := "res://scripts/tests/"
const RESULTS := "user://test_results.json"

var _results: Array = []


func _ready() -> void:
	await get_tree().process_frame
	var only := "all"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
	var names := _discover()
	var failed := 0
	for name in names:
		if only != "all" and only != name:
			continue
		var ok := await _run_one(name)
		if not ok:
			failed += 1
	if only != "all" and _results.is_empty():
		print("FAIL runner: no test named %s" % only)
		failed += 1
	_write_results()
	print("RESULTS: %d tests, %d failed" % [_results.size(), failed])
	get_tree().quit(0 if failed == 0 else 1)


func _discover() -> Array[String]:
	var names: Array[String] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		print("FAIL runner: cannot open %s" % DIR)
		return names
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			var test_name := file.get_basename().substr(5)
			if test_name in ["ctx", "runner"]:
				continue   # helpers, not tests
			names.append(test_name)
	names.sort()
	return names


func _run_one(name: String) -> bool:
	var path := DIR + "test_" + name + ".gd"
	if not ResourceLoader.exists(path):
		print("FAIL %s: no script at %s" % [name, path])
		_results.append({"name": name, "ok": false, "failures": ["missing script"]})
		return false
	var script: Script = load(path)
	if script == null:
		print("FAIL %s: script did not load (parse error?)" % name)
		_results.append({"name": name, "ok": false, "failures": ["parse error"]})
		return false
	var inst: Object = script.new()
	if inst == null or not inst.has_method("run"):
		print("FAIL %s: test has no run(t) method" % name)
		_results.append({"name": name, "ok": false, "failures": ["no run()"]})
		return false
	var ctx := TestCtx.new()
	ctx.test_name = name
	await inst.run(ctx)
	var ok := ctx.failures.is_empty()
	if ok:
		print("PASS %s (%d checks)" % [name, ctx.checks])
	else:
		print("FAIL %s:" % name)
		for f in ctx.failures:
			print("    - %s" % f)
	_results.append({"name": name, "ok": ok, "checks": ctx.checks, "failures": ctx.failures})
	return ok


func _write_results() -> void:
	var f := FileAccess.open(RESULTS, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"results": _results}, "\t"))
