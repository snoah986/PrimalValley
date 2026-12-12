class_name GrabLink
extends RefCounted
## A hold between two animals: pin, bite-hold, talon carry, death roll or mouth carry.
## The held animal struggles; heavy prey fills the struggle meter fast and gets free.

var holder: Agent
var held: Agent
var type := "pin"
var strength := 1.0
var struggle := 0.0
var active := true


func setup(h: Agent, t: Agent, kind: String) -> void:
	holder = h
	held = t
	type = kind


## Advance the hold. Returns true when it has ended.
func update(dt: float) -> bool:
	if not active:
		return true
	if holder == null or held == null or not is_instance_valid(holder) or not is_instance_valid(held):
		release()
		return true
	if not holder.alive or not held.alive:
		release()
		return true
	var ratio: float = held.body.mass_kg / maxf(holder.body.mass_kg, 1.0)
	struggle += 0.02 * pow(ratio, 2.0) * (1.0 + held.needs.hunger * 0.3) * dt
	if type == "pin":
		held.body.velocity *= 0.5
		holder.body.velocity *= 0.6
	elif type == "bite_hold" or type == "death_roll":
		held.body.velocity *= 0.3
		holder.body.velocity *= 0.4
	if struggle >= 1.0:
		release()
		return true
	return false


func release() -> void:
	active = false
	if holder != null and holder.grab == self:
		holder.grab = null
	if held != null and held.grabbed_by == self:
		held.grabbed_by = null
	if Sim != null and holder != null and held != null:
		Sim.events.post("Released", {"holder_uid": holder.uid, "held_uid": held.uid})


func to_dict() -> Dictionary:
	return {
		"holder_uid": holder.uid if holder != null else 0,
		"held_uid": held.uid if held != null else 0,
		"type": type, "struggle": struggle,
	}
