class_name WorldState
extends RefCounted
## The simulation asks the world only these questions: where is the ground, how
## steep is it, where is the water and what is the ground made of. Tests use
## FlatWorld; the game uses ValleyWorldAdapter (later a 2 km world).


func height_at(_x: float, _z: float) -> float:
	return 0.0


func normal_at(_x: float, _z: float) -> Vector3:
	return Vector3.UP


## Water surface height, or a very low number when there is no water here.
func water_level_at(_x: float, _z: float) -> float:
	return -1000.0


func water_depth_at(x: float, z: float) -> float:
	return maxf(water_level_at(x, z) - height_at(x, z), 0.0)


func is_water_at(x: float, z: float) -> bool:
	return water_depth_at(x, z) > 0.05


## One of: grass, dirt, sand, mud, rock, snow, ash, water.
func ground_type_at(_x: float, _z: float) -> String:
	return "grass"


func in_bounds(_x: float, _z: float) -> bool:
	return true


## Rough vegetation density 0..1, used for sight blocking and stealth.
func cover_at(_x: float, _z: float) -> float:
	return 0.0


## The closest drinkable water to a point. Flat tests say "here".
func nearest_water(_pos: Vector3) -> Vector3:
	return _pos
