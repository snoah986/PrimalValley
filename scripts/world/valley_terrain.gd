class_name ValleyTerrain
extends StaticBody3D
## The valley (about 300 m wide, 600 m long): river down the middle, forest in the north,
## plains in the south, cliffs on both sides with two caves. Built from noise at startup.
## Drawn in chunks so off-screen parts are culled. Ground uses Poly Haven photo textures.

const SIZE := 768.0
const CELLS := 512
const STEP := SIZE / CELLS         # 1.5 m between height samples
const CHUNK := 64                  # cells per chunk side
const RIVER_HALF_WIDTH := 9.0
const FOREST_Z := -40.0            # north of this is forest
const FLOOR_HALF := 140.0          # cliffs start this far from the river
const END_Z := 300.0               # cliffs close the valley at north/south ends
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")
const TEX := "res://assets/textures/"

## Caves: z position along the valley and which wall (-1 west, +1 east).
const CAVE_DEFS := [{"z": -120.0, "side": -1}, {"z": 170.0, "side": 1}]

var heights := PackedFloat32Array()
var verts := CELLS + 1
var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var caves: Array = []          # [{mouth: Vector3, dir: Vector3, floor: float, rect: Rect2}]
var water_mesh: MeshInstance3D
var landmarks := {}            # name -> {name, pos, ...}; see _define_landmarks
var water_bodies: Array = []   # lake, plunge pool, swamp: {pos, radius, level, kind}
var terrain_material: ShaderMaterial


func _enter_tree() -> void:
	Game.terrain = self


func _ready() -> void:
	collision_layer = Game.L_WORLD
	collision_mask = 0
	noise.seed = 7
	noise.frequency = 0.004
	noise.fractal_octaves = 4
	detail.seed = 11
	detail.frequency = 0.05
	_define_landmarks()
	_generate_heights()
	_carve_caves()
	for key in landmarks:
		var lm: Dictionary = landmarks[key]
		lm.pos.y = get_height(lm.pos.x, lm.pos.z)
	_build_chunks()
	_build_collision()
	_build_water()
	_build_bounds()
	_build_cave_roofs()
	_build_water_discs()


# --- shape of the valley -----------------------------------------------------

static func river_x(z: float) -> float:
	return 28.0 * sin(z * 0.007) + 12.0 * sin(z * 0.019 + 1.0)


func water_level(z: float) -> float:
	var drop := 0.6 if Game.is_dry_season() else 0.0
	return 8.0 - z * 0.012 - drop


func _base_water(z: float) -> float:
	return 8.0 - z * 0.012


func _wall_offset(z: float) -> float:
	return noise.get_noise_2d(500.0, z * 0.8) * 18.0


func _sample(x: float, z: float) -> float:
	var d := absf(x - river_x(z))
	var wl := _base_water(z)
	var hills := (noise.get_noise_2d(x * 1.6, z * 1.6) * 0.5 + 0.5) * 10.0 * smoothstep(12.0, 70.0, d)
	var h := wl + 1.0 + hills + detail.get_noise_2d(x, z) * 0.45
	# river channel
	h = lerpf(wl - 1.7, h, smoothstep(5.0, 14.0, d))
	# cliffs on both sides, with a rocky talus slope at the foot
	var wd := d + _wall_offset(z)
	h += smoothstep(FLOOR_HALF - 15.0, FLOOR_HALF, wd) * 4.0
	h += smoothstep(FLOOR_HALF, FLOOR_HALF + 18.0, wd) * 38.0 + smoothstep(FLOOR_HALF + 18.0, FLOOR_HALF + 140.0, wd) * 40.0
	h += absf(noise.get_noise_2d(x * 3.0, z * 3.0)) * 10.0 * smoothstep(FLOOR_HALF, FLOOR_HALF + 25.0, wd)
	# closed ends north and south
	var ed := absf(z) + _wall_offset(z + 300.0) * 0.5
	h += smoothstep(END_Z - 10.0, END_Z + 20.0, ed) * 55.0
	return _carve_landmarks(x, z, h)


# --- landmarks -----------------------------------------------------------------

func _define_landmarks() -> void:
	var z := -(END_Z - 8.0)
	landmarks["falls"] = {"name": "The Falls", "pos": Vector3(river_x(z), 0, z), "level": _base_water(z) - 0.3, "radius": 13.0}
	z = 195.0
	landmarks["lake"] = {"name": "Mirror Lake", "pos": Vector3(river_x(z) + 68.0, 0, z), "radius": 24.0, "level": _base_water(z) + 1.0}
	z = 20.0
	landmarks["ridge"] = {"name": "Lookout Ridge", "pos": Vector3(river_x(z) + 82.0, 0, z), "radius": 14.0}
	z = -75.0
	landmarks["swamp"] = {"name": "The Mire", "pos": Vector3(river_x(z) - 72.0, 0, z), "radius": 36.0, "level": _base_water(z) + 0.8}
	z = 60.0
	landmarks["bones"] = {"name": "Bone Field", "pos": Vector3(river_x(z) - 68.0, 0, z), "radius": 22.0}
	for key in ["lake", "falls", "swamp"]:
		var lm: Dictionary = landmarks[key]
		var r: float = lm.radius * (0.72 if key == "swamp" else 1.0)
		water_bodies.append({"pos": lm.pos, "radius": r, "level": lm.level, "kind": key})


func _carve_landmarks(x: float, z: float, h: float) -> float:
	# Mirror Lake: a bowl with shallow edges
	var lk: Dictionary = landmarks.lake
	var r := Vector2(x - lk.pos.x, z - lk.pos.z).length()
	if r < lk.radius + 18.0:
		var bed: float = lk.level - 2.6 + 2.6 * pow(clampf(r / lk.radius, 0.0, 1.0), 2.0)
		h = lerpf(minf(bed, h), h, smoothstep(lk.radius - 3.0, lk.radius + 18.0, r))
	# Lookout Ridge: a rocky mesa with one gentle ramp facing the river
	var rg: Dictionary = landmarks.ridge
	var v := Vector2(x - rg.pos.x, z - rg.pos.z)
	if v.length() < 90.0:
		var ramp := pow(maxf(cos(atan2(v.y, v.x) - PI), 0.0), 6.0)
		var outer := 28.0 + 42.0 * ramp
		h += smoothstep(outer, 12.0, v.length()) * 19.0 * (1.0 + noise.get_noise_2d(x * 4.0, z * 4.0) * 0.15)
	# The Mire: flat, muddy ground with puddles poking through
	var sw: Dictionary = landmarks.swamp
	var rs := Vector2(x - sw.pos.x, z - sw.pos.z).length()
	if rs < sw.radius:
		var mud: float = sw.level + noise.get_noise_2d(x * 7.0, z * 7.0) * 1.1 - 0.12
		h = lerpf(mud, h, smoothstep(sw.radius * 0.6, sw.radius, rs))
	# plunge pool under The Falls
	var fp: Dictionary = landmarks.falls
	var rp := Vector2(x - fp.pos.x, z - fp.pos.z).length()
	if rp < 22.0:
		h = lerpf(fp.level - 2.4, h, smoothstep(9.0, 20.0, rp))
	return h


func _water_body(pos: Vector3, margin := 0.0) -> Dictionary:
	for b in water_bodies:
		if Vector2(pos.x - b.pos.x, pos.z - b.pos.z).length() < b.radius + margin:
			return b
	return {}


## Lake, plunge pool or swamp (where trees and grass shouldn't grow).
func is_wet_area(pos: Vector3, margin := 2.0) -> bool:
	var b := _water_body(pos, margin)
	return not b.is_empty() and b.kind != "swamp"


func in_swamp(pos: Vector3) -> bool:
	var sw: Dictionary = landmarks.swamp
	return Vector2(pos.x - sw.pos.x, pos.z - sw.pos.z).length() < sw.radius * 0.8


## Closest drinkable water spot (river bank or lake shore) to a position.
func nearest_water(pos: Vector3) -> Vector3:
	var rx := river_x(pos.z)
	var side := signf(pos.x - rx) if pos.x != rx else 1.0
	var best := Vector3(rx + side * (RIVER_HALF_WIDTH + 1.5), 0, pos.z)
	var lk: Dictionary = landmarks.lake
	var to_lake := Vector3(pos.x - lk.pos.x, 0, pos.z - lk.pos.z)
	var shore: Vector3 = lk.pos + to_lake.normalized() * (lk.radius + 1.0)
	if pos.distance_to(Vector3(shore.x, pos.y, shore.z)) < pos.distance_to(Vector3(best.x, pos.y, best.z)):
		best = shore
	best.y = get_height(best.x, best.z)
	return best


func _generate_heights() -> void:
	heights.resize(verts * verts)
	var half := SIZE * 0.5
	for zi in verts:
		var z := zi * STEP - half
		for xi in verts:
			heights[zi * verts + xi] = _sample(xi * STEP - half, z)


func _carve_caves() -> void:
	for def in CAVE_DEFS:
		var z: float = def.z
		var side: int = def.side
		var rx := river_x(z)
		var floor_h := 0.0
		var mouth_x := rx
		# walk out from the river until the ground starts rising steeply
		var x := rx + side * (FLOOR_HALF - 40.0)
		var prev := get_height(x, z)
		while absf(x - rx) < SIZE * 0.5 - 10.0:
			x += side * STEP
			var h := get_height(x, z)
			if h - prev > 1.2:
				mouth_x = x - side * STEP
				floor_h = prev
				break
			prev = h
		var depth := 26.0
		var half_w := 4.5
		var x0 := minf(mouth_x - side * 2.0, mouth_x + side * depth)
		var x1 := maxf(mouth_x - side * 2.0, mouth_x + side * depth)
		_set_rect_height(x0, x1, z - half_w, z + half_w, floor_h)
		var mouth := Vector3(mouth_x, floor_h, z)
		caves.append({
			"mouth": mouth,
			"dir": Vector3(side, 0, 0),
			"floor": floor_h,
			"depth": depth,
			"half_w": half_w,
			"center": Vector3((x0 + x1) * 0.5, floor_h, z),
			"rect": Rect2(x0, z - half_w, x1 - x0, half_w * 2.0),
		})
		Game.safe_zones.append({"pos": Vector3(mouth_x + side * depth * 0.5, floor_h, z), "radius": depth * 0.5 + 3.0})


func _set_rect_height(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var half := SIZE * 0.5
	for zi in range(int((z0 + half) / STEP), int((z1 + half) / STEP) + 1):
		for xi in range(int((x0 + half) / STEP), int((x1 + half) / STEP) + 1):
			if xi >= 0 and xi < verts and zi >= 0 and zi < verts:
				heights[zi * verts + xi] = h


func is_in_cave(pos: Vector3, margin := 2.0) -> bool:
	for c in caves:
		if c.rect.grow(margin).has_point(Vector2(pos.x, pos.z)):
			return true
	return false


## Height of the ground at any x/z (smoothly interpolated).
func get_height(x: float, z: float) -> float:
	var fx := clampf((x + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var fz := clampf((z + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var xi := int(fx)
	var zi := int(fz)
	var tx := fx - xi
	var tz := fz - zi
	var i := zi * verts + xi
	var a := lerpf(heights[i], heights[i + 1], tx)
	var b := lerpf(heights[i + verts], heights[i + verts + 1], tx)
	return lerpf(a, b, tz)


func get_normal(x: float, z: float) -> Vector3:
	var hl := get_height(x - 1.0, z)
	var hr := get_height(x + 1.0, z)
	var hd := get_height(x, z - 1.0)
	var hu := get_height(x, z + 1.0)
	return Vector3(hl - hr, 2.0, hd - hu).normalized()


func distance_to_river(pos: Vector3) -> float:
	return absf(pos.x - river_x(pos.z))


func is_near_water(pos: Vector3, margin := 3.0) -> bool:
	if distance_to_river(pos) < RIVER_HALF_WIDTH + margin and pos.y < water_level(pos.z) + 3.0:
		return true
	var b := _water_body(pos, margin)
	return not b.is_empty() and pos.y < b.level + 3.0


func is_in_water(pos: Vector3) -> bool:
	if distance_to_river(pos) < RIVER_HALF_WIDTH and pos.y < water_level(pos.z):
		return true
	var b := _water_body(pos)
	return not b.is_empty() and pos.y < b.level


## Inside the playable valley floor (not up the cliffs or outside).
func is_valley_floor(pos: Vector3) -> bool:
	return distance_to_river(pos) + _wall_offset(pos.z) < FLOOR_HALF - 8.0 and absf(pos.z) < END_Z - 15.0


# --- meshes ------------------------------------------------------------------

func _build_chunks() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	for layer in [["grass", "leafy_grass"], ["forest", "forest_leaves_02"], ["sand", "gravelly_sand"], ["dirt", "dirt"], ["rock", "rock_face"]]:
		mat.set_shader_parameter(layer[0] + "_alb", load(TEX + layer[1] + "_diff.jpg"))
		mat.set_shader_parameter(layer[0] + "_nrm", load(TEX + layer[1] + "_nor_gl.jpg"))
	var macro := NoiseTexture2D.new()
	var mn := FastNoiseLite.new()
	mn.frequency = 0.01
	mn.fractal_octaves = 3
	macro.noise = mn
	macro.seamless = true
	macro.width = 256
	macro.height = 256
	macro.generate_mipmaps = true
	mat.set_shader_parameter("macro_noise", macro)
	terrain_material = mat

	var half := SIZE * 0.5
	var chunks := CELLS / CHUNK
	for cz in chunks:
		for cx in chunks:
			var v := PackedVector3Array()
			var nrm := PackedVector3Array()
			var col := PackedColorArray()
			var uv := PackedVector2Array()
			var idx := PackedInt32Array()
			var cv := CHUNK + 1
			for lz in cv:
				for lx in cv:
					var xi := cx * CHUNK + lx
					var zi := cz * CHUNK + lz
					var x := xi * STEP - half
					var z := zi * STEP - half
					var h := heights[zi * verts + xi]
					v.append(Vector3(x, h, z))
					var normal := _grid_normal(xi, zi)
					nrm.append(normal)
					col.append(_ground_color(x, z, h, normal))
					uv.append(Vector2(x, z))
			for lz in CHUNK:
				for lx in CHUNK:
					var i := lz * cv + lx
					idx.append_array([i, i + 1, i + cv, i + 1, i + cv + 1, i + cv])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = v
			arrays[Mesh.ARRAY_NORMAL] = nrm
			arrays[Mesh.ARRAY_COLOR] = col
			arrays[Mesh.ARRAY_TEX_UV] = uv
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.name = "Chunk_%d_%d" % [cx, cz]
			add_child(mi)


func _grid_normal(xi: int, zi: int) -> Vector3:
	var l := heights[zi * verts + maxi(xi - 1, 0)]
	var r := heights[zi * verts + mini(xi + 1, CELLS)]
	var d := heights[maxi(zi - 1, 0) * verts + xi]
	var u := heights[mini(zi + 1, CELLS) * verts + xi]
	return Vector3(l - r, 2.0 * STEP, d - u).normalized()


## Texture weights packed in a colour: r grass, g forest floor, b river gravel, a dirt.
func _ground_color(x: float, z: float, _h: float, normal: Vector3) -> Color:
	var d := absf(x - river_x(z))
	var forest := smoothstep(FOREST_Z + 30.0, FOREST_Z - 30.0, z + detail.get_noise_2d(x * 0.3, z * 0.3) * 40.0)
	var sand := 1.0 - smoothstep(10.0, 17.0, d + detail.get_noise_2d(x, z) * 3.0)
	var dirt := clampf(noise.get_noise_2d(x * 4.0, z * 4.0) * 2.0 - 0.3, 0.0, 1.0) * 0.8
	dirt = maxf(dirt, smoothstep(0.92, 0.8, normal.y) * 0.8)   # bare earth on slopes
	var sw: Dictionary = landmarks.swamp
	var swamp := 1.0 - smoothstep(sw.radius * 0.6, sw.radius, Vector2(x - sw.pos.x, z - sw.pos.z).length())
	dirt = maxf(dirt, swamp)
	forest *= 1.0 - swamp * 0.7
	var grass := 1.0
	grass *= 1.0 - forest
	grass *= 1.0 - swamp * 0.8
	var c := Color(grass, forest, 0.0, dirt)
	c = c.lerp(Color(0, 0, 1, 0), sand)
	return c


func _build_collision() -> void:
	# Heightmap shape is scaled uniformly by STEP, so heights are divided by STEP.
	var data := PackedFloat32Array()
	data.resize(heights.size())
	for i in heights.size():
		data[i] = heights[i] / STEP
	var shape := HeightMapShape3D.new()
	shape.map_width = verts
	shape.map_depth = verts
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(STEP, STEP, STEP)
	add_child(cs)


func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var z := -SIZE * 0.5
	while z < SIZE * 0.5:
		var z2 := z + 3.0
		var a := Vector3(river_x(z) - RIVER_HALF_WIDTH - 2.0, _base_water(z) - 0.3, z)
		var b := Vector3(river_x(z) + RIVER_HALF_WIDTH + 2.0, _base_water(z) - 0.3, z)
		var c := Vector3(river_x(z2) - RIVER_HALF_WIDTH - 2.0, _base_water(z2) - 0.3, z2)
		var d := Vector3(river_x(z2) + RIVER_HALF_WIDTH + 2.0, _base_water(z2) - 0.3, z2)
		for p in [a, b, c, b, d, c]:
			st.add_vertex(p)
		z = z2
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	var ripple := NoiseTexture2D.new()
	var rn := FastNoiseLite.new()
	rn.frequency = 0.04
	ripple.noise = rn
	ripple.seamless = true
	ripple.as_normal_map = true
	ripple.bump_strength = 6.0
	ripple.width = 256
	ripple.height = 256
	mat.set_shader_parameter("ripple", ripple)
	water_mesh = MeshInstance3D.new()
	water_mesh.mesh = st.commit()
	water_mesh.material_override = mat
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mesh.name = "River"
	add_child(water_mesh)


func _process(_delta: float) -> void:
	# The river drops a little in the dry season.
	if water_mesh:
		water_mesh.position.y = -0.6 if Game.is_dry_season() else 0.0


func _build_bounds() -> void:
	var half := SIZE * 0.5 - 20.0
	for side in [Vector3(half, 0, 0), Vector3(-half, 0, 0), Vector3(0, 0, half), Vector3(0, 0, -half)]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 400, SIZE) if side.x != 0 else Vector3(SIZE, 400, 4)
		cs.shape = box
		cs.position = side + Vector3(0, 100, 0)
		add_child(cs)


## Each cave is a slot cut into the cliff; this fills the slot above head height,
## leaving a 5 m tall tunnel.
func _build_cave_roofs() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEX + "rock_face_diff.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(TEX + "rock_face_nor_gl.jpg")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.06, 0.06, 0.06)
	mat.albedo_color = Color(0.9, 0.9, 0.9)
	mat.roughness = 0.95
	for c in caves:
		var depth: float = c.depth + 2.0
		var width: float = c.half_w * 2.0 + 4.0
		var ceiling: float = c.floor + 5.0
		# fill the slot only up to the surrounding cliff height, so nothing sticks out
		var mid: Vector3 = c.mouth + c.dir * (depth * 0.5 + 1.5)
		var top := INF
		for k in 5:
			var px: float = c.mouth.x + c.dir.x * (2.0 + depth * k / 4.0)
			top = minf(top, minf(get_height(px, c.mouth.z - c.half_w - 4.0), get_height(px, c.mouth.z + c.half_w + 4.0)))
		top = maxf(top - 0.5, ceiling + 3.0)
		var size := Vector3(depth, top - ceiling, width)
		var center := Vector3(mid.x, ceiling + size.y * 0.5, mid.z)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = center
		mi.name = "CaveRock"
		add_child(mi)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
		cs.position = center
		add_child(cs)
		# a dim glow so the inside isn't pitch black
		var l := OmniLight3D.new()
		l.position = c.mouth + c.dir * (depth * 0.5) + Vector3.UP * 3.0
		l.light_color = Color(0.5, 0.55, 0.7)
		l.light_energy = 0.3
		l.omni_range = 18.0
		add_child(l)


## Flat water surfaces for the lake, the plunge pool and the swamp puddles.
func _build_water_discs() -> void:
	var river_mat: ShaderMaterial = water_mesh.material_override
	var swamp_mat := river_mat.duplicate() as ShaderMaterial
	swamp_mat.set_shader_parameter("shallow_color", Vector3(0.22, 0.24, 0.12))
	swamp_mat.set_shader_parameter("deep_color", Vector3(0.08, 0.09, 0.04))
	swamp_mat.set_shader_parameter("flow_speed", 0.005)
	var still_mat := river_mat.duplicate() as ShaderMaterial
	still_mat.set_shader_parameter("flow_speed", 0.01)
	for b in water_bodies:
		var r: float = b.radius + (6.0 if b.kind != "swamp" else 10.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var segs := 40
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(Vector3(cos(a1), 0, sin(a1)) * r)
			st.add_vertex(Vector3(cos(a0), 0, sin(a0)) * r)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = swamp_mat if b.kind == "swamp" else still_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(b.pos.x, b.level, b.pos.z)
		mi.name = "Water_" + b.kind
		add_child(mi)
