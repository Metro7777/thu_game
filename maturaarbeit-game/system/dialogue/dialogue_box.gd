class_name DialogueBox
extends CanvasLayer


@onready var writer: DialogueWriter = $DialogueWriter

var active := false


func _ready() -> void:
	add_to_group("dialogue_box")

	writer.finished.connect(_on_writer_finished)

	hide()


func start_dialogue(dialogue_id: String) -> void:
	if active:
		return

	var messages := DialogueDatabase.get_dialogue(
		dialogue_id
	)

	var choices := DialogueDatabase.get_choices(
		dialogue_id
	)

	if messages.is_empty():
		return

	active = true
	_set_player_movement(false)

	show()

	writer.start(
		messages,
		choices
	)


func _on_writer_finished() -> void:
	active = false

	hide()

	_set_player_movement(true)


func _set_player_movement(value: bool) -> void:
	var player := get_tree().get_first_node_in_group(
		"player"
	)

	if player == null:
		push_warning(
			"[DialogueBox] Player not found."
		)
		return

	if not player.has_method("set_can_move"):
		push_warning(
			"[DialogueBox] Player has no set_can_move() method."
		)
		return

	player.set_can_move(value)
