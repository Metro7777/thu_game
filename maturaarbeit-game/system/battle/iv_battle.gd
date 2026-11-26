extends "res://system/battle/argument_battle.gd"

const IVData = preload("res://system/battle/iv_battle_data.gd")
const TEXTURE_PATH := "res://textures/dialogue/innervoice/"
const BLINK_MARKER := Color("#01FE02")
const IV_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]

@export var allow_abort := true
@export var voice_pitch := 0.567
@export var pitch_variation := 0.067
@export var voice_volume := -3.0
@export var typing_delay := 0.035
@export var float_amplitude := 3.0
@export var float_speed := 1.5
@export var quiz_damage := 15.0
@export var quiz_time := 6.0
@export var tutorial_blink_color := Color.BLACK
@export var tutorial_blink_interval := 0.25

var stage := "learn"
var menu_kind := ""
var learn_gate := ""
var lessons: Dictionary = {}
var current_lesson := ""
var demo_kind := ""
var demo_running := false
var exhausted_notice_shown := false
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
var dialogue_skipped := false
var choice_lock_left := 0.0
var prateritum_reviewed := false
@export var skipped_choice_lock_duration := 0.67



func _ready() -> void:
	super._ready()
	iv_voice = AudioStreamPlayer.new()
	add_child(iv_voice)
	writer.custom_blip = _play_iv_blip
	writer.message_started.connect(_on_iv_page_started)
	writer.finished.connect(_on_iv_dialogue_finished)


func start_tutorial() -> void:
	opponent = {
		"name": "STIMME",
		"thinking_min": 0.4,
		"thinking_max": 1.2,
		"traits": [{
			"name": "PRÄTERITUM",
			"description": "Die Stimme spricht im Präteritum."
		}]
	}
	player_conviction = 100.0
	enemy_conviction = 100.0
	round_number = 0
	stage = "learn"
	active_tab = 0
	tab_focused = false
	_reset_battle_memories()
	iv_voice.volume_db = voice_volume
	writer.custom_rate_multiplier = 1.0
	for data in IVData.lessons():
		lessons[String(data["id"])] = data
	_refresh_tabs()
	_explain_lesson("will")


func _play_iv_blip() -> void:
	if not speaking_iv or writer.dialogue_choice.active:
		writer.play_default_blip()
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


# STORY-DIALOGE: der originale DialogueWriter bleibt zuständig.
func _say(value: String, eye: String = "idle", mouth_name: String = "smile", fx: String = "", target: String = "") -> Dictionary:
	return {"text": value, "eyes": eye, "mouth": mouth_name, "fx": fx, "target": target}


func _talk(dialogue: Array[Dictionary], next: String) -> void:
	_stop_writer()
	_reset_writer_layout()
	phase = "iv_dialogue"
	dialogue_next = next
	menu_kind = ""
	counter_timer_started = false
	page_data.clear()
	var messages: Array[String] = []
	for original in dialogue:
		var source := String(
			original.get("text", "")
		)

		if bool(original.get("ari", false)):
			source = "Ari: " + source

		var parts := _battle_pages(source, 30)

		if stage == "scene3_intro":
			var combined := "&".join(
				PackedStringArray(parts)
			)

			parts.clear()
			parts.append(combined)

		for part in parts:
			var data: Dictionary = original.duplicate(true)
			var text: String = part
			match String(data.get("fx", "")):
				"decision":
					for word in ["Entscheidung", "ENTSCHEIDUNG"]:
						text = text.replace(
							word,
							"\\T3\\c#FF3030" + word + "\\c0\\T0"
						)
				"all":
					text = text.replace("A L L E S", "^3\\T1A L L E S")
			if stage in ["truth", "scene3_intro"]:
				text = "\\ac" + text
			page_data.append(data)
			messages.append(text + "/")
	if messages.is_empty():
		return
	messages[messages.size() - 1] += "%"
	writer.start(messages)


func _on_iv_page_started(index: int) -> void:
	if phase != "iv_dialogue" or index < 0 or index >= page_data.size():
		return
	var data: Dictionary = page_data[index]
	writer.center_each_line = (
		String(data.get("fx", "")) == "all"
		or stage == "scene3_intro"
	)

	if stage == "scene3_intro":
		var line_count := writer.text.split("&").size()

		var text_height := (
			float(line_count - 1) * writer.vspace
			+ FONT.get_height(FONT_SIZE)
		)

		writer.position.y = roundf(
			120.0 - text_height * 0.5
		)
	current_eyes = String(data.get("eyes", "idle"))
	current_mouth = String(data.get("mouth", "smile"))
	highlight_target = String(data.get("target", ""))
	speaking_iv = (
		not bool(data.get("ari", false))
		and not bool(data.get("narrator", false))
	)
	frozen_face = bool(data.get("frozen", false))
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


func _story_menu(
	options: Array,
	kind: String
) -> void:
	phase = "argument"
	active_tab = 0
	tab_focused = false

	menu_kind = kind
	speaking_iv = false
	highlight_target = ""

	_show_vertical_battle_choices(
		"",
		options,
		"iv_story"
	)

	if options.size() == 1:
		writer.compact_choices = false

	_refresh_tabs()


# PHASE I: geführtes Tutorial.
func _explain_lesson(id: String, return_to_quiz: bool = false) -> void:
	current_lesson = id
	var data: Dictionary = lessons[id]
	var explanation: Array = data["explanation"]
	var dialogue: Array[Dictionary] = []
	for i in range(explanation.size()):
		var target := id
		var eye := "idle"
		if id == "will":
			target = "player_will" if i < 4 else "enemy_will"
		if id == "observe":
			eye = "raisebrow"
		elif id == "memory":
			eye = "glad"
		dialogue.append(_say(String(explanation[i]), eye, "smile", "", target))
	if return_to_quiz:
		_talk(dialogue, "round_pause")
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
			next = "demo_menu"
		"observe":
			next = "gate_memory"
		"memory":
			next = "quiz_intro"
	_talk(dialogue, next)


func _show_demo_menu() -> void:
	phase = "argument"
	menu_kind = "demo_mode"
	active_tab = 0
	tab_focused = false
	choosing_start_mode = true
	highlight_target = ""
	speaking_iv = false
	# Originale ARGUE-/DEFEND-Choices, keine automatische Auswahl.
	super._show_choices("Wähle jetzt " + demo_kind.to_upper() + ".", ["ARGUE", "DEFEND"])
	_refresh_tabs()


func _resolve_demo_choice(index: int) -> void:
	var selected := "argue" if index == 0 else "defend"
	if selected != demo_kind:
		_talk([_say("Versuche zuerst " + demo_kind.to_upper() + ".", "raisebrow")], "demo_menu")
		return
	demo_running = true
	phase = "iv_demo"
	menu_kind = ""
	highlight_target = ""
	argue_active = demo_kind == "argue"
	defend_active = demo_kind == "defend"
	_refresh_tabs()
	# Originale Schadensberechnung, inkl. Bonus in separater Meldung.
	if argue_active:
		_fail("enemy", "ARGUE-Demonstration", 10.0)
	else:
		_fail("player", "DEFEND-Demonstration", 10.0)


func _wait_for_tutorial_tab(target: String) -> void:
	learn_gate = target
	phase = "argument"
	menu_kind = "tutorial_gate"
	tab_focused = true
	highlight_target = target
	speaking_iv = true
	_show_message("Öffne nun " + target.to_upper() + ", Ari.")
	_refresh_tabs()


func _switch_battle_tab(next_tab: int) -> void:
	if stage == "learn":
		if learn_gate.is_empty():
			return
		active_tab = clampi(next_tab, 0, 2)
		tab_focused = true
		_refresh_tabs()
		if (learn_gate == "observe" and active_tab == 1) or (learn_gate == "memory" and active_tab == 2):
			var lesson_id := learn_gate
			learn_gate = ""
			tab_focused = false
			_explain_lesson(lesson_id)
		return
	if stage == "ultimatum" and next_tab == 2:
		next_tab = 0
	speaking_iv = false
	highlight_target = ""
	super._switch_battle_tab(next_tab)


# PHASE II: Daten für die vorhandene Argument-Ketten-Engine.
func _quiz_argument(id: String, value: String, lesson_id: String) -> Dictionary:
	var data: Dictionary = lessons[lesson_id]
	var answers: Array = data["answers"].duplicate()
	var correct := String(answers[0])
	answers.shuffle()
	return {
		"id": id,
		"text": value,
		"lesson": lesson_id,
		"chain": [{
			"reply": String(data["quiz"]),
			"choices": answers,
			"correct": answers.find(correct)
		}]
	}


func _refill_iv_arguments() -> void:
	if not enemy_arguments.is_empty():
		return
	for key in lessons.keys():
		var id := String(key)
		var data: Dictionary = lessons[id]
		enemy_arguments.append(_quiz_argument("iv_q_" + id, String(data["quiz"]), id))


func _begin_quiz() -> void:
	stage = "quiz"
	active_tab = 0
	tab_focused = false
	learn_gate = ""
	exhausted_notice_shown = false
	player_arguments = [
		_quiz_argument("iv_a01", "Ich kann meinen Willen verteidigen!", "will"),
		_quiz_argument("iv_a02", "Ich weiss, wie ich kontern muss!", "counter")
	]
	enemy_arguments.clear()
	_refill_iv_arguments()
	opponent["memories"] = [
		{"id": "tv", "name": "TV", "description": "Die Eisteewerbung im Kindergarten.", "heal": 6},
		{"id": "ice_tea", "name": "Eistee", "description": "Die limitierte Flasche am Regal. Du erinnerst dich, warum du sie unbedingt wolltest.", "heal": 15},
		{"id": "argument", "name": "IVs Erklärung", "description": "Du erinnerst dich daran, was die Stimme über MEMORY erklärte.", "requires_spent_argument": true,
			"argument": _quiz_argument("iv_a03", "Meine Erinnerungen können mir helfen!", "memory")}
	]
	_talk([_say("Alles klar. Dann versuch mal, mich zu besiegen!", "glad")], "quiz_start")


func _start_turn(side: String) -> void:
	if stage == "quiz":
		_refill_iv_arguments()
		speaking_iv = false
		highlight_target = ""
	# Originaler Round-Start, originaler Argumentpool und Modus-Auswahl.
	super._start_turn(side)


func _show_argument_menu() -> void:
	if stage == "ultimatum":
		phase = "argument"
		speaking_iv = false

		if not prateritum_reviewed:
			menu_kind = "ultimatum_review"
			tab_focused = true
			highlight_target = "observe"

			_show_message(
				"Überprüfe OBSERVE nach&" +
				"neuen Beobachtungen!"
			)

			_refresh_tabs()
			return

		menu_kind = "ultimatum"
		highlight_target = ""

		_show_vertical_battle_choices(
			"Warum spricht die Stimme im&" +
			"Präteritum?! Setze ein&" +
			"ULTIMATUM ein!",
			["ULTIMATUM"],
			"iv_ultimatum"
		)

		writer.compact_choices = false
		return

	menu_kind = ""
	speaking_iv = false
	highlight_target = ""

	super._show_argument_menu()


func _show_round_result(
	reason: String,
	loser_name: String,
	actual_damage: float
) -> void:
	if stage != "quiz":
		super._show_round_result(
			reason,
			loser_name,
			actual_damage
		)
		return

	var feedback := _say(
		reason,
		current_eyes,
		current_mouth
	)

	var damage_notice := _say(
		"* %s verliert %d%% Willen." % [
			loser_name,
			roundi(actual_damage)
		],
		current_eyes,
		current_mouth
	)

	damage_notice["narrator"] = true

	_talk(
		[feedback, damage_notice],
		"round_result"
	)

func _open_counter(step: Dictionary, prompt: String) -> void:
	current_lesson = String(current_argument.get("lesson", "will"))
	current_eyes = "raisebrow"
	current_mouth = "smile"
	frozen_face = false
	# Auch aus MEMORY erhaltene Startargumente benutzen dieselbe Kette.
	# Keine erneute Ausgabe von Aris gewähltem Argument.
	super._open_counter(step, prompt)
	time_total = maxf(0.1, quiz_time)
	time_left = time_total


func _show_choices(prompt: String, options: Array) -> void:
	if phase == "counter":
		_show_vertical_battle_choices(prompt, options, "iv_counter")
		speaking_iv = true
		return
	super._show_choices(prompt, options)


func _fail(side: String, reason: String, fixed_damage: float = -1.0) -> void:
	var damage := fixed_damage
	var feedback := reason
	if stage == "quiz" and damage < 0.0:
		damage = quiz_damage
		if side == "enemy":
			feedback = "Genau richtig, Ari!"
			current_eyes = "glad"
		else:
			current_eyes = "sad"
			if not reason.contains("langsam"):
				feedback = "Nicht ganz, Ari."
	speaking_iv = false
	highlight_target = ""
	super._fail(side, feedback, damage)


func _advance_from_result_pause() -> void:
	if defend_bonus_pending:
		_apply_defend_bonus()
		return
	argue_active = false
	defend_active = false
	if demo_running:
		demo_running = false
		var completed := demo_kind
		demo_kind = ""
		if completed == "argue":
			_explain_lesson("defend")
		else:
			_wait_for_tutorial_tab("observe")
		return
	_after_iv_round()


func _after_iv_round() -> void:
	if enemy_conviction <= 50.0:
		_unlock_ultimatum()
		return
	if player_arguments.is_empty() and not exhausted_notice_shown:
		exhausted_notice_shown = true
		_talk([
			_say("Du hast keine eigenen Startargumente mehr, Ari.", "raisebrow"),
			_say("Du kannst nur noch DEFEND wählen, wenn du am Zug bist."),
			_say("Damit überlässt du deinem Gegenüber den Beginn der Argument-Runde."),
			_say("Unter MEMORY findest du vielleicht eine Erinnerung, die dir ein neues Startargument gibt.", "glad", "smile", "", "memory")
		], "after_exhausted")
		return
	if player_conviction < 30.0:
		_heal_ari()
		return
	_resume_round_pause()


func _resume_round_pause() -> void:
	_refill_iv_arguments()
	speaking_iv = false
	highlight_target = ""
	menu_kind = ""
	# WICHTIG: next_turn stammt aus argument_battle._fail().
	# Die siegreiche Seite beginnt die nächste Argument-Runde.
	_open_intermission()


func _heal_ari() -> void:
	var heal_page := _say("Hier. Ich helfe dir wieder auf die Beine.", "glad", "smile", "", "player_will")
	heal_page["heal"] = true
	_talk([
		_say("Hey, hey. Nicht aufgeben, Ari.", "sad", "sad"),
		heal_page,
		_say("Das hier ist kein echter Kampf. Ich will, dass du daraus lernst.", "glad"),
		_say("Soll ich dir das nochmals erklären?", "raisebrow")
	], "relearn")


# PHASE III: Die Observation gilt sofort ab Freischaltung.
func _observation_available(index: int) -> bool:
	return ultimatum_unlocked and index == 0


func _unlock_ultimatum() -> void:
	stage = "ultimatum"
	ultimatum_unlocked = true
	prateritum_reviewed = false
	var notice := _say("Neue Beobachtung! Schau unter OBSERVE nach.", "idle", "smile", "", "observe")
	notice["narrator"] = true
	_talk([notice], "ultimatum_menu")


func _show_observation_detail(index: int) -> void:
	if not _observation_available(index):
		_show_observe()
		return
	_stop_writer()
	_reset_writer_layout()
	observation_detail_index = index
	speaking_iv = false
	writer.position = Vector2(29, 165)
	writer.charline = 34
	writer.single_choice_bottom_right = false
	var message := "\\c#484390PRÄTERITUM\\c0&Die Stimme spricht im Präteritum.&Nutz das \\c#01FE02ULTIMATUM\\c0 um&EXTRA-Damage auszurichten!/%"
	writer.start([message])
	writer.vspace = 15.0
	prateritum_reviewed = true


func _start_ultimatum() -> void:
	var question := _say("Moment. Warum sprichst du im Präteritum?")
	question["ari"] = true
	var impact := _say("Eh-?!", "pupilstare", "sad")
	impact["ultimatum"] = true
	impact["frozen"] = true
	_talk([question, impact], "truth")


func _begin_truth() -> void:
	stage = "truth"
	for panel in tab_panels:
		panel.hide()
	timer_background.hide()
	timer_fill.hide()
	_talk(IVData.truth(), "origin_choice")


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

	stage = "scene3_intro"

	# Sämtliche Battle-UI ausblenden.
	battle_panel.hide()

	for panel in tab_panels:
		panel.hide()

	timer_background.hide()
	timer_fill.hide()

	# Schwarzer Text auf weissem Hintergrund.
	writer.default_color = Color.BLACK
	writer.custom_rate_multiplier = 1.0

	queue_redraw()
	white.queue_free()

	_talk(
		IVData.scene3_intro(),
		"load_scene3"
	)


func _on_choice_selected(choice_set: int, option_index: int, option: String) -> void:
	# Nur gescriptete Sonder-Choices abfangen. Normale Choices,
	# MEMORY, OBSERVE und Rundenpausen gehen an die Basis.
	if phase == "argument" and active_tab == 0 and menu_kind in ["demo_mode", "relearn", "ultimatum", "origin"]:
		var kind := menu_kind
		phase = "resolving"
		call_deferred("_resolve_story_choice", kind, option_index)
		return
	super._on_choice_selected(choice_set, option_index, option)


func _resolve_story_choice(kind: String, index: int) -> void:
	match kind:
		"demo_mode":
			_resolve_demo_choice(index)
		"relearn":
			if index == 0:
				_explain_lesson(current_lesson, true)
			else:
				_resume_round_pause()
		"ultimatum":
			_start_ultimatum()
		"origin":
			_talk(IVData.origin(), "whiteout")


func _advance_iv_dialogue() -> void:
	match dialogue_next:
		"round_result":
			speaking_iv = false
			phase = "result_pause"
			_advance_from_result_pause()
		"learn_counter":
			_explain_lesson("counter")
		"learn_timer":
			_explain_lesson("timer")
		"learn_argue":
			_explain_lesson("argue")
		"demo_menu":
			_show_demo_menu()
		"gate_memory":
			_wait_for_tutorial_tab("memory")
		"quiz_intro":
			_begin_quiz()
		"quiz_start":
			_start_turn("player")
		"round_pause":
			_resume_round_pause()
		"after_exhausted":
			_after_iv_round()
		"relearn":
			_story_menu(["Ja, bitte", "Nein, weiter"], "relearn")
		"ultimatum_menu":
			active_tab = 0
			tab_focused = false
			_show_argument_menu()
			_refresh_tabs()
		"truth":
			_begin_truth()
		"origin_choice":
			_story_menu(["Aber woher weißt du das alles?"], "origin")
		"whiteout":
			_white_out()
		"load_scene3":
			phase = "iv_whiteout"

			_stop_writer()
			iv_voice.stop()

			battle_result = "scene3_ready"

			finished.emit()


# VISUELLE SPEZIALISIERUNG: vorhandene UI, modulare Highlight-Farbe.
func _tutorial_blink(normal_color: Color) -> Color:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var tick := floori(t / maxf(0.2, tutorial_blink_interval))
	return tutorial_blink_color if tick % 2 == 0 else normal_color


func _rally_bar_color(side: String, normal_color: Color) -> Color:
	if (side == "player" and highlight_target == "player_will") or (side == "enemy" and highlight_target == "enemy_will"):
		return _tutorial_blink(normal_color)
	return super._rally_bar_color(side, normal_color)


func _update_response_bar() -> void:
	super._update_response_bar()
	if stage == "learn" and highlight_target == "timer":
		timer_background.show()
		timer_fill.show()
		timer_fill.size.x = 196.5
		timer_fill.color = _tutorial_blink(GOLD)


func _highlight_original_tabs() -> void:
	if stage == "truth":
		return
	var index := -1
	match highlight_target:
		"argue", "defend":
			index = 0
		"observe":
			index = 1
		"memory":
			index = 2
	if index >= 0:
		var normal := YELLOW if index == active_tab and tab_focused else WHITE
		tab_labels[index].add_theme_color_override("font_color", _tutorial_blink(normal))


func _animate_highlight_text() -> void:
	var special_choice := writer.dialogue_choice.active and active_tab == 0 and phase == "argument" and menu_kind in ["demo_mode", "ultimatum"]
	if special_choice:
		writer.choice_highlight_enabled = false
	var changed := false
	for entry in writer.visible_characters:
		var color: Color = entry.get("color", WHITE)
		if color.is_equal_approx(BLINK_MARKER):
			entry["iv_blink"] = true
		if bool(entry.get("iv_blink", false)):
			entry["color"] = _tutorial_blink(WHITE)
			changed = true
		elif special_choice and entry.has("choice_index"):
			var index := int(entry["choice_index"])
			var normal := YELLOW if index == writer.dialogue_choice.get_selected_index() and not tab_focused else WHITE
			var should_blink := menu_kind == "ultimatum" or index == (0 if demo_kind == "argue" else 1)
			entry["color"] = _tutorial_blink(normal) if should_blink else normal
			changed = true
	if changed:
		writer.queue_redraw()


func _iv_texture(part: String, expression: String) -> Texture2D:
	var path := TEXTURE_PATH + "iv_" + part + "_" + expression + ".png"
	if not textures.has(path):
		textures[path] = load(path) as Texture2D
	return textures[path] as Texture2D


func _draw_enemy() -> void:
	var center := Vector2(160, 100 if stage == "truth" else 80)
	if not frozen_face:
		var t := float(Time.get_ticks_msec()) / 1000.0
		center.y += roundf(sin(t * float_speed) * float_amplitude)
	var mouth_name := current_mouth
	if speaking_iv and not writer.halted and writer.is_processing() and not writer.dialogue_choice.active and not frozen_face:
		if floori(float(Time.get_ticks_msec()) / 120.0) % 2 == 0:
			mouth_name = "sadtalk" if current_mouth == "sad" else "smiletalk"
	if current_eyes != "none":
		var eye_texture := _iv_texture("eyes", current_eyes)
		if eye_texture != null:
			draw_texture(eye_texture, center + Vector2(-40, -40))
	var mouth_texture := _iv_texture("mouth", mouth_name)
	if mouth_texture != null:
		draw_texture(mouth_texture, center + Vector2(-40, 40 - mouth_texture.get_height()))


func _battle_background_color() -> Color:
	return Color.BLACK


func _draw() -> void:
	if stage == "scene3_intro":
		draw_rect(
			Rect2(0, 0, 320, 240),
			Color.WHITE
		)
		return

	if stage == "truth":
		draw_rect(
			Rect2(0, 0, 320, 240),
			Color.BLACK
		)

		_draw_enemy()
		return

	super._draw()

func _process(delta: float) -> void:
	if writer.dialogue_choice.active:
		if dialogue_skipped:
			choice_lock_left = skipped_choice_lock_duration
			dialogue_skipped = false
		if not writer.choice_typing:
			choice_lock_left = maxf(0.0, choice_lock_left - delta)
	var battle_delta := 0.0 if phase == "counter" and choice_lock_left > 0.0 else delta
	super._process(battle_delta)
	_animate_highlight_text()
	_highlight_original_tabs()


func _handle_dev_battle_shortcut(key: InputEventKey) -> bool:
	if stage != "quiz":
		return false
	return super._handle_dev_battle_shortcut(key)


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
	if (
		stage == "ultimatum"
		and phase == "argument"
		and active_tab == 0
		and not prateritum_reviewed
	):
		if (
			key.keycode == KEY_TAB
			or event.is_action_pressed("move_right")
		):
			_switch_battle_tab(1)

		elif (
			event.is_action_pressed("interact")
			and not writer.halted
		):
			return

		get_viewport().set_input_as_handled()
		return
	if not learn_gate.is_empty():
		if key.keycode == KEY_TAB:
			_switch_battle_tab((active_tab + 1) % 3)
		elif event.is_action_pressed("move_right"):
			_switch_battle_tab(mini(active_tab + 1, 2))
		elif event.is_action_pressed("move_left"):
			_switch_battle_tab(maxi(active_tab - 1, 0))
		elif event.is_action_pressed("interact") and not writer.halted:
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		if writer.dialogue_choice.active:
			if dialogue_skipped:
				choice_lock_left = skipped_choice_lock_duration
				dialogue_skipped = false
			if writer.choice_typing or choice_lock_left > 0.0:
				get_viewport().set_input_as_handled()
				return
		elif writer.is_processing() and not writer.halted and writer.skippable and not tab_focused:
			dialogue_skipped = true
	# Reine Story-Choices nicht als Tab-Navigation interpretieren.
	if phase == "argument" and menu_kind in ["origin", "relearn", "demo_mode"]:
		return
	if stage in ["truth", "scene3_intro"]:
		return
	super._input(event)
