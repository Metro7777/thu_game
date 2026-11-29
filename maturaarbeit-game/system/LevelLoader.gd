extends Node

@export var room_container: Node2D
@export var player: CharacterBody2D
@export var starting_room: PackedScene

var current_room: Node2D = null



func _ready() -> void:
	add_to_group("level_loader")
	if GameConfig.start_with_intro:
		return

	if starting_room == null:
		push_error("[LevelLoader] No starting room assigned.")
		return

	# Erst alle übrigen Main-Nodes initialisieren.
	await get_tree().process_frame

	# Ari am tatsächlichen Spawnmarker platzieren.
	await load_room(starting_room, &"default")



func load_room(room_scene: PackedScene, spawn_id: StringName = &"") -> void:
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
		
	
	# Ari bleibt bei Roomwechseln bestehen.
	# Seine Standardkollision muss wieder aktiv sein.
	if is_instance_valid(player):
		player.collision_layer = 1
		player.collision_mask = 1

		var player_shape := (
			player.get_node_or_null("CollisionShape2D")
			as CollisionShape2D
		)

		if player_shape != null:
			player_shape.set_deferred("disabled", false)


	current_room = instance as Node2D
	room_container.add_child(current_room)

	if not spawn_id.is_empty():
		move_player_to_spawn(spawn_id)

	print("[LevelLoader] Loaded room: ", current_room.name)


func move_player_to_spawn(spawn_id: StringName) -> void:
	if player == null:
		push_error("[LevelLoader] Player not assigned.")
		return

	var spawn_path := NodePath("SpawnPoints/" + String(spawn_id))
	var spawn := current_room.get_node_or_null(spawn_path) as Marker2D

	if spawn == null:
		push_error(
			'[LevelLoader] Spawn point "%s" not found in room "%s".'
			% [spawn_id, current_room.name]
		)
		return

	player.global_position = spawn.global_position

	print("[LevelLoader] Player moved to spawn: ", spawn_id)
	
func load_room_from_path(room_path: String, spawn_id: StringName = &"") -> void:
	var room_scene := load(room_path) as PackedScene

	if room_scene == null:
		push_error("[LevelLoader] Could not load room: " + room_path)
		return

	await load_room(room_scene, spawn_id)
