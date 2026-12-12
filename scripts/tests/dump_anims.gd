extends SceneTree


func _init() -> void:
	for p in ["trex", "trike", "stego"]:
		print(p, " => ", ModelLoader.animation_names("res://assets/models/%s.glb" % p))
	quit()
