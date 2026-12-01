extends Node

const GameLog = preload("res://system/game_log.gd")

@export var room_container: Node2D
@export var player: CharacterBody2D
@export var starting_room: PackedScene

var current_room: Node2D = null
var room_transition_running := false


func _ready() -> void:
	add_to_group("level_loader")
	if GameConfig.start_with_intro:
		return

	if starting_room == null:
		GameLog.error(["[LevelLoader] No starting room assigned."])
		return

	# Erst alle übrigen Main-Nodes initialisieren.
	await PauseClock.next_frame(get_tree())

	# Ari am tatsächlichen Spawnmarker platzieren.
	await load_room(starting_room, &"default")



func load_room(room_scene: PackedScene, spawn_id: StringName = &"") -> void:
	if room_scene == null:
		GameLog.error(["[LevelLoader] Cannot load a null room."])
		return

	if is_instance_valid(current_room):
		current_room.queue_free()
		await current_room.tree_exited

	var instance := room_scene.instantiate()

	if not instance is Node2D:
		GameLog.error(["[LevelLoader] Room root must inherit Node2D."])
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

	GameLog.info(["[LevelLoader] Loaded room: ", current_room.name])


func move_player_to_spawn(spawn_id: StringName) -> void:
	if player == null:
		GameLog.error(["[LevelLoader] Player not assigned."])
		return

	var spawn_path := NodePath("SpawnPoints/" + String(spawn_id))
	var spawn := current_room.get_node_or_null(spawn_path) as Marker2D

	if spawn == null:
		GameLog.error([
			'[LevelLoader] Spawn point "%s" not found in room "%s".'
			% [spawn_id, current_room.name]
		])
		return

	player.global_position = spawn.global_position

	GameLog.info(["[LevelLoader] Player moved to spawn: ", spawn_id])
	
func load_room_from_path(room_path: String, spawn_id: StringName = &"") -> void:
	var room_scene := load(room_path) as PackedScene

	if room_scene == null:
		GameLog.error(["[LevelLoader] Could not load room: " + room_path])
		return

	await load_room(room_scene, spawn_id)

# ==========================================
# ROOM TRANSITIONS
# ==========================================

func transition_to_room(
	room_scene: PackedScene,
	spawn_id: StringName = &"default",
	fade_out_seconds: float = 0.9,
	fade_in_seconds: float = 0.8,
	blackout_seconds: float = 0.3
) -> void:
	if room_transition_running:
		return

	if room_scene == null:
		GameLog.error(["[LevelLoader] Transition room missing."])
		return

	room_transition_running = true

	if is_instance_valid(player):
		player.request_movement_lock(
			&"room_transition"
		)

	var transition_layer := CanvasLayer.new()

	transition_layer.name = "RoomTransition"
	transition_layer.layer = 110

	add_child(transition_layer)

	var black := ColorRect.new()

	black.color = Color.BLACK
	black.color.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE

	transition_layer.add_child(black)

	black.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	# ---------- FADE OUT ----------

	var fade_out := create_tween()

	fade_out.tween_property(
		black,
		"color:a",
		1.0,
		fade_out_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await fade_out.finished

	# ---------- ROOM CHANGE ----------

	await load_room(room_scene, spawn_id)

	await PauseClock.next_frame(get_tree())
	await PauseClock.next_physics(get_tree())

	await PauseClock.timer(
		get_tree(),
		blackout_seconds
	).timeout

	# ---------- FADE IN ----------

	var fade_in := create_tween()

	fade_in.tween_property(
		black,
		"color:a",
		0.0,
		fade_in_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await fade_in.finished

	transition_layer.queue_free()

	if is_instance_valid(player):
		player.release_movement_lock(
			&"room_transition"
		)

	room_transition_running = false
