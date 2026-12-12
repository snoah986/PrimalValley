class_name Command
extends RefCounted
## What a brain wants its body to do this tick. The player, the AI and (later) the
## network all produce this same object, so every animal uses the same body code.

enum Gait { STILL, SNEAK, WALK, TROT, RUN, SPRINT }
enum Stance { NORMAL, LOW, REAR }
enum Act { NONE, LIGHT, HEAVY, SPECIAL1, SPECIAL2, DODGE, INTERACT, DROP }
enum Call { NONE, FRIENDLY, THREAT, DISTRESS, MATING, FOOD, DANGER_AIR, DANGER_GROUND, RALLY }

var move := Vector2.ZERO       ## desired direction in world XZ, length 0..1
var face := Vector2.ZERO       ## desired facing (0,0 = keep / face movement)
var gait: int = Gait.WALK
var stance: int = Stance.NORMAL
var jump := false
var action: int = Act.NONE
var action_held := false
var aim := Vector3.ZERO
var call_type: int = Call.NONE
var sense_mode := false
var rest := false
var flight := Vector3.ZERO
var target_uid := 0


func to_dict() -> Dictionary:
	return {
		"move": [move.x, move.y],
		"face": [face.x, face.y],
		"gait": gait,
		"stance": stance,
		"jump": jump,
		"action": action,
		"action_held": action_held,
		"aim": [aim.x, aim.y, aim.z],
		"call_type": call_type,
		"sense_mode": sense_mode,
		"rest": rest,
		"flight": [flight.x, flight.y, flight.z],
		"target_uid": target_uid,
	}


static func from_dict(d: Dictionary) -> Command:
	var c := Command.new()
	var m: Array = d.get("move", [0.0, 0.0])
	c.move = Vector2(float(m[0]), float(m[1]))
	var f: Array = d.get("face", [0.0, 0.0])
	c.face = Vector2(float(f[0]), float(f[1]))
	c.gait = int(d.get("gait", Gait.WALK))
	c.stance = int(d.get("stance", Stance.NORMAL))
	c.jump = bool(d.get("jump", false))
	c.action = int(d.get("action", Act.NONE))
	c.action_held = bool(d.get("action_held", false))
	var a: Array = d.get("aim", [0.0, 0.0, 0.0])
	c.aim = Vector3(float(a[0]), float(a[1]), float(a[2]))
	c.call_type = int(d.get("call_type", Call.NONE))
	c.sense_mode = bool(d.get("sense_mode", false))
	c.rest = bool(d.get("rest", false))
	var fl: Array = d.get("flight", [0.0, 0.0, 0.0])
	c.flight = Vector3(float(fl[0]), float(fl[1]), float(fl[2]))
	c.target_uid = int(d.get("target_uid", 0))
	return c


func duplicate_command() -> Command:
	return Command.from_dict(to_dict())
