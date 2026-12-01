extends "res://system/dialogue/iv_story.gd"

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
			"Na, die direkt unter dem Tisch, Ari."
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
		"Deine Eltern haben offenbar grosse Freude daran, dir Verbote auszustellen."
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
		"Vielleicht ist der Schaden doch grösser, als ich vermutete, hahaha...",
		"...",
		"A-Ah! Ich hab's! Pack mal einen der Videospielchips rein!",
		"D-Dann funktioniert's, bestimmt!"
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
		"Der ist nicht zur Dauerversorgung, der ist nur dazu da, die Batterie schnell zu laden.",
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
