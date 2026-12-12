class_name ValleyMap
extends Control
## The valley map (N). It is drawn from the real terrain at runtime, so it always
## matches the world. Landmarks show only after you find them. Your camp, your tribe
## and your position are always shown.

const PAD := 14.0
const TEX_W := 220
const TEX_H := 320
const X_MIN := -220.0
const X_MAX := 220.0
const Z_MIN := -320.0
const Z_MAX := 320.0

const C_DEEP := Color(0.16, 0.32, 0.45)
const C_WATER := Color(0.3, 0.54, 0.67)
const C_SAND := Color(0.61, 0.56, 0.43)
const C_GRASS := Color(0.37, 0.49, 0.24)
const C_FOREST := Color(0.21, 0.31, 0.17)
const C_ROCK := Color(0.48, 0.46, 0.42)
const C_MIRE := Color(0.32, 0.29, 0.19)

var _tex: ImageTexture
var _timer := 0.0
var _scale := 1.0
var _origin := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(520, 560)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_texture()
	queue_redraw()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.3
		queue_redraw()


# --- the drawn terrain ------------------------------------------------------------

func _build_texture() -> void:
	var t: ValleyTerrain = Game.terrain
	if t == null:
		return
	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
	for py in TEX_H:
		var z := lerpf(Z_MIN, Z_MAX, (py + 0.5) / TEX_H)
		var wl := t.water_level(z)
		for px in TEX_W:
			var x := lerpf(X_MIN, X_MAX, (px + 0.5) / TEX_W)
			img.set_pixel(px, py, _ground_color(t, x, z, wl))
	_tex = ImageTexture.create_from_image(img)


func _ground_color(t: ValleyTerrain, x: float, z: float, wl: float) -> Color:
	var h := t.get_height(x, z)
	var pos := Vector3(x, 0.0, z)
	var river := t.distance_to_river(pos) < ValleyTerrain.RIVER_HALF_WIDTH + 2.0 and h < wl
	var still := false
	var level := wl
	for b in t.water_bodies:
		if Vector2(x - b.pos.x, z - b.pos.z).length() < float(b.radius):
			still = true
			level = float(b.level)
			break
	if still and h < level:
		return C_DEEP if h < level - 1.6 else C_WATER
	if h < wl + 0.35 or (still and h < level + 0.35):
		return C_SAND
	if river:
		return C_WATER
	if t.in_swamp(pos):
		return C_MIRE
	if h > wl + 24.0:
		return C_ROCK
	if z < ValleyTerrain.FOREST_Z:
		return C_FOREST
	return C_GRASS


func _to_map(p: Vector3) -> Vector2:
	return _origin + Vector2((p.x - X_MIN) * _scale, (p.z - Z_MIN) * _scale)


# --- the screen -------------------------------------------------------------------

func _draw() -> void:
	if Game.terrain == null:
		return
	var area := Rect2(Vector2(PAD, PAD), size - Vector2(PAD, PAD) * 2.0)
	var world := Vector2(X_MAX - X_MIN, Z_MAX - Z_MIN)
	_scale = minf(area.size.x / world.x, area.size.y / world.y)
	_origin = area.position + (area.size - world * _scale) * 0.5
	var rect := Rect2(_origin, world * _scale)
	draw_rect(rect, Color(0.09, 0.08, 0.06), true)
	if _tex != null:
		draw_texture_rect(_tex, rect, false)
	draw_rect(rect, Color(0.82, 0.72, 0.5, 0.55), false, 2.0)
	_north(rect)
	_caves()
	_landmarks()
	_camp()
	_tribe()
	_player()
	_legend(rect)


func _north(rect: Rect2) -> void:
	var at := rect.position + Vector2(rect.size.x - 22.0, 30.0)
	draw_line(at, at + Vector2(0, 26), Color(1, 1, 1, 0.7), 2.0)
	draw_colored_polygon(PackedVector2Array([at, at + Vector2(-5, 8), at + Vector2(5, 8)]), Color(1, 1, 1, 0.9))
	_label(at + Vector2(-6, 46), "N", Color(1, 1, 1, 0.9), 16)


func _caves() -> void:
	for c in Game.terrain.caves:
		var p := _to_map(c.mouth)
		draw_circle(p, 4.0, Color(0.12, 0.1, 0.08))
		draw_arc(p, 4.0, 0.0, TAU, 12, Color(0.85, 0.8, 0.65, 0.7), 1.0)
		_label(p + Vector2(6, -5), "cave", Color(0.9, 0.85, 0.7, 0.8), 12)


func _landmarks() -> void:
	for key in Game.terrain.landmarks:
		if not Game.landmarks_found.has(key):
			continue
		var lm: Dictionary = Game.terrain.landmarks[key]
		var p := _to_map(lm.pos)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6), p + Vector2(6, 0), p + Vector2(0, 6), p + Vector2(-6, 0)]), Color(1.0, 0.85, 0.35))
		_label(p + Vector2(9, 5), String(lm.name), Color(1.0, 0.92, 0.7), 13)


func _camp() -> void:
	if not Game.has_camp:
		return
	var p := _to_map(Game.camp_pos)
	draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.55, 0.2))
	draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.5), false, 1.0)
	_label(p + Vector2(8, 5), "Camp", Color(1.0, 0.75, 0.45), 13)


func _tribe() -> void:
	for m in Game.tribe:
		if not is_instance_valid(m) or not m.alive:
			continue
		draw_circle(_to_map(m.global_position), 3.5, Color(0.55, 0.85, 1.0))


func _player() -> void:
	var p = Game.player
	if p == null or not p.alive:
		return
	var at := _to_map(p.global_position)
	var fwd: Vector3 = -p.camera.global_basis.z
	var dir := Vector2(fwd.x, fwd.z)
	if dir.length() < 0.01:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var tri := PackedVector2Array([at + dir * 9.0, at - dir * 5.0 + side * 5.0, at - dir * 5.0 - side * 5.0])
	draw_colored_polygon(tri, Color(1, 1, 1))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.7), 1.0)


func _legend(rect: Rect2) -> void:
	var at := rect.position + Vector2(10, rect.size.y - 30.0)
	var parts := [["You", Color.WHITE], ["Camp", Color(1.0, 0.55, 0.2)], ["Tribe", Color(0.55, 0.85, 1.0)], ["Landmark", Color(1.0, 0.85, 0.35)]]
	var x := at.x
	for part in parts:
		draw_circle(Vector2(x + 4, at.y + 6), 4.0, part[1])
		_label(Vector2(x + 12, at.y + 12), part[0], Color(0.9, 0.9, 0.85, 0.95), 13)
		x += 16.0 + String(part[0]).length() * 7.5


func _label(pos: Vector2, text: String, color: Color, size_px: int) -> void:
	var font := get_theme_default_font()
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0, 0, 0, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
