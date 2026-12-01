class_name GameActions
extends Node

const Log_game_actions = preload("res://system/game_log.gd")


const ADDRESS := "game"

var choice_manager: ChoiceManager


func _ready() -> void:
	call_deferred(
		"_register_receiver"
	)


func _register_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group(
			"choice_manager"
		)
		as ChoiceManager
	)

	if choice_manager == null:
		Log_game_actions.warning([
			"[GameActions] ChoiceManager not found."
		])
		return

	choice_manager.register_receiver(
		ADDRESS,
		self
	)


func _exit_tree() -> void:
	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			ADDRESS,
			self
		)


func receive_choice_packet(
	packet: Dictionary
) -> void:
	var action := String(
		packet.get("action", "")
	)

	match action:
		"quit":
			get_tree().quit()

		_:
			Log_game_actions.warning([
				"[GameActions] Unknown action: %s"
				% action
			])
