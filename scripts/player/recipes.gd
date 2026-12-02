class_name Recipes
extends RefCounted
## Crafting recipes. Tools go into your inventory; structures are placed in the world.
## When you are within 15 m of a stockpile, crafting can also use camp storage.

const RECIPES := {
	"stone_axe": {"name": "Stone axe", "cost": {"wood": 2, "stone": 2, "fiber": 2}, "type": "tool",
		"desc": "Chops trees twice as fast. Better weapon than fists."},
	"spear": {"name": "Spear", "cost": {"wood": 2, "stone": 1, "fiber": 1}, "type": "tool",
		"desc": "Stab (left click) or throw (right click). Pick it back up after throwing."},
	"flint_spear": {"name": "Flint spear", "cost": {"wood": 2, "flint": 2, "fiber": 2}, "type": "tool",
		"desc": "Sharper and deadlier than a plain spear. Flint comes from rocks by chance."},
	"torch": {"name": "Torch", "cost": {"wood": 1, "fiber": 2}, "type": "tool",
		"desc": "Light in the dark (slot 5). Burns ~5 min. Small predators keep away - but at night they can see it from afar."},
	"waterskin": {"name": "Waterskin", "cost": {"hide": 2, "bone": 1, "fiber": 2}, "type": "item",
		"desc": "Holds 5 drinks. Fill it at water (E), drink with Q. Rain fills it too. Hide from butchering, bone from the Bone Field."},
	"bandage": {"name": "Bandage", "cost": {"fiber": 3}, "type": "item",
		"desc": "Press B: stops bleeding, helps a hurt leg heal, restores a little health."},
	"skewer": {"name": "Meat skewer", "cost": {"raw_meat": 2, "berries": 1, "wood": 1}, "type": "item", "needs_fire": true,
		"desc": "Cook at a lit campfire. Very filling (+60 food, +10 water)."},
	"campfire": {"name": "Campfire", "cost": {"wood": 4, "stone": 3}, "type": "structure",
		"desc": "Light, warmth, cooking. Predators avoid it. Needs wood to keep burning."},
	"shelter": {"name": "Lean-to shelter", "cost": {"wood": 8, "fiber": 6}, "type": "structure",
		"desc": "Sleep through the night (E) when no predators are near."},
	"stockpile": {"name": "Stockpile", "cost": {"wood": 6}, "type": "structure",
		"desc": "Camp storage. Tribe gatherers and hunters bring things here."},
}

const ITEM_NAMES := {
	"wood": "Wood", "stone": "Stone", "fiber": "Fibre", "berries": "Berries",
	"raw_meat": "Raw meat", "cooked_meat": "Cooked meat", "stone_axe": "Stone axe", "spear": "Spear",
	"flint": "Flint", "hide": "Hide", "bone": "Bone", "torch": "Torch", "waterskin": "Waterskin",
	"bandage": "Bandage", "skewer": "Meat skewer", "flint_spear": "Flint spear",
}


static func can_afford(id: String, inv: Dictionary, use_storage: bool) -> bool:
	for item in RECIPES[id].cost:
		var have: int = inv.get(item, 0) + (Game.camp_storage.get(item, 0) if use_storage else 0)
		if have < RECIPES[id].cost[item]:
			return false
	return true


static func spend(id: String, inv: Dictionary, use_storage: bool) -> void:
	for item in RECIPES[id].cost:
		var need: int = RECIPES[id].cost[item]
		var from_inv := mini(inv.get(item, 0), need)
		inv[item] = inv.get(item, 0) - from_inv
		need -= from_inv
		if need > 0 and use_storage:
			Game.storage_take(item, need)


static func can_afford_storage(id: String) -> bool:
	return can_afford(id, {}, true)


static func spend_storage(id: String) -> void:
	spend(id, {}, true)


static func cost_text(id: String) -> String:
	var parts: Array = []
	for item in RECIPES[id].cost:
		parts.append("%d %s" % [RECIPES[id].cost[item], ITEM_NAMES.get(item, item)])
	return ", ".join(parts)


static func make_structure(id: String) -> Node3D:
	match id:
		"campfire": return Campfire.new()
		"shelter": return Shelter.new()
		"stockpile": return Stockpile.new()
	return null
