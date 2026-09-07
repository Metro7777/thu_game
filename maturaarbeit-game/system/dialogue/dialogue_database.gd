class_name DialogueDatabase
extends RefCounted


const DIALOGUES := {
	"schuhschrank": {
	"messages": [
		"* Willst du weitermachen?\\C2",
		"* Und jetzt die grosse Auswahl!/",
		"\\C4"
	],
	"choices": [
		[
			"Ja",
			"Nein"
		],
		[
			"Alpha",
			"Beta",
			"Gamma",
			"Delta"
		]
	]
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
