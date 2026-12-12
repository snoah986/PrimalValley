class_name AIBrain
extends Brain
## The utility AI. Every think it senses the world, scores a small set of actions
## from its needs, personality, body condition and memory, and does the best one.
##
## A predator does not run in a straight line: it stalks through cover at a crouch
## and sprints only in the last stretch. It weighs its own health and stamina against
## the prey and breaks off when the cost rises. Hungry animals eat carcasses, herds
## stay together, and animals leave the sun or the rain.

const MOMENTUM := 0.1
const HUNT_GIVE_UP_S := 20.0
const STALK_RANGE := 12.0
const STALK_SPRINT_RANGE := 8.0
const COMMIT_VALUE := 0.5
const BREAK_OFF_VALUE := 0.45

var beliefs: Beliefs
var action := "wander"
var target_uid := 0
var role := "wild"          ## "wild" or "tribe"
var stalking := false

var _rng := RandomNumberGenerator.new()
var _wander := Vector3.ZERO
var _wander_timer := 0.0
var _threat_pos := Vector3.ZERO
var _threat_level := 0.0
var _hunt_time := 0.0
var _scan: Array[Dictionary] = []
var _scores := {}
var _cover_goal := Vector3.ZERO
var _has_cover := false


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value
	beliefs = Beliefs.new()


func think(agent: Agent, dt: float) -> Command:
	if Sim.world == null or agent.species == null:
		return Command.new()
	Perception.scan_into(agent, Sim.nearby(agent.body.pos, agent.species.sight_range), Sim.world, Game.rain, Game.wind_dir, _scan)
	beliefs.update(_scan, Sim.sim_time)
	beliefs.decay(Sim.sim_time)
	_update_threat(agent)
	_score(agent)
	_pick(agent)
	return _act(agent, dt)


# --- sensing -------------------------------------------------------------------

func _update_threat(agent: Agent) -> void:
	_threat_level = 0.0
	_threat_pos = Vector3.ZERO
	for uid in beliefs.agents:
		var b: Dictionary = beliefs.agents[uid]
		var ratio: float = float(b.mass) / maxf(agent.body.mass_kg, 1.0)
		var terror := float(b.get("terror", 0.0))
		if ratio < 1.6 and terror < 0.2:
			continue
		var dist: float = agent.body.pos.distance_to(b.pos)
		var level := clampf(maxf(terror, ratio * 0.06) * (1.0 - dist / 70.0) * float(b.certainty), 0.0, 1.0)
		if level > _threat_level:
			_threat_level = level
			_threat_pos = b.pos
	# A herd mate's alarm carries: one animal that bolts warns the others.
	var alarm: Dictionary = Sim.alarm_for(agent.species.id, agent.body.pos, 60.0)
	if not alarm.is_empty():
		_threat_level = maxf(_threat_level, float(alarm.level))
		_threat_pos = alarm.pos
	if agent.species.category == "herbivore":
		_threat_level *= 1.25


# --- scoring -------------------------------------------------------------------

func _score(agent: Agent) -> void:
	var n := agent.needs
	var sp := agent.species
	var t := agent.traits
	var meat := sp.eats.has("meat") and role != "tribe"
	var hour := Game.time_of_day
	var night := hour < 6.0 or hour > 20.0
	var cover_here := _cover_at(agent.body.pos)
	var shelter_need := 0.0
	if Game.rain > 0.3:
		shelter_need = (1.0 - cover_here) * 0.95
	elif hour > 10.5 and hour < 15.5:
		shelter_need = (1.0 - cover_here) * 0.9 * clampf(1.0 - sp.heat_tolerance / 45.0 + 0.3, 0.1, 1.0)
	_scores = {
		"flee": _threat_level * (1.45 - float(t.get("boldness", 0.5))),
		"drink": n.thirst * 1.25,
		"rest": (1.0 - n.energy) * 0.85 + (1.0 - n.stamina) * 0.35 + (0.45 if night else 0.0),
		"hunt": 0.0,
		"scavenge": 0.0,
		"graze": (n.hunger * 1.15) if (not meat and role != "tribe") else 0.0,
		"shade": shelter_need,
		"join": 0.0,
		"gather": 0.9 if (role == "tribe" and night) else 0.0,
		"wander": 0.18 + float(t.get("curiosity", 0.5)) * 0.12,
	}
	if meat:
		var prey := _best_prey(agent)
		if not prey.is_empty():
			var value := _fight_value(agent, prey)
			if value >= COMMIT_VALUE:
				_scores.hunt = clampf(n.hunger * 1.4, 0.0, 1.0) * value * (0.55 + 0.45 * float(t.get("aggression", 0.5)))
		var carcass := _best_carcass(agent)
		if not carcass.is_empty():
			_scores.scavenge = clampf(n.hunger * 1.3, 0.0, 1.0) * (0.6 + 0.4 * float(carcass.freshness))
	# Having found shade or shelter, stay in it.
	if cover_here > 0.35 and shelter_need > 0.0:
		_scores.rest = float(_scores.rest) + 0.35
	if sp.category == "herbivore":
		_scores.join = _herd_need(agent) * float(t.get("sociability", 0.5))
	elif role == "tribe":
		_scores.join = _herd_need(agent) * 0.5
	if n.hunger > 0.85 and meat and _scores.hunt == 0.0 and _scores.scavenge == 0.0:
		_scores.wander = maxf(_scores.wander, 0.3)   # a starving hunter keeps searching


func _herd_need(agent: Agent) -> float:
	var leader := _leader(agent)
	if leader.is_empty():
		return 0.4
	var d: float = agent.body.pos.distance_to(leader.pos)
	return clampf((d - 8.0) / 25.0, 0.0, 1.0) * 0.7


## How much a predator expects this fight to cost. 1 or more means a good hunt.
func _fight_value(agent: Agent, prey: Dictionary) -> float:
	var own := agent.needs.health * 0.45 + agent.needs.stamina * 0.35 + 0.2
	var ratio: float = float(prey.mass) / maxf(agent.body.mass_kg, 1.0)
	var power := ratio * 0.25 + float(prey.get("terror", 0.0)) * 0.35 + float(prey.get("damage", 10.0)) / 120.0
	var prey_cond := 0.4 + float(prey.get("health", 1.0)) * 0.6
	var value := own / maxf(power * prey_cond, 0.15)
	# A hurt animal does not pick a fight with something armed and healthy.
	if agent.needs.health < 0.6 and power > 0.55:
		return 0.0
	return clampf(value, 0.0, 1.5)


func _pick(agent: Agent) -> void:
	var best := "wander"
	var best_score := -1.0
	for k in _scores:
		if float(_scores[k]) > best_score:
			best_score = float(_scores[k])
			best = k
	if best == "flee" and _threat_level > 0.05:
		_leave_hunt()
		action = "flee"
		return
	var current := float(_scores.get(action, 0.0))
	if best != action and best_score < current + MOMENTUM:
		return
	if best == "hunt" and action != "hunt":
		action = "hunt"
		target_uid = 0
		stalking = true
		if Sim != null:
			Sim.ai_stats.hunts += 1
	elif best != "hunt":
		_leave_hunt()
	action = best


func _leave_hunt() -> void:
	if action == "hunt":
		var target: Agent = Sim.agents.get(target_uid)
		if target != null and is_instance_valid(target) and target.alive and Sim != null:
			Sim.ai_stats.failed += 1
	action = "wander" if action == "hunt" else action
	target_uid = 0
	_hunt_time = 0.0
	stalking = false


# --- doing ---------------------------------------------------------------------

func _act(agent: Agent, dt: float) -> Command:
	var c := Command.new()
	match action:
		"flee":
			var away := agent.body.pos - _threat_pos
			away.y = 0.0
			if away.length() < 0.1:
				away = -agent.body.forward()
			var dir := Vector2(away.x, away.z).normalized()
			# Run from danger, but not away from the herd.
			var mate := _leader(agent)
			if not mate.is_empty():
				var toward := Vector2(mate.pos.x - agent.body.pos.x, mate.pos.z - agent.body.pos.z)
				if toward.length() > 0.1:
					dir = (dir + toward.normalized() * 0.6).normalized()
			c.move = dir
			c.gait = Command.Gait.SPRINT if agent.needs.stamina > 0.2 else Command.Gait.RUN
			beliefs.remember("danger", _threat_pos, Sim.sim_time, 2.0)
			Sim.raise_alarm(agent.species.id, agent.body.pos)
		"hunt":
			_hunt_cmd(agent, c, dt)
		"scavenge":
			_scavenge_cmd(agent, c)
		"drink":
			_drink_cmd(agent, c)
		"graze":
			if agent.needs.hunger > 0.02:
				agent.needs.eat(0.004, agent.species.stomach_kg)
			c.gait = Command.Gait.STILL
		"rest":
			c.rest = true
			c.gait = Command.Gait.STILL
			if agent.needs.energy > 0.05:
				agent.needs.rest(dt)
		"shade":
			_shade_cmd(agent, c)
		"gather":
			_move_to(agent, c, agent.home, Command.Gait.WALK)
			if agent.body.pos.distance_to(agent.home) < 3.0:
				c.gait = Command.Gait.STILL
				c.rest = true
		"join":
			var mate := _leader(agent)
			if not mate.is_empty():
				var goal: Vector3 = mate.pos
				var side := Vector3(agent.uid % 7 - 3, 0.0, agent.uid % 5 - 2)
				_move_to(agent, c, goal + side, Command.Gait.TROT if agent.body.pos.distance_to(goal) > 12.0 else Command.Gait.WALK)
			else:
				_wander_cmd(agent, c, dt)
		_:
			_wander_cmd(agent, c, dt)
	return c


func _hunt_cmd(agent: Agent, c: Command, dt: float) -> void:
	var target: Agent = Sim.agents.get(target_uid)
	if target == null or not is_instance_valid(target) or not target.alive:
		var best := _best_prey(agent)
		if best.is_empty():
			_leave_hunt()
			action = "wander"
			return
		target_uid = int(best.uid)
		target = Sim.agents.get(target_uid)
	if target == null:
		_leave_hunt()
		return
	_hunt_time += dt
	var belief: Dictionary = beliefs.agents.get(target_uid, {})
	var value := _fight_value(agent, {
		"mass": target.body.mass_kg,
		"terror": target.species.terror_rating,
		"health": float(belief.get("health", target.needs.health)),
		"damage": _max_damage(target.species),
	})
	var to := target.body.pos - agent.body.pos
	to.y = 0.0
	var d := to.length()
	# Break off when the cost rises: hurt, out of breath, or a stronger target.
	if value < BREAK_OFF_VALUE or agent.needs.stamina < 0.15 or (_hunt_time > HUNT_GIVE_UP_S and d > 10.0) or agent.needs.health < 0.35:
		_leave_hunt()
		action = "wander"
		return
	if d > STALK_RANGE:
		# Stalk: walk in cover, crouched, and use the bush line rather than the road.
		stalking = true
		var dir := _cover_direction(agent, Vector2(to.x, to.z).normalized())
		c.move = dir
		c.gait = Command.Gait.SNEAK if d > 25.0 else Command.Gait.WALK
		c.stance = Command.Stance.LOW
	elif d > STALK_SPRINT_RANGE:
		stalking = true
		c.move = Vector2(to.x, to.z).normalized()
		c.gait = Command.Gait.RUN
		c.stance = Command.Stance.LOW
	else:
		stalking = false
		c.move = Vector2(to.x, to.z).normalized() if d > 0.1 else Vector2.ZERO
		c.gait = Command.Gait.SPRINT if agent.needs.stamina > 0.2 else Command.Gait.RUN
	if d <= 3.0:
		c.move = Vector2.ZERO
		c.action = Command.Act.HEAVY
		c.target_uid = target_uid


## Picks between closing on the prey and keeping to cover, so the approach is not a line.
func _cover_direction(agent: Agent, toward: Vector2) -> Vector2:
	var best := toward
	var best_score := -1.0
	for i in 6:
		var a := toward.angle() + (float(i) - 2.5) * 0.35
		var dir := Vector2(cos(a), sin(a))
		var p: Vector3 = agent.body.pos + Vector3(dir.x, 0.0, dir.y) * 6.0
		var cover := _cover_at(p)
		var align := dir.dot(toward)
		var score := cover * 0.7 + align * 0.5
		if score > best_score:
			best_score = score
			best = dir
	return best


func _scavenge_cmd(agent: Agent, c: Command) -> void:
	var carcass := _best_carcass_node(agent)
	if carcass == null or not is_instance_valid(carcass):
		action = "wander"
		return
	var pos: Vector3 = carcass.position
	var d: float = agent.body.pos.distance_to(pos)
	if d > 2.5:
		_move_to(agent, c, pos, Command.Gait.TROT if d > 10.0 else Command.Gait.WALK)
		return
	c.gait = Command.Gait.STILL
	var take: float = carcass.eat(1.0)
	if take > 0.0:
		agent.needs.eat(take, agent.species.stomach_kg)
		if Sim != null:
			Sim.ai_stats.carcass_kg += take


func _drink_cmd(agent: Agent, c: Command) -> void:
	var spot := beliefs.best_place("water", Sim.sim_time)
	var pos: Vector3 = spot.pos if not spot.is_empty() else Sim.world.nearest_water(agent.body.pos)
	if Sim.world.water_depth_at(agent.body.pos.x, agent.body.pos.z) > 0.1:
		c.gait = Command.Gait.STILL
		agent.needs.drink(0.05)
		beliefs.remember("water", agent.body.pos, Sim.sim_time, 1.0)
		return
	_move_to(agent, c, pos, Command.Gait.TROT)
	if agent.body.pos.distance_to(pos) < 2.5:
		c.gait = Command.Gait.WALK
		c.move = Vector2.ZERO


func _shade_cmd(agent: Agent, c: Command) -> void:
	if _cover_at(agent.body.pos) > 0.35:
		c.gait = Command.Gait.STILL
		c.rest = true
		agent.needs.rest(0.05)
		return
	if not _has_cover:
		_find_cover(agent)
	if _has_cover:
		_move_to(agent, c, _cover_goal, Command.Gait.TROT)


func _find_cover(agent: Agent) -> void:
	_has_cover = false
	var best := 0.0
	# Look at three rings, so a thin belt of bush is not missed between samples.
	for r in [12.0, 26.0, 42.0]:
		for i in 8:
			var a := TAU * float(i) / 8.0
			var p: Vector3 = agent.body.pos + Vector3(cos(a), 0.0, sin(a)) * r
			var cover := _cover_at(p)
			if cover > best:
				best = cover
				_cover_goal = p
	_has_cover = best > 0.15


func _cover_at(pos: Vector3) -> float:
	return Sim.world.cover_at(pos.x, pos.z) if Sim.world != null else 0.0


func _move_to(agent: Agent, c: Command, target: Vector3, gait: int) -> void:
	var to := target - agent.body.pos
	to.y = 0.0
	if to.length() > 0.1:
		c.move = Vector2(to.x, to.z).normalized()
	c.gait = gait


func _wander_cmd(agent: Agent, c: Command, dt: float) -> void:
	_wander_timer -= dt
	if _wander_timer <= 0.0 or agent.body.pos.distance_to(_wander) < 2.0:
		_wander_timer = _rng.randf_range(4.0, 11.0)
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(5.0, 30.0)
		_wander = agent.home + Vector3(cos(a) * r, 0.0, sin(a) * r)
	_move_to(agent, c, _wander, Command.Gait.WALK)


# --- choosing targets ----------------------------------------------------------

func _best_prey(agent: Agent) -> Dictionary:
	var best := {}
	var best_value := 0.0
	var sp := agent.species
	for uid in beliefs.agents:
		var b: Dictionary = beliefs.agents[uid]
		if not bool(b.seen) or str(b.species) == sp.id:
			continue
		var mass := float(b.mass)
		if mass < sp.preferred_prey_mass_min or mass > sp.preferred_prey_mass_max:
			continue
		var d: float = agent.body.pos.distance_to(b.pos)
		var value := mass / maxf(d, 1.0) * float(b.certainty)
		if value > best_value:
			best_value = value
			best = b
	return best


func _best_carcass(agent: Agent) -> Dictionary:
	var c := _best_carcass_node(agent)
	if c == null or not is_instance_valid(c):
		return {}
	var d: float = agent.body.pos.distance_to(c.position)
	if d > agent.species.smell_range:
		return {}
	return {"pos": c.position, "freshness": c.freshness, "mass": c.meat_kg}


func _best_carcass_node(agent: Agent) -> Carcass:
	if Sim == null:
		return null
	var best: Carcass = null
	var best_d := agent.species.smell_range
	for uid in Sim.carcasses:
		var c = Sim.carcasses[uid]
		if c == null or not is_instance_valid(c) or c.meat_kg <= 0.5:
			continue
		var d: float = agent.body.pos.distance_to(c.position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _leader(agent: Agent) -> Dictionary:
	var best := {}
	var best_d := 120.0
	for uid in beliefs.agents:
		var b: Dictionary = beliefs.agents[uid]
		if str(b.species) != agent.species.id:
			continue
		var d: float = agent.body.pos.distance_to(b.pos)
		if d < best_d:
			best_d = d
			best = b
	return best


func _max_damage(sp: AnimalSpecies) -> float:
	var d := 10.0
	for a in sp.attacks:
		d = maxf(d, float(a.get("damage", 0.0)))
	return d
