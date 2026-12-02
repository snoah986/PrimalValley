extends Node3D
## Builds the valley's landmarks (the terrain shapes come from ValleyTerrain) and
## announces them when you first arrive: The Falls, Mirror Lake, Lookout Ridge,
## The Mire and the Bone Field. Finding all five completes a milestone.

const WATERFALL_SHADER := preload("res://shaders/waterfall.gdshader")

var terrain: ValleyTerrain
var _check := 0.0


func _ready() -> void:
	terrain = Game.terrain
	_waterfall()
	_skeleton()
	_cairn()


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or Game.player == null:
		return
	_check = 0.5
	var p: Vector3 = Game.player.global_position
	for key in terrain.landmarks:
		var lm: Dictionary = terrain.landmarks[key]
		if not Game.landmarks_found.has(key) and Vector2(p.x - lm.pos.x, p.z - lm.pos.z).length() < lm.radius + 18.0:
			Game.discover_landmark(key, lm.name)


func _waterfall() -> void:
	var fp: Dictionary = terrain.landmarks.falls
	var x: float = fp.pos.x
	# follow the cliff up (northwards) from the pool until it stops rising
	var z: float = fp.pos.z - 6.0
	var pts: Array = []
	var prev := terrain.get_height(x, z)
	var flat := 0
	while z > -ValleyTerrain.SIZE * 0.5 + 10.0 and flat < 3:
		var h := terrain.get_height(x, z)
		pts.append(Vector3(x, maxf(h, fp.level) + 0.6, z + 0.8))
		flat = flat + 1 if h - prev < 0.4 else 0
		prev = h
		z -= 2.0
	pts.reverse()   # top first
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 7.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var v0 := float(i) / (pts.size() - 1)
		var v1 := float(i + 1) / (pts.size() - 1)
		var quad := [a + Vector3(-w * 0.5, 0, 0), a + Vector3(w * 0.5, 0, 0), b + Vector3(w * 0.5, 0, 0), b + Vector3(-w * 0.5, 0, 0)]
		var uvs := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(0, 0.3, 1).normalized())
			st.set_uv(uvs[k])
			st.add_vertex(quad[k])
	var mat := ShaderMaterial.new()
	mat.shader = WATERFALL_SHADER
	var tex := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	tex.noise = n
	tex.seamless = true
	tex.width = 128
	tex.height = 512
	mat.set_shader_parameter("streaks", tex)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Waterfall"
	add_child(mi)
	# mist at the bottom
	var mist := GPUParticles3D.new()
	mist.amount = 40
	mist.lifetime = 4.0
	mist.position = Vector3(x, fp.level + 0.5, fp.pos.z - 4.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4, 0.5, 2)
	pm.direction = Vector3(0, 1, 1)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 0.2, 0)
	pm.scale_min = 2.0
	pm.scale_max = 4.0
	mist.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(1, 1, 1, 0.12)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = qm
	mist.draw_pass_1 = q
	mist.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 15, 20))
	add_child(mist)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = Sfx.sounds["waterfall"]
	snd.position = Vector3(x, fp.level + 3.0, fp.pos.z - 6.0)
	snd.max_distance = 110.0
	snd.unit_size = 14.0
	snd.volume_db = 2.0
	add_child(snd)
	snd.play()


## The bones of a giant long-necked dinosaur, half sunk into the plain.
func _skeleton() -> void:
	var bf: Dictionary = terrain.landmarks.bones
	var root := Node3D.new()
	root.name = "Skeleton"
	root.position = bf.pos + Vector3(0, -0.3, 0)
	root.rotation.y = 0.6
	add_child(root)
	var bone := Color(0.82, 0.77, 0.64)
	var sph := Creature.ellipsoid_mesh()
	var mat := Creature.skin_for(bone)
	# spine: neck - back - tail in a gentle curve, vertebrae get smaller at the ends
	var n := 34
	for i in n:
		var t := float(i) / (n - 1)
		var px := lerpf(-17.0, 19.0, t)
		var py := 3.2 * sin(PI * clampf(t * 1.3 - 0.05, 0.0, 1.0)) + (1.2 if t < 0.3 else 0.0) * (0.3 - t) * 6.0
		var size := 0.9 * sin(PI * clampf(t * 1.1, 0.05, 1.0)) + 0.2
		_piece(root, sph, Vector3(px, maxf(py, 0.3), sin(t * 4.0) * 0.8), Vector3(size * 0.7, size, size * 0.8), mat)
		if i % 2 == 0 and t > 0.3 and t < 0.75:   # spines on the back
			_piece(root, Creature.taper(0.12, 0.04, size * 1.6), Vector3(px, maxf(py, 0.3) + size * 0.8, sin(t * 4.0) * 0.8), Vector3.ONE, mat)
	# ribs: arches over the body
	for i in 9:
		var px := lerpf(-3.5, 6.5, i / 8.0)
		var top := 3.6 - absf(i - 4.0) * 0.2
		for sx in [-1.0, 1.0]:
			for k in 5:
				var a0 := k / 5.0 * PI * 0.5
				var a1 := (k + 1) / 5.0 * PI * 0.5
				var p0 := Vector3(px, top * cos(a0), sx * top * 0.75 * sin(a0))
				var p1 := Vector3(px, top * cos(a1), sx * top * 0.75 * sin(a1))
				var seg := _piece(root, Creature.taper(0.13, 0.11, p0.distance_to(p1) + 0.05), (p0 + p1) * 0.5, Vector3.ONE, mat)
				seg.basis = Basis(Quaternion(Vector3.UP, (p1 - p0).normalized()))
	# skull at the end of the neck, lying on the ground
	_piece(root, sph, Vector3(-19.0, 0.6, 1.2), Vector3(1.2, 0.9, 2.2), mat).rotation = Vector3(0, 1.3, 0.2)
	# a few leg bones scattered around
	for i in 4:
		var lb := _piece(root, Creature.taper(0.3, 0.22, 4.5), Vector3(randf_range(-6, 8), 0.4, randf_range(-6, 6)), Vector3.ONE, mat)
		lb.rotation = Vector3(PI * 0.5, randf() * TAU, 0)
	# collision: you can walk under the ribs, not through the spine
	var body := StaticBody3D.new()
	body.collision_layer = Game.L_WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(26, 1.2, 1.4)
	cs.shape = box
	cs.position = Vector3(1, 3.4, 0)
	body.add_child(cs)
	root.add_child(body)


func _piece(parent: Node3D, mesh: Mesh, pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A pile of stones on top of Lookout Ridge.
func _cairn() -> void:
	var rg: Dictionary = terrain.landmarks.ridge
	var rock := ProcMesh.rock(21, Vector3(1.2, 0.7, 1.1))
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.mesh = rock
		var s := 1.0 - i * 0.13
		mi.scale = Vector3(s, s, s)
		mi.position = rg.pos + Vector3(randf_range(-0.2, 0.2), 0.2 + i * 0.5, randf_range(-0.2, 0.2))
		mi.rotation.y = randf() * TAU
		add_child(mi)
