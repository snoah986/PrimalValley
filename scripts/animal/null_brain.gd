class_name NullBrain
extends Brain
## Does nothing. Used for tests and for animals that are asleep or inactive.


func think(_agent: Agent, _dt: float) -> Command:
	var c := Command.new()
	c.gait = Command.Gait.STILL
	c.rest = true
	return c
