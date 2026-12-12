class_name HumanNPC
extends Creature
## Another human. Wild ones wander near their spot until recruited (press E, costs 2 food).
## Tribe members do a job: Follow, Gather, Hunt, Guard, Build or Stay.
## Each has their own fear - when it gets too high they freeze, scream or scatter.

const JOBS := ["Follow", "Gather", "Hunt", "Guard", "Build", "Stay"]
const WALK := 2.6
const RUN := 6.0

var in_tribe := false
var job := "Follow"
var bravery := 1.0
var fear := 0.0
var panic := ""            # "", "freeze", "scream", "scatter"
var panic_time := 0.0
var panic_cooldown := 0.0
var threat: Node = null
var hunger := 100.0
var carrying := {}
var spot := Vector3.ZERO    # wild home spot / stay spot
var move_target := Vector3.ZERO
var work_field: ResourceField = null
var work_index := -1
var work_time := 0.0
var hunt_target: Node = null
var attack_timer := 0.0
var think_timer := 0.0
var fear_timer := 0.0
var build_site := Vector3.INF
var label: Label3D
var _wander_time := 0.0
var _color := Color(0.6, 0.45, 0.3)


func _init() -> void:
	kind = "human"
	diet = "omnivore"
	size = 1.8
	max_health = 100.0
	health = 100.0
	_hip = 0.9
	_walk_ref = WALK


func _ready() -> void:
	super._ready()
	if display_name == "Creature":   # not restored from a save
		display_name = Game.new_name()
	name = "Human_" + display_name
	bravery = randf_range(0.6, 1.4)
	heading = randf() * TAU
	_build_body()


func _build_body() -> void:
	visual = Node3D.new()
	add_child(visual)
	var skin := Color(randf_range(0.5, 0.78), randf_range(0.36, 0.55), randf_range(0.25, 0.38))
	var hairs := [Color(0.07, 0.06, 0.05), Color(0.2, 0.12, 0.06), Color(0.33, 0.21, 0.1), Color(0.55, 0.5, 0.44)]
	var hair: Color = hairs[randi() % hairs.size()]
	_color = Color(randf_range(0.3, 0.55), randf_range(0.25, 0.4), randf_range(0.15, 0.25))   # tunic
	var leather := Color(0.32, 0.22, 0.13)
	# torso, belt and shoulders
	_part(visual, ellipsoid(Vector3(0.42, 0.34, 0.3)), Vector3(0, 1.02, 0), _color.darkened(0.15))
	_part(visual, taper(0.24, 0.29, 0.55), Vector3(0, 1.33, 0), _color)
	_part(visual, box(Vector3(0.5, 0.08, 0.32)), Vector3(0, 1.06, 0), leather)
	for sx in [-1.0, 1.0]:
		_part(visual, ellipsoid(Vector3(0.2, 0.2, 0.22)), Vector3(sx * 0.25, 1.57, 0), _color)
	# neck, head, hair, nose and eyes
	_part(visual, taper(0.075, 0.07, 0.12), Vector3(0, 1.66, 0), skin)
	_part(visual, ellipsoid(Vector3(0.26, 0.3, 0.26)), Vector3(0, 1.78, 0), skin)
	_part(visual, ellipsoid(Vector3(0.27, 0.17, 0.28)), Vector3(0, 1.87, 0.01), hair)
	_part(visual, ellipsoid(Vector3(0.055, 0.05, 0.06)), Vector3(0, 1.76, -0.14), skin.darkened(0.12))
	for sx in [-1.0, 1.0]:
		_part(visual, ellipsoid(Vector3(0.045, 0.045, 0.03)), Vector3(sx * 0.065, 1.8, -0.125), Color(0.06, 0.05, 0.04))
	# legs: thigh swings at the hip, shin bends at the knee, feet stay flat
	for sx in [-1.0, 1.0]:
		var hip := Node3D.new()
		var knee := Node3D.new()
		hip.position = Vector3(sx * 0.11, 0.98, 0)
		visual.add_child(hip)
		_part(hip, taper(0.1, 0.075, 0.46), Vector3(0, -0.23, 0), _color.darkened(0.25))
		knee.position = Vector3(0, -0.46, 0)
		hip.add_child(knee)
		_part(knee, taper(0.07, 0.055, 0.44), Vector3(0, -0.22, 0), skin.darkened(0.08))
		_part(knee, box(Vector3(0.12, 0.09, 0.26)), Vector3(0, -0.46, -0.05), leather)
		_legs.append(hip)
		_knees.append(knee)
	# arms swing with the walk
	for sx in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		var elbow := Node3D.new()
		shoulder.position = Vector3(sx * 0.28, 1.54, 0)
		visual.add_child(shoulder)
		_part(shoulder, taper(0.065, 0.055, 0.36), Vector3(0, -0.18, 0), _color)
		elbow.position = Vector3(0, -0.36, 0)
		shoulder.add_child(elbow)
		_part(elbow, taper(0.05, 0.04, 0.34), Vector3(0, -0.17, 0), _color.darkened(0.12))
		_part(elbow, ellipsoid(Vector3(0.1, 0.12, 0.1)), Vector3(0, -0.37, 0), skin)
		_arms.append(shoulder)  
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.15, 0)
	label.font_size = 28
	label.pixel_size = 0.004
	label.outline_size = 6
	label.visibility_range_end = 18.0
	label.no_depth_test = false
	add_child(label)
	_update_label()


func _update_label() -> void:
	if label == null:
		return
	if not alive:
		label.text = ""
	elif in_tribe:
		label.text = "%s - %s%s" % [display_name, job, ("  (%s!)" % panic) if panic != "" else ""]
	else:
		label.text = "%s (stranger)\nE: recruit (2 food)" % display_name


func recruit() -> void:
	in_tribe = true
	job = "Follow"
	Game.tribe.append(self)
	Game.complete("first_recruit")
	if Game.tribe_size() >= 5:
		Game.complete("tribe_of_5")
	Game.tribe_changed.emit()
	_update_label()


func set_job(j: String) -> void:
	job = j
	work_index = -1
	hunt_target = null
	build_site = Vector3.INF
	if j == "Stay":
		spot = global_position
	_update_label()


func next_job() -> void:
	set_job(JOBS[(JOBS.find(job) + 1) % JOBS.size()])


# --- loop ------------------------------------------------------------------------

func tick(dt: float) -> void:
	attack_timer -= dt
	panic_cooldown -= dt
	fear_timer -= dt
	if fear_timer <= 0.0:
		fear_timer = 0.4
		_update_fear(0.4)
	if in_tribe:
		_needs(dt)
	noise = clampf(speed / RUN, 0.1, 1.0)
	if panic != "":
		_do_panic(dt)
		return
	if not in_tribe:
		_wild(dt)
		return
	match job:
		"Follow": _job_follow(dt)
		"Gather": _job_gather(dt)
		"Hunt": _job_hunt(dt)
		"Guard": _job_guard(dt)
		"Build": _job_build(dt)
		_: _job_stay(dt)


func _needs(dt: float) -> void:
	hunger -= dt * Game.time_scale * 100.0 / 2400.0
	if hunger < 40.0:
		var food := Game.take_food_from_storage()
		hunger += food
	if hunger <= 0.0:
		hunger = 0.0
		health -= 0.2 * dt * Game.time_scale
		if health <= 0.0:
			die(null)
	elif health < max_health and hunger > 50.0:
		health = minf(health + 0.3 * dt, max_health)


# --- fear and panic ------------------------------------------------------------

func _update_fear(dt: float) -> void:
	var target_fear := 0.0
	var worst: Node = null
	var worst_v := 0.0
	for c in Game.creatures:
		if not (c is Dino) or not c.alive:
			continue
		var d: float = global_position.distance_to(c.global_position)
		if d > 50.0:
			continue
		var danger: float = c.size / 12.0 if c.diet == "carnivore" else c.size / 30.0
		if c.target == self:
			danger *= 2.5
		var v: float = danger * (1.0 - d / 50.0)
		target_fear += v
		if v > worst_v:
			worst_v = v
			worst = c
	target_fear = clampf(target_fear / (bravery * (1.6 if job == "Guard" else 1.0)), 0.0, 1.0)
	if Game.fire_near(global_position, 10.0):
		target_fear *= 0.6
	if target_fear > fear:
		fear = move_toward(fear, target_fear, 1.5 * dt)
	else:
		fear = move_toward(fear, target_fear, 0.08 * dt)
	threat = worst
	if panic == "" and fear > 0.6 and panic_cooldown <= 0.0 and worst != null:
		var r := randf()
		if r < 0.35:
			_start_panic("freeze", randf_range(1.5, 3.0))
		elif r < 0.65:
			_start_panic("scream", 1.2)
			Sfx.play_at("scream", global_position + Vector3.UP * 1.6, 2.0, randf_range(0.9, 1.2), 90.0)
			Game.emit_noise(global_position, 1.0, self)
			for m in Game.tribe:   # panic spreads
				if m != self and is_instance_valid(m) and m.global_position.distance_to(global_position) < 25.0:
					m.fear = minf(m.fear + 0.2, 1.0)
		else:
			_start_panic("scatter", randf_range(4.0, 7.0))


func _start_panic(kind_: String, t: float) -> void:
	panic = kind_
	panic_time = t
	_update_label()


func _do_panic(dt: float) -> void:
	panic_time -= dt
	match panic:
		"freeze":
			stop(dt)
			visual.position.x = randf_range(-0.02, 0.02)   # trembling
		"scream":
			stop(dt)
			if threat != null and is_instance_valid(threat):
				face_point(threat.global_position, dt, 8.0)
		"scatter":
			var away: Vector3 = global_position - (threat.global_position if threat != null and is_instance_valid(threat) else global_position + forward())
			away.y = 0.0
			var dir: Vector3 = away.normalized() if away.length() > 0.1 else forward()
			if blocked:
				dir = dir.rotated(Vector3.UP, PI * 0.5)
			move_toward_point(global_position + dir * 15.0, RUN, dt, 6.0)
	if panic_time <= 0.0:
		if panic == "scream":
			_start_panic("scatter", randf_range(3.0, 5.0))
			return
		panic = ""
		visual.position.x = 0.0
		panic_cooldown = randf_range(6.0, 12.0)
		_update_label()


# --- behaviours ----------------------------------------------------------------

func _wild(dt: float) -> void:
	if threat != null and is_instance_valid(threat) and fear > 0.3:
		_start_panic("scatter", 4.0)
		return
	_wander_near(spot, 15.0, dt)


func _wander_near(center: Vector3, radius: float, dt: float) -> void:
	_wander_time -= dt
	if _wander_time <= 0.0 or blocked:
		_wander_time = randf_range(4.0, 10.0)
		var a := randf() * TAU
		move_target = center + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, radius)
	if flat_dist(move_target) > 1.0:
		move_toward_point(move_target, WALK * 0.6, dt, 5.0)
	else:
		stop(dt)


func _go(p: Vector3, dt: float, run := false) -> float:
	return move_toward_point(p, RUN if run else WALK, dt, 6.0)


func _job_follow(dt: float) -> void:
	var p: Node3D = Game.player
	if p == null or not p.alive:
		_job_stay(dt)
		return
	var d := flat_dist(p.global_position)
	if d > 5.0:
		var behind: Vector3 = p.global_position + (global_position - p.global_position).normalized() * 3.5
		_go(behind, dt, d > 14.0)
	else:
		stop(dt)
		_help_fight(dt, 12.0)


func _job_stay(dt: float) -> void:
	if spot == Vector3.ZERO:
		spot = global_position
	if flat_dist(spot) > 2.0:
		_go(spot, dt)
	else:
		stop(dt)


func _camp() -> Vector3:
	if Game.has_camp:
		return Game.camp_pos
	return Game.player.global_position if Game.player != null else global_position


func _drop_off_point() -> Vector3:
	var s := Game.nearest_structure("stockpile", global_position)
	return s.global_position if s != null else _camp()


func _carry_total() -> int:
	var n := 0
	for k in carrying:
		n += carrying[k]
	return n


func _deliver(dt: float) -> bool:
	## Walk back to camp and put things in storage. Returns true while busy.
	if _carry_total() == 0:
		return false
	if _go(_drop_off_point(), dt) < 3.0:
		for k in carrying:
			Game.storage_add(k, carrying[k])
		carrying.clear()
	return true


func _job_gather(dt: float) -> void:
	if not Game.has_camp:
		_job_follow(dt)
		return
	if _carry_total() >= 6:
		_deliver(dt)
		return
	if work_field == null or not work_field.is_available(work_index):
		_pick_gather_target()
		if work_index < 0:
			_wander_near(_camp(), 8.0, dt)
			return
	var p := work_field.position_of(work_index)
	if _go(p, dt) > 2.2:
		return
	stop(dt)
	face_point(p, dt, 6.0)
	work_time += dt
	if work_time > 3.0:
		work_time = 0.0
		var got := work_field.harvest(work_index)
		if got > 0:
			Sfx.play_at("chop", p + Vector3.UP, -6.0, randf_range(0.9, 1.1), 40.0)
			carrying[work_field.item] = carrying.get(work_field.item, 0) + got


func _pick_gather_target() -> void:
	# Collect whatever the camp has least of.
	var options := ["wood", "stone", "fiber", "berries"]
	options.sort_custom(func(a, b): return Game.camp_storage.get(a, 0) < Game.camp_storage.get(b, 0))
	var kinds := {"wood": "tree", "stone": "rock", "fiber": "fiber", "berries": "bush"}
	for item in options:
		var f: ResourceField = Game.fields.get(kinds[item])
		if f == null:
			continue
		var i := f.nearest(_camp(), 120.0)
		if i >= 0:
			work_field = f
			work_index = i
			return
	work_index = -1


func _job_hunt(dt: float) -> void:
	if _carry_total() > 0:
		_deliver(dt)
		return
	if hunt_target == null or not is_instance_valid(hunt_target):
		hunt_target = _find_prey()
		if hunt_target == null:
			_wander_near(_camp(), 20.0, dt)
			return
	var t: Creature = hunt_target
	if not t.alive:
		if t.meat_left <= 0:
			hunt_target = null
			return
		if _go(t.global_position, dt) < 2.5 + t.size * 0.3:
			var take := mini(t.meat_left, 6)
			t.meat_left -= take
			carrying["raw_meat"] = take
			hunt_target = null
		return
	if _danger_near(t.global_position, 25.0):
		hunt_target = null
		return
	var d := flat_dist(t.global_position)
	if d > 14.0:
		_go(t.global_position, dt, d < 40.0)
	else:
		stop(dt)
		face_point(t.global_position, dt, 8.0)
		_throw_at(t, 25.0)


func _find_prey() -> Node:
	var best: Node = null
	var best_d := 160.0
	for c in Game.creatures:
		if c is Dino and c.alive and c.diet == "herbivore" and c.size <= 5.0 and not _danger_near(c.global_position, 30.0):
			var d: float = c.global_position.distance_to(_camp())
			if d < best_d:
				best_d = d
				best = c
	# finish off carcasses we already made
	for c in Game.carcasses:
		if is_instance_valid(c) and c.meat_left > 0 and c.global_position.distance_to(_camp()) < 120.0 and c.last_attacker != null and is_instance_valid(c.last_attacker) and c.last_attacker.kind == "human":
			return c
	return best


func _throw_at(t: Node, damage: float) -> void:
	if attack_timer > 0.0:
		return
	attack_timer = 2.0
	Sfx.play_at("whoosh", global_position + Vector3.UP * 1.5, -4.0)
	var hit_chance := 0.7 - fear * 0.4
	if randf() < hit_chance:
		t.take_damage(damage, self)


func _help_fight(_dt: float, radius: float) -> void:
	# Followers and guards throw spears at small predators that come close.
	for c in Game.creatures:
		if c is Dino and c.alive and c.diet == "carnivore" and c.size <= 4.0 and flat_dist(c.global_position) < radius:
			_throw_at(c, 20.0)
			return


func _job_guard(dt: float) -> void:
	var camp := _camp()
	# drive off small predators near camp; warn about big ones
	for c in Game.creatures:
		if c is Dino and c.alive and c.diet == "carnivore" and c.global_position.distance_to(camp) < 35.0:
			if c.size <= 4.0:
				var d := flat_dist(c.global_position)
				if d > 10.0:
					_go(c.global_position, dt, true)
				else:
					stop(dt)
					face_point(c.global_position, dt, 8.0)
					_throw_at(c, 25.0)
				return
			elif panic_cooldown <= 0.0:
				panic_cooldown = 20.0
				Game.notify("%s: \"Big one coming! Hide!\"" % display_name)
				Sfx.play_at("scream", global_position + Vector3.UP * 1.6, 0.0, 0.8, 90.0)
	# keep the fire going
	var fire := Game.nearest_structure("campfire", camp, 40.0)
	if fire != null and fire.fuel < fire.MAX_FUEL * 0.3 and Game.camp_storage.get("wood", 0) > 0:
		if _go(fire.global_position, dt) < 2.5:
			Game.storage_take("wood", 1)
			fire.add_fuel()
		return
	_wander_near(camp, 12.0, dt)


func _job_build(dt: float) -> void:
	if not Game.has_camp:
		_job_follow(dt)
		return
	var camp := _camp()
	var fire := Game.nearest_structure("campfire", camp, 40.0)
	if fire != null and fire.fuel < fire.MAX_FUEL * 0.5 and Game.camp_storage.get("wood", 0) > 0:
		if _go(fire.global_position, dt) < 2.5:
			Game.storage_take("wood", 1)
			fire.add_fuel()
		return
	var want := ""
	if Game.count_structures("stockpile") == 0:
		want = "stockpile"
	elif Game.count_structures("shelter") * 2 < Game.tribe_size():
		want = "shelter"
	elif fire == null:
		want = "campfire"
	if want != "" and Recipes.can_afford_storage(want):
		if build_site == Vector3.INF:
			var a := randf() * TAU
			build_site = camp + Vector3(cos(a), 0, sin(a)) * randf_range(6.0, 11.0)
			build_site.y = Game.terrain.get_height(build_site.x, build_site.z)
		if _go(build_site, dt) < 2.0:
			stop(dt)
			work_time += dt
			if work_time > 6.0:
				work_time = 0.0
				Recipes.spend_storage(want)
				var s := Recipes.make_structure(want)
				get_parent().add_child(s)
				s.global_position = build_site
				s.rotation.y = randf() * TAU
				Game.notify("%s built a %s." % [display_name, Recipes.RECIPES[want].name])
				build_site = Vector3.INF
		return
	# nothing to build: gather wood and fiber
	_job_gather(dt)


func die(killer: Node) -> void:
	if not alive:
		return
	Sfx.play_at("scream", global_position + Vector3.UP * 1.5, 3.0, 0.9, 80.0)
	super.die(killer)
	_update_label()


## Is there a predator or a defensive giant (e.g. Triceratops) near this spot?
func _danger_near(pos: Vector3, r: float) -> bool:
	for c in Game.creatures:
		if c is Dino and c.alive and (c.diet == "carnivore" or c.species.defensive) and c.global_position.distance_to(pos) < r:
			return true
	return false
