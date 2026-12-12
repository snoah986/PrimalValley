extends RefCounted
## The owner's reason for one world: a tribesman an animal kills must be gone when the
## human side loads. This test writes a small version-1 human save, removes a person
## through SharedWorld, and checks the file and every other key.

const PATH := "user://save.json"


func _write(data: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var backup := ""
	var had := FileAccess.file_exists(PATH)
	if had:
		backup = FileAccess.get_file_as_string(PATH)

	var save := {
		"version": 1,
		"game": {"day": 7, "has_camp": true, "camp_pos": [12.0, 3.0, 180.0], "player_name": "Kara"},
		"humans": [
			{"name": "Kara", "pos": [0, 0, 0], "spot": [0, 0, 0], "tribe": true, "job": "gatherer", "health": 90.0},
			{"name": "Nala", "pos": [1, 0, 0], "spot": [1, 0, 0], "tribe": true, "job": "hunter", "health": 80.0},
			{"name": "Stranger", "pos": [9, 0, 9], "spot": [9, 0, 9], "tribe": false, "job": "idle", "health": 70.0},
		],
		"structures": [{"kind": "campfire", "pos": [12, 3, 180], "yaw": 0.0, "fuel": 200.0}],
	}
	_write(save)

	var data := SharedWorld.human_save()
	t.check(not data.is_empty(), "the human save is read")
	t.check(SharedWorld.tribe_people(data) == ["Kara", "Nala"], "the tribe roster lists both tribespeople")

	var removed := SharedWorld.human_died("Nala")
	var after := SharedWorld.human_save()
	var names := SharedWorld.tribe_people(after)
	t.check(removed, "a tribesman killed by an animal is removed from the save")
	t.check(not names.has("Nala"), "the dead tribesman is not in the tribe any more")
	t.check(names.has("Kara"), "the rest of the tribe is untouched")
	t.check(int((after.get("game", {}) as Dictionary).get("day", 0)) == 7, "the day is kept")
	t.check((after.get("structures", []) as Array).size() == 1, "the camp is kept")
	var stranger := false
	for h in after.get("humans", []):
		if str(h.get("name", "")) == "Stranger":
			stranger = true
	t.check(stranger, "a tribesman outside the tribe is not touched")
	t.check(not SharedWorld.human_died("Nala"), "removing the same person twice reports nothing to do")
	t.check(not SharedWorld.human_died(""), "an animal with no saved name changes no save")

	if had:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(backup)
	else:
		DirAccess.remove_absolute(PATH)
