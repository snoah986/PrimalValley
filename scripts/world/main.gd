extends Node3D
## Root of the game scene. Resets global state when the scene (re)starts,
## and restores a saved game once everything has been built.


func _enter_tree() -> void:
	Game.reset()
	get_tree().paused = false


func _ready() -> void:
	if Game.pending_load != null:
		var data: Dictionary = Game.pending_load
		Game.pending_load = null
		SaveGame.apply(self, data)
