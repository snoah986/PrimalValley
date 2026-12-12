class_name Stockpile
extends Structure
## Camp storage. E deposits your materials and food. Crafting nearby can use it.

## Everything the camp can hold. Tools and personal items stay with you.
const STORABLE := ["wood", "stone", "fiber", "berries", "flint", "hide", "bone", "raw_meat", "cooked_meat", "skewer"]



func _build() -> void:
	kind = "stockpile"
	_mesh(Creature.box(Vector3(2.6, 0.2, 2.0)), Vector3(0, 0.1, 0), Color(0.4, 0.3, 0.2))
	var log_mesh := Creature.box(Vector3(0.25, 0.25, 1.8))
	for i in 3:
		_mesh(log_mesh, Vector3(-0.8 + i * 0.3, 0.33, 0), Color(0.38, 0.26, 0.16))
	var stone := SphereMesh.new()
	stone.radius = 0.25
	stone.height = 0.35
	for i in 3:
		_mesh(stone, Vector3(0.6 + (i % 2) * 0.35, 0.3 + (i / 2) * 0.2, -0.3 + i * 0.25), Color(0.5, 0.48, 0.45))
	_box_shape(Vector3(2.6, 0.25, 2.0), Vector3(0, 0.12, 0))


func prompt(_p: Node) -> String:
	return "E: store materials   (camp: %s)" % _summary()


func _summary() -> String:
	var parts: Array = []
	for k in Game.camp_storage:
		if Game.camp_storage[k] > 0:
			parts.append("%d %s" % [Game.camp_storage[k], Recipes.ITEM_NAMES.get(k, k)])
	return "empty" if parts.is_empty() else ", ".join(parts)


func interact(p: Node) -> void:
	var moved := 0
	for item in STORABLE:
		var n: int = p.inventory.get(item, 0)
		if n > 0:
			Game.storage_add(item, n)
			p.inventory[item] = 0
			moved += n
	Game.notify("Stored %d items." % moved if moved > 0 else "Nothing to store. Camp: " + _summary())
