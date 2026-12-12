class_name AIScheduler
extends RefCounted
## Decides which animals think this tick. Animals near the player think every tick;
## farther ones think less often. A per-tick budget keeps a crowded valley inside the
## frame, and round-robin order stops the same animals from always being skipped.

const HOT := 80.0
const WARM := 250.0
const COLD := 800.0
const DEFAULT_BUDGET := 12

var budget := DEFAULT_BUDGET
var hot_interval := 1
var warm_interval := 4
var cold_interval := 40
var far_interval := 120

var last_thinks := 0
var last_skipped := 0
var last_usec := 0


func reset_tick() -> void:
	last_thinks = 0
	last_skipped = 0
	last_usec = 0


## True when this animal should think now. Runs the brain and times it.
func maybe_think(a: Agent, dt: float) -> void:
	if a.brain == null:
		return
	var interval := _interval(a)
	if (Sim.tick_count + a.uid) % interval != 0:
		return
	# The player and the animals beside it never wait for the budget.
	if interval > hot_interval:
		if last_thinks >= budget:
			last_skipped += 1
			return
	last_thinks += 1
	var t0 := Time.get_ticks_usec()
	a.command = a.brain.think(a, dt * interval)
	last_usec += Time.get_ticks_usec() - t0


func _interval(a: Agent) -> int:
	if a.brain_type == "player":
		return hot_interval
	var p := Sim.player_agent()
	if p == null:
		return hot_interval
	var d := a.body.pos.distance_to(p.body.pos)
	if d < HOT:
		return hot_interval
	if d < WARM:
		return warm_interval
	if d < COLD:
		return cold_interval
	return far_interval
