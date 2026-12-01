@tool
extends RefCounted

# Central game logging; retain the engine's warning/error severity.
static func _message(parts: Array, separator: String = "") -> String:
	var values := PackedStringArray()
	for value in parts:
		values.append(str(value))
	var message := separator.join(values)
	# Older scene log wrappers already supply HH:MM:SS.
	if message.begins_with("[") and message.length() >= 10:
		if message.substr(3, 1) == ":" and message.substr(6, 1) == ":" and message.substr(9, 1) == "]":
			return message
	return "[%s] %s" % [Time.get_time_string_from_system(), message]


static func info(parts: Array) -> void:
	print(_message(parts))


static func spaced(parts: Array) -> void:
	print(_message(parts, " "))


static func stderr(parts: Array) -> void:
	printerr(_message(parts))


static func rich(parts: Array) -> void:
	print_rich(_message(parts))


static func debug(parts: Array) -> void:
	print_debug(_message(parts))


static func warning(parts: Array) -> void:
	push_warning(_message(parts))


static func error(parts: Array) -> void:
	push_error(_message(parts))
