class_name Beliefs
extends RefCounted
## What one animal thinks it knows: other animals (with a certainty that falls when
## it loses sight of them) and places (water, food, danger). Old memories fade.

const BELIEF_LIFE := 30.0
const PLACE_LIFE := 120.0

var agents := {}      ## uid -> {uid, species, pos, time, certainty, seen, mass, terror}
var places := {}      ## kind -> Array of {pos, time, weight}


func update(scan: Array[Dictionary], now: float) -> void:
	for b in scan:
		var uid := int(b.uid)
		var e: Dictionary = agents.get(uid, {})
		e["uid"] = uid
		e["species"] = str(b.species)
		e["pos"] = b.pos
		e["time"] = now
		e["certainty"] = b.certainty
		e["seen"] = b.seen
		e["mass"] = b.mass_kg
		e["terror"] = b.get("terror", 0.0)
		agents[uid] = e


## Forgets what is too old and fades what is now only heard or smelt.
func decay(now: float) -> void:
	for uid in agents.keys():
		var b: Dictionary = agents[uid]
		if now - float(b.time) > BELIEF_LIFE:
			agents.erase(uid)
		elif not bool(b.seen):
			b.certainty = maxf(float(b.certainty) - 0.02, 0.1)
	for kind in places.keys():
		var arr: Array = places[kind]
		for i in range(arr.size() - 1, -1, -1):
			if now - float(arr[i].time) > PLACE_LIFE:
				arr.remove_at(i)


func remember(kind: String, pos: Vector3, now: float, weight := 1.0) -> void:
	var arr: Array = places.get(kind, [])
	# Do not keep two memories of the same spot.
	for p in arr:
		if Vector2(p.pos.x - pos.x, p.pos.z - pos.z).length() < 6.0:
			p["pos"] = pos
			p["time"] = now
			p["weight"] = maxf(float(p.weight), weight)
			places[kind] = arr
			return
	arr.append({"pos": pos, "time": now, "weight": weight})
	if arr.size() > 8:
		arr.pop_front()
	places[kind] = arr


func best_place(kind: String, now: float) -> Dictionary:
	var arr: Array = places.get(kind, [])
	var best := {}
	var best_w := -1.0
	for p in arr:
		var age := now - float(p.time)
		if age > PLACE_LIFE:
			continue
		var w := float(p.weight) * (1.0 - age / PLACE_LIFE)
		if w > best_w:
			best_w = w
			best = p
	return best


func forget_place(kind: String, pos: Vector3) -> void:
	var arr: Array = places.get(kind, [])
	for i in range(arr.size() - 1, -1, -1):
		if Vector2(arr[i].pos.x - pos.x, arr[i].pos.z - pos.z).length() < 8.0:
			arr.remove_at(i)
	places[kind] = arr


func count() -> int:
	return agents.size()
