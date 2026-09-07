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
var default_color := Color.WHITE
var current_color := Color.WHITE

var default_text_sound: AudioStream
var current_text_type := "0"

var text_alignment := ""
var alignment_offset_x := 0.0

var skippable := true
var halted := false
var ending := false

var typing_timer := 0.0
var pause_timer := 0.0

var visible_characters: Array[Dictionary] = []
var effects: DialogueEffects = DialogueEffects.new()
var text_types: DialogueTextTypes = DialogueTextTypes.new()
var markup: DialogueMarkup = DialogueMarkup.new()

@onready var text_sound_player: AudioStreamPlayer = $TextSoundPlayer
@onready var one_shot_player: AudioStreamPlayer = $OneShotPlayer

@export var text_sound: AudioStream
@export var one_shot_sounds: Array[AudioStream] = []

var suppress_text_sound := false

var shake := 0.0
var special := 0

func start(new_messages: Array[String]) -> void:
	messages = new_messages.duplicate()
	msg_no = 0

	if messages.is_empty():
		finished.emit()
		return

	_load_message()


func _process(delta: float) -> void:
	effects.process(delta)

	if effects.needs_redraw():
		queue_redraw()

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

		effects.draw_character(
			self,
			DIALOGUE_FONT,
			FONT_SIZE,
			entry
		)
		

	
	

		
		


	
	

		
		


		


func _load_message() -> void:
	_apply_text_type("0")
	
	text = markup.format_message(
		messages[msg_no],
		charline
	)

	text_alignment = markup.get_message_alignment(
		text
	)
	alignment_offset_x = _get_alignment_offset(text)

	pos = 0
	halted = false
	ending = false

	typing_timer = 0.0
	pause_timer = 0.0

	current_color = default_color

	visible_characters.clear()
	
	effects.reset()

	queue_redraw()
	
	


	
	
func _get_alignment_offset(source: String) -> float:
	if text_alignment != "c":
		return 0.0

	var max_line_length := markup.get_max_visible_line_length(
		source
	)
	var text_width := max_line_length * hspace

	var viewport_center_x := get_viewport_rect().size.x / 2.0
	var writer_screen_x := position.x

	return round(
		viewport_center_x
		- writer_screen_x
		- text_width / 2.0
	)	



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
		"color": current_color,
		"shake": shake,
		"special": special
	})
	
	effects.register_character(
		shake,
		special
	)
	
	if _should_play_text_sound(character):
		_play_text_sound()

	queue_redraw()
	
	
func _should_play_text_sound(character: String) -> bool:
	if suppress_text_sound:
		return false

	if text_sound == null:
		return false

	var silent_characters := [
		" ",
		"^",
		"!",
		".",
		"?",
		",",
		":",
		"/",
		"\\",
		"|",
		"*"
	]

	return character not in silent_characters


func _play_text_sound() -> void:
	text_sound_player.stream = text_sound
	text_sound_player.play()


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
		alignment_offset_x + column * hspace,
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
	if pos + 1 >= text.length():
		return false

	var command := text.substr(pos + 1, 1)

	match command:
		"s":
			if pos + 2 >= text.length():
				return false

			var argument := text.substr(pos + 2, 1)

			if argument == "0":
				skippable = false
			elif argument == "1":
				skippable = true
			else:
				return false

			pos += 3
			return true

		"c":
			return _parse_color_command()

		"a":
			if pos + 2 >= text.length():
				return false

			var argument := text.substr(pos + 2, 1)

			if argument == "c":
				pos += 3
				return true

			return false
			
		"S":
			if pos + 2 >= text.length():
				return false

			var argument := text.substr(pos + 2, 1)

			if not argument.is_valid_int():
				return false

			var sound_id := argument.to_int()

			if sound_id < 0 or sound_id >= one_shot_sounds.size():
				push_warning(
					"[DialogueWriter] Missing one-shot sound ID: %d" % sound_id
				)
			else:
				var sound := one_shot_sounds[sound_id]

				if sound != null:
					one_shot_player.stream = sound
					one_shot_player.play()

			pos += 3
			return true
			
		"T":
			if pos + 2 >= text.length():
				return false

			var type_code := text.substr(pos + 2, 1)

			_apply_text_type(type_code)

			pos += 3
			return true

	return false
	
	
func _parse_color_command() -> bool:
	if pos + 2 >= text.length():
		return false

	var argument := text.substr(pos + 2, 1)

	# \c0 = Standardfarbe
	if argument == "0":
		current_color = default_color
		pos += 3
		return true

	# \c#RRGGBB
	if argument != "#":
		return false

	if pos + 8 >= text.length():
		return false

	var hex_code := text.substr(pos + 2, 7)

	if not Color.html_is_valid(hex_code):
		push_warning(
			"[DialogueWriter] Invalid hex color: %s" % hex_code
		)
		pos += 9
		return true

	current_color = Color.html(hex_code)
	pos += 9
	return true


func _reveal_until_halt() -> void:
	var safety := 0

	suppress_text_sound = true

	while not halted and pos < text.length():
		pause_timer = 0.0
		_process_next_token()

		safety += 1

		if safety > 10_000:
			push_error("[DialogueWriter] Safety limit reached while skipping.")
			break

	suppress_text_sound = false
	
	
func _apply_text_type(type_code: String) -> void:
	var preset: Dictionary = text_types.get_preset(
		type_code,
		DEFAULT_HSPACE,
		DEFAULT_VSPACE,
		default_text_sound
	)

	if not bool(preset["valid"]):
		push_warning(
			"[DialogueWriter] Unknown text type: %s" % type_code
		)
		return

	current_text_type = type_code

	rate = float(preset["rate"])
	hspace = float(preset["hspace"])
	vspace = float(preset["vspace"])

	text_sound = preset["text_sound"] as AudioStream

	shake = float(preset["shake"])
	special = int(preset["special"])
	
	
func _make_test_text_blip() -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	const DURATION := 0.05
	const FREQUENCY := 975.0

	var sample_count := int(SAMPLE_RATE * DURATION)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)

	for i in range(sample_count):
		var t := float(i) / float(SAMPLE_RATE)

		# Kurzer Fade-out, damit der Blip nicht hart klickt.
		var envelope := 1.0 - float(i) / float(sample_count)

		var wave := sin(TAU * FREQUENCY * t)
		var sample := int(
			wave
			* envelope
			* 0.25
			* 32767.0
		)

		pcm.encode_s16(i * 2, sample)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm

	return stream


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
	default_text_sound = _make_test_text_blip()

	if text_sound == null:
		text_sound = default_text_sound

	start([
	"* Zeile eins&* Zeile zwei/",
	"* Lang langer langer langer langer langer Text fuer automatisches Wrapping/",
	"* Vorher^5Nach Pause/",
	"\\c#FF0000* Rot \\c0Weiss/",
	"\\ac* CENTERED/",
	"\\T2* EFFECT/%"
])


#Oke als nächstes würde ich glaub sogar etwas in Richtung Dialog Database anlegen oder so idk
#Und dann halt den automatischen Dialogstarter am Start entfernen und stattdessen einen an den Schuhschrank knüpfen
