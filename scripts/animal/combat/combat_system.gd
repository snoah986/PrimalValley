class_name CombatSystem
extends RefCounted
## Resolves one attack: does it reach, which body zone does it hit, how much damage
## does armour stop, and how hard is the knockback. Damage and effects are data.

const KNOCKDOWN_SPEED := 4.0


static func zone_for(attacker: Agent, defender: Agent, attack: Dictionary) -> Dictionary:
	var zones: Array = defender.species.hit_zones
	if zones.is_empty():
		return {"name": "torso", "armor": 0.0, "damage_mult": 1.0, "effect": ""}
	var rel := (attacker.body.pos - defender.body.pos)
	rel.y = 0.0
	var local := rel.rotated(Vector3.UP, -defender.body.heading)
	var front := Vector2(local.x, local.z).length() > 0.01 and local.z < -0.15 * defender.body.length
	var back := local.z > 0.15 * defender.body.length
	var wanted: Array[String] = []
	if back:
		wanted = ["tail", "legs_back", "torso"]
	elif front:
		wanted = ["head", "neck", "legs_front", "torso"]
	else:
		wanted = ["torso", "belly", "legs_front", "legs_back"]
	for want in wanted:
		for z in zones:
			if str(z.get("name", "")) == want:
				return z
	return zones[0]


## Returns {hit, zone, damage, killed, knocked, grabbed}.
static func resolve_attack(attacker: Agent, defender: Agent, attack: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"hit": false, "zone": "", "damage": 0.0, "killed": false, "knocked": false}
	if attacker == null or defender == null or not attacker.alive or not defender.alive:
		return out
	if attacker.species == null or defender.species == null:
		return out
	var to := defender.body.pos - attacker.body.pos
	to.y = 0.0
	var dist := to.length()
	var reach: float = float(attack.get("reach_m", 2.0)) + attacker.body.length * 0.2
	if dist > reach:
		return out
	var arc: float = float(attack.get("arc_deg", 90.0)) * 0.5
	if dist > 0.05:
		var dir := to.normalized()
		if rad_to_deg(attacker.body.forward().angle_to(dir)) > arc:
			return out
	var zone := zone_for(attacker, defender, attack)
	var mult: float = float(zone.get("damage_mult", 1.0))
	var bonus: Dictionary = attack.get("zone_bonus", {})
	mult *= float(bonus.get(str(zone.get("name", "")), 1.0))
	var armor: float = clampf(float(zone.get("armor", 0.0)) + defender.species.armor_global, 0.0, 1.0)
	var pierce: float = clampf(float(attack.get("armor_pierce", 0.0)), 0.0, 1.0)
	var size_ratio: float = clampf(pow(attacker.body.mass_kg / maxf(defender.body.mass_kg, 1.0), 0.15), 0.5, 1.5)
	var damage: float = float(attack.get("damage", 5.0)) * mult * (1.0 - armor * (1.0 - pierce)) * size_ratio
	var crit := rng.randf() < 0.1
	if crit:
		damage *= 1.5
	if defender.invuln > 0.0:
		damage *= 0.5
	out["hit"] = true
	out["zone"] = str(zone.get("name", ""))
	out["damage"] = damage
	# Knockback: heavy attackers push light defenders much further.
	var force: float = float(attack.get("force", 0.0))
	if force > 0.0 and dist > 0.01:
		var dv: float = force * pow(attacker.body.mass_kg, 0.33) / maxf(defender.body.mass_kg, 1.0)
		defender.body.velocity += to.normalized() * dv
		if dv > KNOCKDOWN_SPEED:
			defender.body.knocked_down = 1.2
			out["knocked"] = true
	var effect := str(zone.get("effect", ""))
	var bleed: float = float(attack.get("bleed", 0.0))
	if bleed > 0.0 or effect == "bleed":
		if not defender.needs.injuries.has("bleed"):
			defender.needs.injuries.append("bleed")
	if effect == "limp" or str(zone.get("name", "")).begins_with("legs"):
		if rng.randf() < 0.3:
			defender.needs.injuries.append("limp")
	if effect == "stun" and rng.randf() < 0.25:
		defender.body.knocked_down = maxf(defender.body.knocked_down, 0.6)
	if defender.needs.hurt(damage):
		out["killed"] = true
		defender.die(attacker)
	if Sim != null:
		Sim.events.post("Damaged", {
			"attacker_uid": attacker.uid, "uid": defender.uid,
			"damage": damage, "zone": out["zone"], "pos": defender.body.pos,
		})
	return out


## Starts a pin or hold. Returns null when the target is too heavy to grab.
## Nearest living animal inside a cone in front of the player, for soft lock-on.
static func nearest_in_cone(origin: Vector3, forward: Vector3, agents: Array, max_dist: float, cone_deg: float) -> Agent:
	var best: Agent = null
	var best_d := max_dist
	var fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	for item in agents:
		if not is_instance_valid(item):
			continue
		var a: Agent = item
		if not a.alive:
			continue
		var to := a.body.pos - origin
		to.y = 0.0
		var d := to.length()
		if d < 0.01 or d > best_d:
			continue
		if rad_to_deg(fwd.angle_to(to.normalized())) > cone_deg * 0.5:
			continue
		best_d = d
		best = a
	return best


## A pin can leap onto prey up to six times its own mass, but anything above that
## shakes the rider off almost at once. Carrying uses the species' own limit.
const PIN_MASS_LIMIT := 6.0


static func start_grab(holder: Agent, held: Agent, kind: String) -> GrabLink:
	if holder == null or held == null or not holder.alive or not held.alive:
		return null
	var ratio := held.body.mass_kg / maxf(holder.body.mass_kg, 1.0)
	if ratio > (PIN_MASS_LIMIT if kind == "pin" else holder.species.grab_max_mass_ratio) * 6.0:
		return null
	var link := GrabLink.new()
	link.setup(holder, held, kind)
	if ratio > PIN_MASS_LIMIT:
		link.struggle = 0.7   ## far too heavy: the victim throws the rider off in a moment
	holder.grab = link
	held.grabbed_by = link
	if Sim != null:
		Sim.events.post("Grabbed", {"holder_uid": holder.uid, "held_uid": held.uid, "type": kind})
	return link
