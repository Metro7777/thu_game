class_name DialogueWriter
extends Node2D

signal finished

signal message_started(message_index: int)


signal choice_selected(
	choice_set: int,
	option_index: int,
	option: String
)

const DIALOGUE_FONT: Font = preload("res://fonts/8bitoperator_jve.ttf")

const FONT_SIZE := 16
const DEFAULT_HSPACE := 8.0
const DEFAULT_VSPACE := 18.0
const DEFAULT_CHARLINE := 33

const CHOICE_SELECTED_COLOR := Color("#484390")
var choice_selected_color := CHOICE_SELECTED_COLOR
var center_each_line := false
var choice_row_offset := 0
var dialogue_choice: DialogueChoice = DialogueChoice.new()

# Nur für die einzelne Proceed-Choice im Battle.
var single_choice_bottom_right := false
var story_vertical_choices := false
var choice_sets: Array = []
var choice_set_no := 0
var custom_blip: Callable
var use_iv_voice := false
var custom_rate_multiplier := 1.0
var choice_highlight_enabled := true
var battle_long_choices := false
var choice_typing := false
var choice_option_index := 0
var choice_character_index := 0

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

# Nur für Battle-Instanzen einschalten.
# Normale Story-Dialoge bleiben unverändert.
var compact_choices := false
var choices_interactive_during_typing := false
var choice_typing_multiplier := 1
var compact_choice_font_size := 12


var battle_observation_choices := false
var battle_observation_locked_indices: Array[int] = []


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


# ==========================================
# INITIALIZATION / LIFECYCLE
# ==========================================

func _ready() -> void:
	default_text_sound = _make_test_text_blip()

	if text_sound == null:
		text_sound = default_text_sound

	set_process(false)
	set_process_unhandled_input(false)
	
	dialogue_choice.selection_changed.connect(
	_on_choice_selection_changed
)

	dialogue_choice.choice_confirmed.connect(
	_on_choice_confirmed
)


func start(
	new_messages: Array[String],
	new_choice_sets: Array = []
) -> void:
	messages = new_messages.duplicate()
	choice_sets = new_choice_sets.duplicate(true)

	msg_no = 0
	choice_set_no = 0

	if messages.is_empty():
		_finish()
		return

	set_process(true)
	set_process_unhandled_input(true)

	_load_message()


func _finish() -> void:
	set_process(false)
	set_process_unhandled_input(false)

	finished.emit()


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
	
	message_started.emit(msg_no)


func _next_message() -> void:
	msg_no += 1

	if msg_no >= messages.size():
		_finish()
		return

	_load_message()




# ==========================================
# INPUT / TYPEWRITER
# ==========================================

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
		if choice_typing:
			for i in range(maxi(1, choice_typing_multiplier)):
				if not choice_typing:
					break

				_process_next_choice_character()
		else:
			_process_next_token()


		typing_timer = _rate_to_seconds(rate)


func _unhandled_input(event: InputEvent) -> void:
	
	if (
		dialogue_choice.active
		and (
			not choice_typing
			or choices_interactive_during_typing
		)
	):

		if dialogue_choice.handle_input(event):
			get_viewport().set_input_as_handled()
			return
		
	if event.is_action_pressed("interact"):
		if halted:
			if ending:
				_finish()
			else:
				_next_message()

			get_viewport().set_input_as_handled()
			return

		if skippable:
			_reveal_until_halt()

		get_viewport().set_input_as_handled()


func _process_next_token() -> void:
	if pos >= text.length():
		halted = true
		ending = msg_no >= messages.size() - 1
		return

	var token: Dictionary = markup.read_token(
		text,
		pos
	)

	match token["type"]:
		"line_break":
			_add_line_break()
			pos += int(token["length"])

		"halt":
			pos += int(token["length"])
			halted = true

		"dialog_end":
			pos += int(token["length"])
			halted = true
			ending = true

		"pause":
			pause_timer = _pause_level_to_seconds(
				int(token["level"])
			)

			pos += int(token["length"])

		"command":
			if _execute_command(token):
				pos += int(token["length"])
			else:
				_add_character("\\")
				pos += 1

		"character":
			_add_character(
				String(token["character"])
			)

			pos += int(token["length"])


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


func _execute_command(
	token: Dictionary
) -> bool:
	var command: String = token["command"]
	var argument: String = token["argument"]

	match command:

		"A":
			if argument != "1":
				return false

			halted = true
			call_deferred("_next_message")

		"L":
			_add_character(argument)


		"s":
			if argument == "0":
				skippable = false
			elif argument == "1":
				skippable = true
			else:
				return false

		"c":
			if argument == "0":
				current_color = default_color

			elif argument.begins_with("#"):
				if not Color.html_is_valid(argument):
					push_warning(
						"[DialogueWriter] Invalid hex color: %s"
						% argument
					)
				else:
					current_color = Color.html(argument)

			else:
				return false

		"a":
			if argument != "c":
				return false

		"S":
			if not argument.is_valid_int():
				return false

			var sound_id := argument.to_int()

			if (
				sound_id < 0
				or sound_id >= one_shot_sounds.size()
			):
				push_warning(
					"[DialogueWriter] Missing one-shot sound ID: %d"
					% sound_id
				)
			else:
				var sound := one_shot_sounds[sound_id]

				if sound != null:
					one_shot_player.stream = sound
					one_shot_player.play()

		"T":
			_apply_text_type(argument)

		"C":
			if not argument.is_valid_int():
				return false

			var option_count := argument.to_int()

			
			if (
				option_count < 1
				or option_count > 4
				or (
					option_count == 1
					and not single_choice_bottom_right
				)
			):

				push_warning(
					"[DialogueWriter] Dialogue choices support only 2 to 4 options."
				)
				return false

			if not _start_choice(option_count):
				return false

		_:
			return false

	return true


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

	rate = float(preset["rate"]) * custom_rate_multiplier
	hspace = float(preset["hspace"])
	vspace = float(preset["vspace"])

	text_sound = preset["text_sound"] as AudioStream

	shake = float(preset["shake"])
	special = int(preset["special"])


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


func _has_visible_text() -> bool:
	for entry in visible_characters:
		if not entry.get("line_break", false):
			return true

	return false




# ==========================================
# GLYPHS / LAYOUT
# ==========================================

func _draw() -> void:
	for entry in visible_characters:
		if entry.get("line_break", false):
			continue
			
		if String(entry.get("character", "")).is_empty():
			continue


		var draw_entry: Dictionary = entry

		# Zentrale Choice-Markierung.
		
		if (
			dialogue_choice.active
			and choice_highlight_enabled
			and entry.has("choice_index")
		):


			draw_entry = entry.duplicate()

			
			if (
				int(entry["choice_index"])
				== dialogue_choice.get_selected_index()
				and not bool(
					entry.get("battle_observation_locked", false)
				)
			):
				draw_entry["color"] = choice_selected_color


		# Standardtext bleibt IMMER 16 px.
		var glyph_size: int = FONT_SIZE

		# Nur speziell markierte Battle-Choices: 8 px.
		
		if bool(entry.get("compact_choice", false)):
			glyph_size = compact_choice_font_size


		# MUSS innerhalb der for-Schleife stehen,
		# aber ausserhalb der Choice-Bedingung!
		effects.draw_character(
			self,
			DIALOGUE_FONT,
			glyph_size,
			draw_entry
		)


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


func _add_line_break() -> void:
	visible_characters.append({
		"character": "",
		"position": Vector2.ZERO,
		"color": Color.WHITE,
		"line_break": true
	})


func _get_next_character_position() -> Vector2:
	var line := 0
	var column := 0

	for entry in visible_characters:
		if entry.get("line_break", false):
			line += 1
			column = 0
		else:
			column += 1

	var offset := alignment_offset_x

	if center_each_line and text_alignment == "c":
		var lines := text.split("&")

		if line < lines.size():
			var length := markup.get_max_visible_line_length(
				lines[line]
			)

			offset = roundf(
				get_viewport_rect().size.x / 2.0
				- position.x
				- length * hspace / 2.0
			)

	return Vector2(
		offset + column * hspace,
		line * vspace
	)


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


func center_page_vertically(
	_message_index: int,
	center_y: float = 120.0
) -> void:
	var line_count := text.split("&").size()

	position.y = roundf(
		center_y
		+ (
			DIALOGUE_FONT.get_ascent(FONT_SIZE)
			- DIALOGUE_FONT.get_descent(FONT_SIZE)
		) * 0.5
		- float(line_count - 1) * vspace * 0.5
	)




# ==========================================
# CHOICES
# ==========================================

func _start_choice(option_count: int) -> bool:
	if option_count >= 3 and _has_visible_text():
		push_warning(
			"[DialogueWriter] \\C3 and \\C4 must use their own message."
		)
		return false

	if choice_set_no >= choice_sets.size():
		push_warning(
			"[DialogueWriter] Missing choice set for \\C%d."
			% option_count
		)
		return false
		
	var choice_data: Dictionary = choice_sets[
		choice_set_no
	]

	var raw_options: Array = choice_data.get(
		"options",
		[]
	)
	var options: Array[String] = []

	for option in raw_options:
		options.append(String(option))

	if options.size() != option_count:
		push_warning(
			"[DialogueWriter] \\C%d expected %d options, received %d."
			% [
				option_count,
				option_count,
				options.size()
			]
		)
		return false

	if not dialogue_choice.start(options):
		return false
	if story_vertical_choices:
		dialogue_choice.command.columns = 1
	if battle_long_choices:
		dialogue_choice.command.columns = 1
	
	if battle_observation_choices:
		dialogue_choice.command.columns = 1

		# Wenn alle Observations gesperrt sind,
		# existiert noch keine gültige Auswahl.
		if battle_observation_locked_indices.size() == options.size():
			dialogue_choice.command.selected_index = -1



	choice_typing = true
	choice_option_index = 0
	choice_character_index = 0

	return true


func _process_next_choice_character() -> void:
	var options := dialogue_choice.options

	if choice_option_index >= options.size():
		choice_typing = false
		return

	var option: String = options[choice_option_index]

	if choice_character_index >= option.length():
		choice_option_index += 1
		choice_character_index = 0
		return

	var character := option.substr(
		choice_character_index,
		1
	)

	_add_choice_character(
		character,
		choice_option_index,
		choice_character_index
	)

	choice_character_index += 1


func _add_choice_character(
	character: String,
	option_index: int,
	character_index: int
) -> void:
	
	if battle_long_choices:
		_add_long_battle_choice_character(
			character,
			option_index,
			character_index
		)
		return
	if battle_observation_choices:
		_add_battle_observation_choice_character(
			character,
			option_index,
			character_index
		)
		return
		
	
	if compact_choices:
		_add_compact_choice_character(
			character,
			option_index,
			character_index
		)
		return


	var option_count: int = dialogue_choice.options.size()

	var grid_column: int = option_index % 2
	var grid_row: int = 0

	if (
		option_count == 1
		and single_choice_bottom_right
	):
		grid_column = 1
		grid_row = 2

	elif option_count == 2:
		grid_row = 2
	else:
		# 3/4 Choices:
		# A B oben, C D unten.
		grid_row = floori(
			float(option_index) / 2.0
		) * 2
	if story_vertical_choices:
		grid_column = 0
		grid_row = option_index * 2 + choice_row_offset
	var option: String = dialogue_choice.options[
		option_index
	]

	# Entspricht optisch dem Platz von "* ".
	var side_padding := hspace * 2.0

	# Unsere normale Textbreite:
	# 33 Zeichen * 8 Pixel = 264 Pixel standardmässig.
	var dialogue_width := charline * hspace

	var start_x: float

	if story_vertical_choices and center_each_line:
		var option_width := option.length() * hspace

		start_x = roundf(
			get_viewport_rect().size.x / 2.0
			- position.x
			- option_width / 2.0
		)

	elif grid_column == 0:

		# Linke Optionen:
		# Zwei Zeichenplätze Abstand von links.
		start_x = side_padding
	else:
		# Rechte Optionen:
		# Rechtsbündig mit demselben Abstand von rechts.
		var option_width := option.length() * hspace

		start_x = (
			dialogue_width
			- side_padding
			- option_width
		)

	var char_position := Vector2(
		start_x + character_index * hspace,
		grid_row * vspace
	)

	var baseline_position := Vector2(
		char_position.x,
		char_position.y
		+ DIALOGUE_FONT.get_ascent(FONT_SIZE)
	)

	visible_characters.append({
		"character": character,
		"position": baseline_position,
		"color": current_color,
		"shake": shake,
		"special": special,
		"choice_index": option_index
	})

	effects.register_character(
		shake,
		special
	)

	if _should_play_text_sound(character):
		_play_text_sound()

	queue_redraw()


func _add_battle_observation_choice_character(
	character: String,
	option_index: int,
	character_index: int
) -> void:
	var locked := (
		option_index in battle_observation_locked_indices
	)

	var text_color := Color.WHITE

	if locked:
		text_color = Color(0.5, 0.5, 0.5)

	
		
	var font_size: int = FONT_SIZE
	var row_spacing := 19.0

	var option_text: String = dialogue_choice.options[option_index]

	# Originale 16-px-Font, aber bei langen
	# Einträgen etwas engerer Zeichenabstand.
	var letter_spacing := minf(
		DEFAULT_HSPACE,
		276.0 / maxf(1.0, float(option_text.length()))
	)



	var baseline := Vector2(
		4.0 + float(character_index) * letter_spacing,
		float(option_index) * row_spacing
		+ DIALOGUE_FONT.get_ascent(font_size)
	)

	visible_characters.append({
		"character": character,
		"position": baseline,
		"color": text_color,
		"shake": shake,
		"special": special,
		"choice_index": option_index,
		"battle_observation_locked": locked,
		"compact_choice": false
	})

	effects.register_character(shake, special)

	if _should_play_text_sound(character):
		_play_text_sound()

	queue_redraw()


func _add_long_battle_choice_character(
	character: String,
	option_index: int,
	character_index: int
) -> void:
	var option: String = dialogue_choice.options[option_index]

	var font_size := compact_choice_font_size

	var letter_spacing := minf(
		6.0,
		258.0 / maxf(1.0, float(option.length()))
	)

	var baseline := Vector2(
		roundf(4.0 + float(character_index) * letter_spacing),
		float(option_index) * 14.0
		+ DIALOGUE_FONT.get_ascent(font_size)
	)

	visible_characters.append({
		"character": character,
		"position": baseline,
		"color": current_color,
		"shake": shake,
		"special": special,
		"choice_index": option_index,
		"compact_choice": true
	})

	effects.register_character(shake, special)

	if _should_play_text_sound(character):
		_play_text_sound()

	queue_redraw()


func _add_single_battle_choice_character(
	character: String,
	option_index: int,
	character_index: int
) -> void:
	var option: String = dialogue_choice.options[option_index]

	var letter_spacing := 6.0
	var font_size := compact_choice_font_size

	# Relativ zum Writer bei (29, 170).
	# Die Choice sitzt unten rechts im Panel.
	var text_width := float(option.length()) * letter_spacing
	var start_x := 260.0 - text_width

	var baseline := Vector2(
		start_x + float(character_index) * letter_spacing,
		44.0 + DIALOGUE_FONT.get_ascent(font_size)
	)

	visible_characters.append({
		"character": character,
		"position": baseline,
		"color": current_color,
		"shake": shake,
		"special": special,
		"choice_index": option_index,
		"compact_choice": true
	})

	effects.register_character(shake, special)

	if _should_play_text_sound(character):
		_play_text_sound()

	queue_redraw()


func _add_compact_choice_character(
	character: String,
	option_index: int,
	character_index: int
) -> void:
	
	
	if (
		single_choice_bottom_right
		and dialogue_choice.options.size() == 1
	):
		_add_single_battle_choice_character(
			character,
			option_index,
			character_index
		)
		return

	
	const MAX_CHARS := 20
	const MINI_SPACING := 6.0
	const MINI_LINE_HEIGHT := 12.0


	var option: String = dialogue_choice.options[option_index]

	# Möglichst an einem Leerzeichen umbrechen.
	var split_at := -1

	if option.length() > MAX_CHARS:
		split_at = MAX_CHARS

		for j in range(MAX_CHARS, 8, -1):
			if option.substr(j, 1) == " ":
				split_at = j
				break

	var second_start := split_at

	if (
		split_at >= 0
		and option.substr(split_at, 1) == " "
	):
		if character_index == split_at:
			return

		second_start = split_at + 1

	var mini_line := 0
	var local_index := character_index

	if split_at >= 0 and character_index >= second_start:
		mini_line = 1
		local_index = character_index - second_start

	# Maximal zwei Zeilen.
	if local_index >= MAX_CHARS:
		return

	var displayed_character := character

	# Bei extrem langen Einträgen Ellipse anzeigen.
	if (
		mini_line == 1
		and option.length() - second_start > MAX_CHARS
		and local_index >= MAX_CHARS - 3
	):
		displayed_character = "."

	var column := option_index % 2
	var row_offset := 0.0

	if dialogue_choice.options.size() == 2:
		row_offset = 24.0
	else:
		row_offset = (
			float(floori(float(option_index) / 2.0))
			* 36.0
		)

	var x_offset := 4.0 if column == 0 else 140.0
	var mini_font_size := compact_choice_font_size

	var baseline := Vector2(
		x_offset + float(local_index) * MINI_SPACING,
		row_offset
		+ float(mini_line) * MINI_LINE_HEIGHT
		+ DIALOGUE_FONT.get_ascent(mini_font_size)
	)

	visible_characters.append({
		"character": displayed_character,
		"position": baseline,
		"color": current_color,
		"shake": shake,
		"special": special,
		"choice_index": option_index,
		"compact_choice": true
	})

	effects.register_character(shake, special)

	if _should_play_text_sound(displayed_character):
		_play_text_sound()

	queue_redraw()


func _on_choice_selection_changed(
	_index: int
) -> void:
	queue_redraw()


func _on_choice_confirmed(
	index: int,
	option: String
) -> void:
	var completed_choice_set := choice_set_no

	dialogue_choice.stop()
	choice_typing = false

	choice_selected.emit(
		completed_choice_set,
		index,
		option
	)

	choice_set_no += 1

	if msg_no >= messages.size() - 1:
		_finish()
	else:
		_next_message()




# ==========================================
# AUDIO
# ==========================================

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
	if custom_blip.is_valid():
		custom_blip.call()
		return

	if use_iv_voice:
		IVVoice.play(text_sound_player)
		return

	play_default_blip()


func play_default_blip() -> void:
	text_sound_player.pitch_scale = 1.0
	text_sound_player.stream = text_sound
	text_sound_player.play()


func _make_test_text_blip() -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	const DURATION := 0.05
	const FREQUENCY := 981.0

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




# ==========================================
# SHARED PLAIN-TEXT / HUD UTILITIES
# ==========================================

# For the IV encounter, which has a separate cinematic state machine.
# The caller controls scene-specific timing; text advancement lives here.
static func advance_plain_reveal(
	value: String,
	count: int,
	elapsed: float,
	delay_for_index: Callable,
	on_character: Callable
) -> Dictionary:
	while count < value.length():
		var delay := maxf(0.01, float(delay_for_index.call(count)))
		if elapsed < delay:
			break

		elapsed -= delay
		var character := value.substr(count, 1)
		count += 1
		if on_character.is_valid():
			on_character.call(character)

	return {
		"count": count,
		"elapsed": elapsed,
		"typing": count < value.length()
	}


static func make_label(
	value: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int = FONT_SIZE,
	color: Color = Color.WHITE,
	outline: int = 0
) -> Label:
	var label := Label.new()
	label.text = value
	label.position = label_position
	label.size = label_size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", DIALOGUE_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", outline)

	return label

# Reusable timed reveal for a static UI Label (not a second dialogue writer).
static func reveal_label(
	label: Label,
	seconds_per_character: float,
	on_character: Callable = Callable()
) -> void:
	label.visible_characters = 0

	for i in range(label.text.length()):
		if not is_instance_valid(label) or not label.is_inside_tree():
			return
		label.visible_characters = i + 1
		if on_character.is_valid():
			on_character.call(label.text.substr(i, 1))
		await PauseClock.timer(label.get_tree(), seconds_per_character).timeout
