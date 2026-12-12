extends RefCounted
## Heavy animals must feel heavy: long stopping distance and a wide turning circle.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var world := FlatWorld.new()
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")

	var light := AnimalBody.new()
	light.setup(sp, world, 1.0)
	light.pos = Vector3.ZERO

	var heavy_sp: AnimalSpecies = sp.duplicate()
	heavy_sp.id = "heavy_dummy"
	heavy_sp.adult_mass_kg = 8000.0
	heavy_sp.adult_length = 12.0
	heavy_sp.adult_height = 3.8
	heavy_sp.run_speed = 7.5
	heavy_sp.walk_speed = 3.0
	heavy_sp.trot_speed = 5.0
	heavy_sp.turn_rate_deg = 60.0
	var heavy := AnimalBody.new()
	heavy.setup(heavy_sp, world, 1.0)
	heavy.pos = Vector3.ZERO

	var run := Command.new()
	run.gait = Command.Gait.RUN
	run.move = Vector2(0, -1)

	for i in 400:
		light.step(run, 0.05)
		heavy.step(run, 0.05)
	t.near(light.speed(), light.run_speed, 0.2, "light body reaches its run speed")
	t.near(heavy.speed(), heavy.run_speed, 0.2, "heavy body reaches its run speed")
	t.check(light.speed() > 7.5, "raptor runs at 8 m/s")
	t.check(heavy.speed() < 8.0, "heavy body runs at 7.5 m/s")

	var stop := Command.new()
	stop.gait = Command.Gait.STILL
	var light_start := light.pos
	var heavy_start := heavy.pos
	var light_dist := _stop_distance(light, stop)
	var heavy_dist := _stop_distance(heavy, stop)
	t.check(light_dist < 2.0, "a 75 kg body stops in under 2 m (%.2f m)" % light_dist)
	t.check(heavy_dist > 6.0, "an 8000 kg body needs over 6 m to stop (%.2f m)" % heavy_dist)
	t.check(Vector3(light.pos - light_start).length() > 0.1, "the light body moved before stopping")
	t.check(Vector3(heavy.pos - heavy_start).length() > 0.1, "the heavy body moved before stopping")

	# Turning circle: charge both at full run and measure the radius.
	var light_radius := _turn_radius_of(light, run)
	var heavy_radius := _turn_radius_of(heavy, run)
	t.check(heavy_radius > light_radius * 2.0,
		"the heavy body turns much wider (%.1f m vs %.1f m)" % [heavy_radius, light_radius])
	t.check(heavy.turn_radius() > 6.0, "heavy turn radius is large at run speed (%.1f m)" % heavy.turn_radius())
	t.check(light.turn_radius() < 6.0, "raptor turn radius is small at run speed (%.1f m)" % light.turn_radius())

	# Jumping: the body must really leave the ground, not just receive the command.
	var jumper := AnimalBody.new()
	jumper.setup(sp, world, 1.0)
	var jump := Command.new()
	jump.jump = true
	jumper.step(jump, 0.05)
	var highest := 0.0
	for i in 30:
		jumper.step(Command.new(), 0.05)
		highest = maxf(highest, jumper.pos.y - world.height_at(jumper.pos.x, jumper.pos.z))
	t.check(highest > 0.6, "the body leaves the ground on a jump (%.2f m)" % highest)
	t.check(jumper.grounded, "the body lands again")

	# Water: a body in deep water swims and slows down.
	var wet := FlatWorld.new(0.0, 2.0)
	var swimmer := AnimalBody.new()
	swimmer.setup(sp, wet, 1.0)
	swimmer.step(run, 0.05)
	t.check(swimmer.swimming, "a body in deep water swims")
	t.check(swimmer.speed() <= sp.swim_speed + 0.5, "swimming is slower than running")


func _stop_distance(body: AnimalBody, stop: Command) -> float:
	var start := body.pos
	for i in 600:
		body.step(stop, 0.05)
		if body.speed() <= 0.01:
			break
	return Vector2(body.pos.x - start.x, body.pos.z - start.z).length()


func _turn_radius_of(body: AnimalBody, run: Command) -> float:
	var best := 0.0
	for i in 120:
		body.step(run, 0.05)
		best = maxf(best, body.turn_radius())
	return best
