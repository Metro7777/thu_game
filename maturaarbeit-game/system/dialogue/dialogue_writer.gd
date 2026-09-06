class_name DialogueWriter
extends Node2D

signal finished

const DIALOGUE_FONT: Font = preload("res://fonts/8bitoperator_jve.ttf")

const FONT_SIZE := 16
const DEFAULT_HSPACE := 8.0
const DEFAULT_VSPACE := 18.0
const DEFAULT_CHARLINE := 33

var messages: Array[String] = []

var msg_no := 0
var text := ""

# Toby-style writer state
var pos := 0
var rate := 1.0
var hspace := DEFAULT_HSPACE
var vspace := DEFAULT_VSPACE
var charline := DEFAULT_CHARLINE

var skippable := true
var halted := false
var ending := false

var typing_timer := 0.0
var pause_timer := 0.0

var visible_characters: Array[Dictionary] = []


func start(new_messages: Array[String]) -> void:
	messages = new_messages.duplicate()
	msg_no = 0

	if messages.is_empty():
		finished.emit()
		return

	_load_message()


func _process(delta: float) -> void:
	if halted:
		return

	if pause_timer > 0.0:
		pause_timer -= delta
		return

	typing_timer -= delta

	if typing_timer <= 0.0:
		_process_next_token()
		typing_timer = _rate_to_seconds(rate)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dialog_advance"):
		if halted:
			if ending:
				finished.emit()
			else:
				_next_message()

			get_viewport().set_input_as_handled()
			return

		if skippable:
			_reveal_until_halt()

		get_viewport().set_input_as_handled()


func _draw() -> void:
	for entry in visible_characters:
		if entry.get("line_break", false):
			continue

		draw_char(
			DIALOGUE_FONT,
			entry["position"],
			entry["character"],
			FONT_SIZE,
			entry["color"]
		)

func _format_message(raw_text: String) -> String:
	var formatted := raw_text
	var line_start := 0
	var visible_count := 0
	var last_space := -1
	var i := 0

	while i < formatted.length():
		var character := formatted.substr(i, 1)

		# Manueller Zeilenumbruch
		if character == "&":
			line_start = i + 1
			visible_count = 0
			last_space = -1
			i += 1
			continue

		# Pause: ^1 bis ^9
		if character == "^":
			i += min(2, formatted.length() - i)
			continue

		# Halt oder Dialogende
		if character == "/":
			if i + 1 < formatted.length() \
			and formatted.substr(i + 1, 1) == "%":
				i += 2
			else:
				i += 1

			continue

		# Backslash-Kommandos
		if character == "\\":
			var token_length := _get_command_token_length(formatted, i)

			if token_length > 0:
				i += token_length
				continue

			# Unbekanntes Kommando:
			# Backslash normal mitzählen, damit kein Endlosloop entsteht.
			visible_count += 1
			i += 1
			continue

		if character == " ":
			last_space = i

		visible_count += 1

		if visible_count >= charline:
			if last_space >= line_start:
				# Letztes Leerzeichen wird zum Zeilenumbruch.
				formatted = (
					formatted.substr(0, last_space)
					+ "&"
					+ formatted.substr(last_space + 1)
				)

				i = last_space
			else:
				# Extrem langes Wort ohne Leerzeichen.
				formatted = (
					formatted.substr(0, i)
					+ "&"
					+ formatted.substr(i)
				)

			line_start = i + 1
			visible_count = 0
			last_space = -1

		i += 1

	return formatted


func _get_command_token_length(source: String, start_index: int) -> int:
	if start_index + 1 >= source.length():
		return 0

	var command := source.substr(start_index + 1, 1)

	match command:
		# Thu-Hexfarbe:
		# \c#RRGGBB
		"c":
			if start_index + 2 < source.length():
				var argument := source.substr(start_index + 2, 1)

				# Farbreset: \c0
				if argument == "0":
					return 3

				# Hexfarbe: \c#FF3B30
				if argument == "#" \
				and start_index + 8 < source.length():
					return 9

			return 0

		# Ein-Zeichen-Argument.
		# Diese Commands sind Teil unseres gelockten Systems.
		"s", "a", "C", "I", "*", "M", "F", "E", "T", "S":
			if start_index + 2 < source.length():
				return 3

			return 0

	return 0


func _load_message() -> void:
	text = _format_message(messages[msg_no])

	pos = 0
	halted = false
	ending = false

	typing_timer = 0.0
	pause_timer = 0.0

	visible_characters.clear()

	queue_redraw()


func _next_message() -> void:
	msg_no += 1

	if msg_no >= messages.size():
		finished.emit()
		return

	_load_message()


func _process_next_token() -> void:
	if pos >= text.length():
		halted = true
		ending = msg_no >= messages.size() - 1
		return

	var character := text.substr(pos, 1)

	# Manual newline
	if character == "&":
		_add_line_break()
		pos += 1
		return

	# Halt / end
	if character == "/":
		if pos + 1 < text.length() and text.substr(pos + 1, 1) == "%":
			pos += 2
			halted = true
			ending = true
		else:
			pos += 1
			halted = true

		return

	# Pause
	if character == "^":
		_parse_pause()
		return

	# Backslash commands
	if character == "\\":
		if _parse_command():
			return

	# Normal visible character
	_add_character(character)
	pos += 1


func _add_character(character: String) -> void:

	var char_position := _get_next_character_position()

	var baseline_position := Vector2(
		char_position.x,
		char_position.y + DIALOGUE_FONT.get_ascent(FONT_SIZE)
	)

	visible_characters.append({
		"character": character,
		"position": baseline_position,
		"color": Color.WHITE
	})

	queue_redraw()


func _add_line_break() -> void:
	visible_characters.append({
		"character": "",
		"position": Vector2.ZERO,
		"color": Color.WHITE,
		"line_break": true
	})


func _wrap_current_line() -> void:
	_add_line_break()


func _get_next_character_position() -> Vector2:
	var line := 0
	var column := 0

	for entry in visible_characters:
		if entry.get("line_break", false):
			line += 1
			column = 0
		else:
			column += 1

	return Vector2(
		column * hspace,
		line * vspace
	)


func _get_current_line_info() -> Dictionary:
	var characters := 0

	for i in range(visible_characters.size() - 1, -1, -1):
		var entry := visible_characters[i]

		if entry.get("line_break", false):
			break

		characters += 1

	return {
		"characters": characters
	}


func _parse_pause() -> void:
	if pos + 1 >= text.length():
		pos += 1
		return

	var value := text.substr(pos + 1, 1)

	if not value.is_valid_int():
		pos += 1
		return

	var pause_level := value.to_int()

	pause_timer = _pause_level_to_seconds(pause_level)
	pos += 2


func _parse_command() -> bool:
	if pos + 2 >= text.length():
		return false

	var command := text.substr(pos + 1, 1)
	var argument := text.substr(pos + 2, 1)

	match command:
		"s":
			if argument == "0":
				skippable = false
			elif argument == "1":
				skippable = true
			else:
				return false

			pos += 3
			return true

	return false


func _reveal_until_halt() -> void:
	var safety := 0

	while not halted and pos < text.length():
		pause_timer = 0.0
		_process_next_token()

		safety += 1

		if safety > 10_000:
			push_error("[DialogueWriter] Safety limit reached while skipping.")
			break


func _rate_to_seconds(value: float) -> float:
	# Behaviour equivalent, not literal GameMaker Alarm timing.
	return max(value, 1.0) / 60.0


func _pause_level_to_seconds(level: int) -> float:
	match level:
		1:
			return 5.0 / 60.0
		2:
			return 10.0 / 60.0
		3:
			return 15.0 / 60.0
		4:
			return 20.0 / 60.0
		5:
			return 30.0 / 60.0
		6:
			return 40.0 / 60.0
		7:
			return 60.0 / 60.0
		8:
			return 90.0 / 60.0
		9:
			return 150.0 / 60.0

	return 0.0
	
	
	
	
func _ready() -> void:
	start([
		"* This is \c#FF0000colored\c0 text that should still wrap normally even though several control characters are hidden./%"
	])
