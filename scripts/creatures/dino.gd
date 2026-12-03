class_name Dino
extends Creature
## Dinosaur AI: a simple state machine driven by senses (sight cone, hearing, smell on the wind).
## Herbivores graze in herds and flee (or charge, if defensive). Predators get hungry, then
## stalk, chase and attack prey - including each other, the player and the tribe.
## Packs share a target and flank. Territorial species defend their nest or lair.

enum S { IDLE, WANDER, GRAZE, ALERT, FLEE, STALK, CHASE, ATTACK, DEFEND, EAT, RETURN, SLEEP, REST }
const STATE_NAMES := ["idle", "wander", "graze", "alert", "flee", "stalk", "chase", "attack", "defend", "eat", "return", "sleep", "rest"]

var species: Species
var state := S.IDLE
var state_time := 0.0
var state_duration := 3.0
var move_target := Vector3.ZERO
var home := Vector3.ZERO
var has_nest := false
var group: Array = []          # shared by all herd / pack members; group[0] leads
var target: Node3D = null
var target_pos := Vector3.ZERO
var lost_time := 0.0
var hunger := 0.0
var stamina := 1.0
var attack_timer := 0.0
var sense_timer := 0.0
var call_timer := 0.0
var flank_angle := 0.0
var perceived: Array = []      # [{c, how, d}]
var _alert_pos := Vector3.ZERO


func setup(sp: Species, home_pos: Vector3, herd: Array, nest := false) -> void:
	species = sp
	kind = "dino"
	display_name = sp.display_name
	diet = sp.diet
	size = sp.length
	max_health = sp.max_health
	health = max_health
	home = home_pos
	has_nest = nest
	group = herd
	group.append(self)
	hunger = randf_range(0.0, 0.3)
	heading = randf() * TAU
	_walk_ref = sp.walk_speed
	accel_rate = clampf(24.0 / sp.length, 2.5, 10.0)   # big animals are slow to get going
	var idx := group.size() - 1
	flank_angle = 0.0 if idx == 0 else (1.0 if idx % 2 == 1 else -1.0) * (0.9 + 0.4 * float(idx / 2))
	name = "%s_%d" % [sp.display_name, randi() % 10000]


func _ready() -> void:
	super._ready()
	if build_model(species):
		build_hitbox(species.length, species.hip_height, species.quadruped)
	else:
		build_dino_body(species.length, species.hip_height, species.quadruped, species.color.lerp(Color(randf(), randf(), randf()), 0.06), species.horns, species.crest, diet == "carnivore", species.plates)
	_change(S.IDLE, randf_range(1.0, 4.0))


func leader() -> Dino:
	for m in group:
		if is_instance_valid(m) and m.alive:
			return m
	return self


func is_leader() -> bool:
	return leader() == self


func state_name() -> String:
	return STATE_NAMES[state]


func _change(s: S, duration := 3.0) -> void:
	state = s
	state_time = 0.0
	state_duration = duration


# --- main loop -----------------------------------------------------------------

func tick(dt: float) -> void:
	state_time += dt
	attack_timer -= dt
	call_timer -= dt
	hunger = minf(hunger + species.hunger_rate * dt, 1.0)
	if speed > species.walk_speed * 1.5:
		stamina = maxf(stamina - dt / species.stamina_time, 0.0)
	else:
		stamina = minf(stamina + dt / (species.stamina_time * 1.5), 1.0)
	noise = clampf(speed / species.run_speed, 0.1, 1.0)
	sense_timer -= dt
	if sense_timer <= 0.0:
		sense_timer = 0.3 if is_near_player(80.0) else 1.0
		_sense()
		if diet == "herbivore":
			_think_herbivore()
		else:
			_think_carnivore()
	_act(dt)


# --- senses ------------------------------------------------------------------

func _sense() -> void:
	perceived.clear()
	var night := Game.is_night()
	var eye := global_position + Vector3.UP * (species.hip_height + size * 0.15)
	var fwd := forward()
	var cone := cos(deg_to_rad(species.sight_angle * 0.5))
	var max_r := maxf(species.sight_range * 1.2, maxf(species.hearing_range, species.smell_range * 1.6))
	var space := get_world_3d().direct_space_state
	for c in Game.creatures:
		if c == self or not is_instance_valid(c) or not c.alive:
			continue
		if c is Dino and group.has(c):
			continue
		var to: Vector3 = c.global_position - global_position
		var d := to.length()
		if d > max_r:
			continue
		var how := ""
		var sr := species.sight_range
		if night:
			sr *= 0.45 if diet == "herbivore" else 0.75
		if night and c.has_method("torch_lit") and c.torch_lit():
			sr = species.sight_range * 1.2   # a torch in the dark is easy to spot
		if c.crouching:
			sr *= 0.6
		if d < sr:
			var flat := Vector3(to.x, 0.0, to.z).normalized()
			if d < 5.0 or fwd.dot(flat) > cone:
				var q := PhysicsRayQueryParameters3D.create(eye, c.global_position + Vector3.UP * minf(c.size * 0.4, 1.5), Game.L_WORLD)
				if space.intersect_ray(q).is_empty():
					how = "sight"
		if how == "" and d < species.hearing_range * float(c.noise) * (1.0 - 0.45 * Game.rain):
			how = "hearing"
		var smell := species.smell_range * (1.0 - 0.6 * Game.rain) * (1.6 if c.get("bleeding") else 1.0)
		if how == "" and d < smell:
			var from_c := Vector3(-to.x, 0.0, -to.z).normalized()
			if from_c.dot(Game.wind_dir) > 0.5:
				how = "smell"
		if how != "":
			perceived.append({"c": c, "how": how, "d": d})


func _perceives(c: Node) -> bool:
	for p in perceived:
		if p.c == c:
			return true
	return false


func on_noise(pos: Vector3, loudness: float, source: Node) -> void:
	if not alive:
		return
	var d := global_position.distance_to(pos)
	if d > species.hearing_range * loudness * 1.5:
		return
	if diet == "carnivore" and hunger > 0.4 and source != null and _is_prey(source) and state in [S.IDLE, S.WANDER, S.REST, S.SLEEP]:
		# a scream gives away a meal
		target = source
		target_pos = pos
		lost_time = 0.0
		_change(S.STALK, 20.0)
	elif state in [S.IDLE, S.WANDER, S.GRAZE, S.SLEEP]:
		_alert_pos = pos
		_change(S.ALERT, randf_range(2.0, 4.0))


func on_damaged(from: Node) -> void:
	if from == null or not is_instance_valid(from) or not from.alive:
		return
	if diet == "herbivore":
		if species.defensive:
			_set_target(from)
			_change(S.DEFEND, 12.0)
		else:
			_flee(from)
			_alert_group(from)
	else:
		if from.size < size * 1.6:
			_set_target(from)
			_change(S.CHASE, 20.0)
			_call()
			for m in group:   # the pack joins in
				if is_instance_valid(m) and m != self and m.alive and m.state != S.EAT:
					m._set_target(from)
					m._change(S.CHASE, 20.0)
		else:
			_flee(from)


# --- classification ----------------------------------------------------------

func _is_threat(c: Node) -> bool:
	if c is Dino:
		if diet == "herbivore":
			return c.diet == "carnivore" and c.size > size * 0.25
		return c.diet == "carnivore" and c.size > size * 1.6
	return diet == "herbivore"   # humans worry herbivores (depending on distance)


func _is_prey(c: Node) -> bool:
	if diet != "carnivore" or c == null or not is_instance_valid(c) or not c.alive:
		return false
	if c.kind == "human":
		return true
	if c is Dino:
		if c.species == species:
			return false
		if c.size > species.prey_max_length:
			return false
		if c.diet == "carnivore" and c.size >= size * 0.6:
			return false
		if c.species.defensive and c.size > size * 0.6 and not species.pack:
			return false
		return true
	return false


func _set_target(c: Node) -> void:
	target = c
	target_pos = c.global_position
	lost_time = 0.0


func _flee(from: Node) -> void:
	_set_target(from)
	if state != S.FLEE:
		_change(S.FLEE, 8.0)
		if call_timer <= 0.0 and diet == "herbivore":
			_call()
	else:
		state_time = 0.0


func _alert_group(threat: Node) -> void:
	for m in group:
		if is_instance_valid(m) and m != self and m.alive and m.state != S.FLEE and m.state != S.DEFEND:
			if m.species.defensive and threat.size < m.size * 1.6:
				m._set_target(threat)
				m._change(S.DEFEND, 10.0)
			else:
				m._flee(threat)


func _call() -> void:
	call_timer = 8.0
	_open_jaw(1.5)
	play_action("roar")
	var vol := 6.0 if size > 8.0 else 0.0
	Sfx.play_at(species.call_sound, global_position + Vector3.UP * species.hip_height, vol, randf_range(0.9, 1.1) * clampf(10.0 / size, 0.6, 1.6), 60.0 + size * 15.0)
	Game.emit_noise(global_position, 1.0, self)
	if size >= 10.0 and is_near_player(90.0):
		Game.player.add_shake(0.25)


# --- herbivore brain ---------------------------------------------------------

func _think_herbivore() -> void:
	var threat: Node = null
	var threat_d := INF
	for p in perceived:
		var c: Node = p.c
		if not _is_threat(c):
			continue
		var d: float = p.d
		if c is Dino:
			# Prey tolerates a predator at a distance unless it is hunting.
			var flight := 15.0 + 20.0 * species.skittish
			if c.state == S.CHASE or c.state == S.ATTACK:
				flight = 55.0
			elif c.state == S.STALK:
				flight = 22.0 + 18.0 * species.skittish
			if d > flight and c != last_attacker:
				continue
		if c.kind == "human":
			var scare := 6.0 + 30.0 * species.skittish
			if c.crouching:
				scare *= 0.5
			if c == last_attacker:
				scare = 60.0
			if d > scare:
				continue
		if d < threat_d:
			threat = c
			threat_d = d
	if threat != null:
		if species.defensive and (threat_d < 15.0 or threat == last_attacker) and threat.size < size * 1.6:
			if state != S.DEFEND:
				_set_target(threat)
				_change(S.DEFEND, 10.0)
				_call()
		else:
			_flee(threat)
			_alert_group(threat)
		return
	# fire scares herbivores away
	if Game.fire_near(global_position, 14.0):
		move_target = global_position + (global_position - Game.camp_pos).normalized() * 25.0
		_change(S.WANDER, 8.0)
		return
	match state:
		S.FLEE:
			if state_time > state_duration:
				_change(S.ALERT, 3.0)
		S.DEFEND:
			if target == null or not is_instance_valid(target) or not target.alive or state_time > state_duration or flat_dist(home) > species.roam_radius * 1.5:
				_go_home()
		_:
			if has_nest and _nest_intruder():
				return
			if state_time > state_duration:
				_choose_calm()


func _nest_intruder() -> bool:
	for p in perceived:
		var c: Node = p.c
		if c.global_position.distance_to(home) < species.nest_radius and (c.kind == "human" or (c is Dino and c.species != species)):
			if c is Dino and c.size > size * 1.6:
				continue
			_set_target(c)
			_change(S.DEFEND, 12.0)
			_call()
			return true
	return false


func _choose_calm() -> void:
	if Game.is_night() and diet == "herbivore":
		move_target = _herd_spot(6.0)
		_change(S.SLEEP, randf_range(15.0, 30.0))
		return
	var r := randf()
	if r < 0.12 and is_leader():
		# go for a drink - the whole herd follows the leader
		var w: Vector3 = Game.terrain.nearest_water(global_position)
		if w.distance_to(global_position) < 140.0:
			home = w
			move_target = w
			_change(S.WANDER, 40.0)
			return
	if r < 0.45:
		_change(S.GRAZE, randf_range(5.0, 12.0))
	elif r < 0.85:
		move_target = _herd_spot(species.roam_radius * 0.25)
		_change(S.WANDER, 15.0)
	else:
		_change(S.IDLE, randf_range(2.0, 5.0))


## A spot near the herd leader (or home for leaders / loners).
func _herd_spot(radius: float) -> Vector3:
	var lead := leader()
	var center := home
	if lead != self:
		center = lead.global_position
	else:
		# leaders slowly drift the herd around its range
		home += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 12.0
		var anchor: Vector3 = get_meta("anchor", home)
		if home.distance_to(anchor) > species.roam_radius:
			home = anchor + (home - anchor).normalized() * species.roam_radius * 0.8
		center = home
	return valley_point(center, radius)


func _go_home() -> void:
	target = null
	move_target = home
	_change(S.RETURN, 30.0)


# --- carnivore brain -----------------------------------------------------------

func _think_carnivore() -> void:
	# bigger predators are dangerous
	for p in perceived:
		if p.c is Dino and _is_threat(p.c) and p.d < 40.0:
			_flee(p.c)
			return
	# defend the lair
	if species.territorial and state not in [S.CHASE, S.ATTACK, S.EAT] and _nest_intruder():
		return
	# follow the pack leader's hunt
	var lead := leader()
	if species.pack and lead != self and lead.target != null and is_instance_valid(lead.target) and lead.state in [S.STALK, S.CHASE, S.ATTACK]:
		if target != lead.target:
			_set_target(lead.target)
		if state != S.ATTACK and state != lead.state:
			_change(lead.state, 20.0)
		_update_hunt()
		return
	match state:
		S.STALK, S.CHASE, S.ATTACK, S.DEFEND:
			_update_hunt()
			return
		S.EAT:
			return
		S.FLEE:
			if state_time > state_duration:
				_change(S.IDLE, 3.0)
			return
		S.REST:
			if state_time < state_duration:
				return
	var hungry := hunger > 0.45
	if hungry:
		# scavenge first - it's free food
		var carcass := _nearest_carcass(90.0)
		if carcass != null:
			target = carcass
			_change(S.EAT, 60.0)
			return
		var prey := _choose_prey()
		if prey != null:
			_set_target(prey)
			var d := flat_dist(prey.global_position)
			if d > 22.0 and not species.pack or d > 30.0:
				_change(S.STALK, 30.0)
			else:
				_change(S.CHASE, 20.0)
				_call()
			return
	if state_time > state_duration:
		var r := randf()
		if r < 0.6:
			var center := home if lead == self else lead.global_position
			var radius := species.roam_radius if lead == self else 10.0
			if hungry and lead == self:
				radius *= 2.0   # prowl further afield when hungry
			move_target = valley_point(center, radius)
			_change(S.WANDER, 30.0)
		else:
			_change(S.IDLE, randf_range(3.0, 8.0))


func _choose_prey() -> Node:
	var best: Node = null
	var best_score := INF
	for p in perceived:
		var c: Node = p.c
		if not _is_prey(c):
			continue
		if Game.fire_near(c.global_position, 12.0) and hunger < 0.9:
			continue
		var score: float = p.d
		if c.kind == "human":
			score *= 0.8   # easy meat
		if c is Dino and c.species.defensive:
			score *= 2.0
		if score < best_score:
			best_score = score
			best = c
	return best


func _nearest_carcass(max_d: float) -> Creature:
	var best: Creature = null
	var best_d := max_d
	for c in Game.carcasses:
		if is_instance_valid(c) and c.meat_left > 0:
			var d := global_position.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best


func _update_hunt() -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		if target != null and is_instance_valid(target) and target is Dino and target.meat_left > 0:
			_change(S.EAT, 60.0)
			return
		target = null
		_change(S.IDLE, 2.0)
		return
	if _perceives(target):
		target_pos = target.global_position
		lost_time = 0.0
	else:
		lost_time += 0.3 if is_near_player(80.0) else 1.0
	var give_up := lost_time > 6.0
	if state == S.CHASE and stamina <= 0.0:
		give_up = true
	if target.kind == "human" and Game.fire_near(target.global_position, 10.0) and hunger < 0.9:
		give_up = true
	if size > 5.0 and Game.in_safe_zone(target.global_position):
		give_up = true
	if state == S.DEFEND and target.global_position.distance_to(home) > species.nest_radius * 1.8:
		give_up = true
	if give_up:
		target = null
		if state == S.DEFEND:
			_go_home()
		else:
			_change(S.REST, randf_range(6.0, 12.0))
		return
	var d := flat_dist(target_pos)
	if state == S.STALK:
		var prey_running: bool = target.speed > 3.0 if target is Creature else float(target.noise) > 0.7
		if d < 18.0 or (prey_running and d < 40.0) or state_time > state_duration:
			_change(S.CHASE, 20.0)
			if call_timer <= 0.0:
				_call()


# --- doing things --------------------------------------------------------------

func _act(dt: float) -> void:
	var sp := species
	match state:
		S.IDLE, S.GRAZE, S.ALERT, S.REST:
			stop(dt)
			if state == S.ALERT:
				face_point(_alert_pos, dt, sp.turn_speed)
		S.SLEEP:
			if flat_dist(move_target) > 2.0:
				move_toward_point(move_target, sp.walk_speed, dt, sp.turn_speed)
			else:
				stop(dt)
			if not Game.is_night() and state_time > 5.0:
				_change(S.IDLE, 2.0)
		S.WANDER, S.RETURN:
			var d := move_toward_point(move_target, sp.walk_speed, dt, sp.turn_speed)
			if d < 2.0 or blocked:
				state_duration = 0.0
				if state == S.RETURN:
					_change(S.IDLE, 3.0)
				elif blocked:
					move_target = global_position - forward() * 10.0 + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
		S.FLEE:
			var away: Vector3 = global_position - (target.global_position if target != null and is_instance_valid(target) else target_pos)
			away.y = 0.0
			if away.length() < 0.1:
				away = forward()
			var dir := away.normalized()
			if blocked:
				dir = dir.rotated(Vector3.UP, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0))
			var run := sp.run_speed if stamina > 0.0 else sp.walk_speed * 1.6
			move_toward_point(global_position + dir * 20.0, run, dt, sp.turn_speed * 1.5)
		S.STALK:
			move_toward_point(_flank_point(), sp.walk_speed * 0.8, dt, sp.turn_speed)
			noise = 0.15
		S.CHASE, S.DEFEND:
			var tp := _flank_point()
			var run := sp.run_speed if stamina > 0.0 else sp.walk_speed * 1.6
			if state == S.CHASE and state_time < 4.0 and diet == "carnivore":
				run *= 1.3   # ambush burst
			move_toward_point(tp, run, dt, sp.turn_speed * 1.3)
			if target != null and is_instance_valid(target) and flat_dist(target.global_position) < sp.attack_range + target.size * 0.25 + size * 0.15:
				_change(S.ATTACK, 20.0)
		S.ATTACK:
			_act_attack(dt)
		S.EAT:
			_act_eat(dt)


func _flank_point() -> Vector3:
	if target == null or not is_instance_valid(target):
		return target_pos
	var tp := target.global_position
	if not species.pack or flank_angle == 0.0:
		return tp
	var d := flat_dist(tp)
	var approach := (global_position - tp)
	approach.y = 0.0
	approach = approach.normalized()
	var lead := leader()
	if lead != self:
		approach = (lead.global_position - tp)
		approach.y = 0.0
		approach = approach.normalized()
	var offset := approach.rotated(Vector3.UP, flank_angle) * clampf((d - 5.0) / 20.0, 0.0, 1.0) * 14.0
	return tp + offset


func _act_attack(dt: float) -> void:
	if target == null or not is_instance_valid(target) or not target.alive:
		_update_hunt()
		return
	var reach: float = species.attack_range + target.size * 0.25 + size * 0.15
	var d := flat_dist(target.global_position)
	face_point(target.global_position, dt, species.turn_speed * 2.0)
	if d > reach + 1.5:
		move_toward_point(target.global_position, species.run_speed * 0.8, dt, species.turn_speed * 2.0)
		if d > reach + 4.0:
			_change(S.DEFEND if diet == "herbivore" else S.CHASE, 10.0)
		return
	stop(dt)
	if attack_timer <= 0.0:
		attack_timer = species.attack_cooldown * randf_range(0.85, 1.15)
		Sfx.play_at("hiss" if size < 5.0 else "growl", global_position + Vector3.UP, 0.0, randf_range(0.9, 1.1))
		Sfx.play_at("hit", target.global_position + Vector3.UP, -4.0)
		_open_jaw(0.5)
		play_action("attack")
		target.take_damage(species.attack_damage, self)
		if not target.alive and diet == "carnivore" and target is Dino:
			_change(S.EAT, 60.0)
		elif not target.alive:
			target = null
			hunger = maxf(hunger - 0.5, 0.0)
			_change(S.REST, 10.0)


func _act_eat(dt: float) -> void:
	if target == null or not is_instance_valid(target) or target.alive or target.meat_left <= 0:
		target = null
		_change(S.REST, 8.0)
		return
	var reach: float = 1.5 + size * 0.3 + target.size * 0.2
	if flat_dist(target.global_position) > reach:
		move_toward_point(target.global_position, species.walk_speed * 1.5, dt, species.turn_speed)
		if state_time > state_duration:
			_change(S.IDLE, 3.0)
		return
	stop(dt)
	hunger = maxf(hunger - 0.05 * dt, 0.0)
	if randf() < dt * 0.4:
		target.meat_left = maxi(target.meat_left - 1, 0)
	if hunger <= 0.02:
		target = null
		_change(S.REST, 20.0)


func die(killer: Node) -> void:
	group.erase(self)
	meat_left = species.meat
	super.die(killer)


func _open_jaw(t: float) -> void:
	jaw_open = 0.6
	get_tree().create_timer(t).timeout.connect(func(): jaw_open = 0.0)


## Which looping animation to show when standing still (models only).
func _anim_for_rest() -> String:
	match state:
		S.GRAZE, S.EAT:
			if Game.terrain != null and _roles.has("drink") and Game.terrain.is_near_water(global_position, 5.0):
				return _roles.drink
			return _roles.get("eat", _roles.get("idle", ""))
		S.SLEEP:
			if flat_dist(move_target) <= 2.0:
				return _roles.get("sleep", _roles.get("idle", ""))
	return _roles.get("idle", "")
