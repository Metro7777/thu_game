extends Area2D

const GameLog = preload("res://system/game_log.gd")

@export_file("*.tscn") var target_room_path: String
@export var target_spawn: StringName = &"default"

var player_in_range := false


func _ready() -> void:
	if not GameConfig.dev_mode:
		queue_free()
		return

	GameLog.info(["[DevRoomSwitcher] Ready"])


func _unhandled_input(event: InputEvent) -> void:
	if not player_in_range:
		return

	if event.is_action_pressed("interact"):
		GameLog.info(["[DevRoomSwitcher] interact erkannt"])

		var level_loader := get_tree().get_first_node_in_group("level_loader")

		if level_loader == null:
			GameLog.error(["[DevRoomSwitcher] LevelLoader nicht gefunden"])
			return

		if target_room_path.is_empty():
			GameLog.error(["[DevRoomSwitcher] Kein Target Room gesetzt"])
			return

		level_loader.load_room_from_path(target_room_path, target_spawn)



func _on_body_entered(body: Node2D) -> void:
	GameLog.info(["[DevRoomSwitcher] Body entered: ", body.name])

	if body.is_in_group("player"):
		player_in_range = true
		GameLog.info(["[DevRoomSwitcher] Ari ist in Reichweite"])


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
