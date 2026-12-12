class_name Carcass
extends Node3D
## A dead animal that others can eat. It rots over one to two in-game days and
## holds a scent plume that grows as it rots (Phase 16 will use the plume).

var uid := 0
var species_id := ""
var meat_kg := 20.0
var bone_kg := 5.0
var freshness := 1.0
var scent := 0.2
var eaten_kg := 0.0
var _mesh: MeshInstance3D


func setup(id: String, meat: float, pos: Vector3) -> void:
	species_id = id
	meat_kg = meat
	bone_kg = meat * 0.25
	position = pos
	_build()


func _build() -> void:
	_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.7
	sph.height = 1.1
	_mesh.mesh = sph
	_mesh.material_override = Creature.material_for(Color(0.32, 0.09, 0.07))
	_mesh.position.y = 0.35
	_mesh.scale = Vector3(1.4, 0.7, 1.0)
	add_child(_mesh)
	var rib := MeshInstance3D.new()
	rib.mesh = Creature.taper(0.05, 0.03, 1.4, 6)
	rib.material_override = Creature.material_for(Color(0.85, 0.82, 0.74))
	rib.position = Vector3(0.0, 0.5, 0.2)
	rib.rotation.z = PI * 0.5
	add_child(rib)


## Rots faster in heat and rain, slower in the cold.
func update(dt: float, air_temp := 20.0) -> bool:
	var rate := 1.0 / (2.0 * 1200.0)   # two in-game days when cool
	rate *= clampf(0.6 + (air_temp - 10.0) / 40.0, 0.4, 2.0)
	freshness = maxf(freshness - rate * dt, 0.0)
	scent = clampf(0.2 + (1.0 - freshness) * 0.8, 0.0, 1.0)
	if _mesh != null:
		_mesh.scale = Vector3(1.4, 0.7, 1.0) * lerpf(0.5, 1.0, meat_kg / maxf(meat_kg + eaten_kg, 1.0))
	return meat_kg <= 0.01


## Takes up to kg of meat. Returns how much was actually taken.
func eat(kg: float) -> float:
	var take := minf(kg, meat_kg)
	meat_kg -= take
	eaten_kg += take
	if meat_kg <= 0.01 and _mesh != null:
		_mesh.visible = false
	return take


func to_dict() -> Dictionary:
	return {
		"species": species_id, "meat_kg": meat_kg, "bone_kg": bone_kg,
		"freshness": freshness, "eaten_kg": eaten_kg,
		"pos": [position.x, position.y, position.z],
	}
