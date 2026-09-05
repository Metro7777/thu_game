extends Node

@export var room_container: Node2D
@export var starting_room: PackedScene

var current_room: Node2D = null


func _ready() -> void:
	if starting_room == null:
		push_error("[LevelLoader] No starting room assigned.")
		return

	await load_room(starting_room)


func load_room(room_scene: PackedScene) -> void:
	if room_scene == null:
		push_error("[LevelLoader] Cannot load a null room.")
		return

	if is_instance_valid(current_room):
		current_room.queue_free()
		await current_room.tree_exited

	var instance := room_scene.instantiate()

	if not instance is Node2D:
		push_error("[LevelLoader] Room root must inherit Node2D.")
		instance.queue_free()
		return

	current_room = instance as Node2D
	room_container.add_child(current_room)

	print("[LevelLoader] Loaded room: ", current_room.name)
