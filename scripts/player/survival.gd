class_name Survival
extends Node
## Hunger, thirst, stamina and health. Moderate and forgiving.

signal died

const HUNGER_TIME := 1800.0   # seconds from full to empty (30 min)
const THIRST_TIME := 1200.0   # 20 min (faster in the dry season)

var health := 100.0
var hunger := 100.0
var thirst := 100.0
var stamina := 100.0
var _regen_delay := 0.0
var _dead := false


func reset(h := 100.0) -> void:
	health = h
	hunger = 80.0
	thirst = 80.0
	stamina = 100.0
	_dead = false


func _process(delta: float) -> void:
	if _dead:
		return
	var ts := Game.time_scale
	hunger = maxf(hunger - delta * ts * 100.0 / HUNGER_TIME, 0.0)
	var thirst_rate := 1.5 if Game.is_dry_season() else 1.0
	thirst = maxf(thirst - delta * ts * thirst_rate * 100.0 / THIRST_TIME, 0.0)
	_regen_delay -= delta
	if _regen_delay <= 0.0:
		var regen := 20.0
		if hunger < 20.0 or thirst < 20.0:
			regen *= 0.5
		stamina = minf(stamina + regen * delta, 100.0)
	if hunger <= 0.0 or thirst <= 0.0:
		damage(0.5 * delta * maxf(ts, 1.0))
	elif hunger > 50.0 and thirst > 50.0 and health < 100.0:
		health = minf(health + 0.3 * delta, 100.0)


func use_stamina(amount: float) -> bool:
	if stamina < amount * 0.5:
		return false
	stamina = maxf(stamina - amount, 0.0)
	_regen_delay = 1.0
	return true


func drain_stamina(amount: float) -> void:
	stamina = maxf(stamina - amount, 0.0)
	_regen_delay = 1.0


func damage(amount: float) -> void:
	if _dead:
		return
	health -= amount
	if health <= 0.0:
		health = 0.0
		_dead = true
		died.emit()


func eat(food: float, water := 0.0) -> void:
	hunger = minf(hunger + food, 100.0)
	thirst = minf(thirst + water, 100.0)


func drink(amount: float) -> void:
	thirst = minf(thirst + amount, 100.0)
