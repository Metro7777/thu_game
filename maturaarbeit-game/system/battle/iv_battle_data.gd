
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
				"Links siehst du deinen WILL.&Meist beginnst du einen Kampf&mit 100%.",
				"WILL zeigt deine Bereitschaft,&deine Meinung zu verteidigen&oder andere zu überzeugen.",
				"Bei 0% verlierst du.&Das heisst nicht, dass sich&deine Meinung geändert hat.",
				"Die Argumente des Gegenübers&waren einfach stärker.",
				"Rechts siehst du meinen WILL."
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
				"Wie damals bei deiner Mutter:&Passende Konter halten die&Argument-Runde am Laufen.",
				"Schaden wird erst am Ende&der Argument-Runde ausgeteilt."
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
				"Der Balken zeigt deine&verbleibende Antwortzeit.&Bei Ablauf verlierst du."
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
				"Mit ARGUE beginnst du selbst&die Argument-Runde mit&einem Startargument.",
				"Gewinnst du, teilst du 50%&mehr Schaden aus.&Aus 10% werden 15%."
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
				"Mit DEFEND überlässt du&deinem Gegner den Beginn&der Argument-Runde.",
				"Verlierst du, wird dein&erlittener Schaden halbiert.&Aus 10% werden 5%."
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
				"OBSERVE zeigt Eigenschaften&deines Gegenübers, die ihm&helfen oder schaden können.",
				"Ihre Effekte wirken ab dem&Moment der Freischaltung,&auch ohne Detailansicht."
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
				"Damals spornte die Erinnerung&an den limitierten Eistee&deinen WILL erneut an.",
				"Die Motivation, dein Ziel zu&erreichen, regenerierte WILL.",
				"Erinnerungen heilen WILL oder&geben dir neue Startargumente.&Pro Kampf nur einmal nutzbar."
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
			"Auch wenn du nicht weisst, wie.",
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
		p("Ähm...", "crossed", "sad"),
		p("Nun...", "closeddown", "sad"),
		p(
			"Weil ich genau dann entstand, als du zerbrachst, Ari.",
			"sad", "sad"
		),

		p(
			"Die Wunden deiner Psyche liessen eine kleine Stimme keimen, Ari.",
			"closeddown", "sad"
		),

		p("Ich bin diese Stimme.", "idle"),

		p("Ich bin DEINE Stimme.", "pupilstare"),

		p(
			"Also lass deine Stimme endlich sprechen.",
			"pupilcat"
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

static func scene3_intro() -> Array[Dictionary]:
	return [
		p("Reisen wir mal ein paar Jahre weiter."),

		p("Lange nach deiner Kindheit, du warst ungefähr..."),

		p("13 Jahre alt."),

		p("Erinnerst du dich? Das ist das eine Mal mit dem Staubsauger, Ari."),

		p(
			"Ich könnte dir unzählige Erinnerungen darüber aufzählen, wie es zu deiner ENTSCHEIDUNG kam, aber diese hier ist die aufschlussreichste",
			"idle", "smile", "decision"
		),

		p("Es war der eine Tag zuhause, nach der Schule"),

		p("Der Tag, seit welchem du nie wieder staubsaugen wolltest.")
	]
