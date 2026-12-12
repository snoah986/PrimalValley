class_name Agent
extends Node3D
## One simulated animal in Animal Life. The agent owns a body, needs and a brain;
## the simulation ticks it. Player and AI agents are the same class.

var uid := 0
var species: AnimalSpecies
var sex := "female"
var stage := "hatchling"
var growth := 0.05
var alive := true
var body: AnimalBody
var needs: Needs
var brain: Brain
var command: Command
var group_uid := 0
var rank := 0.0
var home := Vector3.ZERO
var traits := {}
var memory := {}
var view: Node3D             ## AnimalView, created by the presentation layer
var brain_type := "ai"
var invuln := 0.0            ## seconds of reduced damage (dodge)
var _attack_cd := 0.0
var grab: GrabLink
var grabbed_by: GrabLink


func setup(sp: AnimalSpecies, world: WorldState, growth_frac := 0.05) -> void:
	species = sp
	growth = clampf(growth_frac, 0.02, 1.0)
	stage = sp.stage_name(growth)
	body = AnimalBody.new()
	body.setup(sp, world, growth)
	body.pos = world_pos()
	needs = Needs.new()
	needs.configure(sp)
	command = Command.new()
	brain = NullBrain.new()
	if Sim != null:
		uid = Sim.next_uid()
	randomize_traits()


func randomize_traits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = uid * 7919 + 13
	traits = {
		"boldness": rng.randf_range(species.trait_boldness.x, species.trait_boldness.y),
		"aggression": rng.randf_range(species.trait_aggression.x, species.trait_aggression.y),
		"curiosity": rng.randf_range(species.trait_curiosity.x, species.trait_curiosity.y),
		"sociability": rng.randf_range(species.trait_sociability.x, species.trait_sociability.y),
		"patience": rng.randf_range(species.trait_patience.x, species.trait_patience.y),
	}


## One fixed simulation tick (20 Hz). Called by SimWorld.
func sim_tick(dt: float) -> void:
	if not alive or body == null:
		return
	_attack_cd = maxf(_attack_cd - dt, 0.0)
	# AI level of detail: full thinking near the player, coarse thinking far away.
	var interval := 1
	if Sim != null and Sim.running:
		var p := Sim.player_agent()
		if p != null and p != self:
			var d := body.pos.distance_to(p.body.pos)
			interval = 1 if d < 80.0 else (4 if d < 200.0 else 20)
	if brain != null and (Sim == null or (Sim.tick_count + uid) % interval == 0):
		command = brain.think(self, dt * interval)
	body.step(command, dt)
	set_world_pos(body.pos)
	rotation.y = body.heading
	var effort := clampf(body.speed() / maxf(body.run_speed, 0.1), 0.0, 1.0)
	var sprinting := command.gait == Command.Gait.SPRINT and body.speed() > 0.1
	needs.update(dt, effort, sprinting)
	invuln = maxf(invuln - dt, 0.0)
	if grab != null and grab.update(dt):
		grab = null
	if Sim != null:
		Sim.grid.move(uid, body.pos)
	if _attack_cd <= 0.0 and command != null and command.action in [Command.Act.LIGHT, Command.Act.HEAVY, Command.Act.SPECIAL1, Command.Act.SPECIAL2]:
		resolve_attack()
	if needs.health <= 0.0:
		die(null)


## Turns the brain's attack command into a real hit. Cooldown comes from the data.
func resolve_attack() -> Dictionary:
	var key := "light"
	if command.action == Command.Act.HEAVY:
		key = "heavy"
	elif command.action == Command.Act.SPECIAL1:
		key = "special1"
	elif command.action == Command.Act.SPECIAL2:
		key = "special2"
	var data := {}
	for a in species.attacks:
		if str(a.get("input", "")) == key:
			data = a
			break
	if data.is_empty():
		return {}
	var target: Agent = Sim.agents.get(command.target_uid) if Sim != null else null
	if target == null or not is_instance_valid(target) or not target.alive:
		target = _nearest_target(float(data.get("reach_m", 2.0)) + 1.0)
	if target == null:
		return {}
	_attack_cd = float(data.get("cooldown_s", 1.0))
	return CombatSystem.resolve_attack(self, target, data, Sim.rng)


func _nearest_target(reach: float) -> Agent:
	if Sim == null:
		return null
	var best: Agent = null
	var best_d := reach
	for uid in Sim.agents:
		var a: Agent = Sim.agents[uid]
		if a == self or not a.alive:
			continue
		var d := a.body.pos.distance_to(body.pos)
		if d < best_d:
			best_d = d
			best = a
	return best


func set_growth(growth_frac: float) -> void:
	growth = clampf(growth_frac, 0.02, 1.0)
	stage = species.stage_name(growth)
	body.configure_growth(growth)


func mass() -> float:
	return body.mass_kg


func is_adult() -> bool:
	return growth >= 0.85


func die(killer: Agent) -> void:
	if not alive:
		return
	alive = false
	if Sim != null:
		Sim.grid.remove(uid)
		var killer_uid := killer.uid if killer != null else 0
		Sim.events.post("Died", {"uid": uid, "killer_uid": killer_uid, "pos": body.pos})
	if view != null and is_instance_valid(view):
		view.on_died()


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"species": species.id,
		"sex": sex,
		"stage": stage,
		"growth": growth,
		"needs": needs.to_dict(),
		"traits": traits.duplicate(),
		"group_uid": group_uid,
		"rank": rank,
		"brain_type": brain_type,
		"home": [home.x, home.y, home.z],
		"body": body.to_dict(),
	}


static func from_dict(sp: AnimalSpecies, world: WorldState, d: Dictionary) -> Agent:
	var a := Agent.new()
	a.species = sp
	a.growth = clampf(float(d.get("growth", 0.05)), 0.02, 1.0)
	a.stage = sp.stage_name(a.growth)
	a.body = AnimalBody.new()
	a.needs = Needs.new()
	a.needs.configure(sp)
	a.needs.from_dict(d.get("needs", {}))
	a.body.from_dict(d.get("body", {}), sp, world)
	a.uid = int(d.get("uid", 0))
	if a.uid == 0 and Sim != null:
		a.uid = Sim.next_uid()
	a.sex = str(d.get("sex", "female"))
	a.group_uid = int(d.get("group_uid", 0))
	a.rank = float(d.get("rank", 0.0))
	a.brain_type = str(d.get("brain_type", "ai"))
	a.growth = clampf(float(d.get("growth", 0.05)), 0.02, 1.0)
	a.traits = (d.get("traits", {}) as Dictionary).duplicate()
	var h: Array = d.get("home", [0.0, 0.0, 0.0])
	a.home = Vector3(float(h[0]), float(h[1]), float(h[2]))
	a.command = Command.new()
	a.brain = NullBrain.new()
	a.set_world_pos(a.body.pos)
	return a


## Position in world space, also when the agent is not inside the scene tree (tests).
func world_pos() -> Vector3:
	return global_position if is_inside_tree() else position


func set_world_pos(p: Vector3) -> void:
	if is_inside_tree():
		global_position = p
	else:
		position = p
