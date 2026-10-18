class_name DialogueDatabase
extends RefCounted


const DIALOGUES := {
	"schuhschrank": {
		"messages": [
			"* Das ist ein Schuhschrank./",
			"* Schuhschrank öffnen?\\C2"
		],
		"choices": [
			{
				"id": "schuhschrank_closed",
				"options": [
					"Ja",
					"Nein"
				]
			}
		]
	},
	
	"schuhschrank_open": {
		"messages": [
			"* Das ist ein offener Schuhschrank./",
			"* Schuhschrank schließen?/",
			"\\C4"
		],
		"choices": [
			{
				"id": "schuhschrank_open",
				"options": [
					"Ja",
					"Nein",
					"Vielleicht",
					"Reinklettern"
				]
			}
		]
	},
	
	"schuhschrank_maybe": {
		"messages": [
			"* Der Schuhschrank.../",
			"\\T3* DER SCHUHSCHRANK...-!./",
			"\\T4* Der Schuhschrank hat^4 DICH geschlossen./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:schuhschrank_maybe",
				"to": "game",
				"action": "quit"
			}
		]
	},

	"schuhschrank_enter": {
		"messages": [
			"* Du wolltest in den Schuhschrank hineinklettern.../",
			"\\T5* Aber dort war bereits jemand \\c#FF0000anderes\\c0 drinnen./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:schuhschrank_enter",
				"to": "object:schuhschrank",
				"action": "close"
			}
		]
	},

	"randomdevmonolith_interact": {
		"messages": [
			"* Das ist kein offener Schuhschrank./",
			"* Aber auch kein geschlossener Schuhschrank/",
			"* Was machen wir jetzt damit?/",
			"\\C4"
		],
		"choices": [
			{
				"id": "randomdevmonolith_interact",
				"options": [
					"Cutscene",
					"Abbrechen",
					"Aufgeben",
					"Schuhschrank"
				]
			}
		]
	},
	
		"dev_shortcut": {
		"messages": [
			"* DEV-SHORTCUT ACTIVATED/",
			"\\C2"
		],
		"choices": [
			{
				"id": "dev_shortcut",
				"options": [
					"room_0",
					"room_1_2_3_4"
				]
			}
		]
	},

	"dev_room_selection": {
		"messages": [
			"* Select room:/",
			"\\C4"
		],
		"choices": [
			{
				"id": "dev_room_selection",
				"options": [
					"1",
					"2",
					"3",
					"4"
				]
			}
		]
	},

	"dev_room_missing": {
		"messages": [
			"* This room does not exist.&And neither do you./%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:dev_room_missing",
				"to": "game",
				"action": "quit"
			}
		]
	},
	
	"dev_subscene_missing": {
		"messages": [
			"* No possible subscene found./%"
		],
		"choices": []
	},

	"dev_subscenes_room_1_0": {
		"messages": [
			"* Select subscene:/",
			"\\C2"
		],
		"choices": [
			{
				"id": "dev_subscenes_room_1_0",
				"options": [
					"1. Hide n Seek",
					"Cancel"
				]
			}
		]
	},
	
	"scene1_rvlin_intro": {
		"messages": [
			"* Rvlin: H-Ha! Hab ich dic-/",
			"* Rvlin: O-Oh, Ari...?!/",
			"* Rvlin: Oh Mann, sorry, i-ich wollte dich gar nicht finden/",
			"* Rvlin: Äh, also ich meinte ich wollte einfach so tun als-/",
			"* Rvlin: Ach, äh, vergiss es. Also ich kann auch einfach meine Augen zudrücken.../",
			"* .../",
			"* Rvlin: Wobei komm. Lass doch gemeinsam die anderen suchen!/",
			"* Rvlin: Ich gehe vor!/%"
		],
		"choices": [],
		"on_finish": [
			{
				"from": "dialogue:scene1_rvlin_intro",
				"to": "stage:hide_and_seek",
				"action": "intro_finished"
			}
		]
	},
	
	"scene1_rvlin_return": {
		"messages": [
			"* Rvlin: Ari! Ich hab die anderen bereits gefunden!/",
			"* Rvlin: Kommt zurück zum Treffpunkt./%"
		],
		"choices": []
	}

}


static func get_dialogue(dialogue_id: String) -> Array[String]:
	if not DIALOGUES.has(dialogue_id):
		push_warning(
			"[DialogueDatabase] Unknown dialogue ID: %s"
			% dialogue_id
		)
		return []

	var result: Array[String] = []
	var entry: Dictionary = DIALOGUES[dialogue_id]

	for message in entry["messages"]:
		result.append(String(message))

	return result


static func get_choices(dialogue_id: String) -> Array:
	if not DIALOGUES.has(dialogue_id):
		return []

	var entry: Dictionary = DIALOGUES[dialogue_id]

	if not entry.has("choices"):
		return []

	var choices: Array = entry["choices"]

	return choices.duplicate(true)
	

static func get_choice_id(
	dialogue_id: String,
	choice_set_index: int
) -> String:
	if not DIALOGUES.has(dialogue_id):
		push_warning(
			"[DialogueDatabase] Unknown dialogue ID: %s"
			% dialogue_id
		)
		return ""

	var dialogue_data: Dictionary = DIALOGUES[
		dialogue_id
	]

	var choices: Array = dialogue_data.get(
		"choices",
		[]
	)

	if (
		choice_set_index < 0
		or choice_set_index >= choices.size()
	):
		push_warning(
			"[DialogueDatabase] Invalid choice set %d for dialogue '%s'."
			% [
				choice_set_index,
				dialogue_id
			]
		)
		return ""

	var choice_data: Dictionary = choices[
		choice_set_index
	]

	return String(
		choice_data.get("id", "")
	)

static func get_finish_packets(
	dialogue_id: String
) -> Array:
	if not DIALOGUES.has(dialogue_id):
		return []

	var dialogue_data: Dictionary = DIALOGUES[
		dialogue_id
	]

	var packets: Array = dialogue_data.get(
		"on_finish",
		[]
	)

	return packets.duplicate(true)
