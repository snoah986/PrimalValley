class_name AIBrain
extends Brain
## The utility AI. Every think it senses the world, scores a small set of actions
## from the animal's needs, personality and memory, and does the best one. Needs and
## the body are the same ones the player uses, so the AI plays by the same rules.

const MOMENTUM := 0.1
const HUNT_GIVE_UP_S := 25.0

var beliefs: Beliefs
var action := "wander"
var target_uid := 0

var _rng := RandomNumberGenerator.new()
var _wander := Vector3.ZERO
var _wander_timer := 0.0
var _threat_pos := Vector3.ZERO
var _threat_level := 0.0
var _hunt_time := 0.0
var _scan: Array[Dictionary] = []
var _scores := {}


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value
	beliefs = Beliefs.new()


func think(agent: Agent, dt: float) -> Command:
	if Sim.world == null or agent.species == null:
		return Command.new()
	# Ask the spatial grid who is close enough to sense; never walk every animal.
	Perception.scan_into(agent, Sim.nearby(agent.body.pos, agent.species.sight_range), Sim.world, Game.rain, Game.wind_dir, _scan)
	beliefs.update(_scan, Sim.sim_time)
	beliefs.decay(Sim.sim_time)
	_update_threat(agent)
	_score(agent)
	_pick(agent)
	return _act(agent, dt)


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


func _score(agent: Agent) -> void:
	var n := agent.needs
	var sp := agent.species
	var t := agent.traits
	var meat := sp.eats.has("meat")
	_scores = {
		"flee": _threat_level * (1.45 - float(t.get("boldness", 0.5))),
		"drink": n.thirst * 1.25,
		"rest": (1.0 - n.energy) * 0.85 + (1.0 - n.stamina) * 0.35,
		"hunt": 0.0,
		"graze": 0.0,
		"join": 0.0,
		"wander": 0.18 + float(t.get("curiosity", 0.5)) * 0.12,
	}
	if meat:
		var prey := _best_prey(agent)
		if not prey.is_empty():
			_scores.hunt = clampf(n.hunger * 1.4, 0.0, 1.0) * (0.55 + 0.45 * float(t.get("aggression", 0.5)))
	else:
		_scores.graze = n.hunger * 1.15
	if n.hunger > 0.85 and meat:
		_scores.hunt = maxf(_scores.hunt, 0.32)
	var alone := 1.0 if _same_species_near(agent) == 0 else 0.0
	_scores.join = alone * 0.4 * float(t.get("sociability", 0.5))


func _pick(agent: Agent) -> void:
	var best := "wander"
	var best_score := -1.0
	for k in _scores:
		if float(_scores[k]) > best_score:
			best_score = float(_scores[k])
			best = k
	if best == "flee" and _threat_level > 0.05:
		action = "flee"
		return
	var current := float(_scores.get(action, 0.0))
	if best != action and best_score < current + MOMENTUM:
		return
	action = best
	if action != "hunt":
		target_uid = 0
		_hunt_time = 0.0


func _act(agent: Agent, dt: float) -> Command:
	var c := Command.new()
	match action:
		"flee":
			var away := agent.body.pos - _threat_pos
			away.y = 0.0
			if away.length() < 0.1:
				away = -agent.body.forward()
			c.move = Vector2(away.x, away.z).normalized()
			c.gait = Command.Gait.SPRINT if agent.needs.stamina > 0.15 else Command.Gait.RUN
			beliefs.remember("danger", _threat_pos, Sim.sim_time, 2.0)
		"hunt":
			_hunt_cmd(agent, c, dt)
		"drink":
			_drink_cmd(agent, c)
		"graze":
			if agent.needs.hunger > 0.02:
				agent.needs.eat(0.004, agent.species.stomach_kg)
			c.gait = Command.Gait.STILL
		"rest":
			c.rest = true
			c.gait = Command.Gait.STILL
		"join":
			var mate := _nearest_same_species(agent)
			if not mate.is_empty():
				_move_to(agent, c, mate.pos, Command.Gait.TROT)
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
			action = "wander"
			_wander_cmd(agent, c, dt)
			return
		target_uid = int(best.uid)
		target = Sim.agents.get(target_uid)
	if target == null:
		action = "wander"
		return
	_hunt_time += dt
	var to := target.body.pos - agent.body.pos
	to.y = 0.0
	var d := to.length()
	# Give up when the hunt costs too much.
	if _hunt_time > HUNT_GIVE_UP_S and d > 12.0:
		action = "wander"
		target_uid = 0
		_hunt_time = 0.0
		return
	if d > 0.1:
		c.move = Vector2(to.x, to.z).normalized()
	c.gait = Command.Gait.RUN if d > 10.0 else Command.Gait.TROT
	if d <= 2.6:
		c.move = Vector2.ZERO
		c.action = Command.Act.HEAVY
		c.target_uid = target_uid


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


func _same_species_near(agent: Agent) -> int:
	var n := 0
	for uid in beliefs.agents:
		var b: Dictionary = beliefs.agents[uid]
		if str(b.species) == agent.species.id and agent.body.pos.distance_to(b.pos) < 45.0:
			n += 1
	return n


func _nearest_same_species(agent: Agent) -> Dictionary:
	var best := {}
	var best_d := 45.0
	for uid in beliefs.agents:
		var b: Dictionary = beliefs.agents[uid]
		if str(b.species) != agent.species.id:
			continue
		var d: float = agent.body.pos.distance_to(b.pos)
		if d < best_d:
			best_d = d
			best = b
	return best
