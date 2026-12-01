class_name ChoiceCommand
extends RefCounted


signal selection_changed(index: int)
signal choice_confirmed(index: int)


var options: Array[String] = []
var selected_index := 0
var columns := 1


func setup(
	new_options: Array[String],
	new_columns: int = 1
) -> void:
	options = new_options.duplicate()

	columns = max(
		new_columns,
		1
	)

	selected_index = 0

	if not options.is_empty():
		selection_changed.emit(
			selected_index
		)


func move_left() -> void:
	if options.is_empty():
		return

	@warning_ignore("integer_division")
	var row: int = floori(float(selected_index) / float(columns))
	var row_start: int = row * columns
	var target: int = selected_index - 1

	if target < row_start:
		return

	_set_selection(target)


func move_right() -> void:
	if options.is_empty():
		return

	@warning_ignore("integer_division")
	var row: int = floori(float(selected_index) / float(columns))

	var row_end: int = mini(
		((row + 1) * columns) - 1,
		options.size() - 1
	)

	var target: int = selected_index + 1

	if target > row_end:
		return

	_set_selection(target)


func move_up() -> void:
	if options.is_empty():
		return

	var target: int = selected_index - columns

	if target < 0:
		return

	_set_selection(target)


func move_down() -> void:
	if options.is_empty():
		return

	var target: int = selected_index + columns

	if target >= options.size():
		return

	_set_selection(target)


func confirm() -> void:
	if options.is_empty() or selected_index < 0 or selected_index >= options.size():
		return

	PauseMenu.play_ui_blip()

	choice_confirmed.emit(
		selected_index
	)


func get_selected_option() -> String:
	if options.is_empty():
		return ""

	return options[selected_index]



func _set_selection(index: int) -> void:
	if index < 0 or index >= options.size():
		return

	if index == selected_index:
		return

	selected_index = index

	PauseMenu.play_ui_blip()

	selection_changed.emit(
		selected_index
	)
