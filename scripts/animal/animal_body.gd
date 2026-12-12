class_name AnimalBody
extends RefCounted
## Moves one animal over the world heightmap with mass and momentum. A heavy animal
## takes a long time to stop and turns wide; a small one stops almost at once.
## The same class runs the player and the AI (see 04_MECHANICS.md section 2).

const REF_MASS := 75.0

var world: WorldState
var species: AnimalSpecies
var pos := Vector3.ZERO          ## feet position
var heading := 0.0               ## radians; 0 faces -Z
var velocity := Vector3.ZERO
var mass_kg := 75.0
var length := 3.3
var hip_height := 0.9
var growth := 1.0
var walk_speed := 2.2
var trot_speed := 4.5
var run_speed := 8.0
var sprint_speed := 10.0
var turn_rate_deg := 270.0
var swim_speed := 2.0
var swim_ability := 0.5
var accel := 9.0
var decel := 18.0

var gait: int = Command.Gait.WALK
var vy := 0.0
var grounded := true
var wading := false
var swimming := false
var water_depth := 0.0
var knocked_down := 0.0
var last_move_distance := 0.0


func setup(sp: AnimalSpecies, w: WorldState, growth_frac := 1.0) -> void:
	species = sp
	world = w
	configure_growth(growth_frac)


func configure_growth(growth_frac: float) -> void:
	growth = clampf(growth_frac, 0.02, 1.15)
	var f := species.length_at(growth_frac)
	length = species.adult_length * f
	hip_height = maxf(species.adult_height * f, 0.05)
	mass_kg = species.mass_at(growth_frac)
	walk_speed = species.walk_speed * f
	trot_speed = species.trot_speed * f
	run_speed = species.run_speed * f
	sprint_speed = species.sprint_speed * f
	swim_speed = species.swim_speed
	swim_ability = species.swim_ability
	turn_rate_deg = species.turn_rate_deg
	accel = species.accel
	decel = species.decel


func _accel_rate() -> float:
	return maxf(accel * pow(REF_MASS / maxf(mass_kg, 0.1), 0.4), 0.3)


func _decel_rate() -> float:
	return maxf(decel * pow(REF_MASS / maxf(mass_kg, 0.1), 0.55), 0.25)


func _turn_omega(speed: float) -> float:
	var heavy := clampf(pow(REF_MASS / maxf(mass_kg, 0.1), 0.15), 0.25, 1.2)
	var fast := lerpf(1.0, 0.35, clampf(speed / maxf(run_speed, 0.1), 0.0, 1.0))
	return deg_to_rad(turn_rate_deg) * fast * heavy


## How wide a circle the body makes at its current speed (metres). Tests use this.
func turn_radius() -> float:
	var v := Vector2(velocity.x, velocity.z).length()
	var omega := _turn_omega(v)
	return v / omega if omega > 0.001 else 0.0


func speed_for_gait(g: int) -> float:
	match g:
		Command.Gait.STILL:
			return 0.0
		Command.Gait.SNEAK:
			return walk_speed * 0.45
		Command.Gait.WALK:
			return walk_speed
		Command.Gait.TROT:
			return trot_speed
		Command.Gait.RUN:
			return run_speed
		Command.Gait.SPRINT:
			return sprint_speed
	return walk_speed


func forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Advance the body by one step. Works at any dt (sim tick or 60 Hz player frame).
func step(cmd: Command, dt: float) -> void:
	if dt <= 0.0:
		return
	_update_water()
	# Leaving the ground: jump from a standing body, or fall off a ledge.
	if cmd.jump and grounded and species != null and species.can_jump and not swimming:
		vy = sqrt(2.0 * 9.8 * maxf(species.jump_height, 0.2))
		grounded = false

	var want_speed := 0.0
	if not cmd.rest and cmd.move.length() > 0.05:
		want_speed = speed_for_gait(cmd.gait)
	if knocked_down > 0.0:
		want_speed = 0.0
		knocked_down = maxf(knocked_down - dt, 0.0)
	if swimming:
		want_speed = minf(want_speed, swim_speed * (1.0 + swim_ability * 0.4))
	elif wading:
		want_speed *= 0.55
	if cmd.stance == Command.Stance.LOW:
		want_speed *= 0.35
	elif cmd.stance == Command.Stance.REAR:
		want_speed *= 0.2
	var desired := Vector3.ZERO
	if want_speed > 0.0:
		var dir := Vector3(cmd.move.x, 0.0, cmd.move.y)
		if dir.length_squared() > 0.0001:
			desired = dir.normalized() * want_speed
	var rate := _accel_rate() if desired.length_squared() > 0.0 else _decel_rate()
	if desired.length_squared() > 0.0 and Vector2(desired.x, desired.z).length() < speed():
		rate = _decel_rate()
	var new_v := _move_toward_v3(velocity, desired, rate * dt)
	velocity = new_v
	velocity.y = 0.0

	var move_dir := cmd.face if cmd.face.length() > 0.05 else Vector2(velocity.x, velocity.z)
	if move_dir.length() > 0.05:
		var target_heading := atan2(-move_dir.x, -move_dir.y)
		var omega := _turn_omega(speed())
		heading = _rotate_toward(heading, target_heading, omega * dt)

	var before := pos
	pos += velocity * dt
	if world != null:
		if not world.in_bounds(pos.x, pos.z):
			var try_x := Vector3(pos.x, pos.y, before.z)
			var try_z := Vector3(before.x, pos.y, pos.z)
			if world.in_bounds(try_x.x, try_x.z):
				pos = try_x
				velocity.z = 0.0
			elif world.in_bounds(try_z.x, try_z.z):
				pos = try_z
				velocity.x = 0.0
			else:
				pos = before
				velocity = Vector3.ZERO
		var ground := world.height_at(pos.x, pos.z)
		if grounded:
			if pos.y - ground > 0.65:
				grounded = false   # the ground fell away under the feet
			else:
				pos.y = ground
		if not grounded:
			vy -= 9.8 * dt
			pos.y += vy * dt
			if pos.y <= ground:
				pos.y = ground
				vy = 0.0
				grounded = true
	last_move_distance = Vector2(pos.x - before.x, pos.z - before.z).length()


func _move_toward_v3(from: Vector3, to: Vector3, delta: float) -> Vector3:
	var d := to - from
	var dist := d.length()
	if dist <= delta or dist < 0.0001:
		return to
	return from + d / dist * delta


func _rotate_toward(from: float, to: float, delta: float) -> float:
	var diff := wrapf(to - from, -PI, PI)
	if absf(diff) <= delta:
		return to
	return from + signf(diff) * delta


func _update_water() -> void:
	wading = false
	swimming = false
	water_depth = 0.0
	if world == null:
		return
	water_depth = world.water_depth_at(pos.x, pos.z)
	if water_depth <= 0.02:
		return
	if water_depth > hip_height * 1.1:
		swimming = true
	elif water_depth > hip_height * 0.25:
		wading = true


## Mass-based shove: returns the speed the other body gains.
static func shove_speed(attacker: AnimalBody, defender_mass: float, closing_speed: float) -> float:
	return closing_speed * attacker.mass_kg / maxf(attacker.mass_kg + defender_mass, 1.0)


func to_dict() -> Dictionary:
	return {
		"pos": [pos.x, pos.y, pos.z],
		"heading": heading,
		"velocity": [velocity.x, velocity.y, velocity.z],
		"mass_kg": mass_kg,
		"growth": growth,
	}


func from_dict(d: Dictionary, sp: AnimalSpecies, w: WorldState) -> void:
	species = sp
	world = w
	configure_growth(float(d.get("growth", growth)))
	var p: Array = d.get("pos", [0.0, 0.0, 0.0])
	pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
	heading = float(d.get("heading", 0.0))
	var v: Array = d.get("velocity", [0.0, 0.0, 0.0])
	velocity = Vector3(float(v[0]), float(v[1]), float(v[2]))
