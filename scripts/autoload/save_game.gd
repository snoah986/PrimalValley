extends Node
## Saves and loads the game to user://save.json (one slot, plus autosave every 5 minutes).
## Autoloaded as "SaveGame".
##
## Saved: time/day, milestones, familiarity, camp and storage, built structures,
## what you've harvested, the player, tribe members, strangers and every dinosaur group.
## Not saved (they come back fresh): carcasses, thrown spears, pterosaurs.

const PATH := "user://save.json"
const VERSION := 1
const AUTOSAVE_SECONDS := 300.0

var _autosave := AUTOSAVE_SECONDS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func save_info() -> String:
	var d = read()
	if d == null:
		return ""
	return "Day %d, %s" % [d.game.day, d.player.name]


func read() -> Variant:
	if not has_save():
		return null
	var f := FileAccess.open(PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or data.get("version", 0) != VERSION:
		return null
	return data


func _process(delta: float) -> void:
	if Game.player == null or not Game.player.alive or get_tree().paused:
		return
	_autosave -= delta
	if _autosave <= 0.0:
		_autosave = AUTOSAVE_SECONDS
		save()
		Game.notify("Autosaved.")


# --- helpers -------------------------------------------------------------------

static func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


static func _to_v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# --- saving --------------------------------------------------------------------

func save() -> bool:
	var p = Game.player
	if p == null or not p.alive:
		return false
	var data := {
		"version": VERSION,
		"game": {
			"time_of_day": Game.time_of_day, "day": Game.day,
			"milestones": Game.milestones, "familiarity": Game.familiarity,
			"seen_species": Game.seen_species, "camp_storage": Game.camp_storage,
			"has_camp": Game.has_camp, "camp_pos": _v(Game.camp_pos),
			"player_name": Game.player_name, "used_names": Game._used_names,
			"weather": Game.weather, "landmarks_found": Game.landmarks_found,
		},
		"player": {
			"name": p.display_name, "pos": _v(p.global_position), "yaw": p.rotation.y,
			"pitch": p.head.rotation.x, "health": p.survival.health, "hunger": p.survival.hunger,
			"thirst": p.survival.thirst, "stamina": p.survival.stamina,
			"inventory": p.inventory, "equipped": p.equipped,
			"bleeding": p.survival.bleeding, "leg": p.survival.leg,
			"water": p.water, "torch_fuel": p.torch_fuel,
		},
		"structures": [],
		"fields": {},
		"groups": [],
		"humans": [],
	}
	for s in Game.structures:
		if is_instance_valid(s):
			var e := {"kind": s.kind, "pos": _v(s.global_position), "yaw": s.rotation.y}
			if s is Campfire:
				e["fuel"] = s.fuel
			data.structures.append(e)
	if Game.foliage != null:
		for f in Game.foliage.fields:
			if f.gatherable:
				var depleted := {}
				for i in f.remaining.size():
					if f.remaining[i] < f.harvests:
						depleted[str(i)] = [f.remaining[i], snappedf(f.regrow_at[i] - f._time, 0.1)]
				data.fields[f.name] = depleted
	var spawner = _spawner()
	if spawner != null:
		for g in spawner.groups:
			var members := []
			for m in g.members:
				if is_instance_valid(m) and m.alive:
					members.append({"pos": _v(m.global_position), "heading": m.heading, "health": m.health, "hunger": m.hunger})
			data.groups.append({"home": _v(g.home), "members": members})
	for c in Game.creatures:
		if c is HumanNPC and c.alive:
			data.humans.append({
				"name": c.display_name, "pos": _v(c.global_position), "spot": _v(c.spot),
				"tribe": c.in_tribe, "job": c.job, "health": c.health, "hunger": c.hunger, "bravery": c.bravery,
			})
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	_autosave = AUTOSAVE_SECONDS
	return true


func _spawner() -> Node:
	var main := get_tree().current_scene
	return main.get_node_or_null("Spawner") if main != null else null


# --- loading -------------------------------------------------------------------

## Start the game scene and restore the save into it.
func load_game() -> bool:
	var data = read()
	if data == null:
		return false
	Game.pending_load = data
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	return true


## Called by the game scene once everything is built. The spawner has skipped its
## normal spawning because Game.pending_load was set.
func apply(main: Node, data: Dictionary) -> void:
	var g: Dictionary = data.game
	Game.time_of_day = g.time_of_day
	Game.day = int(g.day)
	Game.milestones = g.milestones
	Game.familiarity = g.familiarity
	Game.seen_species = g.seen_species
	Game.camp_storage = {}
	for k in g.camp_storage:
		Game.camp_storage[k] = int(g.camp_storage[k])
	Game.player_name = g.player_name
	Game._used_names = g.used_names
	Game.landmarks_found = g.get("landmarks_found", {})
	var weather = main.get_node_or_null("Weather")
	if weather != null:
		weather.set_state(g.get("weather", "clear"), true)
	Game.has_camp = true   # stops "camp established" messages while structures are rebuilt
	for s in data.structures:
		var st: Node3D = Recipes.make_structure(s.kind)
		if st == null:
			continue
		st.position = _to_v(s.pos)
		st.rotation.y = s.yaw
		main.add_child(st)
		if st is Campfire and s.has("fuel"):
			st.fuel = s.fuel
	Game.has_camp = g.has_camp
	Game.camp_pos = _to_v(g.camp_pos)
	if Game.foliage != null:
		for f in Game.foliage.fields:
			if data.fields.has(f.name):
				var dep: Dictionary = data.fields[f.name]
				for key in dep:
					var i := int(key)
					if i < f.remaining.size():
						f.remaining[i] = int(dep[key][0])
						f.regrow_at[i] = f._time + float(dep[key][1])
						if f.remaining[i] <= 0:
							f._set_visible(i, false)
	var spawner = main.get_node_or_null("Spawner")
	if spawner != null:
		for i in mini(data.groups.size(), spawner.groups.size()):
			spawner.restore_group(i, data.groups[i])
		for h in data.humans:
			spawner.restore_human(h)
	var p = Game.player
	var pd: Dictionary = data.player
	p.display_name = pd.name
	p.global_position = _to_v(pd.pos) + Vector3.UP * 0.2
	p.rotation.y = pd.yaw
	p.head.rotation.x = pd.pitch
	p.survival.health = pd.health
	p.survival.hunger = pd.hunger
	p.survival.thirst = pd.thirst
	p.survival.stamina = pd.stamina
	p.inventory = {}
	for k in pd.inventory:
		p.inventory[k] = int(pd.inventory[k])
	p.survival.bleeding = pd.get("bleeding", 0.0)
	p.survival.leg = pd.get("leg", 0.0)
	p.water = int(pd.get("water", 0))
	p.torch_fuel = pd.get("torch_fuel", 0.0)
	p.equip(pd.equipped)
	Game.tribe_changed.emit()
	Game.notify("Game loaded - day %d." % Game.day)
