class_name ResourceField
extends Node3D
## Many copies of one gatherable thing (trees, rocks, bushes, grass) drawn with MultiMesh
## in chunks (so off-screen chunks are culled), each with its own collision shape so it
## can be looked at, hit and harvested. Depleted ones vanish and regrow later.

@export var kind := "tree"
@export var item := "wood"
@export var amount := 1
@export var harvests := 5
@export var regrow_time := 600.0
@export var solid := true            # blocks movement (trees, rocks)
@export var gatherable := true
@export var visibility_end := 500.0
@export var cast_shadows := true
@export var fade := false            # dither out near the visibility limit (grass)
var base_visibility_end := 0.0

var parts: Array = []                # [{mesh: Mesh, offset: Transform3D, material: Material}]
var shape: Shape3D
var shape_offset := Transform3D.IDENTITY
var transforms: Array[Transform3D] = []
var colors: Array[Color] = []
var remaining := PackedInt32Array()
var regrow_at := PackedFloat32Array()
var body: StaticBody3D
var _owners := PackedInt32Array()
var _owner_to_index := {}
var _chunk_mmis := []                # per instance: Array of MultiMeshInstance3D
var _chunk_local := PackedInt32Array()
var _time := 0.0
var _check := 0.0

@export var chunk_size := 128.0
var _chunk_center := []              # per instance: Vector3 offset of its chunk


func add_part(mesh: Mesh, color: Color, offset := Transform3D.IDENTITY) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	parts.append({"mesh": mesh, "offset": offset, "material": mat})


## A part whose mesh brings its own materials (ProcMesh plants and rocks).
func add_mesh(mesh: Mesh, offset := Transform3D.IDENTITY) -> void:
	parts.append({"mesh": mesh, "offset": offset, "material": null})


func add_instance(t: Transform3D, tint := Color.WHITE) -> void:
	transforms.append(t)
	colors.append(tint)


func build() -> void:
	base_visibility_end = visibility_end
	var n := transforms.size()
	remaining.resize(n)
	regrow_at.resize(n)
	_chunk_local.resize(n)
	_chunk_mmis.resize(n)
	_chunk_center.resize(n)
	remaining.fill(harvests)
	regrow_at.fill(0.0)
	# group by chunk
	var groups := {}
	for i in n:
		var p := transforms[i].origin
		var key := Vector2i(floori(p.x / chunk_size), floori(p.z / chunk_size))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	for key in groups:
		var ids: Array = groups[key]
		var center := Vector3((key.x + 0.5) * chunk_size, 0.0, (key.y + 0.5) * chunk_size)
		center.y = transforms[ids[0]].origin.y
		var mmis := []
		for part in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = part.mesh
			mm.instance_count = ids.size()
			for j in ids.size():
				mm.set_instance_transform(j, Transform3D(Basis.IDENTITY, -center) * transforms[ids[j]] * part.offset)
				mm.set_instance_color(j, colors[ids[j]])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = center
			mmi.material_override = part.material
			mmi.visibility_range_end = visibility_end
			if fade:
				mmi.visibility_range_end_margin = visibility_end * 0.2
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			mmis.append(mmi)
		for j in ids.size():
			_chunk_mmis[ids[j]] = mmis
			_chunk_local[ids[j]] = j
			_chunk_center[ids[j]] = center
	if shape != null and (solid or gatherable):
		body = StaticBody3D.new()
		body.collision_layer = Game.L_WORLD if solid else Game.L_GATHER
		body.collision_mask = 0
		body.set_meta("field", self)
		add_child(body)
		_owners.resize(n)
		for i in n:
			var o := body.create_shape_owner(body)
			body.shape_owner_add_shape(o, shape)
			# keep collision upright and unscaled in height
			var t := transforms[i] * shape_offset
			body.shape_owner_set_transform(o, t)
			_owners[i] = o
			_owner_to_index[o] = i
	if gatherable:
		Game.fields[kind] = self


## Graphics quality: scale how far away this field is drawn.
func set_distance_scale(f: float) -> void:
	for ch in get_children():
		if ch is MultiMeshInstance3D:
			ch.visibility_range_end = base_visibility_end * f
			if fade:
				ch.visibility_range_end_margin = base_visibility_end * f * 0.2


func index_from_shape(shape_idx: int) -> int:
	if body == null:
		return -1
	var o := body.shape_find_owner(shape_idx)
	return _owner_to_index.get(o, -1)


func position_of(i: int) -> Vector3:
	return transforms[i].origin


func is_available(i: int) -> bool:
	return i >= 0 and i < remaining.size() and remaining[i] > 0


## Take from instance i. Returns how many items were gathered (0 if depleted).
func harvest(i: int, bonus := 1) -> int:
	if not is_available(i):
		return 0
	remaining[i] -= 1
	if remaining[i] <= 0:
		_set_visible(i, false)
		regrow_at[i] = _time + regrow_time * (1.6 if Game.is_dry_season() else 1.0)
	return amount * bonus


func nearest(pos: Vector3, max_dist := 100.0) -> int:
	var best := -1
	var best_d := max_dist * max_dist
	for i in transforms.size():
		if remaining[i] <= 0:
			continue
		var d := transforms[i].origin.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _set_visible(i: int, on: bool) -> void:
	var mmis: Array = _chunk_mmis[i]
	for k in mmis.size():
		var t: Transform3D = Transform3D(Basis.IDENTITY, -_chunk_center[i]) * transforms[i] * parts[k].offset
		if not on:
			t = t.scaled_local(Vector3.ZERO)
		mmis[k].multimesh.set_instance_transform(_chunk_local[i], t)
	if body:
		body.shape_owner_set_disabled(_owners[i], not on)


func _process(delta: float) -> void:
	if not gatherable:
		set_process(false)
		return
	_time += delta * Game.time_scale
	_check -= delta
	if _check > 0.0:
		return
	_check = 5.0
	for i in transforms.size():
		if remaining[i] <= 0 and _time >= regrow_at[i]:
			remaining[i] = harvests
			_set_visible(i, true)
