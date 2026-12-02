extends CharacterBody3D
## First-person player: movement, stamina, noise, gathering, combat, eating/drinking,
## building, and the interface the dinosaurs use to see/hear/hunt you.

@export var walk_speed := 4.0
@export var sprint_speed := 7.0
@export var crouch_speed := 2.0
@export var jump_velocity := 4.5
@export var mouse_sensitivity := 0.002

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const EYE_OFFSET := 0.15
const REACH := 3.5
const TOOLS := ["hands", "stone_axe", "spear", "flint_spear", "torch"]
const TOOL_DAMAGE := {"hands": 6.0, "stone_axe": 18.0, "spear": 28.0, "flint_spear": 40.0, "torch": 8.0}
const THROWN := {"spear": 45.0, "flint_spear": 70.0}
const TORCH_TIME := 300.0
const WATERSKIN_MAX := 5

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hand: Node3D = $Head/Camera3D/Hand
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var survival: Survival = $Survival
@onready var fear: Fear = $Fear

# What the dinosaurs see (same fields as Creature)
var kind := "human"
var display_name := "You"
var size := 1.8
var alive := true
var noise := 0.1
var diet := "omnivore"
var crouching := false
var speed := 0.0
var bleeding := false   # predators smell blood from further away

var inventory := {}
var equipped := "hands"
var prompt := ""
var build_mode := ""
var water := 0            # drinks in the waterskin
var torch_fuel := 0.0     # seconds left on the burning torch
var _torch_light: OmniLight3D
var _rain_fill := 0.0
var shake := 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _height := STAND_HEIGHT
var _bob := 0.0
var _noise_boost := 0.0
var _attack_cd := 0.0
var _look: Dictionary = {}
var _ghost: Node3D
var _ghost_ok := false
var _was_on_floor := true
var _t := 0.0


func _ready() -> void:
	Game.player = self
	Game.register(self)
	survival.died.connect(_on_died)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hand()


func _exit_tree() -> void:
	Game.unregister(self)


# --- input -----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not alive:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.ui_open:
		var sens := Settings.mouse_sensitivity * (0.35 if fear.freeze_time > 0.0 else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-event.relative.y * sens * (-1.0 if Settings.invert_y else 1.0))
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
		return
	if Game.ui_open:
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_tool(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_tool(1)
	if event.is_action_pressed("slot1"):
		equip("hands")
	elif event.is_action_pressed("slot2"):
		equip("stone_axe")
	elif event.is_action_pressed("slot3"):
		equip("spear")
	elif event.is_action_pressed("slot4"):
		equip("flint_spear")
	elif event.is_action_pressed("slot5"):
		equip("torch")
	elif event.is_action_pressed("drink"):
		drink_waterskin()
	elif event.is_action_pressed("bandage"):
		use_bandage()
	elif event.is_action_pressed("interact"):
		interact()
	elif event.is_action_pressed("eat"):
		eat_best()
	elif event.is_action_pressed("attack"):
		if build_mode != "":
			place_build()
		else:
			attack()
	elif event.is_action_pressed("throw"):
		if build_mode != "":
			cancel_build()
		else:
			throw_spear()


# --- movement ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	if not alive:
		return
	var can_act := not Game.ui_open
	crouching = can_act and Input.is_action_pressed("crouch")
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can_act else Vector2.ZERO
	var moving := input.length() > 0.1
	var hurt_leg := survival.leg > 0.0
	var sprinting := can_act and moving and not crouching and not hurt_leg and is_on_floor() and Input.is_action_pressed("sprint") and survival.stamina > 1.0
	if sprinting:
		survival.drain_stamina(14.0 * delta * (1.0 + fear.fear))

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif can_act and Input.is_action_just_pressed("jump") and not crouching and not hurt_leg and survival.use_stamina(8.0 * (1.0 + fear.fear)):
		velocity.y = jump_velocity

	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var spd := crouch_speed if crouching else (sprint_speed if sprinting else walk_speed)
	if fear.freeze_time > 0.0:
		spd *= 0.15
	if Game.terrain != null and Game.terrain.is_in_water(global_position):
		spd *= 0.6
	elif Game.terrain != null and Game.terrain.in_swamp(global_position):
		spd *= 0.75   # sucking mud
	if hurt_leg:
		spd *= 0.65
	var accel := 12.0 if is_on_floor() else 3.0
	velocity.x = lerpf(velocity.x, dir.x * spd, accel * delta)
	velocity.z = lerpf(velocity.z, dir.z * spd, accel * delta)
	var fall_speed := velocity.y
	move_and_slide()
	speed = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and not _was_on_floor and fall_speed < -6.0:
		_noise_boost = 0.6
		if fall_speed < -11.0:
			var dmg := (-fall_speed - 11.0) * 6.0
			take_damage(dmg, null)
			survival.injure(dmg, false, true)
	_was_on_floor = is_on_floor()

	# How loud are you? Dinosaurs hear you within (hearing range x noise).
	var n := 0.05
	if speed > 0.5:
		n = 0.15 if crouching else (1.0 if sprinting else 0.4)
	_noise_boost = maxf(_noise_boost - delta, 0.0)
	noise = clampf(maxf(n, _noise_boost) + fear.panic_noise(), 0.0, 1.0)

	bleeding = survival.bleeding > 0.0
	_update_torch(delta)
	# heavy rain slowly fills an open waterskin
	if Game.rain > 0.5 and inventory.get("waterskin", 0) > 0 and water < WATERSKIN_MAX:
		_rain_fill += delta
		if _rain_fill > 30.0:
			_rain_fill = 0.0
			water += 1
	_attack_cd -= delta
	_update_crouch(delta)
	_update_camera(delta)
	_update_look()
	if build_mode != "":
		_update_ghost()


func _update_crouch(delta: float) -> void:
	var target := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	if not crouching and _height < STAND_HEIGHT:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * _height,
			global_position + Vector3.UP * (STAND_HEIGHT + 0.1), Game.L_WORLD, [get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			target = _height
	_height = move_toward(_height, target, 4.0 * delta)
	(collision.shape as CapsuleShape3D).height = _height
	collision.position.y = _height / 2.0
	head.position.y = _height - EYE_OFFSET


func _update_camera(delta: float) -> void:
	if is_on_floor() and speed > 0.5:
		_bob += delta * speed * 2.2
	else:
		_bob = lerpf(_bob, round(_bob / PI) * PI, 10.0 * delta)
	camera.position.y = sin(_bob) * 0.04
	camera.position.x = cos(_bob * 0.5) * 0.03
	# Shake from footsteps / roars, trembling and sway from fear.
	shake = move_toward(shake, 0.0, delta * 1.2)
	var f := fear.fear
	var tremble := (0.004 + f * 0.006) if fear.freeze_time > 0.0 else 0.0
	var s := shake * shake
	camera.h_offset = randf_range(-1, 1) * (s * 0.12 + tremble)
	camera.v_offset = randf_range(-1, 1) * (s * 0.12 + tremble)
	camera.rotation = Vector3(sin(_t * 1.7) * f * 0.012, sin(_t * 1.13) * f * 0.012, randf_range(-1, 1) * s * 0.02)
	# fear narrows your view slightly
	camera.fov = lerpf(camera.fov, Settings.fov - f * 8.0, 2.0 * delta)


func add_shake(amount: float) -> void:
	shake = clampf(shake + amount, 0.0, 1.2)


# --- looking at things / prompts ------------------------------------------------

func _update_look() -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD | Game.L_CREATURE | Game.L_GATHER, [get_rid()])
	_look = get_world_3d().direct_space_state.intersect_ray(q)
	prompt = _prompt_for(_look)


func _prompt_for(hit: Dictionary) -> String:
	if build_mode != "":
		return "Left click: place %s   Right click: cancel" % Recipes.RECIPES[build_mode].name
	if not hit.is_empty():
		var c: Object = hit.collider
		if c.has_meta("field"):
			var f: ResourceField = c.get_meta("field")
			return "E: gather %s" % Recipes.ITEM_NAMES.get(f.item, f.item)
		if c.has_meta("pickup"):
			return "E: pick up %s" % Recipes.ITEM_NAMES.get(c.get_meta("pickup"), "spear").to_lower()
		if c is HumanNPC and c.alive:
			return ("E: change job (%s)" % c.job) if c.in_tribe else "E: recruit %s (give 2 food)" % c.display_name
		if c is Dino and not c.alive and c.meat_left > 0:
			return "E: butcher %s (%d meat left)" % [c.display_name, c.meat_left]
		if c is Structure:
			return c.prompt(self)
	if _can_drink(hit):
		if inventory.get("waterskin", 0) > 0 and water < WATERSKIN_MAX:
			return "E: drink and fill waterskin"
		return "E: drink"
	return ""


func _can_drink(hit: Dictionary) -> bool:
	var t: ValleyTerrain = Game.terrain
	if t == null:
		return false
	if not hit.is_empty() and hit.collider == t and t.is_in_water(hit.position + Vector3.UP * 0.2):
		return true
	return t.is_in_water(global_position + Vector3.UP * 0.3) or (t.is_near_water(global_position, 1.5) and camera.global_basis.z.y > 0.4)


# --- actions -------------------------------------------------------------------

func interact() -> void:
	var hit := _look
	if not hit.is_empty():
		var c: Object = hit.collider
		if c.has_meta("field"):
			var f: ResourceField = c.get_meta("field")
			_gather(f, f.index_from_shape(hit.shape))
			return
		if c.has_meta("pickup"):
			var it: String = c.get_meta("pickup")
			add_item(it, 1)
			c.get_parent().queue_free()
			if equipped == "hands":
				equip(it)
			return
		if c is HumanNPC and c.alive:
			if c.in_tribe:
				c.next_job()
				Game.notify("%s will now: %s" % [c.display_name, c.job])
			elif _take_food(2):
				c.recruit()
				Game.notify("%s joins your tribe!" % c.display_name)
			else:
				Game.notify("%s is hungry. Bring 2 food (berries or meat)." % c.display_name)
			return
		if c is Dino and not c.alive and c.meat_left > 0:
			var take := mini(c.meat_left, 2)
			c.meat_left -= take
			add_item("raw_meat", take)
			Sfx.play_ui("chop", -4.0, 0.8)
			if randf() < 0.5:
				add_item("hide", 1)
				Game.notify("+%d raw meat, +1 hide" % take)
			else:
				Game.notify("+%d raw meat" % take)
			return
		if c is Structure:
			c.interact(self)
			return
	if _can_drink(hit):
		survival.drink(25.0)
		Sfx.play_ui("drink", -4.0)
		_noise_boost = 0.3
		if inventory.get("waterskin", 0) > 0 and water < WATERSKIN_MAX:
			water = WATERSKIN_MAX
			Game.notify("Waterskin filled (%d drinks)." % water)


func _gather(f: ResourceField, i: int) -> void:
	if i < 0 or _attack_cd > 0.0:
		return
	_attack_cd = 0.5
	var bonus := 2 if equipped == "stone_axe" and f.kind in ["tree", "log", "tree_fern", "dead_tree"] else 1
	var got := f.harvest(i, bonus)
	if got > 0:
		add_item(f.item, got)
		Sfx.play_ui("chop" if f.kind in ["tree", "rock", "log", "tree_fern", "dead_tree", "bone"] else "eat", -6.0, randf_range(0.9, 1.1))
		_noise_boost = 0.45
		_swing()
		var msg := "+%d %s" % [got, Recipes.ITEM_NAMES.get(f.item, f.item)]
		if f.kind == "rock" and randf() < 0.35:
			add_item("flint", 1)
			msg += ", +1 flint!"
		Game.notify(msg)


func attack() -> void:
	if _attack_cd > 0.0 or not survival.use_stamina(6.0):
		return
	_attack_cd = 0.6
	_swing()
	_noise_boost = 0.5
	if _look.is_empty():
		Sfx.play_ui("whoosh", -8.0)
		return
	var c: Object = _look.collider
	if c is Creature and c.alive:
		c.take_damage(TOOL_DAMAGE[equipped], self)
	elif c.has_meta("field"):
		_attack_cd = 0.0
		var f: ResourceField = c.get_meta("field")
		_gather(f, f.index_from_shape(_look.shape))


func throw_spear() -> void:
	if not THROWN.has(equipped) or inventory.get(equipped, 0) <= 0 or _attack_cd > 0.0:
		return
	if not survival.use_stamina(10.0):
		return
	_attack_cd = 0.8
	var kind := equipped
	inventory[kind] -= 1
	var s := SpearProjectile.new()
	s.thrower = self
	s.item = kind
	s.damage = THROWN[kind]
	# fear makes your aim shaky
	var spread := deg_to_rad(fear.fear * 6.0)
	var dir := -camera.global_basis.z
	dir = dir.rotated(camera.global_basis.x, randf_range(-spread, spread)).rotated(Vector3.UP, randf_range(-spread, spread))
	s.velocity = dir * 28.0
	get_parent().add_child(s)
	s.global_position = camera.global_position + dir * 0.8
	Sfx.play_ui("whoosh", -2.0)
	_noise_boost = 0.5
	if inventory[kind] <= 0:
		equip("hands")


func eat_best() -> void:
	var foods := [["skewer", 60.0, 10.0], ["cooked_meat", 40.0, 5.0], ["berries", 10.0, 5.0], ["raw_meat", 15.0, 0.0]]
	for f in foods:
		if inventory.get(f[0], 0) > 0:
			inventory[f[0]] -= 1
			survival.eat(f[1], f[2])
			if f[0] == "raw_meat":
				survival.damage(4.0)
				Game.notify("Raw meat... your stomach turns. Cook it on a fire.")
			Sfx.play_ui("eat", -4.0)
			return
	if Game.nearest_structure("stockpile", global_position, 15.0) != null:
		var food := Game.take_food_from_storage()
		if food > 0.0:
			survival.eat(food)
			Sfx.play_ui("eat", -4.0)
			return
	Game.notify("You have nothing to eat.")


func _take_food(n: int) -> bool:
	var total := 0
	for f in ["berries", "cooked_meat", "raw_meat", "skewer"]:
		total += inventory.get(f, 0)
	if total < n:
		return false
	for f in ["berries", "raw_meat", "cooked_meat", "skewer"]:
		while n > 0 and inventory.get(f, 0) > 0:
			inventory[f] -= 1
			n -= 1
	return true


func add_item(item: String, n: int) -> void:
	inventory[item] = inventory.get(item, 0) + n


func near_stockpile() -> bool:
	return Game.nearest_structure("stockpile", global_position, 15.0) != null


func craft(id: String) -> void:
	var r: Dictionary = Recipes.RECIPES[id]
	if not Recipes.can_afford(id, inventory, near_stockpile()):
		Game.notify("Not enough materials for %s." % r.name)
		return
	if r.get("needs_fire", false) and not Game.fire_near(global_position, 4.0):
		Game.notify("%s needs a lit campfire right next to you." % r.name)
		return
	if r.type == "structure":
		start_build(id)
		return
	Recipes.spend(id, inventory, near_stockpile())
	add_item(id, 1)
	Game.notify("Crafted: %s" % r.name)
	if id in ["stone_axe", "spear", "flint_spear"]:
		Game.complete("first_tool")
	if r.type == "tool":
		equip(id)


# --- tools in hand -----------------------------------------------------------

func equip(tool: String) -> void:
	if tool != "hands" and inventory.get(tool, 0) <= 0:
		return
	equipped = tool
	_update_hand()


func _cycle_tool(step: int) -> void:
	var i := TOOLS.find(equipped)
	for k in TOOLS.size():
		i = (i + step + TOOLS.size()) % TOOLS.size()
		if TOOLS[i] == "hands" or inventory.get(TOOLS[i], 0) > 0:
			equip(TOOLS[i])
			return


func _update_hand() -> void:
	for ch in hand.get_children():
		ch.queue_free()
	_torch_light = null
	if equipped == "torch" and torch_fuel <= 0.0 and inventory.get("torch", 0) > 0:
		torch_fuel = TORCH_TIME
	var wood := Color(0.42, 0.3, 0.18)
	var skin := Color(0.78, 0.6, 0.48)
	var sleeve := Color(0.16, 0.2, 0.26)   # a modern jacket sleeve
	_hand_mesh(Creature.taper(0.055, 0.048, 0.42), Vector3(0.02, -0.03, 0.2), sleeve, Vector3(PI * 0.5, 0, 0))
	var fist := CapsuleMesh.new()
	fist.radius = 0.042
	fist.height = 0.13
	_hand_mesh(fist, Vector3(0, 0, -0.04), skin, Vector3(PI * 0.5, 0, 0.3))
	match equipped:
		"stone_axe":
			_hand_mesh(Creature.box(Vector3(0.035, 0.5, 0.035)), Vector3(0, 0.18, -0.05), wood, Vector3(0.25, 0, 0))
			_hand_mesh(Creature.box(Vector3(0.05, 0.11, 0.16)), Vector3(0, 0.4, -0.13), Color(0.45, 0.44, 0.42), Vector3(0.25, 0, 0))
		"spear", "flint_spear":
			_hand_mesh(Creature.box(Vector3(0.03, 0.03, 1.6)), Vector3(0, 0.02, -0.45), wood)
			var tip := Color(0.18, 0.18, 0.2) if equipped == "flint_spear" else Color(0.45, 0.44, 0.42)
			_hand_mesh(Creature.cone(0.045 if equipped == "flint_spear" else 0.04, 0.0, 0.24 if equipped == "flint_spear" else 0.18), Vector3(0, 0.02, -1.35), tip, Vector3(-PI / 2, 0, 0))
		"torch":
			_hand_mesh(Creature.taper(0.025, 0.035, 0.5), Vector3(0, 0.2, -0.05), wood, Vector3(0.2, 0, 0))
			_hand_mesh(Creature.taper(0.05, 0.04, 0.1), Vector3(0, 0.45, -0.1), Color(0.2, 0.15, 0.1), Vector3(0.2, 0, 0))
			var flame := MeshInstance3D.new()
			flame.mesh = Creature.cone(0.035, 0.0, 0.13)
			flame.position = Vector3(0, 0.56, -0.12)
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color(1.0, 0.6, 0.2)
			fm.emission_enabled = true
			fm.emission = Color(1.0, 0.55, 0.15)
			fm.emission_energy_multiplier = 4.0
			fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flame.material_override = fm
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hand.add_child(flame)
			_torch_light = OmniLight3D.new()
			_torch_light.position = Vector3(0, 0.7, -0.1)
			_torch_light.light_color = Color(1.0, 0.62, 0.32)
			_torch_light.omni_range = 14.0
			_torch_light.light_energy = 1.6
			_torch_light.shadow_enabled = false
			hand.add_child(_torch_light)


func _hand_mesh(mesh: Mesh, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = Creature.material_for(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.add_child(mi)


func _swing() -> void:
	var tw := create_tween()
	tw.tween_property(hand, "rotation:x", -0.9, 0.08)
	tw.tween_property(hand, "rotation:x", 0.0, 0.18)


# --- building -------------------------------------------------------------------

func start_build(id: String) -> void:
	cancel_build()
	build_mode = id
	_ghost = Node3D.new()
	var preview := MeshInstance3D.new()
	preview.mesh = Creature.box(Vector3(2.4, 0.15, 2.4) if id != "campfire" else Vector3(1.6, 0.15, 1.6))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 1.0, 0.4, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	preview.material_override = m
	_ghost.add_child(preview)
	get_parent().add_child(_ghost)
	Game.notify("Placing %s: left click to place, right click to cancel." % Recipes.RECIPES[id].name)


func cancel_build() -> void:
	build_mode = ""
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func _update_ghost() -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * 8.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_ghost_ok = not hit.is_empty() and hit.collider == Game.terrain and hit.normal.y > 0.8
	if not hit.is_empty():
		_ghost.global_position = hit.position
		_ghost.rotation.y = rotation.y
	_ghost.visible = not hit.is_empty()
	var mat: StandardMaterial3D = (_ghost.get_child(0) as MeshInstance3D).material_override
	mat.albedo_color = Color(0.3, 1.0, 0.4, 0.4) if _ghost_ok else Color(1.0, 0.3, 0.3, 0.4)


func place_build() -> void:
	if not _ghost_ok:
		Game.notify("Can't build there - find flat ground.")
		return
	var id := build_mode
	if not Recipes.can_afford(id, inventory, near_stockpile()):
		Game.notify("Not enough materials.")
		cancel_build()
		return
	Recipes.spend(id, inventory, near_stockpile())
	var s := Recipes.make_structure(id)
	s.position = _ghost.global_position
	s.rotation.y = rotation.y + PI
	get_parent().add_child(s)
	Sfx.play_ui("chop", -2.0, 0.7)
	cancel_build()


# --- being hunted ---------------------------------------------------------------

func take_damage(amount: float, from: Node) -> void:
	if not alive:
		return
	survival.damage(amount)
	add_shake(0.5)
	Sfx.play_ui("hit", 0.0, 0.8)
	if from != null:
		fear.add(0.25)
		survival.injure(amount, true)


func _on_died() -> void:
	alive = false
	cancel_build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.notify("You died.")
	Game.on_player_died()


func respawn_as(new_name: String, pos: Vector3) -> void:
	display_name = new_name
	global_position = pos
	velocity = Vector3.ZERO
	survival.reset()
	fear.reset()
	inventory.clear()
	water = 0
	torch_fuel = 0.0
	equip("hands")
	alive = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- torch, waterskin, bandage ------------------------------------------------------

func torch_lit() -> bool:
	return alive and equipped == "torch" and torch_fuel > 0.0


func _update_torch(delta: float) -> void:
	if equipped != "torch":
		return
	torch_fuel -= delta * (1.0 + Game.rain * 2.0)   # rain makes it sputter out faster
	if torch_fuel <= 0.0:
		inventory["torch"] = maxi(inventory.get("torch", 0) - 1, 0)
		if inventory.torch > 0:
			torch_fuel = TORCH_TIME
			Game.notify("Your torch burned out. You light a new one.")
		else:
			Game.notify("Your torch burned out.")
			equip("hands")
		return
	if _torch_light != null:
		_torch_light.light_energy = 1.6 * (0.85 + 0.15 * sin(_t * 13.0) * sin(_t * 7.7))


func drink_waterskin() -> void:
	if inventory.get("waterskin", 0) <= 0:
		Game.notify("You don't have a waterskin. Craft one (Tab).")
	elif water <= 0:
		Game.notify("Your waterskin is empty. Fill it at the river or a lake (E).")
	else:
		water -= 1
		survival.drink(20.0)
		Sfx.play_ui("drink", -4.0)


func use_bandage() -> void:
	if inventory.get("bandage", 0) <= 0:
		Game.notify("No bandages. Craft one from 3 fibre (Tab).")
	elif not survival.bandage():
		Game.notify("You don't need a bandage right now.")
	else:
		inventory.bandage -= 1
		Game.notify("Bandaged.")
		Sfx.play_ui("eat", -8.0, 1.4)
