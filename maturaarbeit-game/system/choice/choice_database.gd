class_name ChoiceDatabase
extends RefCounted

const Log_choice_database = preload("res://system/game_log.gd")


const CHOICES := {

	# ======================================
	# SCENE 1 - HIDING SPOTS
	# ======================================

	"scene1_hideout_confirm": {
		0: [
			{
				"from": "choice:scene1_hideout_confirm",
				"to": "stage:hide_and_seek",
				"action": "inspect_hideout"
			}
		],

		1: []
	},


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
	},
	
		"dev_shortcut": {
		0: [
			{
				"from": "choice:dev_shortcut",
				"to": "dev",
				"action": "load_room",
				"payload": {
					"room_number": 0
				}
			}
		],

		1: [
			{
				"from": "choice:dev_shortcut",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "dev_room_selection"
				}
			}
		],
		
		2: [
			{
				"from": "choice:dev_shortcut",
				"to": "dev",
				"action": "start_argument_battle",
				"payload": {
					"opponent_id": "iv_scene"
				}
			}
		],
		
		3: [
			{
				"from": "choice:dev_shortcut",
				"to": "dev",
				"action": "start_zoomtest"
			}
		]


	},

	"dev_room_selection": {
			0: [
				{
					"from": "choice:dev_room_selection",
					"to": "dev",
					"action": "load_room",
					"payload": {
						"room_number": 1
					}
				}
			],

			1: [
				{
					"from": "choice:dev_room_selection",
					"to": "dev",
					"action": "load_room",
					"payload": {
						"room_number": 2
					}
				}
			],

			2: [
				{
					"from": "choice:dev_room_selection",
					"to": "dev",
					"action": "load_room",
					"payload": {
						"room_number": 3
					}
				}
			],

			3: [
				{
					"from": "choice:dev_room_selection",
					"to": "dev",
					"action": "load_room",
					"payload": {
						"room_number": 4
					}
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
		0: [
			{
				"from": "choice:dev_subscenes_room_1_0",
				"to": "dev",
				"action": "start_subscene",
				"payload": {
					"subscene_id": "hide_and_seek"
				}
			}
		],

		1: []
	},
	
	

	"scene3_repair_choice": {
		0: [
			{
				"from": "choice:scene3_repair_choice",
				"to": "scene3_director",
				"action": "repair_accept"
			}
		],
		1: [
			{
				"from": "choice:scene3_repair_choice",
				"to": "scene3_director",
				"action": "repair_refuse"
			}
		]
	},

	
	
	"scene1_rvlin_garten_choice": {
		0: [
			{
				"from": "choice:scene1_rvlin_garten_choice",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "scene1_rvlin_garten_auch"
				}
			}
		],
		1: []
	},

	"scene1_rvlin_baum_choice": {
		0: [
			{
				"from": "choice:scene1_rvlin_baum_choice",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "scene1_rvlin_baum_ja"
				}
			}
		],
		1: [
			{
				"from": "choice:scene1_rvlin_baum_choice",
				"to": "dialogue_box",
				"action": "start_dialogue",
				"payload": {
					"dialogue_id": "scene1_rvlin_baum_nein"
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
		Log_choice_database.warning([
			"[ChoiceDatabase] Unknown choice ID: %s"
			% choice_id
		])
		return []

	var choice_data: Dictionary = CHOICES[
		choice_id
	]

	if not choice_data.has(option_index):
		Log_choice_database.warning([
			"[ChoiceDatabase] Choice '%s' has no option index %d."
			% [
				choice_id,
				option_index
			]
		])
		return []

	return choice_data[
		option_index
	].duplicate(true)
