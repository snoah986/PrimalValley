class_name AnimalSave
extends RefCounted
## Saves and loads Animal Life worlds. Separate files from the human save; the human
## save format is never touched. Slot 0 is the autosave, slots 1 to 3 are manual.

const VERSION := 1
const SLOTS := 4

## Set this before opening the Animal Life scene to load a save instead of a new game.
static var pending_load := {}


static func path_for(slot: int) -> String:
	return "user://animal_save_%d.json" % clampi(slot, 0, SLOTS - 1)


static func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(path_for(slot))


static func save(slot: int, data: Dictionary) -> bool:
	var d := data.duplicate(true)
	d["format"] = "animal_life"
	d["version"] = VERSION
	var f := FileAccess.open(path_for(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	return true


static func load_data(slot: int) -> Dictionary:
	if not has_slot(slot):
		return {}
	var text := FileAccess.get_file_as_string(path_for(slot))
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if parsed.get("format", "") != "animal_life":
		return {}
	return migrate(parsed)


## Upgrades an old save, one version at a time. Add a step when VERSION changes.
static func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 1))
	while v < VERSION:
		match v:
			1:
				pass
			_:
				v = VERSION
		v += 1
	data["version"] = VERSION
	return data


## Builds the world dictionary from the running simulation.
static func collect(player_uid: int) -> Dictionary:
	var agents: Array = []
	for uid in Sim.agents:
		var a: Agent = Sim.agents[uid]
		if is_instance_valid(a):
			agents.append(a.to_dict())
	return {
		"format": "animal_life",
		"version": VERSION,
		"seed": Sim.rng.seed,
		"sim_time": Sim.sim_time,
		"tick_count": Sim.tick_count,
		"day": Game.day,
		"time_of_day": Game.time_of_day,
		"weather": Game.weather,
		"player_uid": player_uid,
		"agents": agents,
	}
