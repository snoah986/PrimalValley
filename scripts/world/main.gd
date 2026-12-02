extends Node3D
## Root of the game scene. Resets global state when the scene (re)starts.


func _enter_tree() -> void:
	Game.reset()
	get_tree().paused = false
