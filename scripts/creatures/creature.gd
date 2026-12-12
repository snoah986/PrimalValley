class_name Creature
extends StaticBody3D
## Base for anything alive that walks on the terrain: dinosaurs and NPC humans.
## Moves by following the terrain height (no physics) to keep it cheap.

var kind := "dino"
var display_name := "Creature"
var size := 2.0
var health := 100.0
var max_health := 100.0
var alive := true
var noise := 0.2
var diet := "herbivore"
var speed := 0.0
var heading := 0.0
var blocked := false
var last_attacker: Node = null
var meat_left := 0
var crouching := false
var accel_rate := 8.0

var visual: Node3D
var _legs: Array = []
var _gait := 0.0
var _step_side := 0
var _tick_accum := 0.0
var _frame_offset := 0
var _dead_time := 0.0
var _hip := 1.0
var jaw_open := 0.0
var _walk_ref := 2.0

static var _materials := {}
static var _model_cache := {}

# real animated model (when the species has one)
var anim: AnimationPlayer
var _roles := {}          # "walk" -> animation name in the model
var _ref_speed := {}      # animation name -> the speed (m/s) it was animated at
var _action_left := 0.0
var _anim_far := false


func _ready() -> void:
	collision_layer = Game.L_CREATURE
	collision_mask = 0
	_frame_offset = randi() % 12
	Game.register(self)


func _exit_tree() -> void:
	Game.unregister(self)


func _physics_process(delta: float) -> void:
	if not alive:
		_dead_time += delta
		if _dead_time > 600.0 or (kind == "dino" and meat_left <= 0 and _dead_time > 5.0) or (kind == "human" and _dead_time > 30.0):
			queue_free()
		return
	# Far-away creatures think and move less often (cheap AI).
	_tick_accum += delta
	var interval := 1
	if Game.player != null:
		var d := global_position.distance_to(Game.player.global_position)
		interval = 1 if d < 70.0 else (4 if d < 180.0 else 10)
		if anim != null and (d > 170.0) != _anim_far:
			_anim_far = d > 170.0
			anim.active = not _anim_far
	if (Engine.get_physics_frames() + _frame_offset) % interval != 0:
		return
	var dt := minf(_tick_accum, 0.5)
	_tick_accum = 0.0
	tick(dt)


func tick(_dt: float) -> void:
	pass


func is_near_player(dist: float) -> bool:
	return Game.player != null and global_position.distance_to(Game.player.global_position) < dist


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Turns toward a point and moves at the given speed. Returns the remaining distance.
func move_toward_point(target: Vector3, desired_speed: float, dt: float, turn_rate: float, accel := -1.0) -> float:
	if accel < 0.0:
		accel = accel_rate
	var to := target - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.4:
		speed = move_toward(speed, 0.0, accel * dt)
		_step(dt)
		return dist
	heading = rotate_toward(heading, atan2(-to.x, -to.z), turn_rate * dt)
	speed = move_toward(speed, desired_speed, accel * dt)
	_step(dt)
	return dist


func face_point(target: Vector3, dt: float, turn_rate: float) -> void:
	var to := target - global_position
	heading = rotate_toward(heading, atan2(-to.x, -to.z), turn_rate * dt)
	rotation.y = heading


func stop(dt: float) -> void:
	speed = move_toward(speed, 0.0, 10.0 * dt)
	_step(dt)


func _step(dt: float) -> void:
	blocked = false
	var t: ValleyTerrain = Game.terrain
	if speed > 0.01 and t != null:
		var next := global_position + forward() * speed * dt
		var h_now := t.get_height(global_position.x, global_position.z)
		var h := t.get_height(next.x, next.z)
		var rise := (h - h_now) / maxf(speed * dt, 0.001)
		if rise > 1.0 or absf(next.x) > 360.0 or absf(next.z) > 360.0:
			blocked = true
		elif size > 5.0 and Game.in_safe_zone(next):
			blocked = true
		if blocked:
			speed = 0.0
		else:
			next.y = h
			global_position = next
	elif t != null:
		global_position.y = t.get_height(global_position.x, global_position.z)
	rotation.y = heading
	_animate(dt)


func _animate(dt: float) -> void:
	if visual == null:
		return
	if anim != null:
		_animate_model(dt)
		return
	var moving := speed > 0.1
	_gait += speed * dt / maxf(_hip * 1.4, 0.3) * PI
	var amp := clampf(speed / maxf(_walk_ref * 2.0, 0.1), 0.0, 0.7) if moving else 0.0
	for i in _legs.size():
		var phase := _gait + (PI if i % 2 == 1 else 0.0) + (PI * 0.5 if i >= 2 else 0.0)
		_legs[i].rotation.x = sin(phase) * amp
		if i < _knees.size():
			_knees[i].rotation.x = -maxf(cos(phase), 0.0) * amp * 1.2
	for i in _arms.size():
		# arms swing against the leg on the same side
		_arms[i].rotation.x = sin(_gait + PI + (PI if i % 2 == 1 else 0.0)) * amp * 0.8
	_anim_t += dt
	for i in _tail.size():
		_tail[i].rotation.y = sin(_anim_t * (1.2 + speed * 0.3) - i * 0.7) * 0.06 * (i + 1)
	if _jaw != null:
		_jaw.rotation.x = move_toward(_jaw.rotation.x, jaw_open, dt * 3.0)
	visual.position.y = absf(sin(_gait)) * amp * _hip * 0.06
	# footsteps for big animals
	var side := int(floor(_gait / PI)) % 2
	if moving and side != _step_side:
		_step_side = side
		if size >= 6.0:
			Game.footstep(global_position, size)


func take_damage(amount: float, from: Node) -> void:
	if not alive:
		return
	health -= amount
	last_attacker = from
	Sfx.play_at("hit", global_position + Vector3.UP, 0.0, randf_range(0.8, 1.2))
	if health <= 0.0:
		die(from)
	else:
		play_action("hurt")
		on_damaged(from)


func on_damaged(_from: Node) -> void:
	pass


func on_noise(_pos: Vector3, _loudness: float, _source: Node) -> void:
	pass


func die(killer: Node) -> void:
	alive = false
	health = 0.0
	speed = 0.0
	_dead_time = 0.0
	if anim != null and _roles.has("death"):
		anim.speed_scale = 1.0
		anim.play(_roles.death, 0.2)
	elif visual:
		visual.rotation.z = PI * 0.5
		visual.position.y = size * 0.08
	Game.on_creature_died(self, killer)


# --- placeholder bodies ----------------------------------------------------

static func material_for(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		_materials[key] = m
	return _materials[key]


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, detail := true, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = material_for(color)
	# Simple LOD: small details vanish far away, the body stays.
	mi.visibility_range_end = 140.0 + size * 10.0 if detail else 700.0
	parent.add_child(mi)
	return mi


static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func ellipsoid(s: Vector3) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 12
	m.rings = 6
	# scaling done by the caller via mesh size is not possible, so bake size into radius/height
	m.radius = s.x * 0.5
	m.height = s.y
	return m


static func cone(bottom: float, top: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


## Scaly skin: mottled colour + scale bumps, projected so no UVs are needed.
static var _skin_noise: NoiseTexture2D
static var _scale_noise: NoiseTexture2D

static func skin_for(color: Color) -> StandardMaterial3D:
	var key := "skin_" + color.to_html()
	if _materials.has(key):
		return _materials[key]
	if _skin_noise == null:
		_skin_noise = NoiseTexture2D.new()
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		n.fractal_octaves = 3
		_skin_noise.noise = n
		_skin_noise.seamless = true
		var g := Gradient.new()
		g.set_color(0, Color(0.72, 0.72, 0.72))
		g.set_color(1, Color(1.08, 1.08, 1.08))
		_skin_noise.color_ramp = g
		_scale_noise = NoiseTexture2D.new()
		var c := FastNoiseLite.new()
		c.noise_type = FastNoiseLite.TYPE_CELLULAR
		c.frequency = 0.09
		c.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		_scale_noise.noise = c
		_scale_noise.seamless = true
		_scale_noise.as_normal_map = true
		_scale_noise.bump_strength = 3.0
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = _skin_noise
	m.normal_enabled = true
	m.normal_texture = _scale_noise
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.6, 0.6)
	m.roughness = 0.72
	_materials[key] = m
	return m


func _skin_part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, detail := true, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := _part(parent, mesh, pos, color, detail, rot)
	mi.material_override = skin_for(color)
	mi.scale = scl
	return mi


static func ellipsoid_mesh() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 16
	m.rings = 8
	return m


static func taper(bottom: float, top: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = bottom
	c.top_radius = top
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


var _tail: Array = []
var _knees: Array = []
var _arms: Array = []
var _jaw: Node3D
var _anim_t := 0.0


## Builds a dinosaur from smooth shapes, sized by body length and hip height.
func build_dino_body(L: float, hip: float, quad: bool, color: Color, horns: bool, crest: bool, carnivore: bool, plates := false) -> void:
	_hip = hip
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var dark := color.darkened(0.3)
	var belly := color.lightened(0.18)
	var bone := Color(0.85, 0.8, 0.7)
	var sph := ellipsoid_mesh()
	var body_y := hip + L * 0.05
	var body_len := L * 0.42
	var body_h := L * (0.2 if quad else 0.17)
	var body_w := L * (0.17 if quad else 0.13)
	# torso and belly
	_skin_part(visual, sph, Vector3(0, body_y, 0), color, false, Vector3.ZERO, Vector3(body_w, body_h, body_len))
	_skin_part(visual, sph, Vector3(0, body_y - body_h * 0.18, -L * 0.02), belly, true, Vector3.ZERO, Vector3(body_w * 0.9, body_h * 0.75, body_len * 0.85))
	# tail: a chain of tapering segments that sway
	var seg_len := L * 0.14
	var parent: Node3D = visual
	var tail_pos := Vector3(0, body_y + body_h * 0.1, body_len * 0.42)
	var r := body_h * 0.32
	for i in 4:
		var pivot := Node3D.new()
		pivot.position = tail_pos
		pivot.rotation.x = 0.06 if i > 0 else 0.1
		parent.add_child(pivot)
		var r2 := r * 0.62
		_skin_part(pivot, taper(r, r2, seg_len * 1.15), Vector3(0, 0, seg_len * 0.5), color, i > 1, Vector3(PI * 0.5, 0, 0))
		if plates and i == 3:   # thagomizer spikes
			for sx in [-1.0, 1.0]:
				for k in 2:
					_part(pivot, cone(r * 0.5, 0.0, L * 0.09), Vector3(sx * r * 1.6, r, seg_len * (0.4 + k * 0.35)), bone, true, Vector3(0, 0, -sx * 1.0))
		_tail.append(pivot)
		parent = pivot
		tail_pos = Vector3(0, 0, seg_len)
		r = r2
	# neck and head
	var neck_base := Vector3(0, body_y + body_h * 0.2, -body_len * 0.4)
	var head_size := L * (0.09 if carnivore else 0.065)
	var head_pos: Vector3
	if quad:
		head_pos = neck_base + Vector3(0, -L * 0.02, -L * 0.15)
	else:
		head_pos = neck_base + Vector3(0, L * 0.1, -L * 0.08)
	var neck_vec := head_pos - neck_base
	var neck := _skin_part(visual, taper(body_h * 0.32, head_size * 0.45, neck_vec.length() + head_size * 0.5), (neck_base + head_pos) * 0.5, color, false)
	neck.basis = Basis(Quaternion(Vector3.UP, neck_vec.normalized()))
	var head := Node3D.new()
	head.position = head_pos
	visual.add_child(head)
	_skin_part(head, sph, Vector3.ZERO, color, false, Vector3.ZERO, Vector3(head_size * 0.85, head_size * 0.9, head_size * 1.4))
	_skin_part(head, sph, Vector3(0, -head_size * 0.08, -head_size * 0.8), color, true, Vector3.ZERO, Vector3(head_size * 0.6, head_size * 0.55, head_size * 1.2))
	# lower jaw (opens when biting)
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -head_size * 0.3, -head_size * 0.1)
	head.add_child(_jaw)
	_skin_part(_jaw, sph, Vector3(0, -head_size * 0.05, -head_size * 0.6), belly, true, Vector3.ZERO, Vector3(head_size * 0.55, head_size * 0.3, head_size * 1.3))
	if carnivore:  # teeth
		_part(head, box(Vector3(head_size * 0.5, head_size * 0.08, head_size * 1.0)), Vector3(0, -head_size * 0.32, -head_size * 0.75), Color(0.92, 0.9, 0.82), true)
	for sx in [-1.0, 1.0]:  # eyes
		var eye := SphereMesh.new()
		eye.radius = head_size * 0.08
		eye.height = head_size * 0.16
		var e := _part(head, eye, Vector3(sx * head_size * 0.36, head_size * 0.18, -head_size * 0.25), Color(0.05, 0.04, 0.02), true)
		e.material_override.roughness = 0.1
	if horns:
		for hx in [-0.32, 0.32]:
			_part(head, cone(head_size * 0.13, 0.0, head_size * 1.3), Vector3(head_size * hx, head_size * 0.45, -head_size * 0.35), bone, true, Vector3(-1.15, 0, 0))
		_part(head, cone(head_size * 0.1, 0.0, head_size * 0.6), Vector3(0, head_size * 0.1, -head_size * 1.25), bone, true, Vector3(-1.3, 0, 0))
		_skin_part(head, sph, Vector3(0, head_size * 0.55, head_size * 0.75), dark, true, Vector3(-0.5, 0, 0), Vector3(head_size * 2.4, head_size * 1.9, head_size * 0.25))
	if crest:
		_skin_part(head, taper(head_size * 0.2, 0.02, head_size * 2.2, 6), Vector3(0, head_size * 0.55, head_size * 0.9), dark, true, Vector3(1.05, 0, 0))
	if plates:  # back plates
		for i in 9:
			var t := float(i) / 8.0
			var pz := lerpf(-body_len * 0.35, body_len * 0.55, t)
			var ph := L * 0.11 * sin(PI * (0.15 + 0.8 * t))
			var py := body_y + body_h * 0.42 + ph * 0.4
			var sx := 0.08 * (1.0 if i % 2 == 0 else -1.0)
			var plate := PrismMesh.new()
			plate.size = Vector3(ph, ph * 1.3, L * 0.012)
			_skin_part(visual, plate, Vector3(sx * L * 0.3, py, pz), Color(0.5, 0.38, 0.26), true, Vector3(0, PI * 0.5, sx * 1.5))
	# legs: thigh swings at the hip, shin bends at the knee
	var spots: Array = []
	if quad:
		spots = [[Vector3(-body_w * 0.4, 0, body_len * 0.28), 1.0], [Vector3(body_w * 0.4, 0, body_len * 0.28), 1.0],
			[Vector3(-body_w * 0.38, 0, -body_len * 0.3), 0.85], [Vector3(body_w * 0.38, 0, -body_len * 0.3), 0.85]]
	else:
		spots = [[Vector3(-body_w * 0.48, 0, body_len * 0.08), 1.0], [Vector3(body_w * 0.48, 0, body_len * 0.08), 1.0]]
	for sp in spots:
		var spot: Vector3 = sp[0]
		var k: float = sp[1]
		var lh := hip * k
		var pivot := Node3D.new()
		pivot.position = Vector3(spot.x, body_y - (hip - lh), spot.z)
		visual.add_child(pivot)
		var thick := L * (0.06 if quad else 0.07)
		_skin_part(pivot, sph, Vector3(0, -lh * 0.22, 0), color, false, Vector3.ZERO, Vector3(thick * 1.2, lh * 0.6, thick * 1.6))
		var knee := Node3D.new()
		knee.position = Vector3(0, -lh * 0.45, 0)
		pivot.add_child(knee)
		_skin_part(knee, taper(thick * 0.45, thick * 0.3, lh * 0.6), Vector3(0, -lh * 0.28, 0), dark, true)
		_skin_part(knee, box(Vector3(thick * 0.9, thick * 0.3, thick * 1.6)), Vector3(0, -lh * 0.55, -thick * 0.4), dark, true)
		_legs.append(pivot)
		_knees.append(knee)
	if not quad:  # little arms
		var arm := L * (0.05 if L > 8.0 else 0.1)
		for sx in [-1.0, 1.0]:
			_skin_part(visual, taper(arm * 0.18, arm * 0.1, arm), Vector3(sx * body_w * 0.45, body_y - body_h * 0.1, -body_len * 0.38), color, true, Vector3(-0.9, 0, 0))
	build_hitbox(L, hip, quad)


func build_hitbox(L: float, hip: float, quad: bool) -> void:
	var body_y := hip + L * 0.05
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var tall := body_y + L * 0.1
	shape.size = Vector3(maxf(L * 0.22, 0.5), tall, L * 0.7)
	cs.shape = shape
	cs.position = Vector3(0, tall * 0.5, 0)
	add_child(cs)


## Random point on the open valley floor near a center.
static func valley_point(center: Vector3, radius: float) -> Vector3:
	var t: ValleyTerrain = Game.terrain
	for i in 10:
		var a := randf() * TAU
		var p := center + Vector3(cos(a), 0, sin(a)) * randf_range(radius * 0.2, radius)
		if t == null or t.is_valley_floor(p):
			return p
	return center


# --- real animated models -------------------------------------------------------

static func _rel_xf(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Loads a species' model once: works out its scale (from the skeleton's length),
## lifts it so the feet touch the ground, makes walk/run/idle loop, and removes
## any "root motion" (animations that physically move forward) so the AI is in charge.
static func model_info(sp: Species) -> Dictionary:
	if _model_cache.has(sp.model_path):
		return _model_cache[sp.model_path]
	var info := {}
	var scene: PackedScene = load(sp.model_path) if sp.model_path != "" and ResourceLoader.exists(sp.model_path) else null
	if scene == null:
		_model_cache[sp.model_path] = info
		return info
	var inst := scene.instantiate()
	var box = null
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var xf := _rel_xf(sk, inst)
		for i in sk.get_bone_count():
			var p: Vector3 = xf * sk.get_bone_global_rest(i).origin
			box = AABB(p, Vector3.ZERO) if box == null else box.expand(p)
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if box == null or players.is_empty():
		inst.free()
		_model_cache[sp.model_path] = info
		return info
	var scl: float = sp.length / maxf(box.size.x, box.size.z)
	info["scene"] = scene
	info["scale"] = scl
	info["lift"] = -box.position.y * scl
	var refs := {}
	var ap: AnimationPlayer = players[0]
	for role in ["idle", "walk", "run", "eat", "drink", "sleep"]:
		var an: String = sp.get("anim_" + role)
		if an == "" or not ap.has_animation(an):
			continue
		var a := ap.get_animation(an)
		a.loop_mode = Animation.LOOP_LINEAR
		# strip forward travel baked into the animation
		for t in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_POSITION_3D or a.track_get_key_count(t) < 2:
				continue
			var n := a.track_get_key_count(t)
			var drift: Vector3 = a.track_get_key_value(t, n - 1) - a.track_get_key_value(t, 0)
			if drift.length() < 0.05:
				continue
			for k in n:
				var f := a.track_get_key_time(t, k) / maxf(a.length, 0.001)
				a.track_set_key_value(t, k, a.track_get_key_value(t, k) - drift * f)
			refs[an] = drift.length() * scl / maxf(a.length, 0.001)
	info["ref_speed"] = refs
	inst.free()
	_model_cache[sp.model_path] = info
	return info


## Use the real model for this creature. Returns false if there isn't one.
func build_model(sp: Species) -> bool:
	var info := model_info(sp)
	if info.is_empty():
		return false
	_hip = sp.hip_height
	visual = Node3D.new()
	visual.name = "Visual"
	visual.rotation.y = deg_to_rad(sp.model_yaw)
	visual.position.y = info.lift
	visual.scale = Vector3.ONE * info.scale
	add_child(visual)
	var inst: Node = info.scene.instantiate()
	visual.add_child(inst)
	for gi in inst.find_children("*", "GeometryInstance3D", true, false):
		gi.visibility_range_end = 650.0
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	_ref_speed = info.ref_speed
	for role in ["idle", "walk", "run", "attack", "roar", "eat", "drink", "hurt", "death", "sleep"]:
		var an: String = sp.get("anim_" + role)
		if an != "" and anim.has_animation(an):
			_roles[role] = an
	if _roles.has("idle"):
		anim.play(_roles.idle)
		anim.seek(randf() * anim.current_animation_length)
	return true


## Play a one-off action (attack, roar, hurt...) if the model has it.
func play_action(role: String) -> void:
	if anim == null or not _roles.has(role) or not alive:
		return
	anim.speed_scale = 1.0
	anim.play(_roles[role], 0.15)
	_action_left = anim.current_animation_length


func _anim_for_rest() -> String:
	return _roles.get("idle", "")


func _animate_model(dt: float) -> void:
	# footsteps for big animals still follow a stride rhythm
	var moving := speed > 0.1
	_gait += speed * dt / maxf(_hip * 1.4, 0.3) * PI
	var side := int(floor(_gait / PI)) % 2
	if moving and side != _step_side:
		_step_side = side
		if size >= 6.0:
			Game.footstep(global_position, size)
	if not alive or _anim_far:
		return
	if _action_left > 0.0:
		_action_left -= dt
		return
	var want := ""
	var ref := 1.0
	var walk_ref: float = get("species").walk_speed if get("species") != null else 2.0
	var run_ref: float = get("species").run_speed if get("species") != null else 6.0
	if speed > walk_ref * 1.5 and (_roles.has("run") or _roles.has("walk")):
		want = _roles.get("run", _roles.get("walk", ""))
		ref = _ref_speed.get(want, run_ref if _roles.has("run") else walk_ref)
	elif speed > 0.15 and (_roles.has("walk") or _roles.has("run")):
		want = _roles.get("walk", _roles.get("run", ""))
		ref = _ref_speed.get(want, walk_ref if _roles.has("walk") else run_ref)
	else:
		want = _anim_for_rest()
		ref = 0.0
	if want == "":
		return
	if anim.current_animation != want:
		anim.play(want, 0.3)
	anim.speed_scale = clampf(speed / ref, 0.3, 2.5) if ref > 0.0 else 1.0
