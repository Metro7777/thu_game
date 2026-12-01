
extends RefCounted


static func _p(
	value: String,
	eyes: String = "idle",
	mouth: String = "smile",
	fx: String = ""
) -> Dictionary:
	return {
		"text": value,
		"eyes": eyes,
		"mouth": mouth,
		"fx": fx
	}


static func before_reveal(
	suppressed: bool
) -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		_p("Exzellente Frage"),

		_p(
			"Ist es nicht frustrierend,\n" +
			"gegen jemanden zu argumentieren,"
		),

		_p(
			"der seinen Wert nur durch\n" +
			"Autorität allein definiert?"
		),

		_p(
			"Du befandest dich in einer\n" +
			"Position, in der du nicht\n" +
			"widersprechen durftest"
		)
	]

	if suppressed:
		result.append(
			_p(
				"Du hast deinen Willen\n" +
				"unterdrückt, obwohl du diesen\n" +
				"Eistee doch so sehr wolltest"
			)
		)

	result.append_array([
		_p(
			"Im Endeffekt konntest du\n" +
			"deinen Willen nicht mehr\n" +
			"durchsetzen..."
		),

		_p(
			"Ich werde dir helfen,\n" +
			"dass so etwas... NIE WIEDER\n" +
			"passiert.",
			"idle", "smile", "promise"
		),

		_p("Ari..."),

		_p("Ich bin..."),
		_p(""),
		_p("Ähm.."),
		_p("Äh- Also..."),
		_p("")
	])

	return result


static func route_one() -> Array[Dictionary]:
	return [
		_p(
			"Yep. Zumindest ab jetzt",
			"glad"
		),

		_p(
			"Komm schon, Kopf hoch, Ari!",
			"glad"
		),

		_p(
			"Andere Kinder haben sowas\n" +
			"in deinem Alter noch nicht.",
			"grin"
		),

		_p(
			"Später auch nicht.\n" +
			"Wahrscheinlich. Hoffentlich",
			"raisebrow"
		)
	]


static func route_two() -> Array[Dictionary]:
	return [
		_p("Nein? Doch!", "raisebrow")
	]


static func route_three() -> Array[Dictionary]:
	return [
		_p("Äh-", "crossed"),

		_p(
			"Ich meine, es wäre ja nicht\n" +
			"mehr so speziell, dass du\n" +
			"eine innere Stimme hast,",
			"raisebrow"
		),

		_p(
			"wenn jeder eine hat, oder?",
			"raisebrow"
		),

		_p(
			"Es tut mir leid wegen dem\n" +
			"Fall mit deiner Mutter",
			"sad", "sad"
		),

		_p(
			"Ganz ohne gar nichts wurdest\n" +
			"du in ein Kampfsystem geworfen,\n" +
			"von welchem du nichts verstehst.",
			"idle", "sad"
		),

		_p(
			"Wie wär's, wenn ich's dir\n" +
			"richtig beibringe?",
			"glad"
		)
	]


static func route_four() -> Array[Dictionary]:
	return [
		_p("Nun, Ari..."),

		_p(
			"Ich bin natürlich nicht\n" +
			"einfach so entstanden.",
			"pupilstare"
		),

		_p(
			"Natürlich hat es einen Grund,\n" +
			"wie ich entstanden bin...\n" +
			"Warum ich entstanden bin.",
			"suspect"
		),

		_p("Ari.", "pupilstare"),

		_p(
			"Ich möchte diese Gelegenheit\n" +
			"nutzen, um dir das in einem\n" +
			"Argument-Kampf zu erklären"
		),

		_p(
			"Und dir damit auch gleichzeitig\n" +
			"zu erklären, wie du korrekt",
			"glad"
		),

		_p(
			"in einem Argument-Kampf\n" +
			"argumentierst.",
			"glad"
		),

		_p(
			"Dann wird niemand jemals\n" +
			"wieder deine Unkenntnis\n" +
			"ausnutzen können.",
			"grin"
		),

		_p(
			"Auch nicht deine Mutter, Ari",
			"malicious", "smile", "threat"
		)
	]


static func route_five() -> Array[Dictionary]:
	return [
		_p(
			"Ich verstehe, das mag ein\n" +
			"wenig kompliziert klingen.",
			"glad"
		),

		_p("Eine innere Stimme..."),

		_p(
			"Ich kann dir auch versichern,\n" +
			"dass du NICHT träumst.",
			"raisebrow"
		),

		_p(
			"Na ja, so halb versichere ich\n" +
			"dir das. Es ist kompliziert.",
			"crossed"
		),

		_p(
			"Wie wär's, wenn wir das\n" +
			"ordentlich klären?\n" +
			"In einem Argument-Kampf."
		),

		_p(
			"Aber dieses Mal gewinnst\n" +
			"DU, Ari. Versprochen.",
			"glad"
		),

		_p("Denn ich bin eine innere Stimme..."),

		_p(
			"Und ich habe schliesslich\n" +
			"nur EINE Aufgabe",
			"pupilstare"
		),

		_p(
			"Und diese ist es,\n" +
			"dir zu helfen...",
			"sad"
		),

		_p(
			"Und im Notfall dich auch\n" +
			"zu beschützen.",
			"malicious"
		)
	]


static func route_eight() -> Array[Dictionary]:
	return [
		_p(
			"Du denkst, du hast eine Wahl?",
			"deadpan"
		)
	]


static func crashout(
	account_name: String
) -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		_p(
			"WAS ZUR HÖLLE HEISST HIER NEIN?!",
			"angry", "smile", "rage"
		),

		_p(
			"ICH BIN HIER!",
			"angry", "smile", "rage"
		),

		_p(
			"ICH EXISTIERE!",
			"angry", "smile", "rage"
		),

		_p(
			"DU KANNST MEINE EXISTENZ\n" +
			"NICHT VERLEUGNEN, ARI!",
			"angry", "smile", "rage"
		),

		_p(
			"I-ICH... Ich...",
			"tinypupils", "sad", "rage_break"
		),

		_p("", "none", "sad"),

		_p(
			"Du bist gar nicht Ari, oder?",
			"none", "sad"
		),

		_p("", "none", "sad")
	]

	# Auch ungewöhnlich lange Accountnamen
	# passen in die Dialogbox.
	var name_left := account_name

	while name_left.length() > 64:
		result.append(
			_p(
				"Du bist\n" +
				name_left.substr(0, 32) + "\n" +
				name_left.substr(32, 32),
				"none", "sad", "slow"
			)
		)

		name_left = name_left.substr(64)

	var name_page := "Du bist"

	while not name_left.is_empty():
		name_page += "\n" + name_left.substr(0, 32)
		name_left = name_left.substr(32)

	result.append(
		_p(name_page, "none", "sad", "slow")
	)

	result.append_array([
		_p("", "none", "sad"),

		_p(
			"Dann hast du hier\n" +
			"nichts verloren.",
			"none", "sad"
		)
	])

	return result
