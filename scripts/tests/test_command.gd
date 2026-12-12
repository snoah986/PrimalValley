extends RefCounted
## Command must survive a trip through a dictionary (this is what a network sends).


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var c := Command.new()
	c.move = Vector2(0.25, -0.75)
	c.face = Vector2(1.0, 0.0)
	c.gait = Command.Gait.SPRINT
	c.stance = Command.Stance.LOW
	c.jump = true
	c.action = Command.Act.SPECIAL1
	c.action_held = true
	c.aim = Vector3(1.5, -2.0, 3.25)
	c.call_type = Command.Call.RALLY
	c.sense_mode = true
	c.rest = true
	c.flight = Vector3(0.1, -0.4, 0.9)
	c.target_uid = 42
	var d := c.to_dict()
	var back := Command.from_dict(d)
	t.eq(back.to_dict(), d, "command round-trip keeps every field")
	t.eq(back.target_uid, 42, "target uid survives")
	t.eq(back.gait, Command.Gait.SPRINT, "gait survives")
	t.eq(back.aim, Vector3(1.5, -2.0, 3.25), "aim point survives")
	var empty := Command.from_dict({})
	t.eq(empty.gait, Command.Gait.WALK, "missing fields fall back to defaults")
	t.eq(empty.move, Vector2.ZERO, "missing move is zero")
