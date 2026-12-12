class_name SharedWorld
extends RefCounted
## ONE prehistoric world, used by both ways to play.
## The human survivor and the animals share the map, the camp and the tribe.
## The tribe roster is read from the human save file (user://save.json, version 1)
## without changing its format. Writing animal actions back into that save is
## Phase 15 work; until then a killed tribesman is gone for this session only.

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
