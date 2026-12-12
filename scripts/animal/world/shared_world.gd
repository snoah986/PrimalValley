class_name SharedWorld
extends RefCounted
## ONE prehistoric world, used by both ways to play.
## The human survivor and the animals share the map, the camp and the tribe.
## The tribe roster is read from the human save file (user://save.json, version 1)
## without changing its format. A tribesman killed by an animal is removed from that
## save, so the human side finds one fewer person next time. Only the "humans" list
## changes; every other key is written back as it was.

const HUMAN_SAVE := "user://save.json"
const DEFAULT_TRIBE := 4


## The human save as a dictionary, or {} when there is none.
static func human_save() -> Dictionary:
	if not FileAccess.file_exists(HUMAN_SAVE):
		return {}
	var text := FileAccess.get_file_as_string(HUMAN_SAVE)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or int((data as Dictionary).get("version", 0)) != 1:
		return {}
	return data


## How many people the tribe has, including the human player when a save exists.
static func tribe_size(data: Dictionary) -> int:
	if data.is_empty():
		return DEFAULT_TRIBE
	var n := 1 if data.has("player") else 0
	for h in data.get("humans", []):
		if bool((h as Dictionary).get("tribe", false)):
			n += 1
	return maxi(n, 1)


## Names of the tribespeople, in save order.
static func tribe_people(data: Dictionary) -> Array:
	var out: Array = []
	for h in data.get("humans", []):
		if bool((h as Dictionary).get("tribe", false)):
			out.append(str((h as Dictionary).get("name", "")))
	return out


## Removes one dead tribesman from the human save. True when a person was removed.
static func human_died(display_name: String) -> bool:
	if display_name == "":
		return false
	var data := human_save()
	if data.is_empty():
		return false
	var humans: Array = data.get("humans", [])
	var kept: Array = []
	for h in humans:
		if str((h as Dictionary).get("name", "")) != display_name:
			kept.append(h)
	if kept.size() == humans.size():
		return false
	data["humans"] = kept
	var f := FileAccess.open(HUMAN_SAVE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


static func camp_position(data: Dictionary) -> Vector3:
	if data.is_empty():
		return Vector3(ValleyTerrain.river_x(180.0) + 30.0, 0.0, 180.0)
	var g: Dictionary = data.get("game", {})
	if bool(g.get("has_camp", false)):
		var p: Array = g.get("camp_pos", [])
		if p.size() == 3:
			return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return Vector3(ValleyTerrain.river_x(180.0) + 30.0, 0.0, 180.0)


static func saved_day(data: Dictionary) -> int:
	if data.is_empty():
		return 1
	return int((data.get("game", {}) as Dictionary).get("day", 1))
