extends StaticBody2D


@export var dialogue_id := "schuhschrank"

@onready var interaction_area: Interactable = $InteractionArea


func _ready() -> void:
	interaction_area.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	var dialogue_box := (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	if dialogue_box == null:
		push_warning(
			"[Schuhschrank] DialogueBox not found."
		)
		return

	dialogue_box.start_dialogue(dialogue_id)
