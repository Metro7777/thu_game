
extends "res://system/battle/argument_battle.gd"


var allow_abort := true

var wut_active := false
var wut_notice_pending := false

var initial_opening := ""
var mother_effects: Array = []

var pending_ultimatum_damage := 0.0

var used_memories: Array[String] = []
var memory_choices: Array = []
var memory_return_phase := ""

var fade_rect: ColorRect
var fade_tween: Tween


func _ready() -> void:
	super._ready()

	fade_rect = ColorRect.new()
	fade_rect.position = Vector2.ZERO
	fade_rect.size = Vector2(320, 240)
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.z_index = 100

	add_child(fade_rect)

	writer.message_started.connect(
		_on_mother_page_started
	)


func start(
	opponent_id: String,
	opening_argument_id: String = ""
) -> void:
	wut_active = false
	wut_notice_pending = false

	used_memories.clear()
	memory_choices.clear()

	initial_opening = opening_argument_id

	if initial_opening == "none":
		initial_opening = ""

	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)

	super.start(opponent_id, "")


# ==========================================
# ROUND MANAGEMENT
# ==========================================

func _refill_mother_arguments() -> void:
	if not enemy_arguments.is_empty():
		return

	var original: Array = opponent.get(
		"enemy_arguments", []
	)

	# Nur reguläre Argumente wiederholen.
	# Keine Start-Accusations oder B-Signal-Vorwürfe.
	for value in original:
		var entry: Dictionary = value

		if String(entry.get("id", "")).begins_with("m"):
			enemy_arguments.append(
				entry.duplicate(true)
			)


func _start_turn(side: String) -> void:
	if round_number == 0 and not initial_opening.is_empty():
		var openings: Dictionary = opponent.get(
			"openings", {}
		)

		if openings.has(initial_opening):
			var opening: Dictionary = openings[initial_opening]

			enemy_arguments.push_front(
				opening.duplicate(true)
			)

			opening_enemy_index = 0
			side = "enemy"
		else:
			push_warning(
				"Unknown mother opening: " + initial_opening
			)

		initial_opening = ""

	_refill_mother_arguments()

	# Sobald Ari beide Startargumente verbraucht
	# hat, übernimmt Mutter die Initiative.
	if player_arguments.is_empty():
		side = "enemy"

	super._start_turn(side)


# ==========================================
# INDIVIDUAL COUNTER EFFECTS
# ==========================================

func _open_counter(
	step: Dictionary,
	prompt: String
) -> void:
	mother_effects = (
		step.get("effects", []) as Array
	).duplicate(true)

	super._open_counter(step, prompt)

	if phase == "counter" and _trait_active("UNGEDULD"):
		time_total *= 0.8
		time_left = time_total


func _choose_counter(index: int) -> void:
	if index < 0 or index >= mother_effects.size():
		_fail("player", "Invalid counter!", 10.0)
		return

	var effect: Dictionary = mother_effects[index]

	var damage := float(
		effect.get("damage", 0)
	)

	var ultimatum := String(
		effect.get("ultimatum", "")
	)

	# WUT wird sofort durch die Aussage aktiviert.
	if bool(effect.get("wut", false)):
		if not wut_active:
			wut_active = true
			wut_notice_pending = true

	# Ein Ultimatum beendet die Rallye.
	if not ultimatum.is_empty():
		_start_ultimatum(ultimatum)
		return

	# Erfolgreiches Gegenargument.
	if damage > 0.0:
		_fail(
			"enemy",
			"Dein Argument hat Wirkung!",
			damage
		)
		return

	# NO EFFECT.
	_fail(
		"player",
		"NO EFFECT!&MUTTER: Das ist kein Grund.",
		10.0
	)


func _start_ultimatum(id: String) -> void:
	var ultimatums: Dictionary = opponent.get(
		"ultimatums", {}
	)

	if not ultimatums.has(id):
		push_error("Unknown ultimatum: " + id)
		_fail("player", "ULTIMATUM!", 20.0)
		return

	var entry: Dictionary = ultimatums[id]

	pending_ultimatum_damage = float(
		entry.get("damage", 20)
	)

	phase = "mother_ultimatum"
	counter_timer_started = false

	var pages := _pages_for_text(
		"MUTTER: " + String(entry["text"])
	)

	_show_mother_pages(pages)


func _fail(
	side: String,
	reason: String,
	fixed_damage: float = -1.0
) -> void:
	var damage := fixed_damage

	# Timeouts nutzen bei Mutter feste Schäden.
	if damage < 0.0:
		damage = 10.0 if side == "player" else 2.0

	# WUT deaktiviert beide DEFEND-Boni.
	# Auch wenn WUT erst während dieser Rallye
	# durch die gewählte Antwort ausgelöst wurde.
	if wut_active:
		defend_active = false

	super._fail(side, reason, damage)


func _advance_from_result_pause() -> void:
	# Zuerst den vollständigen DEFEND-Bonus.
	if defend_bonus_pending:
		_apply_defend_bonus()
		return

	defend_active = false

	# Mutter-spezifische Kampfendbedingungen.
	if (
		enemy_conviction <= 80.0
		or player_conviction < 40.0
	):
		_begin_escalation()
		return

	_refill_mother_arguments()

	# Kein weiterer eigener Startzug,
	# sobald beide Ari-Argumente verbraucht sind.
	if player_arguments.is_empty():
		next_turn = "enemy"

	# Neue Observation durch WUT oder Runde 3.
	if wut_notice_pending or round_number == 2:
		wut_notice_pending = false

		phase = "observation_notice"

		_show_message(
			"New Observation made!" +
			"&Check out \\c#FF9F1COBSERVE\\c0."
		)
		return

	_open_intermission()


# ==========================================
# OBSERVE
# ==========================================

func _observation_available(index: int) -> bool:
	var traits: Array = opponent.get("traits", [])

	if index < 0 or index >= traits.size():
		return false

	var trait_data: Dictionary = traits[index]

	if String(trait_data.get("name", "")) == "WUT":
		return wut_active

	return super._observation_available(index)


func _show_observation_detail(index: int) -> void:
	if not _observation_available(index):
		_show_observe()
		return

	observation_detail_index = index

	var traits: Array = opponent.get("traits", [])
	var trait_data: Dictionary = traits[index]

	var value := String(
		trait_data.get("description", "")
	)

	var effect_lines: Array = trait_data.get(
		"effect_lines", []
	)

	var pages: Array[String] = []

	pages.append(
		"\\c#FFD166" +
		String(trait_data.get("name", "")) +
		"\\c0"
	)

	pages.append_array(
		_pages_for_text(value)
	)

	var effect_text := ""

	for effect_line in effect_lines:
		if not effect_text.is_empty():
			effect_text += " "

		effect_text += String(effect_line)

	if not effect_text.is_empty():
		pages.append_array(
			_pages_for_text(effect_text)
		)

	_show_mother_pages(pages)


# ==========================================
# MEMORY
# ==========================================

func _show_items() -> void:
	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false
	writer.battle_long_choices = true

	memory_choices.clear()

	var options: Array[String] = []
	var memories: Array = opponent.get("memories", [])

	for value in memories:
		var memory: Dictionary = value
		var id := String(memory["id"])

		if id in used_memories:
			continue

		memory_choices.append(memory)

		options.append(
			"%s (+%d%% WILL)" % [
				String(memory["name"]),
				int(memory["heal"])
			]
		)

	if options.is_empty():
		_show_message(
			"No memories remaining."
		)
		return

	options.append("Back")

	var messages: Array[String] = [
		"\\C%d" % options.size()
	]

	var choice_sets: Array = [
		{
			"id": "battle_memory",
			"options": options
		}
	]

	writer.start(messages, choice_sets)


func _use_memory(index: int) -> void:
	# Back.
	if index >= memory_choices.size() or index < 0:
		phase = memory_return_phase
		_switch_battle_tab(0)
		return

	phase = "memory_notice"

	# Keine Memory verschwenden,
	# solange Ari bereits 100% WILL hat.
	if player_conviction >= 100.0:
		_show_message(
			"Your WILL is already full!"
		)
		return

	var memory: Dictionary = memory_choices[index]
	var id := String(memory["id"])

	if id in used_memories:
		_show_message("Memory already used.")
		return

	used_memories.append(id)

	var before := player_conviction

	player_conviction = minf(
		100.0,
		player_conviction + float(memory["heal"])
	)

	var restored := roundi(
		player_conviction - before
	)

	var pages := _pages_for_text(
		String(memory["description"])
	)

	pages.append(
		"* \\c#50FF75+%d%% WILL\\c0 restored!" % restored
	)

	_show_mother_pages(pages)


func _on_choice_selected(
	choice_set: int,
	option_index: int,
	option: String
) -> void:
	if (
		active_tab == 2
		and phase in ["argument", "intermission"]
	):
		memory_return_phase = phase
		phase = "memory_resolving"

		call_deferred(
			"_use_memory",
			option_index
		)

		return

	super._on_choice_selected(
		choice_set,
		option_index,
		option
	)


# ==========================================
# DIALOGUE LAYOUT
# ==========================================

func _reset_writer_layout() -> void:
	super._reset_writer_layout()

	writer.battle_long_choices = false


# Lange Mutter-Dialoge auf mehrere Seiten
# verteilen, damit nichts aus der Box läuft.
func _pages_for_text(value: String) -> Array[String]:
	var lines: Array[String] = []
	var line := ""

	for word in value.split(" ", false):
		if (
			not line.is_empty()
			and line.length() + word.length() + 1 > 29
		):
			lines.append(line)
			line = word
		else:
			if not line.is_empty():
				line += " "

			line += word

	if not line.is_empty():
		lines.append(line)

	if lines.is_empty():
		lines.append("...")

	var pages: Array[String] = []

	for i in range(0, lines.size(), 3):
		var page := "* " + lines[i]

		for j in range(i + 1, mini(i + 3, lines.size())):
			page += "&" + lines[j]

		pages.append(page)

	return pages


func _show_mother_pages(
	raw_pages: Array[String]
) -> void:
	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false

	var messages: Array[String] = []

	for i in range(raw_pages.size()):
		var ending := "/"

		if i == raw_pages.size() - 1:
			ending = "/%"

		messages.append(
			raw_pages[i] + ending
		)

	writer.start(messages)


func _show_choices(
	prompt: String,
	options: Array
) -> void:
	# Andere Battle-Menüs behalten ihr Layout.
	if phase != "counter":
		super._show_choices(prompt, options)
		return

	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false
	writer.battle_long_choices = true

	var messages: Array[String] = []

	for page in _pages_for_text(prompt):
		messages.append(page + "/")

	messages.append(
		"\\C%d" % options.size()
	)

	var choice_sets: Array = [
		{
			"id": "mother_counter",
			"options": options
		}
	]

	writer.start(messages, choice_sets)


# ==========================================
# ESCALATION
# ==========================================

func _begin_escalation() -> void:
	if phase in ["mother_escalation", "mother_fading"]:
		return

	battle_result = "escalation"
	phase = "mother_escalation"

	counter_timer_started = false
	defend_active = false
	defend_bonus_pending = false

	rejection_left = 0.0

	var pages: Array[String] = []

	for value in opponent.get("escalation", []):
		for page in _pages_for_text(String(value)):
			pages.append(
				"\\T5" + page
			)

	_show_mother_pages(pages)

	# Geschrei muss vollständig geschrieben werden.
	writer.skippable = false


func _on_mother_page_started(index: int) -> void:
	if phase != "mother_escalation":
		return

	var darkness := minf(
		0.78,
		float(index + 1) * 0.12
	)

	_fade_to(darkness, 0.7)


func _fade_to(
	target: float,
	duration: float
) -> void:
	if fade_tween != null and fade_tween.is_valid():
		fade_tween.kill()

	fade_tween = create_tween()

	fade_tween.tween_property(
		fade_rect,
		"color:a",
		target,
		duration
	)


func _finish_escalation() -> void:
	if phase != "mother_escalation":
		return

	phase = "mother_fading"

	writer.set_process_unhandled_input(false)

	_fade_to(1.0, 1.8)

	await fade_tween.finished

	finished.emit()


# ==========================================
# INPUT EXTENSIONS
# ==========================================

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return

	# ESC nur bei Dev-Battles gestatten.
	if key.keycode == KEY_ESCAPE:
		if allow_abort:
			super._input(event)
		else:
			get_viewport().set_input_as_handled()

		return

	if phase == "mother_fading":
		get_viewport().set_input_as_handled()
		return

	# Spezielle Dialogzustände.
	if phase in [
		"mother_ultimatum",
		"mother_escalation",
		"memory_notice"
	]:
		if (
			event.is_action_pressed("interact")
			and writer.halted
			and writer.ending
		):
			get_viewport().set_input_as_handled()

			match phase:
				"mother_ultimatum":
					_fail(
						"player",
						"\\c#FF3030ULTIMATUM!\\c0",
						pending_ultimatum_damage
					)

				"mother_escalation":
					_finish_escalation()

				"memory_notice":
					phase = memory_return_phase
					_show_items()
					_refresh_tabs()

		# Nicht finale Dialogseiten werden
		# weiterhin vom Writer verarbeitet.
		return

	if phase in ["argument", "intermission"]:

		# MEMORY-Tab entsperren.
		if active_tab == 2 and tab_focused:
			if (
				event.is_action_pressed("move_down")
				or event.is_action_pressed("interact")
			):
				if memory_choices.is_empty():
					_reject_unavailable_tab()
				else:
					tab_focused = false
					_refresh_tabs()

				get_viewport().set_input_as_handled()
				return

		# Innerhalb der MEMORY-Liste nach oben.
		if (
			active_tab == 2
			and not tab_focused
			and writer.dialogue_choice.active
			and event.is_action_pressed("move_up")
			and writer.dialogue_choice.get_selected_index() > 0
		):
			return

		# Mehrseitige Observation-Details.
		if (
			active_tab == 1
			and observation_detail_index >= 0
			and event.is_action_pressed("interact")
			and writer.halted
			and not writer.ending
		):
			return

		# OBSERVE: Gesperrte Einträge überspringen.
		# WUT kann vor UNGEDULD freigeschaltet sein.
		if (
			active_tab == 1
			and not tab_focused
			and observation_detail_index == -1
			and writer.dialogue_choice.active
		):
			var command = writer.dialogue_choice.command
			var current := writer.dialogue_choice.get_selected_index()

			if event.is_action_pressed("move_down"):
				for i in range(current + 1, 3):
					if _observation_available(i):
						command._set_selection(i)

						get_viewport().set_input_as_handled()
						return

				_reject_unavailable_tab()
				get_viewport().set_input_as_handled()
				return

			if event.is_action_pressed("move_up"):
				for i in range(current - 1, -1, -1):
					if _observation_available(i):
						command._set_selection(i)

						get_viewport().set_input_as_handled()
						return

				tab_focused = true
				_refresh_tabs()

				get_viewport().set_input_as_handled()
				return

	super._input(event)
