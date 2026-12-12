class_name SpatialGrid
extends RefCounted
## A uniform grid of agent uids, cell 32 m. Lets the AI ask "who is near me?"
## without walking over every animal in the world.

const CELL := 32.0

var _cells := {}          # int cell key -> Array[int] of uids
var _pos := {}            # uid -> Vector3
var _cell_of := {}        # uid -> int


func clear() -> void:
	_cells.clear()
	_pos.clear()
	_cell_of.clear()


func size() -> int:
	return _pos.size()


static func _key(x: float, z: float) -> int:
	return int(floor(x / CELL)) * 100003 + int(floor(z / CELL))


func insert(uid: int, pos: Vector3) -> void:
	_pos[uid] = pos
	_cell_of[uid] = _key(pos.x, pos.z)
	var arr: Array = _cells.get(_cell_of[uid], [])
	arr.append(uid)
	_cells[_cell_of[uid]] = arr


func move(uid: int, pos: Vector3) -> void:
	if not _pos.has(uid):
		insert(uid, pos)
		return
	var old_key: int = _cell_of[uid]
	var new_key := _key(pos.x, pos.z)
	_pos[uid] = pos
	if old_key == new_key:
		return
	var old: Array = _cells.get(old_key, [])
	old.erase(uid)
	_cells[old_key] = old
	var arr: Array = _cells.get(new_key, [])
	arr.append(uid)
	_cells[new_key] = arr
	_cell_of[uid] = new_key


func remove(uid: int) -> void:
	if not _pos.has(uid):
		return
	var key: int = _cell_of[uid]
	var arr: Array = _cells.get(key, [])
	arr.erase(uid)
	_cells[key] = arr
	_pos.erase(uid)
	_cell_of.erase(uid)


## Fills out with the uids within radius of pos and returns it.
func query_radius(pos: Vector3, radius: float, out: Array = []) -> Array:
	out.clear()
	var r2 := radius * radius
	var steps := int(ceil(radius / CELL))
	var cx := int(floor(pos.x / CELL))
	var cz := int(floor(pos.z / CELL))
	for dz in range(-steps, steps + 1):
		for dx in range(-steps, steps + 1):
			var arr: Array = _cells.get((cx + dx) * 100003 + (cz + dz), [])
			for uid in arr:
				var p: Vector3 = _pos[uid]
				if Vector2(p.x - pos.x, p.z - pos.z).length_squared() <= r2:
					out.append(uid)
	return out


func position_of(uid: int) -> Vector3:
	return _pos.get(uid, Vector3.ZERO)


func all_uids() -> Array:
	return _pos.keys()
