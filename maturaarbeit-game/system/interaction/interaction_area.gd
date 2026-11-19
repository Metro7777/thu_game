class_name Interactable
extends Area2D

signal interacted

var player_in_range := false
var interaction_enabled := true


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled = enabled


func _unhandled_input(event: InputEvent) -> void:
	if not interaction_enabled:
		return

	if not player_in_range:
		return

	if event.is_action_pressed("interact"):
		interacted.emit()
		get_viewport().set_input_as_handled()
		
	
	if event.is_action_pressed("interact"):
		var npc := get_parent() as CharacterBody2D

		if npc != null:
			var box := (
				get_tree().get_first_node_in_group("dialogue_box")
				as DialogueBox
			)

			if box != null:
				box.set_interacting_actor(npc)

		interacted.emit()
		get_viewport().set_input_as_handled()



func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
