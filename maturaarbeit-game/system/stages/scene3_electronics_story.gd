
extends Node

const IV_PATH := "res://textures/dialogue/innervoice/"

const EYES_IDLE := preload(IV_PATH + "iv_eyes_idle.png")
const MOUTH_IDLE := preload(IV_PATH + "iv_mouth_smile.png")
const MOUTH_TALK := preload(IV_PATH + "iv_mouth_smiletalk.png")

const EYES_GLAD := preload(IV_PATH + "iv_eyes_glad.png")
const EYES_GRIN := preload(IV_PATH + "iv_eyes_grin.png")
const EYES_ANGRY := preload(IV_PATH + "iv_eyes_angry.png")
const EYES_DEADPAN := preload(IV_PATH + "iv_eyes_deadpan.png")
const EYES_SUSPECT := preload(IV_PATH + "iv_eyes_suspect.png")
const EYES_BIG := preload(IV_PATH + "iv_eyes_bigeyes.png")
const EYES_RAISEBROW := preload(IV_PATH + "iv_eyes_raisebrow.png")
const EYES_CLOSED := preload(IV_PATH + "iv_eyes_closeddown.png")
const EYES_SAD := preload(IV_PATH + "iv_eyes_sad.png")

const MOUTH_SAD := preload(IV_PATH + "iv_mouth_sad.png")
const MOUTH_SAD_TALK := preload(IV_PATH + "iv_mouth_sadtalk.png")

var expression_eyes: Texture2D = EYES_IDLE
var expression_mouth: Texture2D = MOUTH_IDLE
var expression_talk: Texture2D = MOUTH_TALK

var blink_elapsed := 0.0
var local_talk_serial := 0

const AQUA_GLOW := "\\T3\\c#00FFFFSCHALTKREIS\\c0\\T0"

var director

var portrait: Node2D
var eyes: Sprite2D
var mouth: Sprite2D

var portrait_enabled := false
var choice_page := -1
var selected_option := -1

var normal_writer_position := Vector2.ZERO


func setup(scene_director: Node) -> void:
	director = scene_director

	_create_portrait()


# ==========================================
# IV PORTRAIT
# ==========================================

func _create_portrait() -> void:
	portrait = Node2D.new()
	portrait.name = "IVPortrait"
	portrait.scale = Vector2(0.5, 0.5)
	portrait.z_index = 1

	director.dialogue_box.add_child(portrait)

	eyes = Sprite2D.new()
	eyes.texture = EYES_IDLE
	eyes.centered = false
	eyes.position = Vector2(-40, -40)

	portrait.add_child(eyes)

	mouth = Sprite2D.new()
	mouth.centered = false

	portrait.add_child(mouth)

	_set_mouth(MOUTH_IDLE)

	portrait.hide()


func _set_mouth(texture: Texture2D) -> void:
	mouth.texture = texture

	mouth.position = Vector2(
		-40,
		40 - texture.get_height()
	)


func _set_portrait_expression(page: String) -> void:
	var line := page.to_lower().replace("&", " ")

	expression_eyes = EYES_IDLE
	expression_mouth = MOUTH_IDLE
	expression_talk = MOUTH_TALK

	if "wunderbar" in line:
		expression_eyes = EYES_DEADPAN

	elif "woah" in line or "geschafft" in line:
		expression_eyes = EYES_BIG

	elif (
		"hinreissende" in line
		or "leuchtlein" in line
		or "ins licht starren" in line
		or "genau passend" in line
	):
		expression_eyes = EYES_GLAD

	elif "ha ha ha" in line:
		expression_eyes = EYES_GRIN

	elif (
		"vielleicht" in line
		or "ähm" in line
		or "hahaha" in line
		or "hmm." in line
	):
		expression_eyes = EYES_SUSPECT
		expression_mouth = MOUTH_SAD
		expression_talk = MOUTH_SAD_TALK

	elif "vorbei" in line or "so viel dazu" in line:
		expression_eyes = EYES_SAD
		expression_mouth = MOUTH_SAD
		expression_talk = MOUTH_SAD_TALK

	elif (
		"verbote" in line
		or "autorität" in line
		or "auseinandergenommen" in line
		or "zerstört" in line
	):
		expression_eyes = EYES_ANGRY

	elif (
		"stromversorgung" in line
		or "ich habs" in line
		or "aber pass auf" in line
	):
		expression_eyes = EYES_RAISEBROW

	blink_elapsed = 0.0

	eyes.texture = expression_eyes
	_set_mouth(expression_mouth)



func _process(delta: float) -> void:
	if not is_instance_valid(portrait):
		return

	if not portrait.visible:
		return

	var writer: DialogueWriter = (
		director.dialogue_box.writer
	)

	var speaking: bool = (
		director.dialogue_box.active
		and not writer.halted
		and not writer.dialogue_choice.active
		and writer.pause_timer <= 0.0
	)

	# IV blinzelt gelegentlich.
	blink_elapsed += delta

	if blink_elapsed >= 3.8:
		eyes.texture = EYES_CLOSED

		if blink_elapsed >= 3.92:
			blink_elapsed = 0.0
			eyes.texture = expression_eyes

	else:
		eyes.texture = expression_eyes

	# Mundbewegung abhängig von der Emotion.
	if speaking:
		var frame := (
			floori(Time.get_ticks_msec() / 120.0) % 2
		)

		_set_mouth(
			expression_talk
			if frame == 0
			else expression_mouth
		)

	else:
		_set_mouth(expression_mouth)



# ==========================================
# LOCAL DIALOGUE SYSTEM
# ==========================================

func talk(
	pages: Array,
	options: Array = [],
	show_portrait: bool = true,
	auto_end: bool = false,
	shout: bool = false,
	use_iv_voice: bool = true,
	choice_timeout: float = 0.0
) -> int:

	var box: DialogueBox = director.dialogue_box
	var writer: DialogueWriter = box.writer

	if box.active:
		return -1
	local_talk_serial += 1

	var talk_serial := local_talk_serial

	var old_single_choice := (
		writer.single_choice_bottom_right
	)

	writer.single_choice_bottom_right = (
		options.size() == 1
	)

	var old_layer := box.layer
	var old_position := writer.position
	var old_scale := writer.scale
	var old_charline := writer.charline
	var old_skippable := writer.skippable
	var old_blip := writer.custom_blip
	var old_vertical := writer.story_vertical_choices

	normal_writer_position = old_position

	# Dialogbox muss über dem Minigame liegen.
	box.layer = 101

	selected_option = -1
	portrait_enabled = show_portrait and not shout

	if portrait_enabled:
		var normalized_pages: Array[String] = []

		for page in pages:
			var formatted := (
				writer.markup.format_message(
					page,
					26
				)
			)

			var rows := formatted.split("&", true)

			for i in range(0, rows.size(), 3):
				var page_rows := rows.slice(
					i,
					mini(i + 3, rows.size())
				)

				normalized_pages.append(
					"&".join(page_rows)
				)

		pages = normalized_pages

	choice_page = (
		pages.size()
		if not options.is_empty()
		else -1
	)

	var messages: Array[String] = []
	var choices: Array = []

	for i in range(pages.size()):
		var suffix := "/"

		if (
			i == pages.size() - 1
			and options.is_empty()
		):
			suffix = "/%"

		messages.append(pages[i] + suffix)

	if not options.is_empty():
		messages.append("\\C%d" % options.size())

		choices.append({
			"id": "local_electronics_choice",
			"options": options
		})

	writer.story_vertical_choices = (
		not options.is_empty()
	)

	writer.skippable = not auto_end

	if use_iv_voice:
		writer.custom_blip = Callable(
			director,
			"_play_iv_blip"
		)

	else:
		writer.custom_blip = Callable()

	if portrait_enabled:
		writer.charline = 27

		writer.position = Vector2(
			80,
			old_position.y
		)

		portrait.position = Vector2(
			52,
			box.panel.position.y + 38
		)

		portrait.show()

	else:
		portrait.hide()
		writer.charline = 33


	if shout:
		var character_count := (
			writer.markup.get_max_visible_line_length(
				String(pages[0])
			)
		)
		writer.charline = maxi(
			33,
			character_count + 1
		)

		var text_width := maxf(
			8.0,
			float(character_count) * 8.0
		)

		var factor := minf(
			3.0,
			264.0 / text_width
		)

		writer.scale = Vector2.ONE * factor

		writer.position = Vector2(
			box.panel.position.x
				+ box.panel.size.x * 0.5
				- text_width * factor * 0.5,

			box.panel.position.y
				+ (box.panel.size.y - 16.0 * factor) * 0.5
		).round()


	writer.choice_selected.connect(
		_on_local_choice
	)

	writer.message_started.connect(
		_on_local_message_started
	)

	box.start_local_dialogue(
		messages,
		choices
	)

	if choice_timeout > 0.0:
		call_deferred(
			"_expire_local_choice",
			talk_serial,
			choice_timeout
		)

	if auto_end:
		writer.set_process_unhandled_input(false)
		call_deferred("_auto_finish_dialogue")

	if box.active:
		await writer.finished

	writer.choice_selected.disconnect(
		_on_local_choice
	)

	writer.message_started.disconnect(
		_on_local_message_started
	)

	portrait.hide()

	writer.position = old_position
	writer.scale = old_scale
	writer.charline = old_charline
	writer.skippable = old_skippable
	writer.custom_blip = old_blip
	writer.story_vertical_choices = old_vertical
	writer.single_choice_bottom_right = old_single_choice

	box.layer = old_layer

	return selected_option



func _on_local_choice(
	_choice_set: int,
	option_index: int,
	_option: String
) -> void:
	selected_option = option_index


func _expire_local_choice(
	talk_serial: int,
	seconds: float
) -> void:
	var box: DialogueBox = director.dialogue_box
	var writer: DialogueWriter = box.writer

	while (
		box.active
		and local_talk_serial == talk_serial
	):
		if (
			writer.dialogue_choice.active
			and not writer.choice_typing
		):
			break

		await get_tree().process_frame

	if not box.active:
		return

	if local_talk_serial != talk_serial:
		return

	await get_tree().create_timer(seconds).timeout

	if (
		box.active
		and local_talk_serial == talk_serial
		and writer.dialogue_choice.active
	):
		writer.dialogue_choice.stop()
		writer.choice_typing = false

		selected_option = -1

		writer._finish()


func _on_local_message_started(
	message_index: int
) -> void:
	var writer: DialogueWriter = (
		director.dialogue_box.writer
	)

	if message_index == choice_page:
		portrait.hide()

		writer.position = normal_writer_position
		writer.charline = 33

		return

	if not portrait_enabled:
		return

	if message_index < writer.messages.size():
		_set_portrait_expression(
			writer.messages[message_index]
		)



func _auto_finish_dialogue() -> void:
	var box: DialogueBox = director.dialogue_box
	var writer: DialogueWriter = box.writer

	while box.active and not writer.halted:
		await get_tree().process_frame

	if not box.active:
		return

	await get_tree().create_timer(0.12).timeout

	if box.active:
		writer._finish()


# ==========================================
# MINIGAME EVENT ROUTER
# ==========================================

func handle_event(
	event: String,
	game: Node
) -> bool:

	match event:
		"lamp_intro":
			await _lamp_intro(game)

		"lamp_parts":
			await _lamp_parts(game)

		"lamp_cable":
			await _lamp_cable(game)

		"lamp_lit":
			await _lamp_lit(game)

		"calc_intro":
			await _calc_intro(game)

		"calc_wire_1":
			await _calc_wire_1(game)

		"calc_wire_2":
			await _calc_wire_2(game)

		"calc_wire_3":
			await _calc_wire_3(game)

		"calc_switch":
			await _calc_switch(game)

		"calc_card":
			return await _calc_card(game)

		"socket_intro":
			await _socket_intro(game)

		"socket_connected":
			await _socket_connected()

	return false


# ==========================================
# LAMP STORY
# ==========================================

func _lamp_intro(game) -> void:
	var answer := await talk(
		[
			"Die Batterie fehlt, ein Kabel ist zerstört und die Glühbirne fehlt.",
			"Wunderbar.",
			"Man frage sich, was dein Vater damit zu erreichen vermochte,",
			"aber Ersatzteile haben wir.",
			"Schau mal in der Schublade unter dem Tisch nach."
		],
		[
			"Nachschauen",
			"Welche Schublade?"
		]
	)

	if answer == 1:
		await talk([
			"Na die direkt unter dem Tisch, Ari."
		])

	await talk([
		"Oh! Genau passend!",
		"Nimm die Ersatzteile und baue sie korrekt ein.",
		"Dazu kannst du den Cursor nutzen."
	])

	game.inventory.show()
	game.battery.show()
	game.bulb.show()
	game.cursor.show()


func _lamp_parts(game) -> void:
	game.inventory.hide()

	if game.cable_connected:
		await talk([
			"Kabel auch wieder verbunden, perfekt.",
			"Aktiviere nun den Schalter, Ari!"
		])

	else:
		await talk([
			"Verbinde nun noch das Kabel, Ari."
		])


func _lamp_cable(game) -> void:
	game.inventory.hide()

	await talk([
		"Kabel auch wieder verbunden, perfekt.",
		"Aktiviere nun den Schalter, Ari!"
	])


func _lamp_lit(game) -> void:
	game.inventory.hide()

	var answer := await talk(
		[
			"Woah! Wir haben es geschafft!",
			"Du hast deinen Schaltkreis wieder repariert!",
			"...",
			"Lass uns noch ein Weilchen auf dieses...",
			"\\T5\\c#00FFFFhinreissende Leuchtlein\\c0\\T0 blicken..."
		],
		[
			"Lampe betrachten",
			"Keine Zeit"
		]
	)

	while answer == 0:
		# Leere Dialogbox. Ari kann so
		# lange schauen, wie er möchte.
		await talk(
			[""],
			[],
			false
		)

		answer = await talk(
			[
				"Schon fertig?",
				"Willst du nicht noch ein bisschen länger ins Licht starren?"
			],
			[
				"Lampe betrachten",
				"Keine Zeit"
			]
		)


# ==========================================
# CALCULATOR STORY
# ==========================================

func _calc_intro(game) -> void:
	game.inventory.hide()
	game.cursor.hide()

	await talk([
		"Ach ja, dein Schultaschenrechner.",
		"Dein \\T5modifizierter\\T0 Schultaschenrechner.",
		"Diesen hier hat dein Vater WIRKLICH auseinandergenommen.",
		"Die Platinen und Module sind alle aus dem Inneren rausgerissen.",
		"Lass uns zuerst wieder die Kabel reparieren."
	])

	game.cursor.show()


func _calc_wire_1(game) -> void:
	game.inventory.hide()

	await talk([
		"Deine Eltern haben offenbar große Freude daran, dir Verbote auszustellen."
	])

	game._set_story_footer("...")


func _calc_wire_2(game) -> void:
	game.inventory.hide()

	await talk([
		"Aber sobald man merkt, dass Autorität nicht gleich Gerechtigkeit bedeutet...",
		"Dann..."
	])

	game._set_story_footer("...")


func _calc_wire_3(game) -> void:
	game.inventory.hide()

	await talk([
		"Dann baut man sich eben die Videospiele in den Taschenrechner ein, HA HA HA.",
		"",
		"Okay, hau den Schalter an, Ari."
	])

	game._set_story_footer("")


func _calc_switch(game) -> void:
	game.inventory.hide()

	await talk([
		"...",
		"Hmm.",
		"Vielleicht...",
		"Ä-Ähm...",
		"Vielleicht ist der Schaden doch größer, als ich vermutete, hahaha...",
		"...",
		"A-Ah! Ich habs! Pack mal eine der Videospielchips rein!",
		"D-Dann funktionierts, bestimmt!"
	])

	game._set_story_footer("")
	game.game_card.show()



func _calc_card(game) -> bool:
	game.inventory.hide()

	var answer := await talk(
		[
			"...",
			"So viel dazu.",
			"Ari...",
			"Vielleicht ist es vorbei mit den Videospielen."
		],
		[
			"Schicksal akzeptieren",
			"Stromversorgung prüfen"
		]
	)

	if answer == 1:
		await talk([
			"Stromversorgung? Oh Tiger, Ari, du könntest recht haben!"
		])

	else:
		await talk([
			"...",
			"Warte mal, Ari.",
			"Die Stromversorgung! Die haben wir noch gar nicht überprüft!",
			"Vielleicht ist doch noch nicht alles verloren."
		])

	return true



# ==========================================
# SOCKET STORY
# ==========================================

func _socket_intro(game) -> void:
	game.cursor.hide()

	await talk([
		"Das ist es doch tatsächlich!",
		"Aber pass auf...",
		"Der ist nicht zur Dauerversorgung, der ist nur zum schnell die Batterie laden.",
		"Wenn du ihn jetzt einsteckst, musst du ihn so nach etwa 30 Sekunden wieder rausziehen.",
		"Sonst...",
		"Ja, sonst ist es halt vorbei damit, Ari.",
		"...",
		"Auf dein Kommando"
	])

	game.cursor.show()


func _socket_connected() -> void:
	await talk(
		["Okay, zählen wir ab jet-"],
		[],
		true,
		true
	)

	await _father_shout()


# ==========================================
# FATHER INTERRUPTION
# ==========================================

func _father_shout() -> void:
	await talk(
		["\\T9\\c#FF2020ARI!!!!\\c0\\T0"],
		[],
		false,
		false,
		true,
		false
	)


func _exit_tree() -> void:
	if is_instance_valid(portrait):
		portrait.queue_free()
