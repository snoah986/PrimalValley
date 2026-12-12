class_name Campfire
extends Structure
## Burns wood. While lit: light, cooking, scares predators and herbivores, calms fear.

const MAX_FUEL := 600.0   # seconds of burning

var fuel := MAX_FUEL
var lit := true
var light: OmniLight3D
var flame: MeshInstance3D
var crackle: AudioStreamPlayer3D
var _t := 0.0


func _build() -> void:
	kind = "campfire"
	Game.complete("first_fire")
	var stone := SphereMesh.new()
	stone.radius = 0.18
	stone.height = 0.25
	for i in 8:
		var a := TAU * i / 8.0
		_mesh(stone, Vector3(cos(a) * 0.7, 0.08, sin(a) * 0.7), Color(0.45, 0.43, 0.4))
	var log_mesh := Creature.box(Vector3(0.15, 0.15, 1.1))
	_mesh(log_mesh, Vector3(0, 0.12, 0), Color(0.35, 0.24, 0.15), Vector3(0, 0.7, 0))
	_mesh(log_mesh, Vector3(0, 0.2, 0), Color(0.35, 0.24, 0.15), Vector3(0, -0.7, 0))
	flame = _mesh(Creature.cone(0.35, 0.0, 0.9), Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.15), Vector3.ZERO, true)
	light = OmniLight3D.new()
	light.position = Vector3(0, 1.0, 0)
	light.light_color = Color(1.0, 0.6, 0.3)
	light.omni_range = 16.0
	light.light_energy = 2.0
	light.shadow_enabled = false
	add_child(light)
	if Sfx.sounds.has("fire") and Sfx.is_loop("fire"):
		crackle = AudioStreamPlayer3D.new()
		crackle.stream = Sfx.sounds["fire"]
		crackle.max_distance = 28.0
		crackle.unit_size = 4.0
		crackle.volume_db = -4.0
		crackle.position = Vector3(0, 0.5, 0)
		add_child(crackle)
		crackle.play()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.8
	cyl.height = 0.4
	cs.shape = cyl
	cs.position = Vector3(0, 0.2, 0)
	add_child(cs)


func add_fuel(amount := 120.0) -> void:
	fuel = minf(fuel + amount, MAX_FUEL)


func _process(delta: float) -> void:
	var rain_mult := 1.0
	if Game.rain > 0.05 and Game.nearest_structure("shelter", global_position, 4.0) == null:
		rain_mult += Game.rain * 2.0   # rain puts out fires that aren't under a shelter
	fuel = maxf(fuel - delta * Game.time_scale * rain_mult, 0.0)
	lit = fuel > 0.0
	flame.visible = lit
	light.visible = lit
	if crackle != null and crackle.playing != lit:
		crackle.playing = lit
	if lit:
		_t += delta
		var flick := 0.85 + 0.15 * sin(_t * 13.0) * sin(_t * 7.3)
		light.light_energy = 2.0 * flick * clampf(fuel / 60.0, 0.3, 1.0)
		flame.scale = Vector3(1.0, flick, 1.0) * clampf(fuel / 120.0, 0.4, 1.0)


func prompt(p: Node) -> String:
	if not lit:
		return "E: relight fire (1 wood)" if p.inventory.get("wood", 0) > 0 else "Fire is out - bring wood"
	# A low fire gets wood first, even if you carry meat; cooking can wait.
	if fuel < MAX_FUEL * 0.6 and p.inventory.get("wood", 0) > 0:
		return "E: add wood (fuel %d%%)" % int(100.0 * fuel / MAX_FUEL)
	if p.inventory.get("raw_meat", 0) > 0:
		return "E: cook meat (%d raw)" % p.inventory.raw_meat
	return "Campfire (fuel %d%%)" % int(100.0 * fuel / MAX_FUEL)


func interact(p: Node) -> void:
	if lit and fuel < MAX_FUEL * 0.6 and p.inventory.get("wood", 0) > 0:
		p.inventory.wood -= 1
		add_fuel()
		Game.notify("Added wood to the fire.")
	elif lit and p.inventory.get("raw_meat", 0) > 0:
		p.inventory.raw_meat -= 1
		p.inventory["cooked_meat"] = p.inventory.get("cooked_meat", 0) + 1
		Sfx.play_at("eat", global_position, -6.0, 0.6)
		Game.notify("Cooked 1 meat.")
	elif p.inventory.get("wood", 0) > 0 and fuel < MAX_FUEL * 0.95:
		p.inventory.wood -= 1
		add_fuel()
		Game.notify("Added wood to the fire.")
