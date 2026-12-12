class_name ValleyWorldAdapter
extends WorldState
## Lets the Animal Life simulation use the existing valley terrain (ValleyTerrain).
## The 2 km world of Phase 9 will replace this behind the same interface.

var terrain: ValleyTerrain


func _init(t: ValleyTerrain = null) -> void:
	terrain = t


func _t() -> ValleyTerrain:
	if terrain == null and Game.terrain != null:
		terrain = Game.terrain as ValleyTerrain
	return terrain


func height_at(x: float, z: float) -> float:
	var t := _t()
	return t.get_height(x, z) if t != null else 0.0


func normal_at(x: float, z: float) -> Vector3:
	var t := _t()
	return t.get_normal(x, z) if t != null else Vector3.UP


func water_level_at(x: float, z: float) -> float:
	var t := _t()
	if t == null:
		return -1000.0
	for b in t.water_bodies:
		var p: Vector3 = b.pos
		if Vector2(x - p.x, z - p.z).length() < float(b.radius):
			return float(b.level)
	if absf(x - ValleyTerrain.river_x(z)) < ValleyTerrain.RIVER_HALF_WIDTH + 2.0:
		return t.water_level(z)
	return -1000.0


func ground_type_at(x: float, z: float) -> String:
	var t := _t()
	if t == null:
		return "grass"
	if t.in_swamp(Vector3(x, height_at(x, z), z)):
		return "mud"
	if absf(x - ValleyTerrain.river_x(z)) < 12.0:
		return "sand"
	var n := normal_at(x, z)
	if n.y < 0.85:
		return "rock"
	if z < ValleyTerrain.FOREST_Z:
		return "dirt"
	return "grass"


func in_bounds(x: float, z: float) -> bool:
	return absf(x) < ValleyTerrain.SIZE * 0.5 - 6.0 and absf(z) < ValleyTerrain.SIZE * 0.5 - 6.0


func nearest_water(pos: Vector3) -> Vector3:
	var t := _t()
	if t == null:
		return pos
	return t.nearest_water(pos)


func cover_at(x: float, z: float) -> float:
	var t := _t()
	if t == null:
		return 0.0
	if t.is_in_cave(Vector3(x, 0, z), 2.0):
		return 0.3
	if z < ValleyTerrain.FOREST_Z:
		return 0.8
	return 0.25
