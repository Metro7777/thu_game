class_name DialogueTextTypes
extends RefCounted


func get_preset(
	type_code: String,
	default_hspace: float,
	default_vspace: float,
	default_text_sound: AudioStream
) -> Dictionary:
	var preset := {
		"valid": true,
		"rate": 1.0,
		"hspace": default_hspace,
		"vspace": default_vspace,
		"text_sound": default_text_sound,
		"shake": 0.0,
		"special": 0
	}

	match type_code:
		"0":
			pass

		"1":
			# Temporärer Slow-Test
			preset["rate"] = 3.0

		"2":
			# Temporärer Special-1-Test
			preset["special"] = 1

		"3":
			# Temporärer Special-2-Test
			preset["special"] = 2

		"4":
			# Temporärer Special-3-Test
			preset["special"] = 3

		"5":
			# Temporärer Shake-Test
			preset["shake"] = 0.6
			
		
		"6":
			# Slow Glow
			preset["rate"] = 5.0
			preset["special"] = 2

		"7":
			# Slow Shake
			preset["rate"] = 5.0
			preset["shake"] = 0.6

		"8":
			# Slow Shadow
			preset["rate"] = 5.0
			preset["special"] = 1

		"9":
			# Starkes Zittern mit Glow.
			preset["shake"] = 2.0
			preset["special"] = 2
			
		"F":
			# Normaler Vater: roter Glow und leichtes Zittern.
			preset["shake"] = 0.6
			preset["special"] = 2

		"L":
			# Langsamer Vater.
			preset["rate"] = 5.0
			preset["shake"] = 0.6
			preset["special"] = 2

		_:
			preset["valid"] = false

	return preset
