
extends "res://system/battle/argument_battle.gd"


const IVData = preload(
	"res://system/battle/iv_battle_data.gd"
)

const TEXTURE_PATH := "res://textures/dialogue/innervoice/"

const IV_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]

const RAINBOW_MARKER := Color("#01FE02")

@export var allow_abort := true

@export var voice_pitch := 0.567
@export var pitch_variation := 0.067
@export var voice_volume := -3.0
@export var typing_delay := 0.08
@export var float_amplitude := 3.0
@export var float_speed := 1.5
@export var quiz_damage := 15.0
@export var quiz_time := 6.0

var stage := "learn"
var menu_kind := ""
var learn_gate := ""

var spent_start_arguments: Array[Dictionary] = []
var exhausted_notice_shown := false

var pending_quiz_lesson := ""
var iv_prateritum_seen := false
var lessons: Dictionary = {}
var learned: Dictionary = {}

var lesson_choices: Array[String] = []
var quiz_order: Array[String] = []
var quiz_index := 0
var current_lesson := ""

var demo_kind := ""
var demo_running := false

var ultimatum_unlocked := false

var highlight_target := ""
var dialogue_next := ""

var page_data: Array[Dictionary] = []

var current_eyes := "idle"
var current_mouth := "smile"

var speaking_iv := false
var frozen_face := false

var textures: Dictionary = {}
var iv_voice: AudioStreamPlayer

var used_memories: Array[String] = []
var available_memories: Array[String] = []

var dialogue_skipped := false
var choice_lock_left := 0.0


func _ready() -> void:
	super._ready()

	iv_voice = AudioStreamPlayer.new()
	add_child(iv_voice)

	writer.custom_blip = _play_iv_blip

	writer.message_started.connect(
		_on_iv_page_started
	)

	writer.finished.connect(
		_on_iv_dialogue_finished
	)


func start_tutorial() -> void:
	opponent = {
		"name": "IV",
		"traits": [
			{
				"name": "PRÄTERITUM",
				"description":
					"Die Stimme spricht im Präteritum."
			}
		]
	}

	player_conviction = 100.0
	enemy_conviction = 100.0

	stage = "learn"

	active_tab = 0
	tab_focused = false

	iv_voice.volume_db = voice_volume

	writer.custom_rate_multiplier = maxf(
		1.0,
		typing_delay * 60.0
	)

	for data in IVData.lessons():
		var id := String(data["id"])

		# Kein physisches HP-Tutorial.
		if id == "hp":
			continue

		lessons[id] = data
		quiz_order.append(id)

	quiz_order.shuffle()

	_refresh_tabs()

	# Die originale WILL-Anzeige zuerst erklären.
	_explain_lesson("will")


func _play_iv_blip() -> void:
	if not speaking_iv:
		return

	if writer.dialogue_choice.active:
		return

	iv_voice.stream = IV_BLIPS.pick_random()

	iv_voice.pitch_scale = maxf(
		0.1,
		voice_pitch + randf_range(
			-pitch_variation,
			pitch_variation
		)
	)

	iv_voice.play()


func _reset_writer_layout() -> void:
	super._reset_writer_layout()

	writer.battle_long_choices = false


func _say(
	value: String,
	eye: String = "idle",
	mouth_name: String = "smile",
	fx: String = "",
	target: String = ""
) -> Dictionary:
	return {
		"text": value,
		"eyes": eye,
		"mouth": mouth_name,
		"fx": fx,
		"target": target
	}


func _wrap_pages(value: String) -> Array[String]:
	var lines: Array[String] = []

	for raw_line in value.split("\n"):
		var line := ""

		for word in String(raw_line).split(" ", false):
			if (
				not line.is_empty()
				and line.length() + word.length() + 1 > 30
			):
				lines.append(line)
				line = String(word)

			else:
				if not line.is_empty():
					line += " "

				line += String(word)

		lines.append(line)

	var result: Array[String] = []

	for i in range(0, lines.size(), 3):
		result.append(
			"&".join(
				PackedStringArray(
					lines.slice(i, i + 3)
				)
			)
		)

	return result


func _talk(
	dialogue: Array[Dictionary],
	next: String
) -> void:
	_stop_writer()
	_reset_writer_layout()

	phase = "iv_dialogue"
	dialogue_next = next

	counter_timer_started = false

	page_data.clear()

	var messages: Array[String] = []

	for original in dialogue:
		for part in _wrap_pages(
			String(original.get("text", ""))
		):
			var data: Dictionary = original.duplicate(true)

			var text := part
			var fx := String(data.get("fx", ""))

			match fx:
				"decision":
					text = text.replace(
						"Entscheidung",
						"\\T3\\c#FF3030Entscheidung\\c0\\T0"
					)

				"all":
					text = text.replace(
						"A L L E S",
						"^3\\T1A L L E S"
					)

			if stage == "truth":
				text = "\\ac" + text

			page_data.append(data)
			messages.append(text + "/")

	if messages.is_empty():
		return

	messages[messages.size() - 1] += "%"

	writer.start(messages)


func _on_iv_page_started(index: int) -> void:
	if phase != "iv_dialogue":
		return

	if index < 0 or index >= page_data.size():
		return

	var data: Dictionary = page_data[index]

	current_eyes = String(
		data.get("eyes", "idle")
	)

	current_mouth = String(
		data.get("mouth", "smile")
	)

	highlight_target = String(
		data.get("target", "")
	)

	speaking_iv = not bool(
		data.get("ari", false)
	)

	frozen_face = bool(
		data.get("frozen", false)
	)

	if bool(data.get("heal", false)):
		player_conviction = 80.0

	if bool(data.get("ultimatum", false)):
		enemy_conviction = 0.0

	if String(data.get("fx", "")) == "all":
		writer.skippable = false

	_refresh_tabs()


func _on_iv_dialogue_finished() -> void:
	if phase != "iv_dialogue":
		return

	phase = "iv_wait"

	call_deferred("_advance_iv_dialogue")


func _iv_options(
	options: Array,
	kind: String,
	prompt: String = ""
) -> void:
	_stop_writer()
	_reset_writer_layout()

	menu_kind = kind
	speaking_iv = false
	highlight_target = ""
	_refresh_tabs()

	writer.battle_long_choices = true
	writer.single_choice_bottom_right = (
		options.size() == 1
	)

	var messages: Array[String] = []

	if not prompt.is_empty():
		for value in _wrap_pages(prompt):
			messages.append(value + "/")

	messages.append(
		"\\C%d" % options.size()
	)

	writer.start(
		messages,
		[
			{
				"id": "iv",
				"options": options
			}
		]
	)


func _open_iv_menu(
	options: Array,
	kind: String
) -> void:
	phase = "argument"

	active_tab = 0
	tab_focused = false

	_iv_options(options, kind)
	_refresh_tabs()



func _show_argument_menu() -> void:
	phase = "argument"

	match stage:
		"quiz":
			if player_arguments.is_empty():
				_iv_options(
					["DEFEND"],
					"defend_only"
				)
				return

			menu_kind = "quiz_mode"

			speaking_iv = false
			highlight_target = ""

			# Originale ARGUE-/DEFEND-Auswahl
			# UND originale Startargument-Auswahl.
			super._show_argument_menu()

		"ultimatum":
			if not iv_prateritum_seen:
				tab_focused = true

				_show_message(
					"Sieh dir deine neue Observation an."
				)
			else:
				_iv_options(
					["ULTIMATUM"],
					"ultimatum"
				)


func _open_learn_questions() -> void:
	if learned.size() >= lessons.size():
		_begin_quiz()
		return

	var remaining: Array[String] = []
	var known: Array[String] = []

	for key in lessons.keys():
		var id := String(key)

		if learned.has(id):
			known.append(id)
		else:
			remaining.append(id)

	remaining.shuffle()
	known.shuffle()

	remaining.append_array(known)

	lesson_choices.clear()

	var options: Array[String] = []

	for i in range(mini(3, remaining.size())):
		var id: String = remaining[i]

		lesson_choices.append(id)

		options.append(
			String(lessons[id]["question"])
		)

	options.append(
		"Okay, ich habs glaub verstanden."
	)

	_open_iv_menu(options, "learn_questions")



func _explain_lesson(
	id: String,
	return_to_quiz: bool = false
) -> void:
	current_lesson = id

	var data: Dictionary = lessons[id]
	var explanation: Array = data["explanation"]

	var dialogue: Array[Dictionary] = []

	for i in range(explanation.size()):
		var target := id
		var eye := "idle"
		var mouth_name := "smile"

		# Immer nur die erklärte WILL-Leiste.
		if id == "will":
			target = (
				"player_will"
				if i < 7
				else "enemy_will"
			)

		if id == "observe":
			eye = "raisebrow"

		if id == "memory":
			eye = "glad"

		dialogue.append(
			_say(
				String(explanation[i]),
				eye,
				mouth_name,
				"",
				target
			)
		)

	learned[id] = true

	if return_to_quiz:
		_talk(dialogue, "mode")
		return

	var next := ""

	match id:
		"will":
			next = "learn_counter"

		"counter":
			next = "learn_timer"

		"timer":
			next = "learn_argue"

		"argue", "defend":
			demo_kind = id
			next = "demo"

		"observe":
			next = "gate_memory"

		"memory":
			next = "quiz_intro"

	_talk(dialogue, next)


func _wait_for_tutorial_tab(
	target: String
) -> void:
	learn_gate = target

	phase = "argument"
	menu_kind = "tutorial_gate"

	tab_focused = true

	highlight_target = target
	speaking_iv = true

	match target:
		"observe":
			_show_message(
				"Öffne nun OBSERVE, Ari."
			)

		"memory":
			_show_message(
				"Öffne nun MEMORY."
			)

	_refresh_tabs()


func _confirm_learning() -> void:
	_talk(
		[
			_say(
				"Du hast alles verstanden? Bist du dir sicher?",
				"raisebrow"
			)
		],
		"learn_confirm"
	)


func _open_mode_menu() -> void:
	active_tab = 0
	tab_focused = false

	choosing_start_mode = true

	_roll_argument_offer()
	_show_argument_menu()
	_refresh_tabs()


func _begin_quiz() -> void:
	stage = "quiz"

	active_tab = 0
	tab_focused = false

	learn_gate = ""

	player_arguments = [
		{
			"id": "iv_a01",
			"text": "Ich kann meinen Willen verteidigen!",
			"lesson": "will"
		},
		{
			"id": "iv_a02",
			"text": "Ich weiss, wie ich kontern muss!",
			"lesson": "counter"
		}
	]

	spent_start_arguments.clear()
	exhausted_notice_shown = false

	# WILL aus den Demonstrationen bleibt erhalten.
	_talk(
		[
			_say(
				"Alles klar. Dann versuch mal, mich zu besiegen!",
				"glad"
			)
		],
		"mode"
	)


func _choose_argument(index: int) -> void:
	var pool_index: int = (
		offered_argument_indices[index]
	)

	var argument: Dictionary = (
		player_arguments[pool_index]
	)

	player_arguments.remove_at(pool_index)
	spent_start_arguments.append(argument)

	argue_active = true
	defend_active = false

	defend_bonus_pending = false

	offered_argument_indices.clear()

	exchanges = 0
	chain_step = 0

	round_number += 1

	pending_quiz_lesson = String(
		argument.get("lesson", "")
	)

	var ari_argument := _say(
		String(argument["text"])
	)

	ari_argument["ari"] = true

	_talk(
		[ari_argument],
		"quiz_question"
	)


func _run_demo() -> void:
	demo_running = true

	phase = "iv_demo"
	highlight_target = ""

	_refresh_tabs()

	argue_active = demo_kind == "argue"
	defend_active = demo_kind == "defend"

	if argue_active:
		_fail(
			"enemy",
			"ARGUE-Demonstration",
			10.0
		)
	else:
		_fail(
			"player",
			"DEFEND-Demonstration",
			10.0
		)

func _resolve_start_mode(index: int) -> void:
	if stage != "quiz":
		return

	if index == 0:
		# Originales ARGUE-Menü öffnen.
		super._resolve_start_mode(index)
		return

	_begin_iv_defend()


func _begin_iv_defend() -> void:
	argue_active = false
	defend_active = true

	defend_bonus_pending = false

	exchanges = 0
	chain_step = 0

	round_number += 1

	pending_quiz_lesson = ""

	_start_quiz_question()



func _start_quiz_question() -> void:
	if not pending_quiz_lesson.is_empty():
		current_lesson = pending_quiz_lesson
		pending_quiz_lesson = ""

	else:
		current_lesson = quiz_order[
			quiz_index % quiz_order.size()
		]

		quiz_index += 1

	var data: Dictionary = lessons[current_lesson]
	var options: Array = data["answers"].duplicate()

	var correct := String(options[0])

	options.shuffle()

	var step := {
		"choices": options,
		"correct": options.find(correct)
	}

	current_eyes = "raisebrow"
	current_mouth = "smile"

	# ORIGINALER Counter-State und Timer.
	super._open_counter(
		step,
		String(data["quiz"])
	)

	time_total = quiz_time
	time_left = quiz_time


func _show_choices(
	prompt: String,
	options: Array
) -> void:
	if phase != "counter":
		super._show_choices(prompt, options)
		return

	# Gleiche vertikale Anordnung wie
	# bei Mutters langen Konterantworten.
	_iv_options(
		options,
		"quiz_counter",
		prompt
	)

	speaking_iv = true


func _choose_counter(index: int) -> void:
	if index == correct_counter:
		current_eyes = "glad"

		_fail(
			"enemy",
			"Genau richtig, Ari!",
			quiz_damage
		)

	else:
		current_eyes = "sad"

		_fail(
			"player",
			"Nicht ganz, Ari.",
			quiz_damage
		)


func _fail(
	side: String,
	reason: String,
	fixed_damage: float = -1.0
) -> void:
	var damage := fixed_damage

	# Auch Timeouts verwenden Quiz-Schaden.
	if stage == "quiz" and damage < 0.0:
		damage = quiz_damage

	speaking_iv = false
	highlight_target = ""

	# ORIGINALER Battle-Schaden.
	super._fail(
		side,
		reason,
		damage
	)



func _advance_from_result_pause() -> void:
	if defend_bonus_pending:
		_apply_defend_bonus()
		return

	argue_active = false
	defend_active = false

	if demo_running:
		demo_running = false

		var completed_demo := demo_kind
		demo_kind = ""

		match completed_demo:
			"argue":
				_explain_lesson("defend")

			"defend":
				_wait_for_tutorial_tab(
					"observe"
				)

		return

	_after_iv_round()



func _explain_argument_exhaustion() -> void:
	_talk(
		[
			_say(
				"Du hast keine eigenen Startargumente mehr, Ari.",
				"raisebrow"
			),

			_say(
				"Du kannst deshalb momentan keine Argument-Runde mehr selbst beginnen."
			),

			_say(
				"Mit DEFEND kannst du aber weiterhin argumentieren, indem du deinem Gegner den Beginn überlässt."
			),

			_say(
				"Vielleicht findest du unter MEMORY auch eine Erinnerung, die dir ein Argument zurückgibt.",
				"glad",
				"smile",
				"",
				"memory"
			)
		],
		"after_exhausted"
	)


func _after_iv_round() -> void:
	if enemy_conviction <= 50.0:
		_unlock_ultimatum()
		return

	if player_arguments.is_empty():
		if not exhausted_notice_shown:
			exhausted_notice_shown = true

			_explain_argument_exhaustion()
			return

	if player_conviction < 30.0:
		_heal_ari()
		return

	_open_mode_menu()



func _heal_ari() -> void:
	var heal_page := _say(
		"Hier. Ich helfe dir wieder auf die Beine.",
		"glad",
		"smile",
		"",
		"player_will"
	)

	heal_page["heal"] = true

	_talk(
		[
			_say(
				"Hey, hey. Nicht aufgeben, Ari.",
				"sad",
				"sad"
			),

			heal_page,

			_say(
				"Das hier ist kein echter Kampf. Ich will, dass du daraus lernst.",
				"glad"
			),

			_say(
				"Soll ich dir das nochmals erklären?",
				"raisebrow"
			)
		],
		"relearn"
	)



func _switch_battle_tab(
	next_tab: int
) -> void:
	if stage == "learn":
		if learn_gate.is_empty():
			return

		active_tab = clampi(next_tab, 0, 2)
		tab_focused = true

		_refresh_tabs()

		var correct_tab := (
			(learn_gate == "observe" and active_tab == 1)
			or
			(learn_gate == "memory" and active_tab == 2)
		)

		if correct_tab:
			var lesson_id := learn_gate
			learn_gate = ""

			tab_focused = false

			_explain_lesson(lesson_id)

		return

	if stage == "ultimatum" and next_tab == 2:
		next_tab = 0

	super._switch_battle_tab(next_tab)


func _observation_available(index: int) -> bool:
	return ultimatum_unlocked and index == 0


func _unlock_ultimatum() -> void:
	stage = "ultimatum"
	ultimatum_unlocked = true

	var notice := _say(
		"Neue Beobachtung! Schau unter OBSERVE nach.",
		"idle",
		"smile",
		"",
		"observe"
	)

	notice["ari"] = true

	_talk(
		[notice],
		"mode"
	)


func _show_observation_detail(index: int) -> void:
	if not _observation_available(index):
		_show_observe()
		return
	iv_prateritum_seen = true
	_stop_writer()
	_reset_writer_layout()

	observation_detail_index = index

	speaking_iv = false

	writer.position = Vector2(29, 165)
	writer.charline = 34
	writer.single_choice_bottom_right = false

	var message := (
		"\\c#484390PRÄTERITUM\\c0&" +
		"Die Stimme spricht im Präteritum.&" +
		"Nutz das \\c#01FE02ULTIMATUM\\c0 um&" +
		"EXTRA-Damage auszurichten!/%"
	)

	writer.start([message])
	writer.vspace = 15.0



func _show_items() -> void:
	available_memories.clear()

	var options: Array[String] = []

	if not used_memories.has("tv"):
		available_memories.append("tv")
		options.append("TV (+6% WILLE)")

	if not used_memories.has("ice_tea"):
		available_memories.append("ice_tea")
		options.append("Eistee (+15% WILLE)")

	if (
		not used_memories.has("argument")
		and not spent_start_arguments.is_empty()
	):
		available_memories.append("argument")

		options.append(
			"IVs Erklärung (+1 Argument)"
		)

	options.append("Zurück")

	_iv_options(options, "memory")



func _use_iv_memory(index: int) -> void:
	if (
		index < 0
		or index >= available_memories.size()
	):
		_open_mode_menu()
		return

	var id: String = available_memories[index]

	# Argument-Erinnerung funktioniert auch
	# bei vollständig regeneriertem WILL.
	if id == "argument":
		if spent_start_arguments.is_empty():
			_open_mode_menu()
			return

		var restored: Dictionary = (
			spent_start_arguments.pop_back()
		)

		player_arguments.append(restored)

		used_memories.append(id)

		var notice := _say(
			"Du erinnerst dich an dein Argument:"
		)

		notice["ari"] = true

		var restored_page := _say(
			String(restored["text"]),
			"glad",
			"smile",
			"",
			"argue"
		)

		restored_page["ari"] = true

		_talk(
			[notice, restored_page],
			"mode"
		)

		return

	# Normale WILL-Regeneration.
	if player_conviction >= 100.0:
		_talk(
			[
				_say(
					"Dein Wille ist bereits bei 100%!"
				)
			],
			"mode"
		)
		return

	var amount := 6.0

	if id == "ice_tea":
		amount = 15.0

	var before := player_conviction

	player_conviction = minf(
		100.0,
		player_conviction + amount
	)

	used_memories.append(id)

	_talk(
		[
			_say(
				"Du regenerierst %d%% WILL." %
				roundi(player_conviction - before),
				"glad",
				"smile",
				"",
				"player_will"
			)
		],
		"mode"
	)



func _start_ultimatum() -> void:
	var question := _say(
		"Moment. Warum sprichst du im Präteritum?"
	)

	question["ari"] = true

	var impact := _say(
		"Eh-?!",
		"pupilstare",
		"sad"
	)

	impact["ultimatum"] = true
	impact["frozen"] = true

	_talk(
		[question, impact],
		"truth"
	)


func _begin_truth() -> void:
	stage = "truth"

	# Nur für den abschliessenden Story-Dialog
	# verschwindet die Battle-Oberfläche.
	for panel in tab_panels:
		panel.hide()

	timer_background.hide()
	timer_fill.hide()

	_talk(
		IVData.truth(),
		"origin_choice"
	)


func _white_out() -> void:
	phase = "iv_whiteout"

	_stop_writer()
	iv_voice.stop()

	var white := ColorRect.new()

	white.size = Vector2(320, 240)
	white.color = Color(1, 1, 1, 0)
	white.z_index = 10
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(white)

	var tween := create_tween()

	tween.tween_property(
		white,
		"color:a",
		1.0,
		1.8
	)

	await tween.finished
	await get_tree().create_timer(0.75).timeout

	finished.emit()


func _on_choice_selected(
	choice_set: int,
	option_index: int,
	option: String
) -> void:
	# Originales OBSERVE-Menü.
	if active_tab == 1:
		super._on_choice_selected(
			choice_set,
			option_index,
			option
		)
		return

	# Originaler Counter- und ARGUE-/DEFEND-State.
	if (
		phase == "counter"
		or (
			active_tab == 0
			and menu_kind == "quiz_mode"
		)
	):
		super._on_choice_selected(
			choice_set,
			option_index,
			option
		)
		return

	if phase != "argument":
		return

	phase = "resolving"

	# Erst nach Abschluss des Writer-Callbacks
	# den nächsten Dialog beginnen.
	call_deferred(
		"_resolve_iv_choice",
		option_index
	)



func _resolve_iv_choice(index: int) -> void:
	match menu_kind:
		"defend_only":
			_begin_iv_defend()

		"relearn":
			if index == 0:
				_explain_lesson(
					current_lesson,
					true
				)
			else:
				_open_mode_menu()

		"memory":
			_use_iv_memory(index)

		"ultimatum":
			_start_ultimatum()

		"origin":
			_talk(
				IVData.origin(),
				"whiteout"
			)



func _advance_iv_dialogue() -> void:
	match dialogue_next:
		"learn_counter":
			_explain_lesson("counter")

		"learn_timer":
			_explain_lesson("timer")

		"learn_argue":
			_explain_lesson("argue")

		"demo":
			_run_demo()

		"gate_memory":
			_wait_for_tutorial_tab("memory")

		"quiz_intro":
			_begin_quiz()

		"quiz_question":
			_start_quiz_question()

		"mode":
			_open_mode_menu()

		"after_exhausted":
			_after_iv_round()

		"relearn":
			_open_iv_menu(
				["Ja, bitte", "Nein, weiter"],
				"relearn"
			)

		"truth":
			_begin_truth()

		"origin_choice":
			_open_iv_menu(
				["Aber woher weißt du das alles?"],
				"origin"
			)

		"whiteout":
			_white_out()


func _rainbow(offset: float = 0.0) -> Color:
	var t := float(Time.get_ticks_msec()) / 1000.0

	return Color.from_hsv(
		fposmod(t * 0.75 - offset, 1.0),
		0.9,
		1.0
	)


func _rally_bar_color(
	side: String,
	normal_color: Color
) -> Color:
	if (
		side == "player"
		and highlight_target == "player_will"
	):
		return _tutorial_blink(normal_color)

	if (
		side == "enemy"
		and highlight_target == "enemy_will"
	):
		return _tutorial_blink(normal_color)

	return super._rally_bar_color(
		side,
		normal_color
	)

func _update_response_bar() -> void:
	super._update_response_bar()

	# Nur eine Vorschau des ORIGINALEN
	# Timers während dessen Erklärung.
	if (
		stage == "learn"
		and highlight_target == "timer"
	):
		timer_background.show()
		timer_fill.show()

		timer_fill.size.x = 196.5
		timer_fill.color = _tutorial_blink(GOLD)


func _animate_ultimatum_text() -> void:
	var rainbow_choice := (
		ultimatum_unlocked
		and active_tab == 0
		and menu_kind == "ultimatum"
		and writer.dialogue_choice.active
	)

	if rainbow_choice:
		writer.choice_highlight_enabled = false

	var changed := false

	for entry in writer.visible_characters:
		if not entry.has("position"):
			continue

		var color: Color = entry.get(
			"color",
			Color.WHITE
		)

		if color.is_equal_approx(RAINBOW_MARKER):
			entry["iv_rainbow"] = true

		if (
			bool(entry.get("iv_rainbow", false))
			or (
				rainbow_choice
				and entry.has("choice_index")
			)
		):
			var glyph: Vector2 = entry["position"]

			entry["color"] = _rainbow(
				glyph.x * 0.0125
			)

			changed = true

	if changed:
		writer.queue_redraw()


func _highlight_original_tabs() -> void:
	var index := -1

	match highlight_target:
		"argue", "defend", "ultimatum":
			index = 0

		"observe":
			index = 1

		"memory":
			index = 2

	if index >= 0:
		var normal := WHITE

		if index == active_tab and tab_focused:
			normal = YELLOW

		var color := _tutorial_blink(normal)

		tab_labels[index].add_theme_color_override(
			"font_color",
			color
		)


func _iv_texture(
	part: String,
	expression: String
) -> Texture2D:
	var path := (
		TEXTURE_PATH +
		"iv_" + part + "_" +
		expression + ".png"
	)

	if not textures.has(path):
		textures[path] = load(path) as Texture2D

	return textures[path] as Texture2D


func _draw_enemy() -> void:
	var center := Vector2(160, 80)

	if stage == "truth":
		center.y = 100.0
	if not frozen_face:
		var t := float(
			Time.get_ticks_msec()
		) / 1000.0

		center.y += roundf(
			sin(t * float_speed)
			* float_amplitude
		)

	var mouth_name := current_mouth

	# Talking-Sprites während des Tippens.
	if (
		speaking_iv
		and not writer.halted
		and writer.is_processing()
		and not writer.dialogue_choice.active
		and not frozen_face
	):
		var talk_frame := (
			int(Time.get_ticks_msec() / 120.0) % 2 == 0
		)

		if talk_frame:
			mouth_name = (
				"sadtalk"
				if current_mouth == "sad"
				else "smiletalk"
			)

	if current_eyes != "none":
		var eye_texture := _iv_texture(
			"eyes",
			current_eyes
		)

		draw_texture(
			eye_texture,
			center + Vector2(-40, -40)
		)

	var mouth_texture := _iv_texture(
		"mouth",
		mouth_name
	)

	# Deinen funktionierenden Mund-Offset
	# aus der Introduction übernehmen.
	draw_texture(
		mouth_texture,
		center + Vector2(
			-40,
			40 - mouth_texture.get_height()
		)
	)


@export var tutorial_blink_interval := 0.25


func _tutorial_blink(
	normal_color: Color
) -> Color:
	var t := float(
		Time.get_ticks_msec()
	) / 1000.0

	var tick := floori(
		t / maxf(
			0.2,
			tutorial_blink_interval
		)
	)

	if tick % 2 == 1:
		return normal_color

	var blink_number := floori(
		float(tick) / 2.0
	)

	return Color.from_hsv(
		fposmod(
			float(blink_number) * 0.618034,
			1.0
		),
		0.95,
		1.0
	)

func _draw() -> void:
	if stage == "truth":
		draw_rect(
			Rect2(0, 0, 320, 240),
			Color.BLACK
		)

		_draw_enemy()
		return

	# ORIGINALER Battle-Renderer:
	# Gegner, WILL-Balken, Namen, Prozentanzeigen.
	super._draw()


func _process(delta: float) -> void:
	# Anti-Skip-Sperre erst bei vollständig
	# geschriebenen Antwortmöglichkeiten.
	if writer.dialogue_choice.active:
		if dialogue_skipped:
			choice_lock_left = 1.0
			dialogue_skipped = false

		if not writer.choice_typing:
			choice_lock_left = maxf(
				0.0,
				choice_lock_left - delta
			)

	# Originaler Counter-Timer.
	# Während der Anti-Skip-Sperre pausieren.
	var battle_delta := delta

	if phase == "counter" and choice_lock_left > 0.0:
		battle_delta = 0.0

	super._process(battle_delta)

	_animate_ultimatum_text()
	_highlight_original_tabs()

	# Automatische Weissblende nach A L L E S.
	if (
		phase == "iv_dialogue"
		and dialogue_next == "whiteout"
		and writer.halted
		and writer.ending
	):
		phase = "iv_wait"

		call_deferred("_white_out")


func _battle_background_color() -> Color:
	return Color.BLACK

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return

	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()

		if allow_abort:
			finished.emit()

		return

	if phase == "iv_whiteout":
		get_viewport().set_input_as_handled()
		return
		
	if not learn_gate.is_empty():
		if key.keycode == KEY_TAB:
			_switch_battle_tab(
				(active_tab + 1) % 3
			)

		elif event.is_action_pressed("move_right"):
			_switch_battle_tab(
				mini(active_tab + 1, 2)
			)

		elif event.is_action_pressed("move_left"):
			_switch_battle_tab(
				maxi(active_tab - 1, 0)
			)

		elif (
			event.is_action_pressed("interact")
			and not writer.halted
		):
			# Writer darf weiterhin skippen.
			return

		get_viewport().set_input_as_handled()
		return

	# Skip erkennen, ohne die eigentliche
	# Skip-Funktion des Writers zu ersetzen.
	if event.is_action_pressed("interact"):
		if writer.dialogue_choice.active:
			if dialogue_skipped:
				choice_lock_left = 1.0
				dialogue_skipped = false

			if (
				writer.choice_typing
				or choice_lock_left > 0.0
			):
				get_viewport().set_input_as_handled()
				return

		elif (
			writer.is_processing()
			and not writer.halted
			and writer.skippable
			and not tab_focused
		):
			dialogue_skipped = true

	# Story-Choices und Bestätigungen:
	# Direkt vom originalen Writer verarbeiten.
	if phase == "argument" and menu_kind in [
		"origin",
		"learn_confirm",
		"relearn"
	]:
		return

	if stage == "truth":
		return

	# MEMORY wie beim Mutter-Battle freigeben.
	if (
		phase == "argument"
		and active_tab == 2
		and tab_focused
		and stage == "quiz"
		and (
			event.is_action_pressed("move_down")
			or event.is_action_pressed("interact")
		)
	):
		tab_focused = false
		_refresh_tabs()

		get_viewport().set_input_as_handled()
		return

	# Vertikale Choice-Liste korrekt navigieren:
	# Erst ganz oben zurück zu den Tabs.
	if (
		phase == "argument"
		and active_tab != 1
		and not tab_focused
		and writer.battle_long_choices
		and writer.dialogue_choice.active
		and writer.dialogue_choice.get_selected_index() > 0
		and event.is_action_pressed("move_up")
	):
		return

	# ALLES ANDERE bleibt der originale Input.
	super._input(event)
