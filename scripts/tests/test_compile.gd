extends RefCounted
## Loads every script and scene in the project. A parse error makes load() return null.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var scripts: Array[String] = []
	var scenes: Array[String] = []
	_collect("res://scripts", ".gd", scripts)
	_collect("res://scenes", ".tscn", scenes)
	t.check(scripts.size() > 20, "found the project scripts (%d)" % scripts.size())
	for path in scripts:
		if path.begins_with("res://scripts/tests/"):
			continue
		var s: Resource = load(path)
		t.check(s != null, "script loads: %s" % path)
	for path in scenes:
		var p: Resource = load(path)
		t.check(p != null, "scene loads: %s" % path)


func _collect(dir_path: String, ext: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path + "/" + name
		if dir.current_is_dir():
			_collect(full, ext, out)
		elif name.ends_with(ext):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
