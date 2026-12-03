class_name Pterosaur
extends Node3D
## Ambient life: a big pterosaur circling high over the valley. Purely visual (no AI cost).

var center := Vector3.ZERO
var radius := 50.0
var height := 60.0
var speed := 9.0
var _angle := 0.0
var _flap := 0.0
var _glide := 0.0
var _wings: Array = []
var _call := 0.0
var _dir := 1.0


const MODEL := "res://assets/models/ptera.glb"
const WINGSPAN := 7.0
var _anim: AnimationPlayer


func _ready() -> void:
	_angle = randf() * TAU
	_dir = 1.0 if randf() < 0.5 else -1.0
	_call = randf_range(10.0, 40.0)
	if ResourceLoader.exists(MODEL):
		_use_model()
		return
	var col := Color(0.4, 0.32, 0.26)
	var sph := Creature.ellipsoid_mesh()
	_mesh(sph, Vector3.ZERO, Vector3(0.4, 0.4, 1.6), col)
	_mesh(sph, Vector3(0, 0.15, -1.0), Vector3(0.25, 0.3, 1.0), col)          # head
	_mesh(Creature.cone(0.08, 0.0, 1.2), Vector3(0, 0.1, -1.8), Vector3.ONE, col, Vector3(-PI * 0.5, 0, 0))  # beak
	_mesh(Creature.cone(0.1, 0.0, 0.9), Vector3(0, 0.35, -0.6), Vector3.ONE, Color(0.6, 0.25, 0.15), Vector3(PI * 0.35, 0, 0))  # crest
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sx * 0.15, 0.05, -0.2)
		add_child(pivot)
		var wing := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(1.4, 4.5, 0.04)
		wing.mesh = pm
		wing.position = Vector3(sx * 2.3, 0, 0.3)
		wing.rotation = Vector3(PI * 0.5, 0, -sx * PI * 0.5)
		wing.material_override = Creature.skin_for(col.lightened(0.1))
		pivot.add_child(wing)
		_wings.append(pivot)


func _use_model() -> void:
	var inst: Node3D = load(MODEL).instantiate()
	var box = null
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var xf := Creature._rel_xf(sk, inst)
		for i in sk.get_bone_count():
			var p: Vector3 = xf * sk.get_bone_global_rest(i).origin
			box = AABB(p, Vector3.ZERO) if box == null else box.expand(p)
	var holder := Node3D.new()
	holder.rotation.y = PI
	if box != null:
		holder.scale = Vector3.ONE * WINGSPAN / maxf(box.size.x, box.size.z)
	add_child(holder)
	holder.add_child(inst)
	_anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.get_animation("flying").loop_mode = Animation.LOOP_LINEAR
	_anim.play("flying")
	_anim.seek(randf() * _anim.current_animation_length)


func _mesh(m: Mesh, pos: Vector3, scl: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	mi.material_override = Creature.skin_for(c)
	add_child(mi)


func _process(delta: float) -> void:
	_angle += speed / radius * delta * _dir
	var pos := center + Vector3(cos(_angle), 0, sin(_angle)) * radius
	pos.y = center.y + height + sin(_angle * 3.0) * 4.0
	var tangent := Vector3(-sin(_angle), 0, cos(_angle)) * _dir
	global_position = pos
	look_at(pos + tangent, Vector3.UP)
	rotate_object_local(Vector3.FORWARD, -0.35 * _dir)   # bank into the turn
	_glide -= delta
	if _anim != null:
		_anim.speed_scale = 1.0
	elif _glide <= 0.0:
		_flap += delta * 5.0
		var a := sin(_flap) * 0.6
		_wings[0].rotation.z = -a
		_wings[1].rotation.z = a
		if fmod(_flap, TAU) < delta * 5.0 and randf() < 0.3:
			_glide = randf_range(3.0, 8.0)
	else:
		_wings[0].rotation.z = 0.05
		_wings[1].rotation.z = -0.05
	_call -= delta
	if _call <= 0.0:
		_call = randf_range(20.0, 60.0)
		Sfx.play_at("ptero" if Sfx.sounds.has("ptero") else "screech", global_position, 4.0, randf_range(0.6, 0.75), 220.0)
