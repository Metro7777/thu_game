
extends RefCounted


const UNIVERSAL := {
	"u01": "Als du ein Kind warst, hast du doch auch...",
	"u02": "Was hat das damit zu tun?",
	"u03": "Das ist unfair!",
	"u04": "Ich habe doch nichts falsch gemacht!",
	"u05": "Du verstehst mich auch nicht!",
	"u06": "Na und?",
	"u07": "Aber warum denn?",
	"u08": "Das wollte ich doch gar nicht!",
	"u09": "Tut mir leid...",
	"u10": "Ich hab doch auch einen eigenen Willen!"
}


const ULTIMATUMS := {
	"submission": {
		"text": "Siehst du! Dann hör endlich auf, darüber zu diskutieren!",
		"damage": 20
	},
	"guilt": {
		"text": "Wenn du doch selbst einsiehst, dass du im Unrecht bist, warum machst du mir dann immer noch solchen Stress?!",
		"damage": 25
	},
	"authority": {
		"text": "ICH bin deine Mutter! Wenn ich Nein sage, dann heisst das NEIN!",
		"damage": 30
	}
}


const MEMORIES := [
	{
		"id": "tv",
		"name": "TV",
		"description": "Die Eisteewerbung im Kindergarten.",
		"heal": 6
	},
	{
		"id": "ice_tea",
		"name": "Eistee",
		"description": "Die limitierte Flasche ist gleich da am Regal.",
		"heal": 15
	}
]



const ESCALATION := [
	"JETZT REICHT ES MIR!",

	"Ich habe genug von dir!",

	"Du bekommst heute&\\c#FF3030GAR NICHTS!\\c0",

	"Du hast ab sofort&\\c#FF3030FERNSEHVERBOT!\\c0",

	"Und dazu noch zwei Wochen&\\c#FF3030HAUSARREST!\\c0",

	"Deine Freunde kannst du&\\c#FF3030VERGESSEN!\\c0",

	"Du bist so unglaublich&\\c#FF3030UNDANKBAR!\\c0",

	"Immer bist du so&\\c#FF3030UNGEHORSAM!\\c0",

	"Wie kannst du nur so&\\c#FF3030RESPEKTLOS SEIN?!\\c0",

	"Du denkst immer nur&\\c#FF3030AN DICH SELBST!\\c0",

	"Du solltest dich&\\c#FF3030SCHÄMEN!\\c0",

	"Ich will, dass du endlich&\\c#FF3030GEHORCHST!\\c0",

	"Ich will kein Wort mehr&von dir hören!",

	"Du hast dir&\\c#FF3030NICHTS VERDIENT!\\c0",

	"NICHT EINMAL DAS&\\c#FF3030VERDIENST DU!\\c0",

	"Du bist eine einzige&^3\\T1\\c#FF3030ENTTÄUSCHUNG\\c0\\T5!"
]





# Eine individuelle Antwort.
static func _c(
	value: String,
	damage: int = 0,
	ultimatum: String = "",
	wut: bool = false
) -> Dictionary:
	return {
		"text": value,
		"damage": damage,
		"ultimatum": ultimatum,
		"wut": wut
	}


# Eine universelle, wiederverwendbare Antwort.
static func _u(
	id: String,
	damage: int = 0,
	ultimatum: String = "",
	wut: bool = false
) -> Dictionary:
	return _c(
		String(UNIVERSAL[id]),
		damage,
		ultimatum,
		wut
	)



static func _step(
	reply: String,
	effects: Array
) -> Dictionary:
	var choices: Array[String] = []

	for effect in effects:
		choices.append(String(effect["text"]))

	return {
		"reply": reply,
		"choices": choices,
		"effects": effects,
		"correct": 0
	}

static func _followup_steps(id: String) -> Array:
	var steps: Array = []

	match id:
		"a01":
			steps.append(_step(
				"Ausverkauft bedeutet doch nicht, dass es nie wieder welchen gibt!",
				[
					_c("Wir wissen nicht, wann er wiederkommt!", 5),
					_c("Aber jetzt gibt es ihn gerade!", 2),
					_c("Du hast doch keine Ahnung!", 2, "", true),
					_c("Dann warte ich eben...", 0, "submission")
				]
			))

		"a02":
			steps.append(_step(
				"Da ist immer noch viel zu viel Zucker drin, Ari!",
				[
					_c("Ich muss ihn ja nicht sofort austrinken!", 5),
					_c("Ich trinke doch sonst auch Eistee!", 2),
					_c("Zucker ist gar nicht ungesund!"),
					_c("Ach so...", 0, "submission")
				]
			))

		"m01":
			steps.append(_step(
				"Du bist noch viel zu jung, um das selbst zu entscheiden!",
				[
					_c("Ich weiss doch, was ich möchte!", 5),
					_u("u03", 2),
					_c("Ich bin kein Baby mehr!", 2, "", true),
					_c("Ich bin wohl zu klein...", 0, "authority")
				]
			))

		"m02":
			steps.append(_step(
				"Es macht doch keinen Unterschied, welchen Eistee du trinkst!",
				[
					_c("Aber diesen gibt es nicht immer!", 5),
					_c("Für mich macht es einen Unterschied!", 2),
					_c("Eistee ist Eistee."),
					_c("Vielleicht hast du recht...", 0, "submission")
				]
			))

		"m03":
			steps.append(_step(
				"Du weisst doch gar nicht, wie hart man für Geld arbeiten muss!",
				[
					_c("Ich verlange doch nicht viel!", 5),
					_c("Ich könnte dir zuhause helfen!", 2),
					_u("u06"),
					_c("Ich weiss es wirklich nicht...", 0, "guilt")
				]
			))

		"m04", "stress", "suppression":
			steps.append(_step(
				"Du kannst dich doch wenigstens vor anderen Leuten benehmen!",
				[
					_c("Ich habe dich nur etwas gefragt!", 5),
					_u("u04", 2),
					_c("Du blamierst dich doch selbst!", 2, "", true),
					_u("u09", 0, "guilt")
				]
			))

		"m05":
			steps.append(_step(
				"Du solltest langsam lernen, das zu schätzen, was du hast!",
				[
					_c("Das heisst nicht, dass ich nichts wollen darf!", 5),
					_c("Ich schätze es doch!", 2),
					_u("u06"),
					_c("Ich bin undankbar...", 0, "guilt")
				]
			))

		"m06":
			steps.append(_step(
				"Eines Tages wirst du verstehen, warum ich das mache.",
				[
					_c("Aber ich möchte es jetzt verstehen!", 5),
					_u("u07", 2),
					_c("Du hörst mir einfach nie zu!", 2, "", true),
					_c("Dann verstehe ich es eben später...")
				]
			))

		"b_wait_01", "b_wait_02":
			steps.append(_step(
				"Wenn ich dich abhole, dann erwarte ich, dass du bereit bist!",
				[
					_c("Ich wusste nicht, dass du schon da bist!", 2),
					_c("Ich wollte nur noch kurz bleiben!", 2),
					_u("u10", 5),
					_u("u09", 0, "guilt")
				]
			))

		"b_help_01", "b_help_02":
			steps.append(_step(
				"Ich sollte dich nicht jedes Mal erst um Hilfe bitten müssen!",
				[
					_c("Ich habe dir doch trotzdem geholfen!", 5),
					_c("Ich kann nicht immer wissen, was du brauchst!", 2),
					_c("Dann mach es doch selber!", 2, "", true),
					_c("Ich hätte mehr helfen sollen...", 0, "guilt")
				]
			))

	# Gemeinsamer dritter Konter für Aris
	# beide Startargumente.
	if id in ["a01", "a02"]:
		steps.append(_step(
			"Du musst nicht immer alles sofort haben!",
			[
				_c("Vielleicht ist es morgen schon zu spät!", 5),
				_c("Ich möchte doch nur diesen Eistee!", 2),
				_c("Ich will aber alles!"),
				_c("Dann eben nicht...", 0, "submission")
			]
		))

	return steps


static func _argument(
	id: String,
	value: String,
	reply: String,
	effects: Array
) -> Dictionary:
	var chain: Array = [
		_step(reply, effects)
	]

	chain.append_array(_followup_steps(id))

	return {
		"id": id,
		"text": value,
		"chain": chain
	}


static func build() -> Dictionary:
	var player_arguments: Array = [
		_argument(
			"a01",
			"Der Eistee ist limitiert!",
			"Das ist nur ein Marketing Trick, Ari. Der Eistee ist NICHT limitiert.",
			[
				_c("Doch! Er ist immer ausverkauft!", 2),
				_c("N-Nur ein Marketing Trick...?", 0, "submission"),
				_c("Alle meine Freunde wollen auch einen!"),
				_c("Und ich will ihn trotzdem")
			]
		),
		_argument(
			"a02",
			"Mami, bitte! Nur ein mal!",
			"Nein, Ari. Nicht dieses mal. Der Eistee ist ohnehin ungesund",
			[
				_c("Das ist der gesündeste Eistee im Laden", 2),
				_c("Was ist an ihm denn so ungesund?", 5),
				_c("Das stimmt nicht! Eistee ist gesund!", 2, "", true),
				_c("Eistee ist ungesund???", 0, "submission")
			]
		)
	]

	var enemy_arguments: Array = [
		_argument(
			"m01",
			"Solange du mein Kind bist, bestimme ich, was du bekommst!",
			"",
			[
				_u("u01", 5),
				_u("u03", 2),
				_c("Du bist nicht der Boss von mir!", 2, "", true),
				_c("Stimmt eigentlich...", 0, "authority")
			]
		),
		_argument(
			"m02",
			"Wir haben zuhause genug Eistee. Trink doch zuerst den!",
			"",
			[
				_c("Aber nicht diesen hier!", 5),
				_c("Den kann ich ja nachher trinken!", 2),
				_c("Der zuhause schmeckt nicht!"),
				_c("Dann brauche ich wohl keinen...", 0, "submission")
			]
		),
		_argument(
			"m03",
			"Glaubst du eigentlich, Geld wächst auf Bäumen?",
			"",
			[
				_c("So teuer ist er doch gar nicht!", 2),
				_c("Ich will doch nur einen!", 2),
				_c("Dann bekomme ich halt sonst nichts!", 5),
				_c("Nein...?")
			]
		),
		_argument(
			"m04",
			"Schau dich doch mal um! Alle Leute schauen uns schon an!",
			"",
			[
				_u("u04", 2),
				_u("u02", 5),
				_c("Du bist doch viel lauter als ich!", 2, "", true),
				_u("u06")
			]
		),
		_argument(
			"m05",
			"Andere Kinder wären froh, überhaupt so viel zu haben wie du!",
			"",
			[
				_u("u02", 5),
				_c("Ich bin doch froh!", 2),
				_c("Dann sollen sie sich einen kaufen!"),
				_c("Ich sollte wohl dankbarer sein...", 0, "guilt")
			]
		),
		_argument(
			"m06",
			"Ari, ich möchte doch nur das Beste für dich. Warum verstehst du das nicht?",
			"",
			[
				_c("Du fragst mich nie, was ich möchte!", 5),
				_u("u05", 2),
				_c("Ich will doch nur den Eistee!", 2),
				_c("Ich weiss...")
			]
		)
	]

	# B-Signal: Kindergarten.
	if Stats.mother_waited:
		enemy_arguments.append(
			_argument(
				"b_wait_01",
				"Wieso musste ich heute so lange auf dich warten?! Ich hab doch auch einen eigenen Willen!",
				"",
				[
					_c("Die Werbung war noch nicht fertig!", 2),
					_c("Ich wollte bei meinen Freunden bleiben!", 2),
					_u("u10", 5),
					_u("u09", 0, "guilt")
				]
			)
		)

		enemy_arguments.append(
			_argument(
				"b_wait_02",
				"Du sabotierst meine Zeit! Glaubst du, ich habe den ganzen Tag nichts zu tun?",
				"",
				[
					_u("u08", 2),
					_c("Ich musste auch schon auf dich warten!", 5),
					_c("Was hat das mit dem Eistee zu tun?", 2),
					_c("Ich bin schuld...", 0, "guilt")
				]
			)
		)

	# B-Signal: Hilfe im Auto verweigert.
	if Stats.mother_help_refused:
		enemy_arguments.append(
			_argument(
				"b_help_01",
				"Nicht mal helfen wolltest du mir! Du bist so ein undankbares Kind!",
				"",
				[
					_c("Aber ich habe dir nachher geholfen!", 5),
					_c("Ich wollte zuerst einfach nicht!", 2),
					_u("u02", 2),
					_c("Ich hätte Ja sagen sollen...", 0, "guilt")
				]
			)
		)

		enemy_arguments.append(
			_argument(
				"b_help_02",
				"Du hast dir diesen Eistee nicht verdient! Wer hilft, der kriegt auch!",
				"",
				[
					_c("Ich habe dir alle vier Sachen gebracht!", 5),
					_u("u04", 2),
					_c("Dann helfe ich dir nie wieder!", 2, "", true),
					_c("Dann verdiene ich ihn wohl nicht...", 0, "submission")
				]
			)
		)

	# Spezielle Story-Eröffnungen.
	# NICHT im normalen Argumentpool.
	var openings := {
		"stress": _argument(
			"stress",
			"Immer musst du mir diesen Stress vor der Kasse anstellen! Du weißt doch, wie ich das HASSE!",
			"",
			[
				_c("Ich wollte dich doch nur fragen!", 2),
				_c("Aber ich habe dir doch geholfen!", 5),
				_c("Du machst doch selber Stress!", 2, "", true),
				_c("E-Es tut mir leid...", 0, "guilt")
			]
		),
		"suppression": _argument(
			"suppression",
			"Immer musst du mir diesen Stress vor der Kasse anstellen! Nein! Es reicht mir!!!",
			"",
			[
				_c("Ich habe doch gar nichts gesagt!", 5),
				_c("Ich wollte nichts Böses...", 2),
				_c("Was habe ich denn falsch gemacht?", 2),
				_c("I-Ich bin schuld...", 0, "guilt")
			]
		)
	}

	return {
		"name": "MUTTER",
		"visual": "muettoh",
		"thinking_min": 0.6,
		"thinking_max": 1.5,

		"player_arguments": player_arguments,
		"enemy_arguments": enemy_arguments,
		"openings": openings,

		"memories": MEMORIES.duplicate(true),
		"ultimatums": ULTIMATUMS.duplicate(true),
		"escalation": ESCALATION.duplicate(),

		"traits": [
			{
				"round": 1,
				"name": "AUTORITÄT",
				"description": "Deine Mutter entscheidet.",
				"effect_lines": [
					"Argumentativer Erfolg bedeutet",
					"nicht, dass sie dir recht gibt."
				]
			},
			{
				"round": 3,
				"name": "UNGEDULD",
				"description": "Sie möchte nach Hause.",
				"effect_lines": [
					"20% weniger Antwortzeit."
				]
			},
			{
				"round": 999999,
				"name": "WUT",
				"description": "Deine Mutter ist genervt von dir.",
				"effect_lines": [
					"Selbst DEFEND bringt nichts mehr,",
					"wenn sie die Fassung verliert."
				]
			}
		]
	}
