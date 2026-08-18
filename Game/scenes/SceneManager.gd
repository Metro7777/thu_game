extends Node

func load_scene(path: String):
	# Alte Scene löschen
	var current_scene = get_tree().current_scene
	if current_scene:
		current_scene.queue_free()
	
	# Neue Scene laden
	var new_scene = load(path).instantiate()
	get_tree().root.add_child(new_scene)
	get_tree().current_scene = new_scene
	print("🗺️ Switched to scene:", path)
