class_name ProcMesh
extends RefCounted
## Builds lightweight plant and rock meshes in code (a few hundred triangles each),
## textured with Poly Haven photos (bark, rock) and our own cut-out foliage textures.
## Cheap enough to draw thousands with MultiMesh.

const TEX := "res://assets/textures/"
const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")

static var _mats := {}


# --- materials -------------------------------------------------------------------

static func foliage_mat(tex: String, sway: float, flutter: float, tint := Color.WHITE, cut := 0.45) -> ShaderMaterial:
	var key := "%s_%s_%s_%s" % [tex, sway, flutter, tint.to_html()]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FOLIAGE_SHADER
		m.set_shader_parameter("albedo_tex", load(TEX + tex))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("flutter", flutter)
		m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		m.set_shader_parameter("alpha_cut", cut)
		_mats[key] = m
	return _mats[key]


static func grass_mat(base: Color, tip: Color) -> ShaderMaterial:
	var key := "grass_" + base.to_html() + tip.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = GRASS_SHADER
		m.set_shader_parameter("base_color", Vector3(base.r, base.g, base.b))
		m.set_shader_parameter("tip_color", Vector3(tip.r, tip.g, tip.b))
		_mats[key] = m
	return _mats[key]


static func bark_mat() -> StandardMaterial3D:
	if not _mats.has("bark"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX + "pine_bark_diff.jpg")
		m.normal_enabled = true
		m.normal_texture = load(TEX + "pine_bark_nor_gl.jpg")
		m.roughness = 0.95
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["bark"] = m
	return _mats["bark"]


static func rock_mat() -> StandardMaterial3D:
	if not _mats.has("rock"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(TEX + "rock_boulder_dry_diff.jpg")
		m.normal_enabled = true
		m.normal_texture = load(TEX + "rock_boulder_dry_nor_gl.jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.35, 0.35, 0.35)
		m.roughness = 0.9
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["rock"] = m
	return _mats["rock"]


static func plain_mat(c: Color) -> StandardMaterial3D:
	var key := "plain_" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.6
		m.vertex_color_use_as_albedo = true
		_mats[key] = m
	return _mats[key]


# --- helpers ---------------------------------------------------------------------

## A tapered cylinder (trunk / log) along +Y from y0 to y1.
static func _trunk(st: SurfaceTool, y0: float, y1: float, r0: float, r1: float, sides: int, uv_v: float) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p := [
			Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0),
			Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
		var u0 := float(i) / sides * 2.0
		var u1 := float(i + 1) / sides * 2.0
		var uv := [Vector2(u0, uv_v), Vector2(u1, uv_v), Vector2(u1, 0.0), Vector2(u0, 0.0)]
		var n0 := Vector3(cos(a0), 0.15, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.15, sin(a1)).normalized()
		var nn := [n0, n1, n1, n0]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nn[k])
			st.set_uv(uv[k])
			st.set_color(Color.WHITE)
			st.add_vertex(p[k])


## A flat textured card: from `base` along `dir` (length), `side` gives width direction.
## The card can droop (bend down) along its length; `segments` > 1 makes it curve.
static func _card(st: SurfaceTool, base: Vector3, dir: Vector3, side: Vector3, length: float, width: float, droop: float, segments: int, normal_center: Vector3, color := Color.WHITE) -> void:
	var pts := []
	for s in segments + 1:
		var t := float(s) / segments
		var p := base + dir * length * t + Vector3.DOWN * droop * t * t
		pts.append(p)
	for s in segments:
		var t0 := float(s) / segments
		var t1 := float(s + 1) / segments
		var a: Vector3 = pts[s] - side * width * 0.5
		var b: Vector3 = pts[s] + side * width * 0.5
		var c: Vector3 = pts[s + 1] + side * width * 0.5
		var d: Vector3 = pts[s + 1] - side * width * 0.5
		var quad := [a, b, c, d]
		var uvs := [Vector2(t0, 0.0), Vector2(t0, 1.0), Vector2(t1, 1.0), Vector2(t1, 0.0)]
		for k in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = quad[k]
			# "rounded" normals pointing away from the plant centre give soft, volumetric shading
			st.set_normal(((v - normal_center).normalized() + Vector3.UP * 0.6).normalized())
			st.set_uv(uvs[k])
			st.set_color(color)
			st.add_vertex(v)


static func _commit_surfaces(surfaces: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in surfaces:
		var st: SurfaceTool = s[0]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, s[1])
	return mesh


static func _new_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# --- plants ----------------------------------------------------------------------

## A conifer (like the araucarias and firs of the Mesozoic): ~12 m tall.
static func fir_tree(seed_value := 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bark := _new_st()
	_trunk(bark, 0.0, 12.5, 0.38, 0.06, 7, 6.0)
	bark.generate_tangents()
	var leaves := _new_st()
	var tiers := 10
	for i in tiers:
		var t := float(i) / (tiers - 1)
		var y := lerpf(2.6, 12.0, t)
		var r := lerpf(3.4, 0.7, pow(t, 0.9))
		var branches := 7 if t < 0.6 else 5
		var off := rng.randf() * TAU
		for b in branches:
			var a := off + TAU * b / branches + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(a), 0.05, sin(a)).normalized()
			var side := Vector3(-sin(a), 0, cos(a))
			for roll in [-0.6, 0.6]:
				var s2 := side.rotated(dir, roll)
				_card(leaves, Vector3(0, y, 0), dir, s2, r, r * 0.75, r * 0.35, 2, Vector3(0, y + 1.0, 0))
	return _commit_surfaces([[bark, bark_mat()], [leaves, foliage_mat("fir_branch.png", 0.05, 0.03)]])


## A tree fern: a shaggy trunk with a crown of big arching fronds. Very Jurassic.
static func tree_fern(seed_value := 2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := 4.5
	var bark := _new_st()
	_trunk(bark, 0.0, h, 0.28, 0.2, 6, 3.0)
	bark.generate_tangents()
	var fronds := _new_st()
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf_range(-0.15, 0.15)
		var up := rng.randf_range(0.25, 0.7)
		var dir := Vector3(cos(a), up, sin(a)).normalized()
		var side := Vector3(-sin(a), 0, cos(a))
		_card(fronds, Vector3(0, h, 0), dir, side, 3.2, 1.3, 2.0, 4, Vector3(0, h - 0.5, 0))
	return _commit_surfaces([[bark, bark_mat()], [fronds, foliage_mat("fern_frond.png", 0.06, 0.05)]])


## Ground fern: fronds arching out from the centre.
static func fern(seed_value := 3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _new_st()
	for i in 8:
		var a := TAU * i / 8.0 + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), rng.randf_range(0.6, 1.1), sin(a)).normalized()
		var side := Vector3(-sin(a), 0, cos(a))
		_card(st, Vector3.ZERO, dir, side, 1.1, 0.5, 0.7, 3, Vector3(0, -0.3, 0))
	return _commit_surfaces([[st, foliage_mat("fern_frond.png", 0.12, 0.05)]])


## Leafy bush (berry bushes use this plus a berries part).
static func bush(seed_value := 4) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _new_st()
	for i in 14:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1.0), rng.randf_range(-1, 1)).normalized()
		var center := Vector3(0, 0.55, 0) + dir * 0.35
		var side := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.95 else Vector3.RIGHT
		var up2 := side.cross(dir).normalized()
		# square card facing outward
		_card(st, center - up2 * 0.55, up2, side, 1.1, 1.1, 0.0, 1, Vector3(0, 0.4, 0))
	return _commit_surfaces([[st, foliage_mat("leaves.png", 0.1, 0.04, Color.WHITE, 0.5)]])


static func berries() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var st := _new_st()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	sphere.radial_segments = 6
	sphere.rings = 3
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for b in 26:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1.0), rng.randf_range(-1, 1)).normalized()
		var c := Vector3(0, 0.55, 0) + dir * rng.randf_range(0.6, 0.8)
		for i in idx:
			st.set_normal(norms[i])
			st.set_color(Color.WHITE)
			st.add_vertex(verts[i] + c)
	return _commit_surfaces([[st, plain_mat(Color(0.55, 0.05, 0.12))]])


## A clump of grass blades (no texture: colour fades from dark base to light tip).
static func grass_clump(blades: int, height: float, base: Color, tip: Color, seed_value := 5) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _new_st()
	for i in blades:
		var a := rng.randf() * TAU
		var pos := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.25)
		var h := height * rng.randf_range(0.6, 1.2)
		var w := rng.randf_range(0.03, 0.06)
		var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * h * 0.35
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face)) * w
		var tint := Color(1, 1, 1).darkened(rng.randf_range(0.0, 0.25))
		var segs := 3
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var p0 := pos + Vector3.UP * h * t0 + lean * t0 * t0
			var p1 := pos + Vector3.UP * h * t1 + lean * t1 * t1
			var w0 := 1.0 - t0
			var w1 := 1.0 - t1
			var q := [p0 - side * w0, p0 + side * w0, p1 + side * w1, p1 - side * w1]
			var uv := [Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), Vector2(0, t1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[k])
				st.set_color(tint)
				st.add_vertex(q[k])
	return _commit_surfaces([[st, grass_mat(base, tip)]])


# --- rocks and logs ------------------------------------------------------------

## A lumpy rock from a noise-displaced icosphere.
static func rock(seed_value := 6, size := Vector3(1.4, 0.9, 1.2)) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.3
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	for level in 2:
		var cache := {}
		var nf := []
		for f in faces:
			var m := []
			for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
				var key := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
				if not cache.has(key):
					verts.append(((verts[e[0]] + verts[e[1]]) * 0.5).normalized())
					cache[key] = verts.size() - 1
				m.append(cache[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	var st := _new_st()
	var shaped := []
	for v in verts:
		var d: float = 1.0 + noise.get_noise_3dv(v) * 0.35
		var p: Vector3 = v * d * size * 0.5
		p.y = maxf(p.y, -size.y * 0.15)   # flat-ish bottom, sits in the ground
		shaped.append(p)
	for f in faces:
		for k in [0, 2, 1]:
			st.set_color(Color.WHITE)
			st.add_vertex(shaped[f[k]])
	st.generate_normals()   # triplanar texturing works out its own tangents
	return _commit_surfaces([[st, rock_mat()]])


## A fallen log lying along X.
static func log_mesh() -> ArrayMesh:
	var st := _new_st()
	_trunk(st, -2.6, 2.6, 0.38, 0.32, 8, 4.0)
	st.generate_tangents()
	var mesh := _commit_surfaces([[st, bark_mat()]])
	return mesh


## A tube from a to b (for branches and bones).
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, sides: int, color := Color.WHITE) -> void:
	var axis := (b - a).normalized()
	var basis := Basis(Quaternion(Vector3.UP, axis))
	var length := a.distance_to(b)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := basis * Vector3(cos(a0), 0, sin(a0))
		var d1 := basis * Vector3(cos(a1), 0, sin(a1))
		var p := [a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1]
		var n := [d0, d1, d1, d0]
		var uv := [Vector2(float(i) / sides, length), Vector2(float(i + 1) / sides, length), Vector2(float(i + 1) / sides, 0), Vector2(float(i) / sides, 0)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n[k])
			st.set_uv(uv[k])
			st.set_color(color)
			st.add_vertex(p[k])


## A dead, bare tree (swamps and old forest).
static func dead_tree(seed_value := 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := _new_st()
	var grey := Color(0.62, 0.6, 0.58)
	_tube(st, Vector3.ZERO, Vector3(0.3, 9.0, 0.1), 0.32, 0.05, 7, grey)
	for i in 6:
		var y := rng.randf_range(3.0, 8.0)
		var base := Vector3(0.3 * y / 9.0, y, 0.1 * y / 9.0)
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), rng.randf_range(0.3, 0.9), sin(a)).normalized()
		_tube(st, base, base + dir * rng.randf_range(1.2, 2.8), 0.1 * (1.0 - y / 11.0), 0.02, 5, grey)
	st.generate_tangents()
	return _commit_surfaces([[st, bark_mat()]])


## A big old bone lying on the ground.
static func bone_piece() -> ArrayMesh:
	var st := _new_st()
	_tube(st, Vector3(-0.9, 0.12, 0), Vector3(0.9, 0.12, 0), 0.11, 0.09, 8)
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.3
	sphere.radial_segments = 8
	sphere.rings = 4
	var arr := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for c in [Vector3(-0.95, 0.14, 0.05), Vector3(-0.95, 0.14, -0.08), Vector3(0.95, 0.13, 0.0)]:
		for i in idx:
			st.set_normal(norms[i])
			st.set_uv(Vector2.ZERO)
			st.set_color(Color.WHITE)
			st.add_vertex(verts[i] + c)
	return _commit_surfaces([[st, Creature.skin_for(Color(0.85, 0.8, 0.68))]])
