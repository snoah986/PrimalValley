class_name FlatWorld
extends WorldState
## A flat test world with an optional water level. Used by unit and scenario tests.

var flat_height := 0.0
var sea_level := -1000.0
var cover := 0.0
var radius := 400.0


func _init(height := 0.0, water := -1000.0) -> void:
	flat_height = height
	sea_level = water


func height_at(_x: float, _z: float) -> float:
	return flat_height


func water_level_at(_x: float, _z: float) -> float:
	return sea_level


func in_bounds(x: float, z: float) -> bool:
	return absf(x) <= radius and absf(z) <= radius


func cover_at(_x: float, _z: float) -> float:
	return cover
