
extends RefCounted

const HOLLOW: Dictionary = {
	"name": "HOLLOW",
	"sprite": preload("res://textures/sprites/hollow_npc.png"),
	"thinking_min": 1.0,
	"thinking_max": 4.0,



	
	"traits": [
		{
			"round": 2,
			"name": "AUTHORITY",
			"description": "Arguing might be useless",
			"effect_lines": [
				"HOLLOW takes 15% less damage",
				"when losing a rally."
			]
		},
		{
			"round": 5,
			"name": "ANNOYED",
			"description": "Your arguments are weaker",
			"effect_lines": [
				"HOLLOW takes 25% less damage",
				"when losing a rally."
			]
		},
		{
			"round": 7,
			"name": "FURIOUS",
			"description": "Enemy has less time to counter",
			"effect_lines": [
				"HOLLOW has 25% less time",
				"to find a counter."
			]
		}
	],


	"player_arguments": [
		{
			"text": "You are just an empty shell.",
			"chain": [
				{
					"reply": "Empty things can have purpose.",
					"choices": [
						"Then name your purpose.",
						"That is irrelevant.",
						"Maybe you're right."
					],
					"correct": 0
				},
				{
					"reply": "I don't need to explain myself.",
					"choices": [
						"Fine.",
						"Then your claim has no proof.",
						"Stop talking."
					],
					"correct": 1
				}
			]
		},
		{
			"text": "You're avoiding the question.",
			"chain": [
				{
					"reply": "You're asking the wrong question.",
					"choices": [
						"I don't care.",
						"Whatever.",
						"Then answer the right one."
					],
					"correct": 2
				},
				{
					"reply": "You wouldn't understand.",
					"choices": [
						"Try explaining it.",
						"Shut up.",
						"Sure."
					],
					"correct": 0
				}
			]
		},
		{
			"text": "Your words contradict each other.",
			"chain": [
				{
					"reply": "Contradiction is a human trait.",
					"choices": [
						"So you're human?",
						"That doesn't resolve it.",
						"Interesting."
					],
					"correct": 1
				},
				{
					"reply": "I never promised consistency.",
					"choices": [
						"Then I cannot trust your claims.",
						"Okay.",
						"Nobody cares."
					],
					"correct": 0
				}
			]
		},
		{
			"text": "You haven't proven anything.",
			"chain": [
				{
					"reply": "Neither have you.",
					"choices": [
						"You're annoying.",
						"Forget it.",
						"Then neither claim is proven."
					],
					"correct": 2
				},
				{
					"reply": "Proof is overrated.",
					"choices": [
						"Only when you lack it.",
						"Fair enough.",
						"Let's leave."
					],
					"correct": 0
				}
			]
		}
	],

	"enemy_arguments": [
		{
			"text": "You cannot change an empty mind.",
			"chain": [
				{
					"reply": "You have never changed anyone.",
					"choices": [
						"Then why are you listening?",
						"I surrender.",
						"Perhaps."
					],
					"correct": 0
				},
				{
					"reply": "Listening proves nothing.",
					"choices": [
						"You're correct.",
						"But you're still engaging.",
						"Go away."
					],
					"correct": 1
				}
			]
		},
		{
			"text": "Your opinion means nothing.",
			"chain": [
				{
					"reply": "Nobody values your words.",
					"choices": [
						"So what?",
						"You're being rude.",
						"Value doesn't determine truth."
					],
					"correct": 2
				},
				{
					"reply": "Truth depends on power.",
					"choices": [
						"Power cannot change facts.",
						"I agree.",
						"Whatever."
					],
					"correct": 0
				}
			]
		},
		{
			"text": "You are wasting your time.",
			"chain": [
				{
					"reply": "Nothing will come of this.",
					"choices": [
						"Fine.",
						"You can't know that yet.",
						"I hate you."
					],
					"correct": 1
				},
				{
					"reply": "I've seen this before.",
					"choices": [
						"That doesn't prove this outcome.",
						"Then leave.",
						"Cool."
					],
					"correct": 0
				}
			]
		},
		{
			"text": "You will run out of arguments.",
			"chain": [
				{
					"reply": "You have nothing left.",
					"choices": [
						"You're stupid.",
						"Maybe.",
						"That remains to be seen."
					],
					"correct": 2
				},
				{
					"reply": "Your silence proves defeat.",
					"choices": [
						"Silence alone proves nothing.",
						"Okay.",
						"I give up."
					],
					"correct": 0
				}
			]
		}
	]
}



static func get_opponent(opponent_id: String) -> Dictionary:
	match opponent_id:
		"hollow":
			return HOLLOW.duplicate(true)

		"muettoh_preview":
			var data: Dictionary = HOLLOW.duplicate(true)

			data["name"] = "MUETTOH"
			data["visual"] = "muettoh"

			return data

	return {}
