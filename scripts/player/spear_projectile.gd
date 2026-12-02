class_name SpearProjectile
extends Node3D
## A thrown spear. Flies with gravity, damages what it hits, then lies there to be picked up.

var damage := 45.0
var item := "spear"
var velocity := Vector3.ZERO
var thrower: Node = null
var flying := true
var _life := 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Creature.box(Vector3(0.05, 0.05, 1.8))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.33, 0.2)
	mi.material_override = m
	add_child(mi)
	var tip := MeshInstance3D.new()
	tip.mesh = Creature.cone(0.05, 0.0, 0.22)
	tip.position = Vector3(0, 0, -1.0)
	tip.rotation.x = -PI * 0.5
	tip.material_override = Creature.material_for(Color(0.2, 0.2, 0.22) if item == "flint_spear" else Color(0.45, 0.44, 0.42))
	add_child(tip)


func _physics_process(delta: float) -> void:
	if not flying:
		return
	_life += delta
	velocity.y -= 9.8 * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD | Game.L_CREATURE)
	if thrower != null:
		q.exclude = [thrower.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var c: Object = hit.collider
		if c is Creature and c.alive:
			c.take_damage(damage, thrower)
			Game.notify("Hit!")
		_land(hit.position)
		return
	global_position = to
	if velocity.length() > 0.1:
		look_at(to + velocity, Vector3.UP)
	if _life > 8.0:
		_land(global_position)


func _land(pos: Vector3) -> void:
	flying = false
	global_position = pos
	Sfx.play_at("hit", pos, -6.0, 1.4)
	# become a pickup lying on the ground
	var body := StaticBody3D.new()
	body.collision_layer = Game.L_GATHER
	body.collision_mask = 0
	body.set_meta("pickup", item)
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.6
	cs.shape = s
	body.add_child(cs)
	add_child(body)
	if Game.terrain:
		global_position.y = Game.terrain.get_height(pos.x, pos.z) + 0.1
	rotation = Vector3(0, rotation.y, 0)
