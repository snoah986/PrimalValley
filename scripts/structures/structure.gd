class_name Structure
extends StaticBody3D
## Base for things you build. Set position before adding to the scene.

var kind := "structure"


func _ready() -> void:
	collision_layer = Game.L_WORLD
	collision_mask = 0
	_build()
	Game.add_structure(self)


func _exit_tree() -> void:
	Game.structures.erase(self)


func _build() -> void:
	pass


func prompt(_player: Node) -> String:
	return ""


func interact(_player: Node) -> void:
	pass


func _mesh(mesh: Mesh, pos: Vector3, color: Color, rot := Vector3.ZERO, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if emissive:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 3.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = m
	add_child(mi)
	return mi


func _box_shape(size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	cs.rotation = rot
	add_child(cs)
