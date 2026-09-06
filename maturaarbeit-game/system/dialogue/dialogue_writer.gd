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

@onready var text_sound_player: AudioStreamPlayer = $TextSoundPlayer
@onready var one_shot_player: AudioStreamPlayer = $OneShotPlayer

@export var text_sound: AudioStream
@export var one_shot_sounds: Array[AudioStream] = []

var suppress_text_sound := false

var shake := 0.0
var special := 0

var effect_time := 0.0
var specfade := 1.0

var animated_effects_active := false
var special3_active := false

var special3_trails: Array[Vector2] = []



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
		
	effect_time += delta * 60.0

	if special3_active:
		_update_special3_trails(delta)

	if animated_effects_active:
		queue_redraw()


func _update_special3_trails(delta: float) -> void:
	var frame_scale := delta * 60.0

	for i in range(special3_trails.size()):
		var direction_degrees := randf_range(315.0, 330.0)
		var direction_radians := deg_to_rad(direction_degrees)

		var movement := Vector2(
			cos(direction_radians),
			-sin(direction_radians)
		) * 2.0 * frame_scale

		special3_trails[i] += movement

		if special3_trails[i].x >= 40.0:
			special3_trails[i] = Vector2.ZERO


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

		_draw_character_entry(entry)
		
		
func _draw_character_entry(entry: Dictionary) -> void:
	var char_position: Vector2 = entry["position"]
	var character: String = entry["character"]
	var color: Color = entry["color"]

	var entry_shake := float(entry.get("shake", 0.0))
	var entry_special := int(entry.get("special", 0))

	match entry_special:
		0:
			_draw_normal_character(
				character,
				char_position,
				color,
				entry_shake
			)

		1:
			_draw_special_1(
				character,
				char_position,
				color,
				entry_shake
			)

		2:
			_draw_special_2(
				character,
				char_position,
				color
			)

		3:
			_draw_special_3(
				character,
				char_position
			)
		
		
func _draw_normal_character(
	character: String,
	char_position: Vector2,
	color: Color,
	shake_amount: float
) -> void:
	draw_char(
		DIALOGUE_FONT,
		char_position + _get_shake_offset(shake_amount),
		character,
		FONT_SIZE,
		color
	)
	
	
func _get_shake_offset(amount: float) -> Vector2:
	if amount <= 0.0:
		return Vector2.ZERO

	return Vector2(
		round(randf_range(0.0, amount)),
		round(randf_range(0.0, amount))
	)
		
		
func _draw_special_1(
	character: String,
	char_position: Vector2,
	color: Color,
	shake_amount: float
) -> void:
	var shadow_position := (
		char_position
		+ _get_shake_offset(shake_amount)
		+ Vector2.ONE
	)

	var main_position := (
		char_position
		+ _get_shake_offset(shake_amount)
	)

	var shadow_color: Color

	if color != Color.WHITE and color != Color.BLACK:
		shadow_color = Color(
			color.r,
			color.g,
			color.b,
			0.3
		)
	else:
		shadow_color = Color(0.15, 0.15, 0.3, 1.0)

	draw_char(
		DIALOGUE_FONT,
		shadow_position,
		character,
		FONT_SIZE,
		shadow_color
	)

	draw_char(
		DIALOGUE_FONT,
		main_position,
		character,
		FONT_SIZE,
		color
	)
	
	
func _draw_special_2(
	character: String,
	char_position: Vector2,
	color: Color
) -> void:
	var wave := sin(effect_time / 14.0)

	_draw_char_alpha(
		character,
		char_position,
		color,
		1.0 * specfade
	)

	var side_alpha := (
		0.3 + wave * 0.1
	) * specfade

	var diagonal_alpha := (
		0.08 + wave * 0.04
	) * specfade

	var side_offsets := [
		Vector2(1, 0),
		Vector2(-1, 0),
		Vector2(0, 1),
		Vector2(0, -1)
	]

	for offset in side_offsets:
		_draw_char_alpha(
			character,
			char_position + offset,
			color,
			side_alpha
		)

	var diagonal_offsets := [
		Vector2(1, 1),
		Vector2(-1, -1),
		Vector2(-1, 1),
		Vector2(1, -1)
	]

	for offset in diagonal_offsets:
		_draw_char_alpha(
			character,
			char_position + offset,
			color,
			diagonal_alpha
		)
		
		
func _draw_char_alpha(
	character: String,
	char_position: Vector2,
	color: Color,
	alpha: float
) -> void:
	var draw_color := Color(
		color.r,
		color.g,
		color.b,
		color.a * clampf(alpha, 0.0, 1.0)
	)

	draw_char(
		DIALOGUE_FONT,
		char_position,
		character,
		FONT_SIZE,
		draw_color
	)
	
	
func _draw_special_3(
	character: String,
	char_position: Vector2
) -> void:
	var white := Color.WHITE

	var main_offset := Vector2(
		sin(effect_time / 4.0),
		cos(effect_time / 4.0)
	).round()

	draw_char(
		DIALOGUE_FONT,
		char_position + main_offset,
		character,
		FONT_SIZE,
		white
	)

	var ghost_color := Color(
		1.0,
		1.0,
		1.0,
		0.5
	)

	for divisor in [5.0, 7.0, 9.0]:
		var ghost_offset := Vector2(
			sin(effect_time / divisor),
			cos(effect_time / divisor)
		).round()

		draw_char(
			DIALOGUE_FONT,
			char_position + ghost_offset,
			character,
			FONT_SIZE,
			ghost_color
		)

	for trail in special3_trails:
		var alpha: float = clampf(
			((40.0 - trail.x) / 40.0) * 0.7,
			0.0,
			1.0
		)

		draw_char(
			DIALOGUE_FONT,
			char_position + trail.round(),
			character,
			FONT_SIZE,
			Color(1.0, 1.0, 1.0, alpha)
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


func _reset_special3_trails() -> void:
	special3_trails.clear()

	for i in range(7):
		special3_trails.append(
			Vector2(i * 6.0, i * 6.0)
		)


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
	_apply_text_type("0")
	
	text = _format_message(messages[msg_no])

	text_alignment = _get_message_alignment(text)
	alignment_offset_x = _get_alignment_offset(text)

	pos = 0
	halted = false
	ending = false

	typing_timer = 0.0
	pause_timer = 0.0

	current_color = default_color

	visible_characters.clear()
	
	effect_time = 0.0
	animated_effects_active = false
	special3_active = false
	_reset_special3_trails()

	queue_redraw()
	
	
func _get_message_alignment(source: String) -> String:
	var i := 0

	while i < source.length():
		if source.substr(i, 1) == "\\":
			var token_length := _get_command_token_length(source, i)

			if token_length > 0:
				if source.substr(i + 1, 1) == "a":
					return source.substr(i + 2, 1)

				i += token_length
				continue

		i += 1

	return ""


func _get_max_visible_line_length(source: String) -> int:
	var current_length := 0
	var max_length := 0
	var i := 0

	while i < source.length():
		var character := source.substr(i, 1)

		if character == "&":
			max_length = max(max_length, current_length)
			current_length = 0
			i += 1
			continue

		if character == "^":
			i += min(2, source.length() - i)
			continue

		if character == "/":
			if i + 1 < source.length() \
			and source.substr(i + 1, 1) == "%":
				i += 2
			else:
				i += 1

			continue

		if character == "\\":
			var token_length := _get_command_token_length(source, i)

			if token_length > 0:
				i += token_length
				continue

		current_length += 1
		i += 1

	max_length = max(max_length, current_length)

	return max_length
	
	
func _get_alignment_offset(source: String) -> float:
	if text_alignment != "c":
		return 0.0

	var max_line_length := _get_max_visible_line_length(source)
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
	
	if shake > 0.0 or special >= 2:
		animated_effects_active = true

	if special == 3:
		special3_active = true
	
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
	current_text_type = type_code

	# Gemeinsamer Default
	rate = 1.0
	hspace = DEFAULT_HSPACE
	vspace = DEFAULT_VSPACE
	text_sound = default_text_sound
	shake = 0.0
	special = 0

	match type_code:
		"0":
			pass

		"1":
			# Temporärer Slow-Test
			rate = 3.0

		"2":
			# Temporärer Special-1-Test
			special = 1

		"3":
			# Temporärer Special-2-Test
			special = 2

		"4":
			# Temporärer Special-3-Test
			special = 3

		"5":
			# Temporärer Shake-Test
			shake = 2.0

		_:
			push_warning(
				"[DialogueWriter] Unknown text type: %s" % type_code
			)
	
	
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
	_reset_special3_trails()

	if text_sound == null:
		text_sound = default_text_sound

	start([
	"* Normal normal normal.\\T1 Slow slow slow.\\T0 Normal again./%"
])


#Oke als nächstes würde ich glaub sogar etwas in Richtung Dialog Database anlegen oder so idk
#Und dann halt den automatischen Dialogstarter am Start entfernen und stattdessen einen an den Schuhschrank knüpfen
