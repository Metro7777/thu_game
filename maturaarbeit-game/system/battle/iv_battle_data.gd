
extends RefCounted


static func lesson(
	id: String,
	question: String,
	explanation: Array[String],
	quiz: String,
	answers: Array[String]
) -> Dictionary:
	return {
		"id": id,
		"question": question,
		"explanation": explanation,
		"quiz": quiz,
		"answers": answers
	}



static func lessons() -> Array[Dictionary]:
	return [
		lesson(
			"will",
			"Was ist WILL?",
			[
				"Schau dir zuerst deinen WILL an, Ari.",
				"Er zeigt deinen Willen und deine Bereitschaft, weiter zu argumentieren.",
				"Du verteidigst deine Meinung oder versuchst, dein Gegenüber von deiner Meinung zu überzeugen.",
				"Bei einem Argument-Kampf startest du meistens mit 100% WILL.",
				"Wer keinen Willen mehr hat zu argumentieren, verliert.",
				"Das bedeutet aber nicht, dass sich seine Meinung geändert hat.",
				"Die Argumente seines Gegenübers waren in diesem Kampf einfach stärker.",
				"Der rechte Balken hingegen zeigt meinen WILL.",
				"Auch ich kann meinen Willen verlieren."
			],
			"Was bedeutet es, wenn dein WILL auf 0% fällt?",
			[
				"Ich gebe die Argumentation auf.",
				"Meine Meinung wurde geändert.",
				"Meine körperlichen HP sind leer.",
				"Ich habe automatisch recht."
			]
		),

		lesson(
			"counter",
			"Wie kontere ich?",
			[
				"In einem Argument-Kampf argumentieren wir abwechselnd.",
				"Als du damals mit deiner Mutter argumentiertest, hattest du verschiedene Antworten zur Auswahl.",
				"Du musst deinem Gegenüber aufmerksam zuhören und eine passende Antwort finden.",
				"Nur weil du etwas erwiderst, bedeutet das nicht, dass es ein gutes Gegenargument ist.",
				"Solange du erfolgreich konterst, geht die Argument-Runde weiter.",
				"Der Schaden wird erst am Ende der Argument-Runde ausgeteilt."
			],
			"Wann wird der Schaden ausgeteilt?",
			[
				"Am Ende der Argument-Runde",
				"Nach jedem Konter",
				"Beim Öffnen von OBSERVE",
				"Vor dem ersten Argument"
			]
		),

		lesson(
			"timer",
			"Was bedeutet der Zeitbalken?",
			[
				"Du hattest damals nicht unendlich viel Zeit, um deiner Mutter zu antworten.",
				"Dieser Balken zeigt dir, wie viel Zeit dir noch bleibt.",
				"Wenn du nicht rechtzeitig antwortest, verlierst du die Argument-Runde."
			],
			"Was geschieht bei Zeitablauf?",
			[
				"Ich verliere die Argument-Runde.",
				"Mein Gegner verliert.",
				"Mein WILL regeneriert sich.",
				"Ich bekomme ein neues Argument."
			]
		),

		lesson(
			"argue",
			"Was bewirkt ARGUE?",
			[
				"Wenn du am Zug bist, kannst du zwischen ARGUE und DEFEND wählen.",
				"Mit ARGUE beginnst du selbst die Argument-Runde.",
				"Dazu stehen dir deine eigenen Startargumente zur Verfügung.",
				"Wenn du die Argument-Runde gewinnst, teilst du 50% mehr Schaden aus.",
				"Aus 10% Schaden werden also 15%.",
				"Ich demonstriere es dir."
			],
			"Welchen Bonus gibt ARGUE?",
			[
				"50% mehr ausgeteilter Schaden",
				"50% weniger erhaltener Schaden",
				"Doppelte Antwortzeit",
				"Regeneration meines WILL"
			]
		),

		lesson(
			"defend",
			"Was bewirkt DEFEND?",
			[
				"Mit DEFEND überlässt du deinem Gegenüber den Beginn der Argument-Runde.",
				"Solltest du verlieren, wird der erhaltene Schaden halbiert.",
				"Aus 10% Schaden werden also 5%.",
				"Auch das demonstriere ich dir kurz."
			],
			"Was bewirkt DEFEND?",
			[
				"Halbierten erhaltenen Schaden",
				"50% mehr Angriffsschaden",
				"Unbegrenzte Antwortzeit",
				"Automatischen Sieg"
			]
		),

		lesson(
			"observe",
			"Was ist OBSERVE?",
			[
				"Sehr gut, Ari.",
				"Nicht jeder Mensch argumentiert auf dieselbe Weise.",
				"Deine Mutter besass Eigenschaften, die deinen Argument-Kampf beeinflussen konnten.",
				"Mit OBSERVE kannst du solche Eigenschaften erkennen.",
				"Sobald eine neue Beobachtung freigeschaltet ist, tritt ihr Effekt in Kraft.",
				"Du musst die Beobachtung nicht erst ansehen. Unter OBSERVE kannst du nachlesen, was sich geändert hat.",
				"Manche Eigenschaften können deinem Gegner helfen.",
				"Andere können dir eine Schwäche deines Gegenübers offenbaren.",
				"Du musst nur aufmerksam genug sein."
			],
			"Wann tritt ein OBSERVE-Effekt in Kraft?",
			[
				"Sobald er freigeschaltet ist.",
				"Direkt zu Beginn des Kampfes.",
				"Sobald ich DEFEND wähle.",
				"Erst nach dem Kampf."
			]
		),

		lesson(
			"memory",
			"Was ist MEMORY?",
			[
				"Hier findest du Erinnerungen, die dir während eines Argument-Kampfes helfen können.",
				"Als du damals den limitierten Eistee wolltest, erinnertest du dich an seine Werbung.",
				"Die Erinnerung an den limitierten Eistee spornte deinen Argumentationswillen noch einmal an.",
				"Die Motivation, dein Ziel zu erreichen, stärkte deinen WILL und liess ihn wieder wachsen.",
				"So können Erinnerungen deinen WILL regenerieren.",
				"Manche Erinnerungen können dir sogar ein neues Startargument geben.",
				"Eine Erinnerung kannst du normalerweise nur 1 Mal pro Argument-Kampf verwenden.",
				"Nutze deine Erinnerungen also mit Bedacht, Ari."
			],
			"Wie können Erinnerungen dir helfen?",
			[
				"WILL heilen oder neue Argumente",
				"Den Gegner sofort besiegen",
				"Alle Antworten richtig machen",
				"Unendlich viel Zeit erhalten"
			]
		)
	]



static func p(
	value: String,
	eye: String = "idle",
	mouth: String = "smile",
	fx: String = ""
) -> Dictionary:
	return {
		"text": value,
		"eyes": eye,
		"mouth": mouth,
		"fx": fx
	}


static func truth() -> Array[Dictionary]:
	return [
		p("", "pupilstare", "sad"),
		p("...", "pupilstare", "sad"),
		p("Ari.", "sad", "sad"),
		p("Die Wahrheit ist...", "closeddown", "sad"),
		p("...", "closeddown", "sad"),

		p("Der Kindergarten...", "sad", "sad"),
		p("Der Supermarkt...", "sad", "sad"),
		p("Der Streit mit deiner Mutter", "sad", "sad"),

		p("...", "closeddown", "sad"),

		p(
			"All das hat vor knapp einem Jahrzehnt stattgefunden.",
			"pupilstare", "sad"
		),

		p(
			"Du bist bald ein erwachsener Mann",
			"idle", "sad"
		),

		p(
			"Es ist Zeit, dass du aufhörst, deine Kindheit zu verdrängen.",
			"sad", "sad"
		),

		p(
			"Auch wenn es dir schwerfällt.",
			"sad", "sad"
		),

		p(
			"Auch wenn du nicht weißt wie.",
			"closeddown", "sad"
		),

		p("...", "closeddown", "sad"),

		p(
			"Ich bin hier, um dir zu helfen.",
			"glad", "smile"
		),

		p("...", "idle", "smile")
	]


static func origin() -> Array[Dictionary]:
	return [
		p(
			"Weil ich genau dann entstand, als du zerbrachst, Ari.",
			"sad", "sad"
		),

		p(
			"Die Wunden deiner Psyche ließen eine kleine Stimme keimen, Ari.",
			"closeddown", "sad"
		),

		p("Ich bin diese Stimme.", "idle"),

		p("Ich bin DEINE Stimme.", "pupilstare"),

		p(
			"Also lass deine Stimme endlich sprechen.",
			"glad"
		),

		p(
			"Nutze deine Stimme, um die Welt zu formen, sonst wird sie dich formen.",
			"pupilstare"
		),

		p("...", "closeddown"),

		p(
			"Noch bin ich schwach... Deine Erinnerungen sind trüb und verdrängt.",
			"sad", "sad"
		),

		p(
			"Aber die letzten Momente vor deiner Entscheidung kann ich dir noch zeigen.",
			"suspect", "smile", "decision"
		),

		p("Dann...", "idle"),

		p(
			"Dann verstehst du wieder\nA L L E S",
			"grin", "smile", "all"
		)
	]
