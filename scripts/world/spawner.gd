extends Node3D
## Places the player, dinosaur herds/packs, nests and lairs, and stranger humans.
## Every so often it tops up species that have been wiped out (far from the player),
## so the food chain keeps going.

const SPECIES_DIR := "res://data/species/"

## off = metres east (+) or west (-) of the river; cave = index of a cave to live in.
var groups := [
	{"sp": "stegosaurus", "off": 50.0, "z": 150.0},
	{"sp": "stegosaurus", "off": -60.0, "z": -170.0},
	{"sp": "triceratops", "off": -80.0, "z": 225.0, "nest": true},
	{"sp": "triceratops", "off": 75.0, "z": -40.0},
	{"sp": "stegosaurus", "off": -75.0, "z": 40.0},
	{"sp": "pachycephalosaurus", "off": 60.0, "z": 20.0},
	{"sp": "pachycephalosaurus", "off": -70.0, "z": -70.0},
	{"sp": "pachycephalosaurus", "off": 90.0, "z": 240.0},
	{"sp": "pachycephalosaurus", "off": -40.0, "z": 105.0},
	{"sp": "pachycephalosaurus", "off": 80.0, "z": -150.0},
	{"sp": "deinonychus", "cave": 0, "nest": true},
	{"sp": "tyrannosaurus", "off": 85.0, "z": -230.0, "nest": true},
]
var strangers := [
	Vector2(25.0, 90.0), Vector2(-50.0, 30.0), Vector2(80.0, -50.0),
	Vector2(-90.0, 190.0), Vector2(30.0, -140.0), Vector2(-30.0, 255.0),
]
var species := {}
var _respawn := 90.0
var terrain: ValleyTerrain


func _ready() -> void:
	terrain = Game.terrain
	for f in ["triceratops", "stegosaurus", "pachycephalosaurus", "deinonychus", "tyrannosaurus"]:
		species[f] = load(SPECIES_DIR + f + ".tres")
	_place_player()
	var loading: bool = Game.pending_load != null   # a save will fill the valley instead
	for g in groups:
		g["home"] = _home_of(g)
		g["members"] = []
		if g.get("nest", false):
			_build_nest(g)
		if not loading:
			_spawn_group(g)
	if not loading:
		for s in strangers:
			_spawn_stranger(s)
	for i in 6:
		var pt := Pterosaur.new()
		var z := randf_range(-220.0, 220.0)
		pt.center = _ground(ValleyTerrain.river_x(z) + randf_range(-60, 60), z)
		pt.radius = randf_range(30.0, 70.0)
		pt.height = randf_range(45.0, 80.0)
		pt.speed = randf_range(7.0, 11.0)
		add_child(pt)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.get_height(x, z), z)


func _home_of(g: Dictionary) -> Vector3:
	if g.has("cave"):
		var c: Dictionary = terrain.caves[g.cave]
		return c.mouth + c.dir * (c.depth * 0.6)
	var z: float = g.z
	return _ground(ValleyTerrain.river_x(z) + g.off, z)


func _place_player() -> void:
	var p := get_node_or_null("../Player")
	if p == null:
		return
	var z := 110.0
	var pos := _ground(ValleyTerrain.river_x(z) + 22.0, z)
	p.global_position = pos + Vector3.UP * 1.0
	p.rotation.y = PI * 0.75   # look toward the river and the herd


func _spawn_group(g: Dictionary) -> void:
	var sp: Species = species[g.sp]
	var count := randi_range(sp.group_min, sp.group_max)
	var members: Array = g.members
	var home: Vector3 = g.home
	for i in count:
		var d := Dino.new()
		d.setup(sp, home, members, g.get("nest", false))
		d.set_meta("anchor", home)
		var spread := 3.0 if g.has("cave") else 12.0
		var p := home + Vector3(randf_range(-spread, spread), 0, randf_range(-spread * 0.4, spread * 0.4) if g.has("cave") else randf_range(-spread, spread))
		d.position = _ground(p.x, p.z)
		add_child(d)


func _build_nest(g: Dictionary) -> void:
	var home: Vector3 = g.home
	var sp: Species = species[g.sp]
	var nest := Node3D.new()
	nest.name = "Nest_" + sp.display_name
	nest.position = home
	add_child(nest)
	var mound := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 2.5 if sp.length > 6.0 else 1.5
	m.height = 0.8
	mound.mesh = m
	mound.material_override = Creature.material_for(Color(0.35, 0.28, 0.18))
	nest.add_child(mound)
	if sp.diet == "herbivore":
		var egg := SphereMesh.new()
		egg.radius = 0.25
		egg.height = 0.6
		for i in 5:
			var e := MeshInstance3D.new()
			e.mesh = egg
			e.material_override = Creature.material_for(Color(0.85, 0.82, 0.72))
			e.position = Vector3(cos(i * 1.3) * 0.7, 0.45, sin(i * 1.3) * 0.7)
			nest.add_child(e)
	else:
		# bones of past meals
		var bone := Creature.cone(0.12, 0.08, 2.2)
		for i in 7:
			var b := MeshInstance3D.new()
			b.mesh = bone
			b.material_override = Creature.material_for(Color(0.88, 0.85, 0.78))
			b.position = Vector3(randf_range(-6, 6), 0.2, randf_range(-6, 6))
			b.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
			nest.add_child(b)
			b.position.y = terrain.get_height(home.x + b.position.x, home.z + b.position.z) - home.y + 0.15


func _spawn_stranger(s: Vector2) -> void:
	var h := HumanNPC.new()
	var pos := _ground(ValleyTerrain.river_x(s.y) + s.x, s.y)
	h.position = pos
	h.spot = pos
	add_child(h)


func _process(delta: float) -> void:
	_respawn -= delta
	if _respawn > 0.0:
		return
	_respawn = 90.0
	var p = Game.player
	for g in groups:
		var members: Array = g.members
		var alive := members.filter(func(m): return is_instance_valid(m) and m.alive).size()
		var sp: Species = species[g.sp]
		if alive < sp.group_min and (p == null or p.global_position.distance_to(g.home) > 120.0):
			_spawn_group(g)


# --- restoring a saved game ------------------------------------------------------

func restore_group(i: int, data: Dictionary) -> void:
	var g: Dictionary = groups[i]
	var sp: Species = species[g.sp]
	var members: Array = g.members
	for m in data.members:
		var d := Dino.new()
		d.setup(sp, SaveGame._to_v(data.home), members, g.get("nest", false))
		d.set_meta("anchor", g.home)
		d.position = SaveGame._to_v(m.pos)
		d.heading = m.heading
		add_child(d)
		d.health = m.health
		d.hunger = m.hunger


func restore_human(data: Dictionary) -> void:
	var h := HumanNPC.new()
	h.display_name = data.name
	h.position = SaveGame._to_v(data.pos)
	h.spot = SaveGame._to_v(data.spot)
	add_child(h)
	h.health = data.health
	h.hunger = data.hunger
	h.bravery = data.bravery
	if data.tribe:
		h.in_tribe = true
		Game.tribe.append(h)
		h.set_job(data.job)
	h._update_label()
