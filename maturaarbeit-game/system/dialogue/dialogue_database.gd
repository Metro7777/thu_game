class_name DialogueDatabase
extends RefCounted


const DIALOGUES := {
	"schuhschrank": [
		"* Das ist ein Schuhschrank./%"
	]
}


static func get_dialogue(dialogue_id: String) -> Array[String]:
	if not DIALOGUES.has(dialogue_id):
		push_warning(
			"[DialogueDatabase] Unknown dialogue ID: %s"
			% dialogue_id
		)
		return []

	var result: Array[String] = []

	for message in DIALOGUES[dialogue_id]:
		result.append(String(message))

	return result
