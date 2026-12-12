class_name WanderBrain
extends Brain
## Walks to random points near home. Test-only: the real AI comes in Phase 5.

var radius := 25.0
var _target := Vector3.ZERO
var _timer := 0.0
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 1) -> void:
	_rng.seed = seed_value


func think(agent: Agent, dt: float) -> Command:
	var c := Command.new()
	_timer -= dt
	var flat := Vector2(_target.x - agent.global_position.x, _target.z - agent.global_position.z)
	if _timer <= 0.0 or flat.length() < 1.5:
		_timer = _rng.randf_range(3.0, 9.0)
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(2.0, radius)
		_target = agent.home + Vector3(cos(a) * r, 0.0, sin(a) * r)
		flat = Vector2(_target.x - agent.global_position.x, _target.z - agent.global_position.z)
	if flat.length() > 0.1:
		c.move = flat.normalized()
		c.gait = Command.Gait.WALK
	return c
