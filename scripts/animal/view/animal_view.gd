class_name AnimalView
extends Node3D
## The look of one animal: its model (or a placeholder body), its animation and a
## simple death pose. The view only reads the simulation; it never changes it.

var agent: Agent
var anim: AnimationPlayer
var model_root: Node3D
var placeholder: Node3D
var _roles := {}
var _ref_speed := {}
var _hip := 1.0
var _gait := 0.0
var _legs: Array[Node3D] = []
var _step_side := 0
var dead := false


func setup(a: Agent) -> void:
	agent = a
	name = "View_%d" % a.uid
	_build()


func _build() -> void:
	var sp := agent.species
	_hip = agent.body.hip_height
	var roles := {
		"idle": sp.anim_idle, "walk": sp.anim_walk, "run": sp.anim_run,
		"eat": sp.anim_eat, "drink": sp.anim_drink, "sleep": sp.anim_sleep,
		"attack_light": sp.anim_attack_light, "attack_heavy": sp.anim_attack_heavy,
		"call": sp.anim_call, "hurt": sp.anim_hurt, "death": sp.anim_death,
	}
	var info := ModelLoader.info(sp.model_path, sp.adult_length, roles)
	if not info.is_empty():
		_build_model(sp, info, roles)
	else:
		_build_placeholder(sp)


func _build_model(sp: AnimalSpecies, info: Dictionary, roles: Dictionary) -> void:
	model_root = Node3D.new()
	model_root.rotation.y = deg_to_rad(sp.model_yaw)
	model_root.position.y = float(info.get("lift", 0.0))
	var scl: float = float(info.get("scale", 1.0)) * agent.body.length / maxf(sp.adult_length, 0.01)
	model_root.scale = Vector3.ONE * scl
	add_child(model_root)
	var scene: PackedScene = info.scene
	var inst: Node = scene.instantiate()
	model_root.add_child(inst)
	for gi in inst.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 650.0
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	anim = players[0]
	_ref_speed = info.get("ref_speed", {})
	for role in roles:
		var an: String = roles[role]
		if an != "" and anim.has_animation(an):
			_roles[role] = an
	if _roles.has("idle"):
		anim.play(_roles.idle)
		anim.seek(randf() * anim.current_animation_length)


## Simple shape body. It follows the standard proportions so animation and scale
## still read correctly when a real model is added later.
func _build_placeholder(sp: AnimalSpecies) -> void:
	placeholder = Node3D.new()
	add_child(placeholder)
	var color: Color = sp.color_variants[0] if not sp.color_variants.is_empty() else Color(0.42, 0.33, 0.24)
	var mat := Creature.skin_for(color)
	var body_len := agent.body.length * 0.45
	var body_h := agent.body.length * 0.16
	var hip := _hip
	var torso := MeshInstance3D.new()
	var sph := Creature.ellipsoid_mesh()
	sph.radius = 0.5
	sph.height = 1.0
	torso.mesh = sph
	torso.scale = Vector3(body_h, body_h, body_len)
	torso.position = Vector3(0, hip + body_h * 0.4, 0)
	torso.material_override = mat
	placeholder.add_child(torso)
	# neck + head
	var head := MeshInstance3D.new()
	head.mesh = sph
	head.scale = Vector3.ONE * body_h * 0.55
	head.position = Vector3(0, hip + body_h * 0.9, -body_len * 0.75)
	head.material_override = mat
	placeholder.add_child(head)
	# tail
	var tail := MeshInstance3D.new()
	tail.mesh = sph
	tail.scale = Vector3(body_h * 0.35, body_h * 0.35, body_len * 0.9)
	tail.position = Vector3(0, hip + body_h * 0.45, body_len * 0.9)
	tail.material_override = mat
	placeholder.add_child(tail)
	# legs
	var leg_mesh := Creature.taper(body_h * 0.16, body_h * 0.1, hip, 8)
	var offsets: Array[Vector3] = []
	if sp.locomotion == "quadruped":
		offsets = [Vector3(-body_h * 0.5, 0, -body_len * 0.5), Vector3(body_h * 0.5, 0, -body_len * 0.5),
			Vector3(-body_h * 0.5, 0, body_len * 0.5), Vector3(body_h * 0.5, 0, body_len * 0.5)]
	else:
		offsets = [Vector3(-body_h * 0.5, 0, 0), Vector3(body_h * 0.5, 0, 0)]
	for off in offsets:
		var pivot := Node3D.new()
		pivot.position = off
		placeholder.add_child(pivot)
		var leg := MeshInstance3D.new()
		leg.mesh = leg_mesh
		leg.position = Vector3(0, -hip * 0.5, 0)
		leg.material_override = mat
		pivot.add_child(leg)
		_legs.append(pivot)


func _process(delta: float) -> void:
	if agent == null or not is_instance_valid(agent):
		return
	if dead:
		return
	var speed := agent.body.speed()
	if anim != null:
		_animate_model(speed)
	elif not _legs.is_empty():
		_animate_placeholder(speed, delta)


func _animate_model(speed: float) -> void:
	if not _roles.has("idle"):
		return
	var want: String = _roles.idle
	var ref := 0.0
	if speed > 0.2:
		var run_at := agent.body.run_speed * 0.62
		if speed >= run_at and _roles.has("run"):
			want = _roles.run
			ref = float(_ref_speed.get(want, agent.body.run_speed))
		elif _roles.has("walk"):
			want = _roles.walk
			ref = float(_ref_speed.get(want, agent.body.walk_speed))
		elif _roles.has("run"):
			want = _roles.run
			ref = float(_ref_speed.get(want, agent.body.walk_speed))
	if anim.current_animation != want:
		anim.play(want, 0.25)
	anim.speed_scale = clampf(speed / ref, 0.35, 2.2) if ref > 0.05 else 1.0


func _animate_placeholder(speed: float, delta: float) -> void:
	_gait += speed * delta / maxf(_hip * 1.4, 0.2) * PI
	var amp := clampf(speed / maxf(agent.body.run_speed, 0.1), 0.0, 0.7)
	for i in _legs.size():
		var phase := _gait + (PI if i % 2 == 1 else 0.0) + (PI * 0.5 if i >= 2 else 0.0)
		_legs[i].rotation.x = sin(phase) * amp
	var side := int(floor(_gait / PI)) % 2
	if speed > 0.2 and side != _step_side:
		_step_side = side
		if agent.body.mass_kg >= 1000.0:
			Game.footstep(global_position, agent.body.length)


func on_died() -> void:
	dead = true
	if anim != null and _roles.has("death"):
		anim.play(_roles.death, 0.15)
	elif placeholder != null:
		placeholder.rotation.z = PI * 0.5
		placeholder.position.y = 0.1
