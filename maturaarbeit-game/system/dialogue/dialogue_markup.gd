class_name DialogueMarkup
extends RefCounted


func format_message(
	raw_text: String,
	charline: int
) -> String:
	var formatted := raw_text
	var line_start := 0
	var visible_count := 0
	var last_space := -1
	var i := 0

	while i < formatted.length():
		var character := formatted.substr(i, 1)

		if character == "&":
			line_start = i + 1
			visible_count = 0
			last_space = -1
			i += 1
			continue

		if character == "^":
			i += min(2, formatted.length() - i)
			continue

		if character == "/":
			if (
				i + 1 < formatted.length()
				and formatted.substr(i + 1, 1) == "%"
			):
				i += 2
			else:
				i += 1

			continue

		if character == "\\":
			var token_length := get_command_token_length(
				formatted,
				i
			)

			if token_length > 0:
				i += token_length
				continue

			# Unbekannter Backslash zählt wie bisher
			# als sichtbares Zeichen.
			visible_count += 1
			i += 1
			continue

		if character == " ":
			last_space = i

		visible_count += 1

		if visible_count >= charline:
			if last_space >= line_start:
				formatted = (
					formatted.substr(0, last_space)
					+ "&"
					+ formatted.substr(last_space + 1)
				)

				i = last_space
			else:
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


func get_command_token_length(
	source: String,
	start_index: int
) -> int:
	if start_index + 1 >= source.length():
		return 0

	var command := source.substr(
		start_index + 1,
		1
	)

	match command:
		"c":
			if start_index + 2 < source.length():
				var argument := source.substr(
					start_index + 2,
					1
				)

				if argument == "0":
					return 3

				if (
					argument == "#"
					and start_index + 8 < source.length()
				):
					return 9

			return 0

		"s", "a", "C", "I", "*", "M", "F", "E", "T", "S", "A", "L":
			if start_index + 2 < source.length():
				return 3

			return 0

	return 0
	
	
func read_command(
	source: String,
	start_index: int
) -> Dictionary:
	var invalid := {
		"valid": false,
		"command": "",
		"argument": "",
		"length": 0
	}

	if start_index < 0 or start_index >= source.length():
		return invalid

	if source.substr(start_index, 1) != "\\":
		return invalid

	var token_length := get_command_token_length(
		source,
		start_index
	)

	if token_length <= 0:
		return invalid

	var command := source.substr(
		start_index + 1,
		1
	)

	var argument := ""

	if command == "c":
		if token_length == 3:
			argument = source.substr(
				start_index + 2,
				1
			)
		elif token_length == 9:
			argument = source.substr(
				start_index + 2,
				7
			)
	else:
		argument = source.substr(
			start_index + 2,
			1
		)

	return {
		"valid": true,
		"command": command,
		"argument": argument,
		"length": token_length
	}


func get_message_alignment(source: String) -> String:
	var i := 0

	while i < source.length():
		if source.substr(i, 1) == "\\":
			var token_length := get_command_token_length(
				source,
				i
			)

			if token_length > 0:
				if source.substr(i + 1, 1) == "a":
					return source.substr(
						i + 2,
						1
					)

				i += token_length
				continue

		i += 1

	return ""


func get_max_visible_line_length(
	source: String
) -> int:
	var current_length := 0
	var max_length := 0
	var i := 0

	while i < source.length():
		var character := source.substr(i, 1)

		if character == "&":
			max_length = max(
				max_length,
				current_length
			)

			current_length = 0
			i += 1
			continue

		if character == "^":
			i += min(
				2,
				source.length() - i
			)
			continue

		if character == "/":
			if (
				i + 1 < source.length()
				and source.substr(i + 1, 1) == "%"
			):
				i += 2
			else:
				i += 1

			continue

		if character == "\\":
			var token_length := get_command_token_length(
				source,
				i
			)

			if token_length > 0:
				i += token_length
				continue

		current_length += 1
		i += 1

	max_length = max(
		max_length,
		current_length
	)

	return max_length


func read_token(
	source: String,
	start_index: int
) -> Dictionary:
	if start_index < 0 or start_index >= source.length():
		return {
			"type": "end_of_text",
			"length": 0
		}

	var character := source.substr(
		start_index,
		1
	)

	if character == "&":
		return {
			"type": "line_break",
			"length": 1
		}

	if character == "/":
		if (
			start_index + 1 < source.length()
			and source.substr(start_index + 1, 1) == "%"
		):
			return {
				"type": "dialog_end",
				"length": 2
			}

		return {
			"type": "halt",
			"length": 1
		}

	if character == "^":
		if start_index + 1 < source.length():
			var argument := source.substr(
				start_index + 1,
				1
			)

			if argument.is_valid_int():
				return {
					"type": "pause",
					"length": 2,
					"level": argument.to_int()
				}

		return {
			"type": "character",
			"length": 1,
			"character": character
		}

	if character == "\\":
		var command := read_command(
			source,
			start_index
		)

		if bool(command["valid"]):
			return {
				"type": "command",
				"length": int(command["length"]),
				"command": command["command"],
				"argument": command["argument"]
			}

	return {
		"type": "character",
		"length": 1,
		"character": character
	}
