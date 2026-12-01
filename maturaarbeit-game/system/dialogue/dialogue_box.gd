class_name DialogueBox
extends CanvasLayer

const Log_dialogue_box = preload("res://system/game_log.gd")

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

var interaction_actor: CharacterBody2D = null


# ==========================================
# INITIALIZATION / CLEANUP
# ==========================================

func _ready() -> void:
	add_to_group("dialogue_box")
	call_deferred("_register_choice_receiver")
	
	writer.message_started.connect(
		_on_writer_message_started
	)


	writer.finished.connect(
		_on_writer_finished
	)

	writer.choice_selected.connect(
		_on_writer_choice_selected
	)

	hide()


func _register_choice_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group("choice_manager")
		as ChoiceManager
	)

	if choice_manager == null:
		Log_dialogue_box.warning([
			"[DialogueBox] ChoiceManager not found."
		])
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




# ==========================================
# DIALOGUE ENTRY POINTS
# ==========================================


func start_dialogue(
	dialogue_id: String,
	variables: Dictionary = {}
) -> void:

	if active:
		return
		
	runtime_choice_active = false
	runtime_choice_packets.clear()

	var messages := DialogueDatabase.get_dialogue(
		dialogue_id
	)


	for i in range(messages.size()):
		for key in variables:
			messages[i] = messages[i].replace(
				"{%s}" % String(key),
				str(variables[key])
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


func start_local_dialogue(
	messages: Array[String],
	choices: Array = []
) -> void:
	if active:
		return

	runtime_choice_active = true
	runtime_choice_packets.clear()

	current_dialogue_id = "local_story_dialogue"

	active = true

	movement_lock_requested.emit(
		MOVEMENT_LOCK_SOURCE
	)

	show()

	writer.start(messages, choices)


func start_runtime_choices(
	prompt: String,
	options: Array[String],
	packets: Array[Dictionary]
) -> void:
	if active:
		return

	if options.size() < 2 or options.size() > 4:
		Log_dialogue_box.warning([
			"[DialogueBox] Runtime choices require 2 to 4 options."
		])
		return

	if options.size() != packets.size():
		Log_dialogue_box.warning([
			"[DialogueBox] Options and packets count mismatch."
		])
		return

	runtime_choice_active = true
	runtime_choice_packets = packets.duplicate(true)

	current_dialogue_id = "runtime_subscene_menu"

	var messages: Array[String] = []
	var formatted_prompt := writer.markup.format_message(
		prompt, writer.charline
	)
	# Keep short two-choice prompts above their answers.
	if options.size() == 2 and formatted_prompt.split("&").size() <= 2:
		messages.append(prompt + "\\C2")
	else:
		messages.append(prompt + "/")
		messages.append("\\C%d" % options.size())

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


func configure_shout_layout(message: String) -> void:
	var character_count := (
		writer.markup.get_max_visible_line_length(
			message
		)
	)

	writer.charline = maxi(
		33,
		character_count + 1
	)

	var text_width := maxf(
		8.0,
		float(character_count) * 8.0
	)

	var factor := minf(
		3.0,
		264.0 / text_width
	)

	writer.scale = Vector2.ONE * factor

	writer.position = Vector2(
		panel.position.x
			+ panel.size.x * 0.5
			- text_width * factor * 0.5,

		panel.position.y
			+ (panel.size.y - 16.0 * factor) * 0.5
	).round()

func play_presented(
	messages: Array[String],
	choices: Array = [],
	presentation: Dictionary = {}
) -> int:
	while active:
		await PauseClock.next_frame(get_tree())

	var previous_layer := layer
	var previous_panel := panel.visible
	var previous := {
		"position": writer.position,
		"scale": writer.scale,
		"charline": writer.charline,
		"center_each_line": writer.center_each_line,
		"default_color": writer.default_color,
		"custom_rate_multiplier": writer.custom_rate_multiplier,
		"custom_blip": writer.custom_blip,
		"skippable": writer.skippable,
		"story_vertical_choices": writer.story_vertical_choices,
		"choice_row_offset": writer.choice_row_offset,
		"single_choice_bottom_right": writer.single_choice_bottom_right,
		"hspace": writer.hspace,
		"vspace": writer.vspace
	}

	layer = int(presentation.get("layer", layer))
	panel.visible = bool(presentation.get("panel", false))

	writer.position = presentation.get("position", Vector2.ZERO)
	writer.scale = Vector2.ONE
	writer.charline = int(presentation.get("charline", 36))
	writer.center_each_line = bool(presentation.get("center", true))
	writer.default_color = presentation.get("color", Color.WHITE)
	writer.custom_rate_multiplier = float(presentation.get("rate", 1.0))
	writer.custom_blip = presentation.get("blip", Callable())
	writer.skippable = bool(presentation.get("skippable", true))
	writer.story_vertical_choices = bool(presentation.get("vertical_choices", false))
	writer.choice_row_offset = int(presentation.get("choice_row_offset", 0))
	writer.single_choice_bottom_right = false

	if bool(presentation.get("shout", false)):
		if not messages.is_empty():
			configure_shout_layout(messages[0])


	var selection: Array[int] = [-1]
	var capture := func(_set: int, index: int, _option: String) -> void:
		selection[0] = index

	writer.choice_selected.connect(capture)

	var center_callback := Callable(writer, "center_page_vertically").bind(
		float(presentation.get("center_y", 120.0))
	)
	var center_vertical := bool(presentation.get("center_vertical", false))
	if center_vertical:
		writer.message_started.connect(center_callback)

	start_local_dialogue(messages, choices)
	if active:
		await writer.finished

	if writer.choice_selected.is_connected(capture):
		writer.choice_selected.disconnect(capture)
	if writer.message_started.is_connected(center_callback):
		writer.message_started.disconnect(center_callback)

	for property in previous:
		writer.set(property, previous[property])
	panel.visible = previous_panel
	layer = previous_layer

	return selection[0]




# ==========================================
# CHOICE PACKETS / WRITER LIFECYCLE
# ==========================================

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
				Log_dialogue_box.warning([
					"[DialogueBox] start_dialogue packet has no dialogue_id."
				])
				return

			pending_dialogue_id = dialogue_id

		_:
			Log_dialogue_box.warning([
				"[DialogueBox] Unknown choice action: %s"
				% action
			])


func _on_writer_choice_selected(
	choice_set: int,
	option_index: int,
	_option: String
) -> void:

	if choice_manager == null:
		Log_dialogue_box.warning([
			"[DialogueBox] ChoiceManager not found."
		])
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
		Log_dialogue_box.warning([
			"[DialogueBox] Missing choice ID for dialogue '%s', set %d."
			% [current_dialogue_id, choice_set]
		])
		return

	choice_manager.submit_choice(
		choice_id,
		option_index
	)


func _on_writer_finished() -> void:
	writer.use_iv_voice = false
	runtime_choice_active = false
	runtime_choice_packets.clear()
	
	var finished_dialogue_id := current_dialogue_id

	active = false
	interaction_actor = null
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




# ==========================================
# SPEAKER / LAYOUT
# ==========================================

func set_position_above(enabled: bool) -> void:
	if enabled:
		panel.position.y = 8.0
		writer.position.y = 18.0
	else:
		panel.position.y = 160.0
		writer.position.y = 170.0


func set_interacting_actor(
	actor: CharacterBody2D
) -> void:
	interaction_actor = actor


func _on_writer_message_started(
	message_index: int
) -> void:
	writer.use_iv_voice = (
		DialogueDatabase.uses_iv_voice(
			current_dialogue_id,
			message_index
		)
	)
	if runtime_choice_active:
		return

	var actor_id := DialogueDatabase.get_speaker_node(
		current_dialogue_id,
		message_index
	)

	if actor_id.is_empty():
		var messages := DialogueDatabase.get_dialogue(
			current_dialogue_id
		)

		if message_index < 0 or message_index >= messages.size():
			return

		var message := messages[message_index]

		if message.begins_with("* Revi:"):
			actor_id = "Rvlin_seeker"

	var actor: Node2D = null

	if not actor_id.is_empty():
		var loader := (
			get_parent().get_node_or_null("LevelLoader")
		)

		if loader == null:
			return

		var room := loader.get("current_room") as Node2D

		if not is_instance_valid(room):
			return

		actor = room.get_node_or_null(
			"Actors/" + actor_id
		) as Node2D

	elif is_instance_valid(interaction_actor):
		actor = interaction_actor


	if is_instance_valid(actor):
		var should_face_ari := (
			actor == interaction_actor
			or current_dialogue_id.begins_with(
				"scene1_rvlin_"
			)
		)

		if should_face_ari:
			var ari := (
				get_tree().get_first_node_in_group(
					"player"
				) as Node2D
			)

			if ari != null:
				WalkingAnimator.face_actor(
					actor,
					ari.global_position
				)


	_shake_actor(actor)


func _shake_actor(actor: Node2D) -> void:
	if not is_instance_valid(actor):
		return

	var visual := (
		actor.get_node_or_null("Sprite2D") as Node2D
	)

	if visual == null and actor is Sprite2D:
		visual = actor

	if visual == null:
		return

	var home := visual.position

	var tween := visual.create_tween()

	tween.tween_property(
		visual,
		"position",
		home + Vector2(-2.0, 0.0),
		0.04
	)

	tween.tween_property(
		visual,
		"position",
		home + Vector2(2.0, 0.0),
		0.06
	)

	tween.tween_property(
		visual,
		"position",
		home,
		0.04
	)
