
extends Node2D


const FONT = DialogueWriter.DIALOGUE_FONT
const FONT_SIZE := 16
const CHAR_WIDTH := 8.0
const LINE_HEIGHT := 18.0

const BOX_SCENE = preload(
	"res://system/dialogue/DialogueBox.tscn"
)

const EYES_IDLE = preload(
	"res://textures/dialogue/innervoice/iv_eyes_idle.png"
)

const EYES_WINK = preload(
	"res://textures/dialogue/innervoice/iv_eyes_wink.png"
)

const MOUTH_SMILE = preload(
	"res://textures/dialogue/innervoice/iv_mouth_smile.png"
)

const MOUTH_TALK = preload(
	"res://textures/dialogue/innervoice/iv_mouth_smiletalk.png"
)

const VOICE_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]


@export var voice_pitch := 0.567
@export var pitch_variation := 0.067
@export var voice_volume := 0.0
@export var typing_delay := 0.18

@export var greeting_move_duration := 1.8
@export var box_fade_duration := 0.6
@export var face_reveal_duration := 2.5
@export var face_pause_duration := 2.0
@export var mouth_frame_duration := 0.12
@export var choice_typing_delay := 0.035


var state := "greeting"

var panel: Panel
var ink: Node2D

var face: Node2D
var eyes: Sprite2D
var mouth: Sprite2D
var voice: AudioStreamPlayer

var choice := DialogueChoice.new()

var greeting_visible := true
var greeting_y := 120.0
var first_line_y := 0.0

var type_text := ""
var visible_count := 0
var typing := false
var type_elapsed := 0.0

var page_text := ""
var pages: Array[String] = []
var page_index := 0
var page_group := ""

var choice_visible := 0
var choice_elapsed := 0.0

var mouth_elapsed := 0.0
var mouth_open := false
var wink_left := 0.0


func _ready() -> void:
	z_index = 102

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_create_panel()
	_create_face()

	ink = Node2D.new()
	ink.z_index = 2
	add_child(ink)

	ink.draw.connect(_draw_ink)

	voice = AudioStreamPlayer.new()
	add_child(voice)

	choice.choice_confirmed.connect(
		_on_choice_confirmed
	)


func start() -> void:
	voice.volume_db = voice_volume

	first_line_y = (
		170.0 + FONT.get_ascent(FONT_SIZE)
	)

	greeting_y = 120.0 + (
		FONT.get_ascent(FONT_SIZE)
		- FONT.get_descent(FONT_SIZE)
	) * 0.5

	state = "greeting"
	greeting_visible = true

	_begin_typing("Hallo Ari.")


# ==========================================
# VISUALS
# ==========================================


func _create_panel() -> void:
	var template := BOX_SCENE.instantiate()

	panel = template.get_node("Panel") as Panel

	template.remove_child(panel)
	template.free()

	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0

	add_child(panel)

	panel.hide()


func _create_face() -> void:
	face = Node2D.new()
	face.position = Vector2(160, 100)
	face.z_index = 1

	add_child(face)

	eyes = Sprite2D.new()
	eyes.texture = EYES_IDLE
	eyes.centered = false
	eyes.position = Vector2(-40, -40)

	face.add_child(eyes)

	mouth = Sprite2D.new()
	mouth.texture = MOUTH_SMILE
	mouth.centered = false
	mouth.position = Vector2(
		-40,
		40 - MOUTH_SMILE.get_height()
	)

	face.add_child(mouth)

	face.hide()
	
	print("IV Eyes: ", EYES_IDLE.get_size())
	print("IV Mouth: ", MOUTH_SMILE.get_size())
	print("IV Mouth Talk: ", MOUTH_TALK.get_size())

# ==========================================
# TYPEWRITER / VOICE
# ==========================================


func _begin_typing(value: String) -> void:
	type_text = value
	visible_count = 0
	type_elapsed = 0.0
	typing = not value.is_empty()

	mouth_elapsed = 0.0
	mouth_open = false
	mouth.texture = MOUTH_SMILE

	ink.queue_redraw()


func _play_blip(character: String) -> void:
	if character in [
		" ", "\n", ".", ",", "!", "?", ":", ";"
	]:
		return

	voice.stream = VOICE_BLIPS.pick_random()

	voice.pitch_scale = maxf(
		0.1,
		voice_pitch + randf_range(
			-pitch_variation,
			pitch_variation
		)
	)

	voice.play()


func _process(delta: float) -> void:
	if typing:
		type_elapsed += delta

		var delay := maxf(
			0.01,
			typing_delay
		)

		while (
			type_elapsed >= delay
			and typing
		):
			type_elapsed -= delay

			visible_count += 1

			var character := type_text.substr(
				visible_count - 1,
				1
			)

			_play_blip(character)

			if visible_count >= type_text.length():
				typing = false

	# Choices werden separat geschrieben.
	if choice.active:
		choice_elapsed += delta

		var delay := maxf(
			0.01,
			choice_typing_delay
		)

		while choice_elapsed >= delay:
			choice_elapsed -= delay

			choice_visible = mini(
				choice_visible + 1,
				_choice_total_length()
			)

	_update_face(delta)

	ink.queue_redraw()


func _update_face(delta: float) -> void:
	if not face.visible:
		return

	# Zwinkern beenden.
	if wink_left > 0.0:
		wink_left -= delta

		if wink_left <= 0.0:
			eyes.texture = EYES_IDLE

	# Mundanimation nur beim Schreiben.
	if not typing:
		mouth.texture = MOUTH_SMILE
		mouth_elapsed = 0.0
		mouth_open = false
		return

	mouth_elapsed += delta

	if mouth_elapsed >= mouth_frame_duration:
		mouth_elapsed = 0.0

		mouth_open = not mouth_open

		mouth.texture = (
			MOUTH_TALK
			if mouth_open
			else MOUTH_SMILE
		)


# ==========================================
# GREETING TRANSITION
# ==========================================


func _lower_greeting() -> void:
	state = "lowering"

	var tween := create_tween()

	tween.tween_property(
		self,
		"greeting_y",
		first_line_y,
		greeting_move_duration
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	await tween.finished

	# Erst jetzt bildet sich die Dialogbox.
	panel.show()

	var box_tween := create_tween()

	box_tween.tween_property(
		panel,
		"modulate:a",
		1.0,
		box_fade_duration
	)

	await box_tween.finished

	_open_choices(
		["Wer bist du?!", "..."],
		"first_choice"
	)


# ==========================================
# CHOICES
# ==========================================


func _open_choices(
	options: Array[String],
	next_state: String
) -> void:
	state = next_state

	choice_visible = 0
	choice_elapsed = 0.0

	choice.start(options)


func _choice_total_length() -> int:
	var total := 0

	for option in choice.options:
		total += option.length()

	return total


func _on_choice_confirmed(
	index: int,
	_option: String
) -> void:
	choice.stop()

	match state:
		"first_choice":
			if index == 0:
				_begin_common_dialogue()
			else:
				_begin_hesitation_dialogue()

		"hesitation_choice":
			_begin_common_dialogue()


# ==========================================
# DIALOGUE ROUTES
# ==========================================


func _begin_hesitation_dialogue() -> void:
	_begin_pages(
		[
			"Du wolltest eine andere\nEntscheidung treffen",
			"Aber es gab keine andere\nEntscheidung",
			"Was geschieht,\nwird unumkehrbar.",
			""
		],
		"hesitation"
	)


func _begin_common_dialogue() -> void:
	_begin_pages(
		[
			"Exzellente Frage",
			"Ich bin...",
			"",
			"Ähm..",
			"Äh- Also...",
			""
		],
		"common"
	)


func _begin_pages(
	new_pages: Array[String],
	group: String
) -> void:
	# Hallo Ari verschwindet im selben Frame,
	# in dem die neue Seite beginnt.
	greeting_visible = false

	state = "pages"

	pages = new_pages.duplicate()
	page_group = group
	page_index = 0

	_show_current_page()


func _show_current_page() -> void:
	page_text = pages[page_index]

	_begin_typing(page_text)


func _advance_page() -> void:
	page_index += 1

	if page_index < pages.size():
		_show_current_page()
		return

	page_text = ""
	_begin_typing("")

	match page_group:
		"hesitation":
			_open_choices(
				["W-Wer... Wer bist du...?"],
				"hesitation_choice"
			)

		"common":
			_reveal_face()


# ==========================================
# IV REVEAL
# ==========================================


func _reveal_face() -> void:
	state = "face_reveal"

	face.scale = Vector2(0.2, 0.2)
	face.modulate = Color.BLACK

	eyes.texture = EYES_IDLE
	mouth.texture = MOUTH_SMILE

	face.show()

	var tween := create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		face,
		"scale",
		Vector2.ONE,
		face_reveal_duration
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT
	)

	tween.tween_property(
		face,
		"modulate",
		Color.WHITE,
		face_reveal_duration
	)

	await tween.finished

	# IV schaut Ari schweigend an.
	await get_tree().create_timer(
		face_pause_duration
	).timeout

	# IV zwinkert für exakt 0.5 Sekunden.
	eyes.texture = EYES_WINK

	await get_tree().create_timer(0.5).timeout

	# Augen wieder öffnen.
	eyes.texture = EYES_IDLE

	# Kurze, unangenehme Stille.
	await get_tree().create_timer(0.75).timeout

	# Erst jetzt beginnt IV zu sprechen.
	state = "identity"

	page_text = "Ich bin deine innere Stimme."

	_begin_typing(page_text)


# ==========================================
# TEXT RENDERING
# ==========================================


func _draw_ink() -> void:
	if greeting_visible:
		_draw_centered_line(
			"Hallo Ari.",
			greeting_y,
			visible_count,
			Color.WHITE
		)

	else:
		_draw_page()

	if choice.active:
		_draw_choices()


func _draw_centered_line(
	value: String,
	y: float,
	count: int,
	color: Color
) -> void:
	var x := 160.0 - (
		value.length() * CHAR_WIDTH
	) * 0.5

	_draw_line(
		value,
		Vector2(x, y),
		count,
		color
	)


func _draw_line(
	value: String,
	origin: Vector2,
	count: int,
	color: Color
) -> void:
	for i in range(
		mini(count, value.length())
	):
		ink.draw_char(
			FONT,
			Vector2(
				origin.x + i * CHAR_WIDTH,
				origin.y
			).round(),
			value.substr(i, 1),
			FONT_SIZE,
			color
		)


func _draw_page() -> void:
	var remaining := visible_count

	var lines := page_text.split("\n")

	for i in range(lines.size()):
		var line: String = lines[i]

		_draw_centered_line(
			line,
			first_line_y + i * LINE_HEIGHT,
			maxi(0, remaining),
			Color.WHITE
		)

		remaining -= line.length() + 1


func _draw_choices() -> void:
	var remaining := choice_visible

	var options := choice.options

	for i in range(options.size()):
		var value: String = options[i]

		var color := Color.WHITE

		if i == choice.get_selected_index():
			color = Color("#484390")

		var count := maxi(
			0,
			remaining
		)

		if options.size() == 1:
			# Einzelne Choice in der Box zentrieren.
			_draw_centered_line(
				value,
				first_line_y + LINE_HEIGHT,
				count,
				color
			)

		else:
			var x := 45.0

			if i == 1:
				x = (
					277.0
					- value.length() * CHAR_WIDTH
				)

			_draw_line(
				value,
				Vector2(
					x,
					first_line_y + LINE_HEIGHT * 2.0
				),
				count,
				color
			)

		remaining -= value.length()


# ==========================================
# INPUT
# ==========================================


func handle_input(event: InputEvent) -> void:
	# Während Bewegungen und Reveal kein Input.
	if state in ["lowering", "face_reveal"]:
		return

	if typing:
		return

	if choice.active:
		if choice_visible < _choice_total_length():
			return

		choice.handle_input(event)
		return

	if not event.is_action_pressed("interact"):
		return

	match state:
		"greeting":
			_lower_greeting()

		"pages":
			_advance_page()

		"identity":
			# Hier setzen wir später den
			# restlichen IV-Dialog fort.
			pass
