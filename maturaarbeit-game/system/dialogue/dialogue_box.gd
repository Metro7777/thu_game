class_name DialogueBox
extends CanvasLayer


@onready var writer: DialogueWriter = $DialogueWriter

const CHOICE_ADDRESS := "dialogue_box"

var choice_manager: ChoiceManager
var pending_dialogue_id := ""
var active := false
var current_dialogue_id := ""


func _ready() -> void:
	add_to_group("dialogue_box")
	call_deferred("_register_choice_receiver")

	writer.finished.connect(
		_on_writer_finished
	)

	writer.choice_selected.connect(
		_on_writer_choice_selected
	)

	hide()
	
	
func _on_writer_choice_selected(
	choice_set: int,
	option_index: int,
	_option: String
) -> void:
	var choice_id: String = DialogueDatabase.get_choice_id(
		current_dialogue_id,
		choice_set
	)

	if choice_id.is_empty():
		push_warning(
			"[DialogueBox] Missing choice ID for dialogue '%s', set %d."
			% [
				current_dialogue_id,
				choice_set
			]
		)
		return

	var choice_manager := (
		get_tree().get_first_node_in_group(
			"choice_manager"
		)
		as ChoiceManager
	)

	if choice_manager == null:
		push_warning(
			"[DialogueBox] ChoiceManager not found."
		)
		return

	print(
		"[DialogueBox] Submitted choice: ",
		choice_id,
		" / ",
		option_index
	)

	choice_manager.submit_choice(
		choice_id,
		option_index
	)
	

func start_dialogue(
	dialogue_id: String
) -> void:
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

	current_dialogue_id = dialogue_id

	active = true
	_set_player_movement(false)
	show()

	writer.start(
		messages,
		choices
	)


func _on_writer_finished() -> void:
	var finished_dialogue_id := current_dialogue_id

	active = false
	hide()

	var finish_packets := (
		DialogueDatabase.get_finish_packets(
			finished_dialogue_id
		)
	)

	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.send_packets(
			finish_packets
		)

	if not pending_dialogue_id.is_empty():
		var next_dialogue_id := pending_dialogue_id
		pending_dialogue_id = ""

		call_deferred(
			"start_dialogue",
			next_dialogue_id
		)

		return

	current_dialogue_id = ""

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
	
func _register_choice_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group("choice_manager")
		as ChoiceManager
	)

	if choice_manager == null:
		push_warning(
			"[DialogueBox] ChoiceManager not found."
		)
		return

	choice_manager.register_receiver(
		CHOICE_ADDRESS,
		self
	)


func _exit_tree() -> void:
	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			CHOICE_ADDRESS,
			self
		)
		
		
func receive_choice_packet(
	packet: Dictionary
) -> void:
	var action := String(
		packet.get("action", "")
	)

	match action:
		"start_dialogue":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var dialogue_id := String(
				payload.get(
					"dialogue_id",
					""
				)
			)

			if dialogue_id.is_empty():
				push_warning(
					"[DialogueBox] start_dialogue packet has no dialogue_id."
				)
				return

			pending_dialogue_id = dialogue_id

		_:
			push_warning(
				"[DialogueBox] Unknown choice action: %s"
				% action
			)
