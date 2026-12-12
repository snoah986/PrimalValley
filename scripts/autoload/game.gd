extends Node
## Global game state. Autoloaded as "Game".

signal message(text: String)
signal milestone_reached(id: String, title: String)
signal tribe_changed
signal player_died
signal game_over

const DAY_LENGTH := 1200.0   # real seconds per in-game day (20 minutes)
const SEASON_LENGTH := 6     # days per season (wet, then dry)
const L_WORLD := 1           # collision layer bits
const L_CREATURE := 2
const L_GATHER := 4
const L_PLAYER := 8

const MILESTONES := [
	["first_tool", "First tool", "Craft a stone axe or a spear."],
	["first_fire", "First fire", "Build a campfire."],
	["first_shelter", "First shelter", "Build a lean-to shelter."],
	["survive_night", "Through the dark", "Survive your first night."],
	["first_hunt", "First hunt", "Kill a dinosaur (you or your tribe)."],
	["first_recruit", "Not alone", "Recruit another human."],
	["face_king", "Face the king", "Look a Tyrannosaurus in the eye - and live."],
	["tribe_of_5", "Tribe of five", "Grow your tribe to 5 people (including you)."],
	["survive_dry", "Survive the dry season", "Reach day 13 with your tribe alive."],
	["explorer", "Valley explorer", "Find all five landmarks: The Falls, Mirror Lake, Lookout Ridge, The Mire and the Bone Field."],
]

const NAMES := ["Aru", "Bena", "Kesh", "Mira", "Tolo", "Ysa", "Dren", "Lio", "Sato", "Neva", "Oren", "Pell"]

var player: Node = null
var terrain: Node = null
var hud: Node = null
var fields := {}             # kind -> ResourceField (tree, rock, bush, fiber)
var foliage: Node = null
var gfx_level := 1          # 0 low, 1 medium, 2 high
var creatures: Array = []    # everything the AI can perceive: dinos, humans, player
var carcasses: Array = []
var tribe: Array = []        # NPC tribe members (the player is not in this list)
var camp_storage := {}       # item -> count
var structures: Array = []
var safe_zones: Array = []   # [{pos, radius}] big dinosaurs cannot enter (caves)
var familiarity := {}        # species name -> 0..1
var seen_species := {}
var milestones := {}
var time_of_day := 8.0
var day := 1
var time_scale := 1.0
var wind_dir := Vector3(1, 0, 0.3).normalized()
var player_name := "You"
var ui_open := false
var weather := "clear"
var rain := 0.0               # 0..1 how hard it's raining
var cloud := 0.0              # 0..1 cloud cover
var landmarks_found := {}
var pending_load = null       # save data to restore when the game scene starts (not cleared by reset)
var has_camp := false
var camp_pos := Vector3.ZERO
var _wind_angle := 0.3
var _used_names: Array = []


func _ready() -> void:
	_setup_input()


func reset() -> void:
	player = null
	terrain = null
	hud = null
	fields.clear()
	foliage = null
	creatures.clear()
	carcasses.clear()
	tribe.clear()
	camp_storage.clear()
	structures.clear()
	safe_zones.clear()
	familiarity.clear()
	seen_species.clear()
	milestones.clear()
	time_of_day = 8.0
	day = 1
	time_scale = 1.0
	player_name = "You"
	weather = "clear"
	rain = 0.0
	cloud = 0.0
	landmarks_found.clear()
	ui_open = false
	has_camp = false
	_used_names.clear()


func _process(delta: float) -> void:
	if player == null:
		return   # in the main menu
	time_of_day += delta * time_scale * 24.0 / DAY_LENGTH
	if time_of_day >= 24.0:
		time_of_day -= 24.0
		_new_day()
	# Wind slowly wanders around
	_wind_angle += sin(Time.get_ticks_msec() * 0.00007) * delta * 0.05
	wind_dir = Vector3(cos(_wind_angle), 0, sin(_wind_angle))


func _new_day() -> void:
	day += 1
	if day == 2:
		complete("survive_night")
	var season := "dry" if is_dry_season() else "wet"
	notify("Day %d - %s season" % [day, season])
	if day == SEASON_LENGTH + 1:
		notify("The dry season begins. Water will be harder to find... stay near the river.")
	if day == SEASON_LENGTH * 2 + 1 and (tribe.size() > 0 or player != null):
		complete("survive_dry")


func skip_time(hours: float) -> void:
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		_new_day()


@warning_ignore("integer_division")
func is_dry_season() -> bool:
	return ((day - 1) / SEASON_LENGTH) % 2 == 1


func is_night() -> bool:
	return time_of_day < 5.5 or time_of_day > 19.5


func notify(text: String) -> void:
	message.emit(text)


func complete(id: String) -> void:
	if milestones.has(id):
		return
	milestones[id] = true
	for m in MILESTONES:
		if m[0] == id:
			milestone_reached.emit(id, m[1])
			Sfx.play_ui("chime")


# --- creatures -------------------------------------------------------------

func register(c: Node) -> void:
	if not creatures.has(c):
		creatures.append(c)


func unregister(c: Node) -> void:
	creatures.erase(c)
	carcasses.erase(c)
	tribe.erase(c)


func on_creature_died(c: Node, killer: Node) -> void:
	creatures.erase(c)
	if c.kind == "dino":
		carcasses.append(c)
		if killer != null and is_instance_valid(killer) and killer.kind == "human":
			if killer == player or tribe.has(killer):
				complete("first_hunt")
	elif c.kind == "human" and tribe.has(c):
		tribe.erase(c)
		var who := "something"
		if killer != null and is_instance_valid(killer) and killer.get("species") != null:
			who = "a " + killer.species.display_name
		notify("%s was killed by %s." % [c.display_name, who])
		tribe_changed.emit()


## A loud sound (scream, roar, impact). Creatures that can hear it react.
func emit_noise(pos: Vector3, loudness: float, source: Node) -> void:
	for c in creatures:
		if c != source and c.has_method("on_noise"):
			c.on_noise(pos, loudness, source)


## Big footsteps shake the player's camera.
func footstep(pos: Vector3, size: float) -> void:
	if player == null:
		return
	var d: float = pos.distance_to(player.global_position)
	if d < 120.0:
		Sfx.play_at("step", pos, linear_to_db(clampf(size / 12.0, 0.2, 1.0)) + 4.0, randf_range(0.8, 1.1), 140.0)
		player.add_shake(clampf(size / 12.0, 0.0, 1.0) * pow(1.0 - d / 120.0, 2.0) * 0.6)


func in_safe_zone(pos: Vector3) -> bool:
	for z in safe_zones:
		if Vector2(pos.x - z.pos.x, pos.z - z.pos.z).length() < z.radius:
			return true
	return false


# --- camp, structures, storage ---------------------------------------------

func add_structure(s: Node) -> void:
	structures.append(s)
	if not has_camp:
		has_camp = true
		camp_pos = s.global_position
		notify("Camp established. Tribe members will bring things here.")


func nearest_structure(kind: String, pos: Vector3, max_dist := INF) -> Node:
	var best: Node = null
	var best_d := max_dist
	for s in structures:
		if is_instance_valid(s) and s.kind == kind:
			var d: float = s.global_position.distance_to(pos)
			if d < best_d:
				best_d = d
				best = s
	return best


func count_structures(kind: String) -> int:
	var n := 0
	for s in structures:
		if is_instance_valid(s) and s.kind == kind:
			n += 1
	return n


func fire_near(pos: Vector3, radius: float) -> bool:
	# a burning torch counts as a small fire
	if player != null and player.alive and player.torch_lit() and player.global_position.distance_to(pos) < minf(radius, 7.0):
		return true
	for s in structures:
		if is_instance_valid(s) and s.kind == "campfire" and s.lit and s.global_position.distance_to(pos) < radius:
			return true
	return false


func storage_add(item: String, n: int) -> void:
	camp_storage[item] = camp_storage.get(item, 0) + n


func storage_take(item: String, n: int) -> int:
	var have: int = camp_storage.get(item, 0)
	var got := mini(have, n)
	camp_storage[item] = have - got
	return got


const FOODS := {"skewer": 60.0, "cooked_meat": 40.0, "berries": 10.0, "raw_meat": 15.0}

## Takes one food item from camp storage. Returns how much hunger it restores (0 if none).
func take_food_from_storage() -> float:
	for f in FOODS:
		if storage_take(f, 1) > 0:
			return FOODS[f]
	return 0.0


func tribe_size() -> int:
	return tribe.size() + (1 if player != null and player.alive else 0)


func new_name() -> String:
	for n in NAMES:
		if not _used_names.has(n):
			_used_names.append(n)
			return n
	return "Stranger"


# --- death and continuing as a tribe member --------------------------------

func on_player_died() -> void:
	var alive_members := tribe.filter(func(m): return is_instance_valid(m) and m.alive)
	get_tree().paused = true
	if alive_members.is_empty():
		game_over.emit()
	else:
		player_died.emit()


func become_member(m: Node) -> void:
	player.respawn_as(m.display_name, m.global_position + Vector3.UP * 0.5)
	player_name = m.display_name
	tribe.erase(m)
	creatures.erase(m)
	m.queue_free()
	tribe_changed.emit()
	get_tree().paused = false
	notify("You are now %s." % player_name)


# --- input -------------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W], "move_back": [KEY_S],
		"move_left": [KEY_A], "move_right": [KEY_D],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C],
		"interact": [KEY_E], "eat": [KEY_F], "inventory": [KEY_TAB, KEY_I],
		"tribe": [KEY_J], "milestones": [KEY_M], "map": [KEY_N], "help": [KEY_H],
		"slot1": [KEY_1], "slot2": [KEY_2], "slot3": [KEY_3], "slot4": [KEY_4], "slot5": [KEY_5],
		"drink": [KEY_Q], "bandage": [KEY_B],
		"fast_time": [KEY_F4],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var mouse := {"attack": MOUSE_BUTTON_LEFT, "throw": MOUSE_BUTTON_RIGHT}
	for action in mouse:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = mouse[action]
		InputMap.action_add_event(action, mb)


func discover_landmark(key: String, title: String) -> void:
	landmarks_found[key] = true
	notify("Discovered: %s  (%d/5)" % [title, landmarks_found.size()])
	Sfx.play_ui("chime", -6.0, 0.8)
	if landmarks_found.size() >= 5:
		complete("explorer")
