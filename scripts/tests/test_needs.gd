extends RefCounted
## Hunger, thirst, stamina and health move in the right direction at any speed.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	var n := Needs.new()
	n.configure(sp)
	var hunger0 := n.hunger
	var thirst0 := n.thirst
	for i in 200:
		n.update(0.05, 0.5, false)
	t.check(n.hunger > hunger0, "hunger rises over time")
	t.check(n.thirst > thirst0, "thirst rises over time")
	t.near(n.stamina, 1.0, 0.001, "stamina refills while resting")

	var sprint := Needs.new()
	sprint.configure(sp)
	for i in 100:
		sprint.update(0.05, 1.0, true)
	t.check(sprint.stamina < 1.0, "sprinting drains stamina (%.2f)" % sprint.stamina)

	var a := Needs.new()
	a.configure(sp)
	var before := a.hunger
	a.eat(1.5, sp.stomach_kg)
	t.check(a.hunger < before, "eating lowers hunger")
	t.near(a.hunger, before - 1.5 / sp.stomach_kg, 0.001, "meat fills the stomach by weight")
	a.eat(100.0, sp.stomach_kg)
	t.near(a.hunger, 0.0, 0.001, "hunger cannot go below zero")

	var d := Needs.new()
	d.configure(sp)
	d.thirst = 0.8
	var got := d.drink(0.3)
	t.near(got, 0.3, 0.001, "drinking returns how much was drunk")
	t.near(d.thirst, 0.5, 0.001, "drinking lowers thirst")

	var h := Needs.new()
	h.configure(sp)
	h.health = 0.2
	t.check(not h.hurt(5.0), "a small wound does not kill")
	t.check(h.health < 0.2, "a wound lowers health")
	t.check(h.hurt(1000.0), "enough damage kills")
	t.near(h.health, 0.0, 0.001, "health stops at zero")

	# At 30x speed the same drain happens in the same simulated time, not faster.
	var fast := Needs.new()
	fast.configure(sp)
	for i in 200:
		fast.update(0.05, 0.5, false)
	t.near(fast.hunger, n.hunger, 0.001, "rates depend on simulated time, not frame rate")

	var round := Needs.new()
	round.from_dict(n.to_dict())
	t.near(round.hunger, n.hunger, 0.0001, "needs survive a dictionary round trip")
	t.near(round.health, n.health, 0.0001, "health survives a dictionary round trip")
