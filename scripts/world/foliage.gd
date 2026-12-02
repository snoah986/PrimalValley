extends Node3D
## Fills the valley with plants and rocks: conifer forest in the north, tree ferns and
## scattered trees on the plains, ferns, berry bushes, tall reeds (fibre), grass,
## rocks, boulders and fallen logs. All drawn with chunked MultiMesh.

@export var tree_count := 1300
@export var tree_fern_count := 260
@export var rock_count := 420
@export var boulder_count := 90
@export var log_count := 110
@export var bush_count := 420
@export var fiber_count := 520
@export var fern_count := 5000
@export var grass_count := 42000

var rng := RandomNumberGenerator.new()
var terrain: ValleyTerrain
var fields: Array = []


func _ready() -> void:
	rng.seed = 42
	terrain = Game.terrain
	_trees()
	_tree_ferns()
	_rocks()
	_boulders()
	_logs()
	_bushes()
	_dead_trees()
	_bones()
	_fiber()
	_ferns()
	_grass()
	Game.foliage = self


## Spread a quality factor (draw distance) to every field.
func set_distance_scale(f: float, grass_f: float) -> void:
	for field in fields:
		field.set_distance_scale(grass_f if field.fade else f)


func _spot(where: String, min_river := 15.0, max_slope := 0.82) -> Vector3:
	## where: "any", "forest", "plains", "edge" (near cliffs), "swamp", "bones"
	for attempt in 40:
		var x := rng.randf_range(-ValleyTerrain.SIZE * 0.5, ValleyTerrain.SIZE * 0.5)
		var z := rng.randf_range(-ValleyTerrain.END_Z, ValleyTerrain.END_Z)
		if where in ["swamp", "bones"]:
			var lm: Dictionary = terrain.landmarks[where]
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * lm.radius * 0.85
			x = lm.pos.x + cos(a) * r
			z = lm.pos.z + sin(a) * r
		var p := Vector3(x, 0, z)
		if not terrain.is_valley_floor(p) or terrain.is_in_cave(p, 6.0) or terrain.is_wet_area(p):
			continue
		if where not in ["swamp", "bones"] and terrain.in_swamp(p) and rng.randf() < 0.85:
			continue
		var dr := terrain.distance_to_river(p)
		if dr < min_river:
			continue
		var forest_edge := ValleyTerrain.FOREST_Z + rng.randf_range(-25.0, 25.0)
		if where == "forest" and z > forest_edge:
			continue
		if where == "plains" and z < forest_edge:
			continue
		if where == "edge" and dr < ValleyTerrain.FLOOR_HALF - 45.0:
			continue
		if where in ["swamp", "bones"]:
			p.y = terrain.get_height(x, z)
			return p
		p.y = terrain.get_height(x, z)
		if terrain.get_normal(x, z).y < max_slope:
			continue
		return p
	return Vector3.INF


func _xf(p: Vector3, s: float, tilt := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	if tilt > 0.0:
		b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0, tilt)) * b
	return Transform3D(b.scaled(Vector3(s, s, s)), p)


func _tint(v: float, warm := 0.0) -> Color:
	var k := rng.randf_range(1.0 - v, 1.0 + v)
	var w := rng.randf_range(-warm, warm)
	return Color(k + w, k, k - w)


func _field(name_: String, kind: String, item: String, gatherable: bool, solid: bool) -> ResourceField:
	var f := ResourceField.new()
	f.name = name_
	f.kind = kind
	f.item = item
	f.gatherable = gatherable
	f.solid = solid
	fields.append(f)
	return f


func _finish(f: ResourceField) -> void:
	add_child(f)
	f.build()


func _trees() -> void:
	var f := _field("Conifers", "tree", "wood", true, true)
	f.harvests = 6
	f.regrow_time = 900.0
	f.visibility_end = 420.0
	f.add_mesh(ProcMesh.fir_tree(1))
	var shape := CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 8.0
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 4.0, 0))
	for i in tree_count:
		var p := _spot("forest" if rng.randf() < 0.88 else "any", 16.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.65, 1.35)), _tint(0.15, 0.04))
	_finish(f)


func _tree_ferns() -> void:
	var f := _field("TreeFerns", "tree_fern", "wood", true, true)
	f.harvests = 3
	f.regrow_time = 900.0
	f.visibility_end = 300.0
	f.add_mesh(ProcMesh.tree_fern(2))
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 4.5
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 2.25, 0))
	for i in tree_fern_count:
		# tree ferns like water: cluster them along the river banks and forest edge
		var p := _spot("any", 13.0)
		if p == Vector3.INF:
			continue
		if terrain.distance_to_river(p) > 45.0 and absf(p.z - ValleyTerrain.FOREST_Z) > 40.0 and rng.randf() < 0.7:
			continue
		f.add_instance(_xf(p, rng.randf_range(0.7, 1.3), 0.12), _tint(0.12, 0.05))
	_finish(f)


func _rocks() -> void:
	var f := _field("Rocks", "rock", "stone", true, true)
	f.harvests = 4
	f.regrow_time = 1200.0
	f.visibility_end = 220.0
	f.add_mesh(ProcMesh.rock(6, Vector3(1.2, 0.7, 1.0)))
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0))
	for i in rock_count:
		var p := _spot("edge" if rng.randf() < 0.3 else "any", 11.0, 0.7)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.6, 1.6), 0.3), _tint(0.12))
	_finish(f)


func _boulders() -> void:
	var f := _field("Boulders", "boulder", "stone", false, true)
	f.visibility_end = 500.0
	f.add_mesh(ProcMesh.rock(11, Vector3(4.0, 2.8, 3.4)))
	var shape := SphereShape3D.new()
	shape.radius = 1.6
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.4, 0))
	for i in boulder_count:
		var p := _spot("edge" if rng.randf() < 0.6 else "any", 14.0, 0.6)
		if p == Vector3.INF:
			continue
		# boulders come in little groups
		for k in rng.randi_range(1, 3):
			var q := p + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
			q.y = terrain.get_height(q.x, q.z) - 0.3
			f.add_instance(_xf(q, rng.randf_range(0.6, 1.5), 0.4), _tint(0.1))
	_finish(f)


func _logs() -> void:
	var f := _field("FallenLogs", "log", "wood", true, true)
	f.harvests = 5
	f.regrow_time = 1500.0
	f.visibility_end = 250.0
	f.add_mesh(ProcMesh.log_mesh(), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.3, 0)))
	var shape := CylinderShape3D.new()
	shape.radius = 0.38
	shape.height = 5.2
	f.shape = shape
	f.shape_offset = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.3, 0))
	for i in log_count:
		var p := _spot("forest" if rng.randf() < 0.7 else "any", 14.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.8, 1.2)), _tint(0.15))
	_finish(f)


func _bushes() -> void:
	var f := _field("BerryBushes", "bush", "berries", true, false)
	f.amount = 2
	f.harvests = 3
	f.regrow_time = 500.0
	f.visibility_end = 160.0
	f.chunk_size = 64.0
	f.add_mesh(ProcMesh.bush(4))
	f.add_mesh(ProcMesh.berries())
	var shape := SphereShape3D.new()
	shape.radius = 0.8
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0))
	for i in bush_count:
		var p := _spot("any", 13.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.8, 1.3)), _tint(0.12, 0.04))
	_finish(f)


func _fiber() -> void:
	var f := _field("Reeds", "fiber", "fiber", true, false)
	f.amount = 2
	f.harvests = 2
	f.regrow_time = 400.0
	f.visibility_end = 140.0
	f.chunk_size = 64.0
	f.cast_shadows = false
	f.add_mesh(ProcMesh.grass_clump(26, 1.4, Color(0.25, 0.3, 0.1), Color(0.75, 0.7, 0.35), 12))
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0))
	for i in 160:   # the Mire is full of reeds
		var q := _spot("swamp", 0.0)
		if q != Vector3.INF:
			f.add_instance(_xf(q, rng.randf_range(0.9, 1.5)), _tint(0.15))
	for i in fiber_count:
		# reeds grow by the water
		var p := _spot("any", 9.0)
		if p == Vector3.INF:
			continue
		if terrain.distance_to_river(p) > 40.0 and rng.randf() < 0.6:
			continue
		f.add_instance(_xf(p, rng.randf_range(0.8, 1.3)), _tint(0.12))
	_finish(f)


func _ferns() -> void:
	var f := _field("Ferns", "fern", "", false, false)
	f.visibility_end = 90.0
	f.chunk_size = 32.0
	f.cast_shadows = false
	f.fade = true
	f.add_mesh(ProcMesh.fern(3))
	for i in fern_count:
		var p := _spot("forest" if rng.randf() < 0.75 else "any", 10.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.6, 1.5)), _tint(0.18, 0.05))
	_finish(f)


func _grass() -> void:
	var f := _field("Grass", "grass", "", false, false)
	f.visibility_end = 55.0
	f.chunk_size = 24.0
	f.cast_shadows = false
	f.fade = true
	f.add_mesh(ProcMesh.grass_clump(16, 0.55, Color(0.1, 0.16, 0.04), Color(0.42, 0.52, 0.18), 5))
	for i in grass_count:
		var p := _spot("plains" if rng.randf() < 0.85 else "any", 8.0, 0.75)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.6, 1.4)), _tint(0.2, 0.06))
	_finish(f)


func _dead_trees() -> void:
	var f := _field("DeadTrees", "dead_tree", "wood", true, true)
	f.harvests = 4
	f.regrow_time = 1500.0
	f.visibility_end = 350.0
	f.add_mesh(ProcMesh.dead_tree(7))
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 8.0
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 4.0, 0))
	for i in 22:
		var p := _spot("swamp", 0.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p - Vector3(0, 0.3, 0), rng.randf_range(0.7, 1.2), 0.15), _tint(0.1))
	for i in 25:
		var p := _spot("forest", 15.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.7, 1.2), 0.1), _tint(0.1))
	_finish(f)


func _bones() -> void:
	var f := _field("Bones", "bone", "bone", true, false)
	f.harvests = 2
	f.regrow_time = 2000.0
	f.visibility_end = 150.0
	f.cast_shadows = true
	f.add_mesh(ProcMesh.bone_piece())
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	f.shape = shape
	f.shape_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0))
	for i in 40:
		var p := _spot("bones", 0.0)
		if p != Vector3.INF:
			f.add_instance(_xf(p, rng.randf_range(0.7, 1.3), 0.2), _tint(0.08))
	_finish(f)
