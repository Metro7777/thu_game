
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
@export var normal_typing_delay := 1.0 / 60.0
@export var greeting_move_duration := 1.8
@export var box_fade_duration := 0.6
@export var face_reveal_duration := 2.5
@export var face_pause_duration := 2.0
@export var mouth_frame_duration := 0.12
@export var choice_typing_delay := 0.035
@export var rainbow_teleport_interval := 0.016
@export var rainbow_shake_strength := 8.0
@export var skipped_choice_lock_duration := 0.67

var dialogue_was_skipped := false
var choice_confirm_lock_left := 0.0
var rainbow_teleport_elapsed := 0.0
var rainbow_target := Vector2(160, 100)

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
var pages: Array[Dictionary] = []
var page_index := 0
var page_group := ""

var choice_visible := 0
var choice_elapsed := 0.0

var mouth_elapsed := 0.0
var mouth_open := false
var wink_left := 0.0

signal battle_requested

const IVData = preload(
	"res://system/stages/iv_dialogue_data.gd"
)

const IV_TEXTURE_PATH := (
	"res://textures/dialogue/innervoice/"
)

const RED_TEXT := Color("#FF3030")

const EYE_NAMES := [
	"idle",
	"angry",
	"bigeyes",
	"closeddown",
	"crossed",
	"deadpan",
	"glad",
	"grin",
	"malicious",
	"pupilcat",
	"pupilstare",
	"raisebrow",
	"reptile",
	"sad",
	"suspect",
	"tearstare",
	"tinypupils",
	"wink"
]

const MOUTH_NAMES := [
	"smile",
	"smiletalk",
	"sad",
	"sadtalk",
	"horror",
	"horror2",
	"horror3",
	"horror4"
]

const HORROR_MOUTHS := [
	"horror",
	"horror2",
	"horror3",
	"horror4"
]


@export var suppressed_will := false

@export var dramatic_typing_delay := 0.35
@export var horror_frame_duration := 0.065
@export var rainbow_duration := 4.0

var eye_textures: Dictionary = {}
var mouth_textures: Dictionary = {}

var current_eyes := "idle"
var current_mouth := "smile"
var page_fx := ""

var denial_loops := 0
var horror_elapsed := 0.0
var horror_frame := 0

var rainbow_elapsed := 0.0
var laugh_elapsed := 0.0


func _ready() -> void:
	z_index = 102

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_create_panel()
	_create_face()
	_load_expression_textures()

	ink = Node2D.new()
	ink.z_index = 2
	add_child(ink)

	ink.draw.connect(_draw_ink)

	voice = AudioStreamPlayer.new()
	add_child(voice)

	choice.choice_confirmed.connect(
		_on_choice_confirmed
	)


func _load_expression_textures() -> void:
	for value in EYE_NAMES:
		var texture := load(
			IV_TEXTURE_PATH + "iv_eyes_" +
			String(value) + ".png"
		) as Texture2D

		if texture != null:
			eye_textures[value] = texture

	for value in MOUTH_NAMES:
		var texture := load(
			IV_TEXTURE_PATH + "iv_mouth_" +
			String(value) + ".png"
		) as Texture2D

		if texture != null:
			mouth_textures[value] = texture


func _set_eyes(value: String) -> void:
	if value == "none":
		eyes.hide()
		return

	eyes.show()

	eyes.texture = eye_textures.get(
		value,
		EYES_IDLE
	) as Texture2D


func _set_mouth_texture(
	value: String
) -> void:
	var texture: Texture2D = mouth_textures.get(
		value,
		MOUTH_SMILE
	) as Texture2D

	mouth.texture = texture

	# Korrigierter Offset für jede Mundtextur.
	mouth.position = Vector2(
		-40,
		40 - texture.get_height()
	)


func _apply_expression() -> void:
	eyes.position = Vector2(-40, -40)

	_set_eyes(current_eyes)
	_set_mouth_texture(current_mouth)

	face.modulate = Color.WHITE

	mouth_open = false
	mouth_elapsed = 0.0
	horror_elapsed = 0.0
	horror_frame = 0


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

		while typing:
			var delay := maxf(
				0.01,
				_character_delay(visible_count)
			)

			if type_elapsed < delay:
				break

			type_elapsed -= delay

			var character := type_text.substr(
				visible_count,
				1
			)

			visible_count += 1

			_play_blip(character)

			if visible_count >= type_text.length():
				typing = false

	# Choices separat schreiben.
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
	# Countdown erst starten, wenn sämtliche
	# Choices vollständig geschrieben sind.
	if (
		choice.active
		and choice_visible >= _choice_total_length()
	):
		choice_confirm_lock_left = maxf(
			0.0,
			choice_confirm_lock_left - delta
		)
	_update_face(delta)

	if state == "rainbow":
		_update_rainbow_crashout(delta)

	ink.queue_redraw()




func _update_face(delta: float) -> void:
	if not face.visible:
		return

	# Reveal und Wink werden weiterhin
	# ausschliesslich von _reveal_face gesteuert.
	if state == "face_reveal":
		return

	if _is_face_raging():
		_update_horror_face(delta)
		return

	eyes.position = Vector2(-40, -40)
	_set_eyes(current_eyes)

	# Geschlossener Mund nach dem Tippen.
	if not typing:
		_set_mouth_texture(current_mouth)

		mouth_elapsed = 0.0
		mouth_open = false
		return

	mouth_elapsed += delta

	if mouth_elapsed >= mouth_frame_duration:
		mouth_elapsed = 0.0
		mouth_open = not mouth_open

		var texture_name := current_mouth

		if mouth_open:
			if current_mouth == "sad":
				texture_name = "sadtalk"
			else:
				texture_name = "smiletalk"

		_set_mouth_texture(texture_name)


func _is_face_raging() -> bool:
	if state == "rainbow":
		return true

	if page_fx == "rage":
		return typing

	if page_fx == "rage_break":
		return typing and visible_count < 8

	return false


func _update_horror_face(
	delta: float
) -> void:
	horror_elapsed += delta

	if horror_elapsed < horror_frame_duration:
		return

	horror_elapsed = 0.0

	horror_frame = (
		horror_frame + 1
	) % HORROR_MOUTHS.size()

	# Vier Horror-Mundphasen.
	_set_mouth_texture(
		String(HORROR_MOUTHS[horror_frame])
	)

	# Zufällige Augentexturen.
	_set_eyes(
		String(EYE_NAMES.pick_random())
	)

	# Augen und Mund zittern unabhängig.
	eyes.position = Vector2(-40, -40) + Vector2(
		randi_range(-5, 5),
		randi_range(-3, 3)
	)

	mouth.position += Vector2(
		randi_range(-7, 7),
		randi_range(-4, 4)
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

	if _choices_stacked():
		choice.command.columns = 1

	# Wurde seit der letzten Choice
	# mindestens ein Dialog geskippt?
	if dialogue_was_skipped:
		choice_confirm_lock_left = (
			skipped_choice_lock_duration
		)
	else:
		choice_confirm_lock_left = 0.0

	dialogue_was_skipped = false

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

		"identity_choice":
			if index == 0:
				_begin_pages(
					IVData.route_one(),
					"route_one"
				)
			else:
				_begin_denial_route()

		"hope_choice":
			if index == 0:
				_begin_pages(
					IVData.route_three(),
					"route_three"
				)
			else:
				_begin_pages(
					IVData.route_four(),
					"battle"
				)

		"denial_choice":
			if index == 0:
				_begin_pages(
					IVData.route_five(),
					"battle"
				)
			else:
				denial_loops += 1

				var account_name := (
					_get_local_account_name()
				)

				if (
					denial_loops >= 10
					and not account_name.is_empty()
				):
					_begin_pages(
						IVData.crashout(account_name),
						"crashout"
					)
				else:
					_begin_denial_route()

		"tutorial_choice":
			if index == 0:
				_request_battle()
			else:
				_begin_pages(
					IVData.route_eight(),
					"battle"
				)


func _begin_denial_route() -> void:
	_begin_pages(
		IVData.route_two(),
		"route_two"
	)



# ==========================================
# DIALOGUE ROUTES
# ==========================================



func _begin_hesitation_dialogue() -> void:
	_begin_pages(
		[
			{
				"text":
					"Du wolltest eine andere\n" +
					"Entscheidung treffen"
			},
			{
				"text":
					"Aber es gab keine andere\n" +
					"Entscheidung"
			},
			{
				"text":
					"Was geschieht,\n" +
					"wird unumkehrbar."
			},
			{
				"text": ""
			}
		],
		"hesitation"
	)

func _begin_common_dialogue() -> void:
	_begin_pages(
		IVData.before_reveal(suppressed_will),
		"common"
	)



func _begin_pages(
	new_pages: Array[Dictionary],
	group: String
) -> void:
	greeting_visible = false

	state = "pages"

	pages = new_pages.duplicate(true)
	page_group = group
	page_index = 0

	_show_current_page()


func _show_current_page() -> void:
	var data: Dictionary = pages[page_index]

	page_text = String(
		data.get("text", "")
	)

	current_eyes = String(
		data.get("eyes", "idle")
	)

	current_mouth = String(
		data.get("mouth", "smile")
	)

	page_fx = String(
		data.get("fx", "")
	)

	_apply_expression()
	_begin_typing(page_text)




func _advance_page() -> void:
	page_index += 1

	if page_index < pages.size():
		_show_current_page()
		return

	if page_group == "battle":
		_request_battle()
		return

	page_text = ""
	page_fx = ""

	_begin_typing("")

	match page_group:
		"hesitation":
			_open_choices(
				["W-Wer... Wer bist du...?"],
				"hesitation_choice"
			)

		"common":
			_reveal_face()

		"route_one":
			_open_choices(
				["Hoffentlich?", "Warum bist du hier?"],
				"hope_choice"
			)

		"route_two":
			_open_choices(
				["Achso okay", "Nö"],
				"denial_choice"
			)

		"route_three":
			_open_choices(
				["Okay...", "Kein Bedarf"],
				"tutorial_choice"
			)

		"crashout":
			_begin_rainbow_crashout()


# ==========================================
# IV REVEAL
# ==========================================


func _reveal_face() -> void:
	state = "face_reveal"

	face.scale = Vector2(0.2, 0.2)
	face.modulate = Color.BLACK

	eyes.texture = EYES_IDLE
	_set_mouth_texture(current_mouth)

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
	var lines := page_text.split("\n")
	var global_index := 0

	for line_index in range(lines.size()):
		var line: String = lines[line_index]

		var start_x := (
			160.0
			- line.length() * CHAR_WIDTH * 0.5
		)

		for i in range(line.length()):
			var index := global_index + i

			if index >= visible_count:
				break

			var character := line.substr(i, 1)

			var glyph_position := Vector2(
				start_x + i * CHAR_WIDTH,
				first_line_y +
				line_index * LINE_HEIGHT
			)

			var shake_amount := (
				_character_shake(index)
			)

			if shake_amount > 0.0:
				glyph_position += Vector2(
					randf_range(
						-shake_amount,
						shake_amount
					),
					randf_range(
						-shake_amount,
						shake_amount
					)
				)

			glyph_position = glyph_position.round()

			if _is_red_character(index):
				_draw_glowing_character(
					character,
					glyph_position
				)
			else:
				ink.draw_char(
					FONT,
					glyph_position,
					character,
					FONT_SIZE,
					Color.WHITE
				)

		global_index += line.length() + 1


func _draw_glowing_character(
	character: String,
	glyph_position: Vector2
) -> void:
	if character == " ":
		return

	var t := float(
		Time.get_ticks_msec()
	) / 1000.0

	var pulse := 0.85 + sin(t * 4.0) * 0.15

	for radius in [3, 2, 1]:
		var glow := RED_TEXT

		glow.a = (
			0.22 / float(radius)
		) * pulse

		for direction in [
			Vector2.LEFT,
			Vector2.RIGHT,
			Vector2.UP,
			Vector2.DOWN,
			Vector2(-1, -1),
			Vector2(1, -1),
			Vector2(-1, 1),
			Vector2(1, 1)
		]:
			ink.draw_char(
				FONT,
				glyph_position +
				direction * float(radius),
				character,
				FONT_SIZE,
				glow
			)

	ink.draw_char(
		FONT,
		glyph_position,
		character,
		FONT_SIZE,
		RED_TEXT
	)

func _choices_stacked() -> bool:
	for option in choice.options:
		if option.length() > 15:
			return true

	return false
	
	



func _draw_choices() -> void:
	var remaining := choice_visible
	var options := choice.options

	for i in range(options.size()):
		var value: String = options[i]

		var color := Color.WHITE

		if i == choice.get_selected_index():
			color = Color("#484390")

		var count := maxi(0, remaining)

		if options.size() == 1:
			_draw_centered_line(
				value,
				first_line_y + LINE_HEIGHT,
				count,
				color
			)

		elif _choices_stacked():
			_draw_centered_line(
				value,
				first_line_y +
				i * LINE_HEIGHT,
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


func _get_local_account_name() -> String:
	var account_name := ""

	match OS.get_name():
		"macOS":
			account_name = OS.get_environment(
				"USER"
			)

			if account_name.is_empty():
				account_name = OS.get_environment(
					"LOGNAME"
				)

		"Windows":
			account_name = OS.get_environment(
				"USERNAME"
			)

		_:
			return ""

	return account_name.replace(
		"\n", ""
	).replace(
		"\r", ""
	).replace(
		"\t", ""
	).strip_edges()



func _begin_rainbow_crashout() -> void:
	state = "rainbow"

	choice.stop()

	page_text = ""
	page_fx = ""

	typing = false

	rainbow_elapsed = 0.0
	laugh_elapsed = 0.0
	horror_elapsed = 0.0

	face.show()
	eyes.show()


func _update_rainbow_crashout(
	delta: float
) -> void:
	rainbow_elapsed += delta
	laugh_elapsed += delta
	# EXTREMER POSITIONSWECHSEL
	rainbow_teleport_elapsed += delta

	if rainbow_teleport_elapsed >= rainbow_teleport_interval:
		rainbow_teleport_elapsed = 0.0

		rainbow_target = Vector2(
			randf_range(48.0, 272.0),
			randf_range(48.0, 112.0)
		).round()

	# Zusätzliches Zittern des gesamten Gesichts.
	face.position = (
		rainbow_target + Vector2(
			randf_range(
				-rainbow_shake_strength,
				rainbow_shake_strength
			),
			randf_range(
				-rainbow_shake_strength,
				rainbow_shake_strength
			)
		)
	).round()
	# Kontinuierlicher RGB-Farbwechsel.
	var hue := fposmod(
		rainbow_elapsed * 1.5,
		1.0
	)

	face.modulate = Color.from_hsv(
		hue,
		1.0,
		1.0
	)

	# Schnelle Voice-Blips als vorläufiges
	# verzerrtes Lachen.
	if laugh_elapsed >= 0.12:
		laugh_elapsed = 0.0

		_play_blip("H")

		voice.pitch_scale = maxf(
			0.1,
			voice_pitch + randf_range(-0.25, 0.4)
		)

	# Nach vier Sekunden Spiel beenden.
	if rainbow_elapsed >= rainbow_duration:
		state = "exiting"

		get_tree().quit()

func _request_battle() -> void:
	choice.stop()

	typing = false
	state = "battle_pending"

	_set_mouth_texture(current_mouth)

	print("[IV] Tutorial battle requested.")

	battle_requested.emit()
	
	


func _is_red_character(
	index: int
) -> bool:
	match page_fx:
		"rage":
			return true

		"rage_break":
			return index < 8

		"promise":
			var start_index := type_text.find(
				"NIE WIEDER"
			)

			return (
				start_index >= 0
				and index >= start_index
				and index < start_index + 10
			)

	return false

func _character_delay(index: int) -> float:
	# Ausschliesslich die erste Begrüssung.
	if state == "greeting":
		return typing_delay

	# Bewusst dramatische Textpassagen.
	if page_fx in ["slow", "threat"]:
		return dramatic_typing_delay

	if page_fx == "promise":
		if _is_red_character(index):
			return dramatic_typing_delay

	if page_fx in ["rage", "rage_break"]:
		if _is_red_character(index):
			return 0.08

	return normal_typing_delay

func _character_shake(
	index: int
) -> float:
	if page_fx == "threat":
		return 2.0

	if page_fx in ["rage", "rage_break"]:
		if _is_red_character(index):
			return 3.0

	return 0.0


# ==========================================
# INPUT
# ==========================================




func handle_input(event: InputEvent) -> void:
	# Unskippable Animationssequenzen.
	if state in [
		"lowering",
		"face_reveal",
		"rainbow",
		"exiting",
		"battle_pending"
	]:
		return

	# Laufenden Dialog sofort fertigschreiben.
	if typing:
		if event.is_action_pressed("interact"):
			visible_count = type_text.length()
			typing = false
			type_elapsed = 0.0

			dialogue_was_skipped = true

			voice.stop()
			_set_mouth_texture(current_mouth)

			ink.queue_redraw()

		return

	if choice.active:
		if choice_visible < _choice_total_length():
			return

		# Nur Interact blockieren.
		# Navigation bleibt möglich.
		if (
			choice_confirm_lock_left > 0.0
			and event.is_action_pressed("interact")
		):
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
			page_text = ""
			page_fx = ""

			_begin_typing("")

			_open_choices(
				[
					"I-Ich hab eine innere Stimme?",
					"Nein"
				],
				"identity_choice"
			)
