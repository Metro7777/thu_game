class_name DialogueBox
extends CanvasLayer

signal movement_lock_requested(source: StringName)
signal movement_lock_released(source: StringName)

const MOVEMENT_LOCK_SOURCE := &"dialogue"

@onready var writer: DialogueWriter = $DialogueWriter
@onready var panel: Panel = $Panel

const CHOICE_ADDRESS := "dialogue_box"

var choice_manager: ChoiceManager
var pending_dialogue_id := ""
var active := false
var current_dialogue_id := ""
var runtime_choice_active := false
var runtime_choice_packets: Array[Dictionary] = []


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
	
	
func start_runtime_choices(
	prompt: String,
	options: Array[String],
	packets: Array[Dictionary]
) -> void:
	if active:
		return

	if options.size() < 2 or options.size() > 4:
		push_warning(
			"[DialogueBox] Runtime choices require 2 to 4 options."
		)
		return

	if options.size() != packets.size():
		push_warning(
			"[DialogueBox] Options and packets count mismatch."
		)
		return

	runtime_choice_active = true
	runtime_choice_packets = packets.duplicate(true)

	current_dialogue_id = "runtime_subscene_menu"

	var messages: Array[String] = [
		prompt + "/",
		"\\C%d" % options.size()
	]

	var choice_sets: Array = [
		{
			"id": "runtime_subscene_menu",
			"options": options
		}
	]

	active = true

	movement_lock_requested.emit(
		MOVEMENT_LOCK_SOURCE
	)

	show()

	writer.start(
		messages,
		choice_sets
	)
	
	
func _on_writer_choice_selected(
	choice_set: int,
	option_index: int,
	_option: String
) -> void:

	if choice_manager == null:
		push_warning(
			"[DialogueBox] ChoiceManager not found."
		)
		return

	# Dynamische Choices direkt als Pakete weiterleiten.
	if runtime_choice_active:
		if (
			option_index < 0
			or option_index >= runtime_choice_packets.size()
		):
			return

		var packet: Dictionary = (
			runtime_choice_packets[option_index]
		)

		# Leeres Paket bedeutet Cancel.
		if packet.is_empty():
			return

		choice_manager.send_packet(packet)
		return

	# Normales bestehendes Choice-System.
	var choice_id: String = DialogueDatabase.get_choice_id(
		current_dialogue_id,
		choice_set
	)

	if choice_id.is_empty():
		push_warning(
			"[DialogueBox] Missing choice ID for dialogue '%s', set %d."
			% [current_dialogue_id, choice_set]
		)
		return

	choice_manager.submit_choice(
		choice_id,
		option_index
	)
	

func start_dialogue(
	dialogue_id: String
) -> void:
	if active:
		return
		
	runtime_choice_active = false
	runtime_choice_packets.clear()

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
	movement_lock_requested.emit(MOVEMENT_LOCK_SOURCE)
	show()

	writer.start(
		messages,
		choices
	)


func _on_writer_finished() -> void:
	runtime_choice_active = false
	runtime_choice_packets.clear()
	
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

	movement_lock_released.emit(MOVEMENT_LOCK_SOURCE)

	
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
			
func set_position_above(enabled: bool) -> void:
	if enabled:
		panel.position.y = 8.0
		writer.position.y = 18.0
	else:
		panel.position.y = 160.0
		writer.position.y = 170.0
