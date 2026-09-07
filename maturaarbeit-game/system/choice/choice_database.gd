class_name ChoiceDatabase
extends RefCounted


const CHOICES := {
		"schuhschrank_closed": {
		0: [
			{
				"from": "choice:schuhschrank_closed",
				"to": "object:schuhschrank",
				"action": "open"
			}
		],

		1: []
	},

	"schuhschrank_open": {
		0: [
			{
				"from": "choice:schuhschrank_open",
				"to": "object:schuhschrank",
				"action": "close"
			}
		],

		1: [],

		2: [
			{
				"from": "choice:schuhschrank_open",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "schuhschrank_maybe"
				}
			}
		],

		3: [
			{
				"from": "choice:schuhschrank_open",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "schuhschrank_enter"
				}
			}
		]
	}
	
}


static func get_packets(
	choice_id: String,
	option_index: int
) -> Array:
	if not CHOICES.has(choice_id):
		push_warning(
			"[ChoiceDatabase] Unknown choice ID: %s"
			% choice_id
		)
		return []

	var choice_data: Dictionary = CHOICES[
		choice_id
	]

	if not choice_data.has(option_index):
		push_warning(
			"[ChoiceDatabase] Choice '%s' has no option index %d."
			% [
				choice_id,
				option_index
			]
		)
		return []

	return choice_data[
		option_index
	].duplicate(true)
