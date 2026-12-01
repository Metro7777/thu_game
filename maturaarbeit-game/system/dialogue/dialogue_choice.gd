class_name DialogueChoice
extends RefCounted

const Log_dialogue_choice = preload("res://system/game_log.gd")


signal selection_changed(index: int)
signal choice_confirmed(index: int, option: String)


const MAX_OPTIONS := 4
const COLUMNS := 2


var command: ChoiceCommand = ChoiceCommand.new()

var options: Array[String] = []
var active := false


func _init() -> void:
	command.selection_changed.connect(
		_on_selection_changed
	)

	command.choice_confirmed.connect(
		_on_choice_confirmed
	)


func start(new_options: Array[String]) -> bool:
	if new_options.is_empty():
		Log_dialogue_choice.warning([
			"[DialogueChoice] Cannot start with zero options."
		])
		return false

	if new_options.size() > MAX_OPTIONS:
		Log_dialogue_choice.warning([
			"[DialogueChoice] Maximum is %d options, received %d."
			% [MAX_OPTIONS, new_options.size()]
		])
		return false

	options = new_options.duplicate()
	active = true

	command.setup(
		options,
		COLUMNS
	)

	return true


func stop() -> void:
	active = false
	options.clear()


func handle_input(event: InputEvent) -> bool:
	if not active:
		return false

	if event.is_action_pressed("move_left"):
		command.move_left()
		return true

	if event.is_action_pressed("move_right"):
		command.move_right()
		return true

	if event.is_action_pressed("move_up"):
		command.move_up()
		return true

	if event.is_action_pressed("move_down"):
		command.move_down()
		return true

	if event.is_action_pressed("interact"):
		command.confirm()
		return true

	return false


func get_selected_index() -> int:
	return command.selected_index


func get_selected_option() -> String:
	return command.get_selected_option()


func _on_selection_changed(index: int) -> void:
	selection_changed.emit(index)


func _on_choice_confirmed(index: int) -> void:
	if index < 0 or index >= options.size():
		return

	choice_confirmed.emit(
		index,
		options[index]
	)
