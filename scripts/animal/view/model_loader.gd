class_name ModelLoader
extends RefCounted
## Loads a GLB model once and works out how to scale it, lift it so the feet touch
## the ground, which animation is for what, and how fast each was animated.
## Extracted from Creature so the Animal Life views can use the same rules.

static var _cache := {}


static func _rel_xf(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


## Returns {} when there is no usable model. Otherwise: scene, scale, lift, ref_speed.
static func info(model_path: String, length: float, roles := {}) -> Dictionary:
	var key := "%s|%.3f" % [model_path, length]
	if _cache.has(key):
		return _cache[key]
	var out := {}
	if model_path == "" or not ResourceLoader.exists(model_path):
		_cache[key] = out
		return out
	var scene: PackedScene = load(model_path)
	if scene == null:
		_cache[key] = out
		return out
	var inst := scene.instantiate()
	var box: Variant = null
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var xf := _rel_xf(sk, inst)
		for i in (sk as Skeleton3D).get_bone_count():
			var p: Vector3 = xf * (sk as Skeleton3D).get_bone_global_rest(i).origin
			box = AABB(p, Vector3.ZERO) if box == null else (box as AABB).expand(p)
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if box == null or players.is_empty():
		inst.free()
		_cache[key] = out
		return out
	var aabb: AABB = box
	var scl: float = length / maxf(aabb.size.x, aabb.size.z)
	out["scene"] = scene
	out["scale"] = scl
	out["lift"] = -aabb.position.y * scl
	var refs := {}
	var ap: AnimationPlayer = players[0]
	for role in roles:
		var an: String = roles[role]
		if an == "" or not ap.has_animation(an):
			continue
		var a := ap.get_animation(an)
		a.loop_mode = Animation.LOOP_LINEAR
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
	out["ref_speed"] = refs
	inst.free()
	_cache[key] = out
	return out


static func animation_names(model_path: String) -> PackedStringArray:
	var names := PackedStringArray()
	if model_path == "" or not ResourceLoader.exists(model_path):
		return names
	var scene: PackedScene = load(model_path)
	if scene == null:
		return names
	var inst := scene.instantiate()
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		for an in (ap as AnimationPlayer).get_animation_list():
			names.append(an)
	inst.free()
	return names
