class_name Needs
extends RefCounted
## What an animal needs to stay alive: food, water, rest, warmth, breath and health.
## All values are 0..1 unless said otherwise. Rates come from the species data.

var hunger := 0.35        ## 0 = full stomach, 1 = starving
var thirst := 0.30        ## 0 = fresh, 1 = parched
var stamina := 1.0
var energy := 0.8         ## 0 = exhausted, 1 = fully rested
var warmth := 0.5         ## 0 = freezing, 0.5 = comfortable, 1 = overheating
var health := 1.0
var breath := 1.0
var condition := 1.0      ## body fat; feeds mass and growth
var max_health := 100.0
var injuries: Array[String] = []

var hunger_per_s := 1.0 / 1800.0
var thirst_per_s := 1.0 / 1200.0
var stamina_regen := 0.16
var stamina_drain := 0.12
var energy_per_s := 1.0 / 2400.0


func configure(sp: AnimalSpecies) -> void:
	# A full adult hunger cycle is about 30 minutes; small animals need food more often.
	var size_factor := clampf(75.0 / maxf(sp.adult_mass_kg, 1.0), 0.35, 4.0)
	hunger_per_s = (1.0 / 1800.0) * size_factor
	thirst_per_s = (1.0 / 1200.0) * clampf(size_factor, 0.5, 2.5)
	# Big animals take much more punishment: a Triceratops is not a large raptor.
	max_health = clampf(60.0 + sp.adult_mass_kg * 0.05, 90.0, 420.0)
	health = 1.0


## One simulation step. `moving` is 0..1 how hard the body is working.
func update(dt: float, moving: float, sprinting: bool) -> void:
	hunger = clampf(hunger + hunger_per_s * dt * (0.6 + moving), 0.0, 1.0)
	thirst = clampf(thirst + thirst_per_s * dt * (0.6 + moving * 0.8), 0.0, 1.0)
	energy = clampf(energy - energy_per_s * dt * (0.5 + moving), 0.0, 1.0)
	if sprinting:
		stamina = clampf(stamina - stamina_drain * dt, 0.0, 1.0)
	else:
		stamina = clampf(stamina + stamina_regen * dt * (1.0 - hunger * 0.5), 0.0, 1.0)
	breath = clampf(breath + 0.25 * dt, 0.0, 1.0)
	if hunger > 0.95 or thirst > 0.95:
		health = clampf(health - 0.004 * dt, 0.0, 1.0)
	elif hunger < 0.6 and thirst < 0.6 and energy > 0.3:
		health = clampf(health + 0.002 * dt, 0.0, 1.0)


func eat(kg: float, stomach_kg: float) -> void:
	hunger = clampf(hunger - kg / maxf(stomach_kg, 0.1), 0.0, 1.0)
	condition = clampf(condition + kg / maxf(stomach_kg, 0.1) * 0.2, 0.8, 1.15)


func drink(amount := 0.35) -> float:
	var before := thirst
	thirst = clampf(thirst - amount, 0.0, 1.0)
	return before - thirst


func rest(dt: float) -> void:
	energy = clampf(energy + 0.008 * dt, 0.0, 1.0)
	stamina = clampf(stamina + stamina_regen * dt, 0.0, 1.0)


func sleep(dt: float) -> void:
	energy = clampf(energy + 0.02 * dt, 0.0, 1.0)
	stamina = clampf(stamina + stamina_regen * 1.5 * dt, 0.0, 1.0)


func hurt(amount: float) -> bool:
	health = clampf(health - amount / maxf(max_health, 1.0), 0.0, 1.0)
	return health <= 0.0


func to_dict() -> Dictionary:
	return {
		"hunger": hunger, "thirst": thirst, "stamina": stamina, "energy": energy,
		"warmth": warmth, "health": health, "breath": breath, "condition": condition,
		"max_health": max_health, "injuries": injuries.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	hunger = float(d.get("hunger", hunger))
	thirst = float(d.get("thirst", thirst))
	stamina = float(d.get("stamina", stamina))
	energy = float(d.get("energy", energy))
	warmth = float(d.get("warmth", warmth))
	health = float(d.get("health", health))
	breath = float(d.get("breath", breath))
	condition = float(d.get("condition", condition))
	max_health = float(d.get("max_health", max_health))
	injuries.clear()
	for i in d.get("injuries", []):
		injuries.append(str(i))
