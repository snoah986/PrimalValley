class_name Perception
extends RefCounted
## What one animal can see, hear and smell on a given think. Sight uses a
## heightmap ray-march instead of physics raycasts, as the performance budget asks.
## The AI never gets information it could not sense.

const MAX_SIGHT_CHECKS := 2
const LOS_STEP := 2.0


static func eye_height(agent: Agent) -> float:
	return maxf(agent.body.hip_height * 1.1, 0.4)


static func target_mid_height(target: Agent, _world: WorldState) -> float:
	if target.body.swimming:
		return target.body.pos.y + 0.15
	return target.body.pos.y + target.body.hip_height * 0.9


## True when the straight line between the two points stays above the terrain.
static func line_of_sight(world: WorldState, from: Vector3, to: Vector3) -> bool:
	if world == null:
		return true
	var d := from.distance_to(to)
	if d < 0.5:
		return true
	var steps := int(ceil(d / LOS_STEP))
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := from.lerp(to, t)
		if world.height_at(p.x, p.z) > p.y + 0.4:
			return false
	return true


static func sight_range(observer: Agent, weather_factor := 1.0) -> float:
	return observer.species.sight_range * weather_factor


static func can_see(observer: Agent, target: Agent, world: WorldState, weather_factor := 1.0) -> bool:
	if observer == null or target == null or not target.alive:
		return false
	if observer.species == null or target.species == null:
		return false
	var to := target.body.pos - observer.body.pos
	to.y = 0.0
	var dist := to.length()
	if dist < 0.01 or dist > sight_range(observer, weather_factor):
		return false
	var fwd := observer.body.forward()
	var half_deg := observer.species.sight_fov_deg * 0.5
	if rad_to_deg(fwd.angle_to(to.normalized())) > half_deg:
		return false
	var from := observer.body.pos + Vector3.UP * eye_height(observer)
	var at := target.body.pos + Vector3.UP * target_mid_height(target, world)
	return line_of_sight(world, from, at)


static func hears(observer: Agent, source_pos: Vector3, loudness: float, rain := 0.0) -> bool:
	if observer == null:
		return false
	var reach := observer.species.hearing_range * clampf(loudness, 0.0, 1.5) * (1.0 - clampf(rain, 0.0, 1.0) * 0.45)
	return observer.body.pos.distance_to(source_pos) <= reach


## Smell only travels downwind. Rain washes it out and mud masks it.
static func smells(observer: Agent, source_pos: Vector3, wind_dir: Vector3, rain := 0.0, masked := false) -> bool:
	if observer == null:
		return false
	var to := source_pos - observer.body.pos
	to.y = 0.0
	if to.length() < 0.1:
		return true
	var wind := Vector3(wind_dir.x, 0.0, wind_dir.z).normalized()
	if wind.length_squared() < 0.01:
		return false
	if to.normalized().dot(wind) > -0.2:   # target is upwind or to the side
		return false
	var reach := observer.species.smell_range * (1.0 - clampf(rain, 0.0, 1.0) * 0.6)
	if masked:
		reach *= 0.4
	return to.length() <= reach


## Builds this think's belief list, with at most three sight checks.
static func scan(observer: Agent, candidates: Array, world: WorldState, rain := 0.0, wind_dir := Vector3.ZERO) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	scan_into(observer, candidates, world, rain, wind_dir, out)
	return out


## The same scan, into a list of dictionaries the caller keeps and reuses.
## No dictionary is allocated after the first few thinks, which keeps the tick smooth.
static func scan_into(observer: Agent, candidates: Array, world: WorldState, rain: float, wind_dir: Vector3, out: Array) -> Array:
	var n := 0
	var checks := 0
	var weather := 1.0 - clampf(rain, 0.0, 1.0) * 0.55
	# Pick the nearest few first: a sight check is the costly part, and the animal
	# should spend them on what is close, not on whatever the grid listed first.
	var near: Array = []
	var near_d: Array = []
	for item in candidates:
		if not is_instance_valid(item):
			continue
		var cand: Agent = item
		if cand == observer or not cand.alive:
			continue
		var cd: float = observer.body.pos.distance_to(cand.body.pos)
		if near.size() < MAX_SIGHT_CHECKS:
			near.append(cand)
			near_d.append(cd)
		else:
			var worst := 0
			for i in near_d.size():
				if float(near_d[i]) > float(near_d[worst]):
					worst = i
			if cd < float(near_d[worst]):
				near[worst] = cand
				near_d[worst] = cd
	for item in candidates:
		if not is_instance_valid(item):
			continue
		var other: Agent = item
		if other == observer or not other.alive:
			continue
		var seen := false
		if checks < MAX_SIGHT_CHECKS and near.has(other):
			checks += 1
			seen = can_see(observer, other, world, weather)
		var heard := hears(observer, other.body.pos, 0.4, rain) if not seen else false
		var smelt := smells(observer, other.body.pos, wind_dir, rain, false) if not seen and not heard else false
		if not seen and not heard and not smelt:
			continue
		var b: Dictionary
		if n < out.size():
			b = out[n]
		else:
			b = {}
			out.append(b)
		b["uid"] = other.uid
		b["species"] = other.species.id
		b["pos"] = other.body.pos
		b["seen"] = seen
		b["heard"] = heard
		b["smelt"] = smelt
		b["certainty"] = 1.0 if seen else (0.6 if heard else 0.45)
		b["mass_kg"] = other.body.mass_kg
		b["terror"] = other.species.terror_rating
		b["distance"] = observer.body.pos.distance_to(other.body.pos)
		n += 1
	if out.size() > n:
		out.resize(n)
	return out
