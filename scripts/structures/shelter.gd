class_name Shelter
extends Structure
## A lean-to. Sleep here at night to skip to morning (only when no predators are near).


func _build() -> void:
	kind = "shelter"
	Game.complete("first_shelter")
	var wood := Color(0.38, 0.27, 0.17)
	var leaves := Color(0.27, 0.36, 0.16)
	var post := Creature.box(Vector3(0.15, 2.2, 0.15))
	for x in [-1.4, 1.4]:
		_mesh(post, Vector3(x, 1.1, -1.0), wood)
	_mesh(Creature.box(Vector3(3.2, 0.12, 0.12)), Vector3(0, 2.2, -1.0), wood)
	_mesh(Creature.box(Vector3(3.2, 0.1, 2.8)), Vector3(0, 1.15, 0.0), leaves, Vector3(-0.9, 0, 0))
	_box_shape(Vector3(3.2, 0.1, 2.8), Vector3(0, 1.15, 0.0), Vector3(-0.9, 0, 0))
	for x in [-1.4, 1.4]:
		_box_shape(Vector3(0.15, 2.2, 0.15), Vector3(x, 1.1, -1.0))


func prompt(_p: Node) -> String:
	return "E: sleep until morning" if Game.is_night() else "Shelter (sleep here at night)"


func interact(p: Node) -> void:
	if not Game.is_night():
		Game.notify("You can only sleep at night.")
		return
	for c in Game.creatures:
		if c is Dino and c.alive and c.diet == "carnivore" and c.global_position.distance_to(global_position) < 50.0:
			Game.notify("Too dangerous to sleep - something is hunting nearby.")
			return
	var hours := fmod(24.0 - Game.time_of_day + 6.0, 24.0)
	Game.skip_time(hours)
	p.survival.hunger = maxf(p.survival.hunger - hours * 1.5, 5.0)
	p.survival.thirst = maxf(p.survival.thirst - hours * 2.0, 5.0)
	p.survival.health = minf(p.survival.health + 30.0, 100.0)
	p.fear.reset()
	Game.notify("You sleep until dawn.")
