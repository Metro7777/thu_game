
extends Control

const Log_argument_battle = preload("res://system/game_log.gd")

signal finished

const BattleData = preload(
	"res://system/battle/argument_battle_data.gd"
)

const DIALOGUE_SCENE: PackedScene = preload(
	"res://system/dialogue/DialogueBox.tscn"
)

const FONT: Font = DialogueWriter.DIALOGUE_FONT
const FONT_SIZE: int = DialogueWriter.FONT_SIZE

const BG := Color(0.055, 0.055, 0.065)
const WHITE := Color(0.95, 0.95, 0.95)
const GOLD := Color(1.0, 0.78, 0.34)
const YELLOW := DialogueWriter.CHOICE_SELECTED_COLOR
const MuettohVisual = preload(
	"res://system/battle/visuals/mother_sprite_renderer.gd"
)
@export var will_animation_speed := 180.0
@export var will_trail_speed := 75.0
@export var will_trail_delay := 0.25
@export var will_trail_brightness := 0.6

# X = sichtbarer WILL
# Y = heller Schadensbalken
# Z = letzter tatsächlicher WILL
# W = verbleibender Delay

var player_will_visual := Vector4(100, 100, 100, 0)
var enemy_will_visual := Vector4(100, 100, 100, 0)
var enemy_animation_start: int = 0
var opponent: Dictionary = {}
var opening_enemy_index: int = -1
var rejected_tab := -1
var rejection_left := 0.0
var damage_side := ""
var battle_result: String = ""
var thinking_dot_elapsed := 0.0
var argue_active := false
var choosing_start_mode := true
var battle_memory_used: Array[String] = []
var battle_memory_choices: Array[Dictionary] = []
var used_start_argument_ids: Array[String] = []
var battle_memory_return_phase := ""
var defend_active := false
var defend_bonus_pending := false

var defend_damage_before := 0.0
var defend_normal_damage := 0.0

var observation_detail_index := -1


var player_arguments: Array = []
var enemy_arguments: Array = []
var offered_argument_indices: Array[int] = []

var player_conviction := 100.0
var enemy_conviction := 100.0

var round_number := 0
var exchanges := 0
var chain_step := 0

var current_argument: Dictionary = {}
var counter_options: Array = []
var correct_counter := 0

var phase := ""
var next_turn := ""

var active_tab := 0
var tab_focused := false

var time_left := 0.0
var time_total := 1.0
var counter_timer_started := false

var thinking_left := 0.0
var thinking_total := 1.0
var shake_left := 0.0
var pause_left := 0.0

var writer: DialogueWriter
var battle_panel: Panel

var tab_panels: Array[Panel] = []
var tab_labels: Array[Label] = []

var timer_background: ColorRect
var timer_fill: ColorRect

var opening_active := false
var opening_progress := 1.0
const OpeningShader := preload("res://system/battle/visuals/battle_opening.gdshader")


func _ready() -> void:
	size = Vector2(320, 240)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_create_dialogue_ui()

func _animate_will(
	visual: Vector4,
	value: float,
	delta: float
) -> Vector4:
	var target := clampf(value, 0.0, 100.0)

	if target < visual.z:
		# Neuer Schaden.
		visual.y = maxf(visual.y, visual.x)
		visual.w = will_trail_delay

	elif target > visual.z:
		# Heilung: kein falscher Schadensrest.
		visual.w = 0.0
		visual.y = visual.x

	visual.z = target

	visual.x = move_toward(
		visual.x,
		target,
		will_animation_speed * delta
	)

	if visual.w > 0.0:
		visual.w = maxf(0.0, visual.w - delta)
	else:
		visual.y = move_toward(
			visual.y,
			visual.x,
			will_trail_speed * delta
		)

	visual.y = maxf(visual.x, visual.y)

	return visual


func _update_will_animation(delta: float) -> void:
	player_will_visual = _animate_will(
		player_will_visual,
		player_conviction,
		delta
	)

	enemy_will_visual = _animate_will(
		enemy_will_visual,
		enemy_conviction,
		delta
	)

func _reject_unavailable_tab() -> void:
	# OBSERVE nur ablehnen, wenn wirklich
	# keine einzige Observation verfügbar ist.
	if active_tab == 1:
		var traits: Array = opponent.get("traits", [])

		for i in range(traits.size()):
			if _observation_available(i):
				return

	rejected_tab = active_tab
	rejection_left = 0.48
	_refresh_tabs()


func _create_dialogue_ui() -> void:
	# Wiederverwendung der ORIGINALEN Dialogbox.
	var template := DIALOGUE_SCENE.instantiate()

	battle_panel = template.get_node("Panel") as Panel
	writer = template.get_node("DialogueWriter") as DialogueWriter

	template.remove_child(battle_panel)
	template.remove_child(writer)
	template.free()

	battle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(battle_panel)

	# Originale StyleBox fuer alle drei Tabs.
	for tab_name in ["ARGUE", "OBSERVE", "MEMORY"]:
		var tab_panel := Panel.new()
		tab_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tab_panel)
		tab_panels.append(tab_panel)

		var tab_label := Label.new()
		tab_label.text = tab_name
		tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		tab_label.add_theme_font_override("font", FONT)
		tab_label.add_theme_font_size_override(
			"font_size",
			FONT_SIZE
		)

		tab_panel.add_child(tab_label)
		tab_labels.append(tab_label)

	# Bestehender Writer und bestehendes Choice-System.
	add_child(writer)
	writer.choice_selected_color = YELLOW
	writer.compact_choices = true
	
	writer.choices_interactive_during_typing = true
	writer.choice_typing_multiplier = 3

	writer.compact_choice_font_size = 12
	writer.choice_selected.connect(_on_choice_selected)

	# Zeitbalken als Control UEBER dem Dialogpanel.
	# So wird er nicht vom Panel ueberzeichnet.
	timer_background = ColorRect.new()
	timer_background.position = Vector2(29, 230)
	timer_background.size = Vector2(262, 3)
	timer_background.color = Color(0.25, 0.25, 0.25)
	timer_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(timer_background)

	timer_fill = ColorRect.new()
	timer_fill.position = Vector2(29, 230)
	timer_fill.size = Vector2(262, 3)
	timer_fill.color = GOLD
	timer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(timer_fill)

	timer_background.hide()
	timer_fill.hide()

	_refresh_tabs()


func start(
	opponent_id: String,
	opening_argument_id: String = ""
) -> void:
	enemy_animation_start = PauseClock.now_msec()
	opponent = BattleData.get_opponent(opponent_id)
	battle_result = ""
	choosing_start_mode = true
	defend_active = false
	argue_active = false
	defend_bonus_pending = false
	_reset_battle_memories()

	if opponent.is_empty():
		Log_argument_battle.error(["Unknown battle opponent: " + opponent_id])
		finished.emit()
		return

	player_arguments = (
		opponent.get("player_arguments", []) as Array
	).duplicate(true)

	enemy_arguments = (
		opponent.get("enemy_arguments", []) as Array
	).duplicate(true)

	player_conviction = 100.0
	enemy_conviction = 100.0
	round_number = 0
	
	observation_detail_index = -1

	
	opening_enemy_index = -1

	if opening_argument_id.is_empty():
		_start_turn("player")
		return

	for i in range(enemy_arguments.size()):
		var entry: Dictionary = enemy_arguments[i]

		if String(entry.get("id", "")) == opening_argument_id:
			opening_enemy_index = i
			break

	if opening_enemy_index == -1:
		Log_argument_battle.error([
			"Unknown opening argument: " + opening_argument_id
		])
		finished.emit()
		return

	_start_turn("enemy")



func _enemy_name() -> String:
	return String(opponent.get("name", "GEGNER"))


# ==================================================
# ORIGINAL DIALOGUE WRITER
# ==================================================

func _stop_writer() -> void:
	writer.dialogue_choice.stop()
	writer.choice_typing = false
	writer.set_process(false)
	writer.set_process_unhandled_input(false)
	writer.visible_characters.clear()
	writer.queue_redraw()


func _reset_writer_layout() -> void:
	writer.skippable = true
	writer.position = Vector2(29, 170)
	writer.charline = DialogueWriter.DEFAULT_CHARLINE
	writer.hspace = DialogueWriter.DEFAULT_HSPACE
	writer.battle_observation_choices = false
	writer.vspace = DialogueWriter.DEFAULT_VSPACE
	writer.compact_choices = true
	writer.battle_long_choices = false
	writer.single_choice_bottom_right = false


func _show_message(value: String) -> void:
	_stop_writer()
	_reset_writer_layout()
	writer.single_choice_bottom_right = false

	var messages: Array[String] = [
		"* " + value + "/%"
	]

	writer.start(messages)


func _show_choices(prompt: String, options: Array) -> void:
	_stop_writer()
	_reset_writer_layout()
	if (
		(phase == "argument" and choosing_start_mode)
		or (phase == "intermission" and next_turn == "player")
	):
		writer.compact_choices = false
	writer.single_choice_bottom_right = false

	var display_options: Array[String] = []

	for option in options:
		display_options.append(String(option))

	if display_options.size() == 1:
		_show_vertical_battle_choices(prompt, display_options)
		return

	if display_options.size() < 2:
		return

	var messages: Array[String] = []

	if (
		phase in ["argument", "intermission"]
		and display_options.size() == 2
	):
		# Prompt und 2 Argumente auf derselben Seite.
		messages.append(
			"* " + prompt + "\\C2"
		)
	else:
		# Fuer 3/4 Konter erst den gegnerischen
		# Text und danach die Choice-Seite.
		messages.append("* " + prompt + "/")
		messages.append(
			"\\C%d" % display_options.size()
		)

	var choice_sets: Array = [
		{
			"id": "battle",
			"options": display_options
		}
	]

	writer.start(messages, choice_sets)


# ==================================================
# ROUND START / ARGUMENT POOL
# ==================================================


func _start_turn(side: String) -> void:
	exchanges = 0
	chain_step = 0
	counter_timer_started = false

	defend_active = false
	argue_active = false
	defend_bonus_pending = false
	choosing_start_mode = true

	offered_argument_indices.clear()

	active_tab = 0
	tab_focused = false

	_refresh_tabs()

	# WILL erschöpft oder beide Startargument-Pools leer.
	if (
		player_conviction <= 0.0
		or enemy_conviction <= 0.0
		or (
			player_arguments.is_empty()
			and enemy_arguments.is_empty()
		)
	):
		_end_by_will()
		return

	# Gegner ohne Startargumente muss Ari beginnen lassen.
	if side == "enemy" and enemy_arguments.is_empty():
		side = "player"

	round_number += 1

	if side == "player":
		_roll_argument_offer()
		_show_argument_menu()
	else:
		_start_enemy_argument()


func _end_by_will() -> void:
	if player_conviction > enemy_conviction:
		_end_battle(true, "Ari has more WILL.")
	elif enemy_conviction > player_conviction:
		_end_battle(false, "Enemy has more WILL.")
	else:
		_end_battle_draw()


func _roll_argument_offer() -> void:
	offered_argument_indices.clear()

	var indices: Array[int] = []

	for i in range(player_arguments.size()):
		indices.append(i)

	indices.shuffle()

	for i in range(mini(2, indices.size())):
		offered_argument_indices.append(indices[i])



func _show_argument_menu() -> void:
	phase = "argument"

	if choosing_start_mode:
		_show_choices(
			"Du bist am Zug.&Wähle dein Vorgehen.",
			_start_mode_options()
		)
		return

	var options: Array = []

	for pool_index in offered_argument_indices:
		var entry: Dictionary = player_arguments[pool_index]
		options.append(String(entry.get("text", "")))

	# Bei nur einem Argument ist die zweite
	# Choice eine echte Zurück-Option.
	if options.size() == 1:
		options.append("Zurück")

	if options.is_empty():
		choosing_start_mode = true
		_show_argument_menu()
		return

	_show_choices("Wähle ein Argument.", options)


func _resolve_start_mode(index: int) -> void:
	var modes := _start_mode_options()
	if index < 0 or index >= modes.size():
		return
	match modes[index]:
		"ARGUE":
			# ARGUE
			if player_arguments.is_empty():
				phase = "no_arguments_notice"

				_show_message(
					"Keine Startargumente übrig!" +
					"&Verteidige deine Meinung!"
				)
				return

			choosing_start_mode = false
			_show_argument_menu()

		"DEFEND":
			# DEFEND
			if enemy_arguments.is_empty():
				phase = "defend_unavailable_notice"

				_show_message(
					"Gegner hat keine Startargumente!" +
					"&Du musst argumentieren."
				)
				return

			_begin_defend()


func _begin_defend() -> void:
	if enemy_arguments.is_empty():
		_end_by_will()
		return

	defend_active = true
	argue_active = false
	choosing_start_mode = false

	# Kein neuer Round-Start!
	# Wir befinden uns weiterhin in derselben Runde.
	_start_enemy_argument()


func _start_enemy_argument() -> void:
	var index := opening_enemy_index
	opening_enemy_index = -1

	if index < 0:
		index = randi_range(
			0,
			enemy_arguments.size() - 1
		)

	current_argument = enemy_arguments[index]
	enemy_arguments.remove_at(index)

	var chain: Array = current_argument.get("chain", [])

	if chain.is_empty():
		_fail("enemy", "Gegner hat keinen Konter!")
		return

	_open_counter(
		chain[0],
		"%s: %s" % [
			_enemy_name(),
			String(current_argument.get("text", ""))
		]
	)





func _on_choice_selected(
	_choice_set: int,
	option_index: int,
	_option: String
) -> void:

	if active_tab == 2 and phase in ["argument", "intermission"]:
		battle_memory_return_phase = phase
		phase = "memory_resolving"
		call_deferred("_use_battle_memory", option_index)
		return

	if (
		active_tab == 1
		and phase in ["argument", "intermission"]
	):
		if _observation_available(option_index):
			observation_detail_index = option_index

			call_deferred(
				"_show_observation_detail",
				option_index
			)
		else:
			call_deferred("_show_observe")

		return

	if phase == "intermission":
		if active_tab != 0:
			return

		if next_turn == "player":
			if option_index not in [0, 1]:
				return

			phase = "resolving"

			call_deferred(
				"_start_turn_with_mode",
				option_index
			)
		else:
			if option_index != 0:
				return

			phase = "resolving"
			call_deferred("_start_turn", next_turn)

		return

	if phase != "argument" and phase != "counter":
		return

	var previous_phase := phase
	phase = "resolving"
	counter_timer_started = false

	call_deferred(
		"_resolve_selection",
		previous_phase,
		option_index
	)


func _start_turn_with_mode(index: int) -> void:
	var modes := _start_mode_options()
	if index < 0 or index >= modes.size():
		return
	var mode: String = modes[index]
	_start_turn("player")
	if phase == "argument":
		var new_modes := _start_mode_options()
		var new_index := new_modes.find(mode)
		if new_index >= 0:
			_resolve_start_mode(new_index)


func _resolve_selection(
	previous_phase: String,
	index: int
) -> void:
	if previous_phase == "argument":

		# Erste Auswahl: ARGUE oder DEFEND.
		if choosing_start_mode:
			_resolve_start_mode(index)
			return

		# Zurück bei nur einem Argument.
		if (
			offered_argument_indices.size() == 1
			and index == 1
		):
			choosing_start_mode = true
			_show_argument_menu()
			return

		# Normale Argumentwahl.
		if (
			index < 0
			or index >= offered_argument_indices.size()
		):
			_show_argument_menu()
			return

		_choose_argument(index)

	elif previous_phase == "counter":
		_choose_counter(index)




func _choose_argument(index: int) -> void:
	var pool_index: int = offered_argument_indices[index]

	current_argument = player_arguments[pool_index]
	var used_id := String(current_argument.get("id", ""))
	if not used_id.is_empty():
		used_start_argument_ids.append(used_id)
	player_arguments.remove_at(pool_index)

	# Offensiver ARGUE-Bonus.
	argue_active = true
	defend_active = false

	offered_argument_indices.clear()

	exchanges = 0
	chain_step = 0

	_begin_enemy_thinking()


# ==================================================
# ENEMY THINKING / SHAKE / RESPONSE
# ==================================================


func _begin_enemy_thinking() -> void:
	phase = "enemy_thinking"
	counter_timer_started = false

	# Wie lange der Gegner tatsächlich überlegen möchte.
	var minimum := maxf(
		0.1,
		float(opponent.get("thinking_min", 0.5))
	)

	var maximum := maxf(
		minimum,
		float(opponent.get("thinking_max", 2.0))
	)

	thinking_total = randf_range(minimum, maximum)
	thinking_left = thinking_total

	# Das tatsächliche Zeitlimit.
	# Gleiche Formel wie bei Aris Konter-Countdown.
	time_total = maxf(
		1.2,
		6.0 * pow(0.80, float(exchanges) / 2.0)
	)
	
	if _trait_active("FURIOUS"):
		time_total = maxf(0.8, time_total * 0.75)

	time_left = time_total

	thinking_dot_elapsed = 0.0

	_show_thinking_dots()


func _show_thinking_dots() -> void:
	_stop_writer()
	_reset_writer_layout()

	# Originaler DialogueWriter.
	# Nur die drei Punkte, kein weiterer Text.
	var messages: Array[String] = [".../%"]
	writer.start(messages)

	# Punkte sofort bereitstellen.
	# Die folgende Animation blendet sie nacheinander ein.
	writer._reveal_until_halt()

	var first_dot := maxi(
		0,
		writer.visible_characters.size() - 3
	)

	for i in range(first_dot, writer.visible_characters.size()):
		var entry: Dictionary = writer.visible_characters[i]
		entry["battle_thinking_dot"] = true
		writer.visible_characters[i] = entry

	_animate_thinking_dots(0.0)


func _animate_thinking_dots(delta: float) -> void:
	thinking_dot_elapsed += delta

	# Alle 0,25 Sekunden ein weiterer Punkt.
	var visible_count := (
		int(thinking_dot_elapsed / 0.25) % 3
	) + 1

	var dot_index := 0

	for i in range(writer.visible_characters.size()):
		var entry: Dictionary = writer.visible_characters[i]

		if not bool(entry.get("battle_thinking_dot", false)):
			continue

		if dot_index < visible_count:
			entry["character"] = "."
		else:
			entry["character"] = ""

		writer.visible_characters[i] = entry
		dot_index += 1

	writer.queue_redraw()


func _open_counter(
	step: Dictionary,
	prompt: String
) -> void:
	counter_options = (
		step.get("choices", []) as Array
	).duplicate()

	correct_counter = int(step.get("correct", 0))

	if counter_options.is_empty():
		_fail("enemy", "Kein Konter verfügbar.")
		return

	phase = "counter"
	counter_timer_started = false

	active_tab = 0
	tab_focused = false
	_refresh_tabs()

	time_total = maxf(
		1.2,
		6.0 * pow(0.80, float(exchanges) / 2.0)
	)

	time_left = time_total

	_show_choices(prompt, counter_options)



func _choose_counter(index: int) -> void:
	if index < 0 or index >= counter_options.size():
		_fail("player", "Ungültiger Konter!")
		return

	if index != correct_counter:
		_fail(
			"player",
			"%s: Das ergibt keinen Sinn!" % _enemy_name()
		)
		return

	exchanges += 1
	chain_step += 1

	var chain: Array = current_argument.get("chain", [])

	# Ari hat alle vorhandenen Gegenargumente
	# erfolgreich entkräftet.
	if chain_step >= chain.size():
		_fail(
			"enemy",
			"%s hat keine Konter mehr!" % _enemy_name()
		)
		return

	_begin_enemy_thinking()



# ==================================================
# DAMAGE / ROUND BREAK / BATTLE END
# ==================================================

func _trait_active(trait_name: String) -> bool:
	var traits: Array = opponent.get("traits", [])
	for i in range(traits.size()):
		var trait_data: Dictionary = traits[i]
		if String(trait_data.get("name", "")) == trait_name:
			return _observation_available(i)
	return false


func _rally_bar_color(
	_side: String,
	normal_color: Color
) -> Color:
	return normal_color

func _fail(
	side: String,
	reason: String,
	fixed_damage: float = -1.0
) -> void:
	if phase in ["ended", "result_pause", "defend_result"]:
		return

	damage_side = side

	var damage := ceilf(
		6.0 * pow(1.55, float(maxi(0, exchanges - 1)))
	)
	if fixed_damage >= 0.0:
		damage = fixed_damage

	var loser_name := "ARI"
	var actual_damage := 0.0

	if side == "player":
		defend_damage_before = player_conviction
		defend_normal_damage = damage

		player_conviction = maxf(
			0.0,
			player_conviction - damage
		)

		actual_damage = (
			defend_damage_before - player_conviction
		)

		next_turn = "enemy"

	else:
		loser_name = _enemy_name()

		if _trait_active("AUTHORITY"):
			damage = ceilf(damage * 0.85)

		if _trait_active("ANNOYED"):
			damage = ceilf(damage * 0.75)

		defend_damage_before = enemy_conviction
		defend_normal_damage = damage

		enemy_conviction = maxf(
			0.0,
			enemy_conviction - damage
		)

		actual_damage = (
			defend_damage_before - enemy_conviction
		)

		next_turn = "player"

	# DEFEND wird erst nach der normalen
	# Schadensmeldung ausgewertet.
	defend_bonus_pending = (
		(defend_active and side == "player")
		or (argue_active and side == "enemy")
	)


	phase = "result_pause"
	counter_timer_started = false

	_show_round_result(
		reason,
		loser_name,
		actual_damage
	)
	Log_argument_battle.info([
		"[BATTLE] ", reason,
		" | Damage: ", actual_damage
	])


func _show_round_result(
	reason: String,
	loser_name: String,
	actual_damage: float
) -> void:
	_show_message(
		"%s&%s verliert %d%% Willen." % [
			reason,
			loser_name,
			roundi(actual_damage)
		]
	)

func _apply_defend_bonus() -> void:
	defend_bonus_pending = false
	phase = "defend_result"

	if damage_side == "enemy":
		# Ari gewinnt: doppelter Schaden.
		var before_bonus := enemy_conviction
				
		enemy_conviction = maxf(
			0.0,
			defend_damage_before
			- ceilf(defend_normal_damage * 1.5)
		)

		var extra_damage := (
			before_bonus - enemy_conviction
		)

		_show_message(
			"\\c#FF9F1CARGUE\\c0: 50% MEHR SCHADEN!" +
			"&(-%d%% AUSGETEILT)" % roundi(extra_damage)
		
		)

		Log_argument_battle.info([
			"[ARGUE] Extra damage: ",
			extra_damage
		])

	else:
		# Ari verliert: halber Schaden.
		var before_bonus := player_conviction
		var reduced_damage := ceilf(
			defend_normal_damage * 0.5
		)

		player_conviction = maxf(
			0.0,
			defend_damage_before - reduced_damage
		)

		var restored := (
			player_conviction - before_bonus
		)

		var suffered := (
			defend_damage_before - player_conviction
		)

		_show_message(
			"\\c#FF9F1CDEFEND\\c0: HALBER SCHADEN!" +
			"&(-%d%% ERLITTEN)" % roundi(suffered) +
			"&(+%d%% REGENERIERT)" % roundi(restored)
		)

		Log_argument_battle.info([
			"[DEFEND] WILL restored: ",
			restored
		])




func _advance_from_result_pause() -> void:
	# Zuerst immer den DEFEND-Bonus auswerten.
	if defend_bonus_pending:
		_apply_defend_bonus()
		return

	defend_active = false

	# Erst jetzt darf das Battle enden.
	if (
		player_conviction <= 0.0
		or enemy_conviction <= 0.0
		or (
			player_arguments.is_empty()
			and enemy_arguments.is_empty()
		)
	):
		_end_by_will()
		return

	# Gegner kann keinen neuen Zug beginnen.
	if next_turn == "enemy" and enemy_arguments.is_empty():
		next_turn = "player"

	# Neue OBSERVE-Eigenschaft?
	var traits: Array = opponent.get("traits", [])

	for trait_variant in traits:
		var trait_data: Dictionary = trait_variant

		if int(trait_data.get("round", -1)) == round_number + 1:
			phase = "observation_notice"

			_show_message(
				"Neue Beobachtung!" +
				"&Schau unter \\c#FF9F1COBSERVE\\c0 nach."
			)
			return

	_open_intermission()



func _open_intermission() -> void:
	phase = "intermission"
	active_tab = 0
	tab_focused = true

	_refresh_tabs()
	_show_intermission_message()






func _end_battle(player_won: bool, _reason: String) -> void:
	battle_result = "win" if player_won else "lose"

	var pages: Array[String] = []

	if player_won:
		pages = [
			"\\s0* Dein Wille war stärker.&" +
			"Du hast länger durchgehalten.&" +
			"^3\\c#50FF75\\T6DU GEWINNST\\T0\\c0/%"
		]
	else:
		pages = [
			"\\s0* Dein Gegner hielt länger durch.&" +
			"Dein Wille hat nachgelassen.&" +
			"^3\\c#FF3030\\T7DU VERLIERST\\T0\\c0/%"
		]

	_show_battle_ending_pages(pages)


func _end_battle_draw() -> void:
	battle_result = "draw"

	var pages: Array[String] = [
		"\\s0* Keiner von euch gab nach.&" +
		"Euer Wille war gleich stark.&" +
		"^3\\c#FF9F1C\\T8UNENTSCHIEDEN\\T0\\c0/%"
	]

	_show_battle_ending_pages(pages)

func _show_battle_ending_pages(
	pages: Array[String]
) -> void:
	phase = "ended"
	counter_timer_started = false

	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false
	writer.start(pages)

	# Verhindert auch das Überspringen,
	# bevor der Writer das \s0 verarbeitet hat.
	writer.skippable = false

	queue_redraw()



# ==================================================
# OBSERVE / ITEMS
# ==================================================


func _show_observe() -> void:
	observation_detail_index = -1

	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false
	writer.battle_observation_choices = true

	var traits: Array = opponent.get("traits", [])
	var options: Array[String] = []
	var locked_indices: Array[int] = []

	for i in range(3):
		if (
			i >= traits.size()
			or not _observation_available(i)
		):
			options.append("[???]")
			locked_indices.append(i)
		else:
			var trait_data: Dictionary = traits[i]

			options.append(
				("%s: %s" % [
					String(trait_data.get("name", "UNBEKANNT")),
					String(trait_data.get("description", ""))
				]).to_upper()
			)




	writer.battle_observation_locked_indices = locked_indices

	var messages: Array[String] = ["\\C3"]

	var choice_sets: Array = [
		{
			"id": "battle_observe",
			"options": options
		}
	]
	writer.position = Vector2(19, 170)
	writer.start(messages, choice_sets)


func _observation_available(index: int) -> bool:
	var traits: Array = opponent.get("traits", [])

	if index < 0 or index >= traits.size():
		return false

	var trait_data: Dictionary = traits[index]
	var available_round := round_number

	# Neue Eigenschaft wird am Ende der
	# vorherigen Runde bereits sichtbar.
	if phase == "intermission":
		available_round += 1

	return available_round >= int(
		trait_data.get("round", 999)
	)



func _show_observation_detail(index: int) -> void:
	var traits: Array = opponent.get("traits", [])

	if not _observation_available(index):
		_show_observe()
		return

	observation_detail_index = index

	var trait_data: Dictionary = traits[index]
	var effect_lines: Array = trait_data.get(
		"effect_lines",
		[]
	)

	var line_one := ""
	var line_two := ""

	if effect_lines.size() >= 1:
		line_one = String(effect_lines[0])

	if effect_lines.size() >= 2:
		line_two = String(effect_lines[1])

	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = false

	# Vier Zeilen passen mit etwas engerem Abstand
	# in die bestehende Dialogbox.
	writer.position = Vector2(29, 165)

	var message := "\\c#FFD166%s\\c0&%s&%s&%s/%%" % [
		String(trait_data.get("name", "UNBEKANNT")),
		String(trait_data.get("description", "")),
		line_one,
		line_two
	]

	var messages: Array[String] = [message]
	writer.start(messages)

	# Nach start(), weil der Writer beim Start
	# den normalen Zeilenabstand wiederherstellt.
	writer.vspace = 15.0


func _switch_battle_tab(next_tab: int) -> void:
	tab_focused = true
	active_tab = clampi(next_tab, 0, 2)

	observation_detail_index = -1

	match active_tab:
		0:
			if phase == "argument":
				_show_argument_menu()
			else:
				_show_intermission_message()

		1:
			_show_observe()

		2:
			_show_items()

	_refresh_tabs()



# ==================================================
# TAB VISUALS
# ==================================================


func _refresh_tabs() -> void:
	if tab_panels.size() != 3:
		return

	# Drei gleich breite Tabs mit 3 px Überlappung.
	var positions := [16.0, 111.0, 206.0]
	var widths := [98.0, 98.0, 99.0]


	var original_style := (
		battle_panel.get_theme_stylebox("panel")
		as StyleBoxFlat
	)

	for i in range(3):
		var is_open := i == active_tab

		var warning_active := (
			is_open
			and rejected_tab == i
			and rejection_left > 0.0
		)

		var warning_red := (
			warning_active
			and int(rejection_left / 0.08) % 2 == 0
		)

		# Aktive Tabs bleiben auf ihrer Höhe.
		# Inaktive Tabs sind 1 px höher.
		var top := 133.0 if is_open else 140.0
		var width: float = widths[i]
		var height := 164.0 - top

		var tab_panel := tab_panels[i]
		var tab_label := tab_labels[i]

		tab_panel.position = Vector2(positions[i], top)
		tab_panel.size = Vector2(width, height)

		var tab_style := (
			original_style.duplicate() as StyleBoxFlat
		)

		if is_open:
			tab_style.border_width_bottom = 0
			tab_style.corner_radius_bottom_left = 0
			tab_style.corner_radius_bottom_right = 0

		# Normaler Fokus gelb, Warnung rot.
		if is_open and tab_focused:
			tab_style.border_color = (
				Color(1.0, 0.1, 0.1)
				if warning_red else YELLOW
			)

		tab_panel.add_theme_stylebox_override(
			"panel",
			tab_style
		)

		# Nur die Beschriftung zittert.
		tab_label.position = Vector2(3, 3)

		if warning_active:
			tab_label.position.x += float(
				int(rejection_left / 0.045) % 3 - 1
			)

		tab_label.size = Vector2(
			width - 6.0,
			height - 6.0
		)

		var label_color := WHITE

		if is_open and tab_focused:
			label_color = (
				Color(1.0, 0.1, 0.1)
				if warning_red else YELLOW
			)

		tab_label.add_theme_color_override(
			"font_color",
			label_color
		)

	# Aktiver Tab wird zuletzt gezeichnet.
	move_child(
		tab_panels[active_tab],
		get_child_count() - 1
	)

	writer.choice_highlight_enabled = not tab_focused
	writer.queue_redraw()



# ==================================================
# PROCESS / TIMERS
# ==================================================

func _process(delta: float) -> void:
	if opening_active:
		return
	_update_will_animation(delta)
	if phase == "ended":
		_update_response_bar()
		queue_redraw()
		return

	match phase:
		
		"enemy_thinking":
			thinking_left -= delta
			time_left -= delta

			_animate_thinking_dots(delta)

			# Eigenes Zeitlimit überschritten.
			if time_left <= 0.0:
				time_left = 0.0

				
				_fail(
					"enemy",
					"%s war zu langsam!" % _enemy_name()
				)


			# Antwort rechtzeitig gefunden.
			elif thinking_left <= 0.0:
				thinking_left = 0.0
				_begin_enemy_shake()


		"enemy_shaking":
			shake_left -= delta

			if shake_left <= 0.0:
				_enemy_reply()

		"counter":
			# Spielerzeit erst nach vollstaendiger
			# Anzeige aller Choices starten.
			if not counter_timer_started:
				if (
					writer.dialogue_choice.active
					and not writer.choice_typing
				):
					counter_timer_started = true
			else:
				time_left -= delta

				if time_left <= 0.0:
					time_left = 0.0
					_fail(
						"player",
						"%s: Zu langsam!" % _enemy_name()
					)

		
		
		"result_pause":
			pass

		"observation_notice":
			pass


	
	if rejection_left > 0.0:
		rejection_left = maxf(
			0.0,
			rejection_left - delta
		)

		if rejection_left <= 0.0:
			rejected_tab = -1

		_refresh_tabs()

	_update_response_bar()
	queue_redraw()



func _update_response_bar() -> void:
	var fraction := 0.0
	var bar_visible := false

	if phase == "enemy_thinking":
		bar_visible = true
		fraction = clampf(
			time_left / time_total,
			0.0,
			1.0
		)

	elif phase == "counter" and counter_timer_started:
		bar_visible = true
		fraction = clampf(
			time_left / time_total,
			0.0,
			1.0
		)

	timer_background.visible = bar_visible
	timer_fill.visible = bar_visible

	if not bar_visible:
		return

	timer_fill.size = Vector2(
		262.0 * fraction,
		3.0
	)

	# Unter 20 % beginnt der Countdown rot zu blinken.
	if fraction < 0.20:
		var blink_on := (
			int(PauseClock.now_msec() / 160.0) % 2 == 0
		)

		if blink_on:
			timer_fill.color = Color(1.0, 0.12, 0.12)
		else:
			timer_fill.color = Color(0.45, 0.04, 0.04)
	else:
		timer_fill.color = GOLD



# ==================================================
# INPUT
# ==================================================

func _input(event: InputEvent) -> void:
	if opening_active:
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return
	if _handle_dev_battle_shortcut(key):
		return

	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finished.emit()
		return

	if phase == "memory_notice":
		if event.is_action_pressed("interact") and writer.halted and writer.ending:
			get_viewport().set_input_as_handled()
			_return_from_battle_memory()
		return

	if phase == "ended":
		if (
			event.is_action_pressed("interact")
			and writer.halted
			and writer.ending
		):
			get_viewport().set_input_as_handled()
			finished.emit()

		return

	
	
	# Ergebnis- und Observation-Meldungen
	# werden ausschliesslich mit Interact bestätigt.
	
	# Meldungen ausschliesslich per Interact bestätigen.
	if phase in [
		"result_pause",
		"defend_result",
		"observation_notice",
		"no_arguments_notice",
		"defend_unavailable_notice"
	]:
		if (
			event.is_action_pressed("interact")
			and writer.halted
		):
			get_viewport().set_input_as_handled()

			match phase:
				"result_pause", "defend_result":
					_advance_from_result_pause()

				"observation_notice":
					_open_intermission()

				"no_arguments_notice":
					_begin_defend()

				"defend_unavailable_notice":
					choosing_start_mode = true
					_show_argument_menu()

		return


	# Tabs nur bei eigener Argumentauswahl
	# oder waehrend der Rundenpause bedienen.
	if phase != "argument" and phase != "intermission":
		return

	if key.keycode == KEY_TAB:
		_switch_battle_tab((active_tab + 1) % 3)
		get_viewport().set_input_as_handled()
		return
	

	# Aus der OBSERVE-Detailansicht zurück zur Liste.
	if (
		active_tab == 1
		and observation_detail_index >= 0
		and event.is_action_pressed("interact")
		and writer.halted
	):
		tab_focused = false
		_show_observe()
		_refresh_tabs()
		get_viewport().set_input_as_handled()
		return

	# Fokus auf der Tab-Leiste.
	if tab_focused:
		if event.is_action_pressed("move_right"):
			_switch_battle_tab(mini(active_tab + 1, 2))

		elif event.is_action_pressed("move_left"):
			_switch_battle_tab(maxi(active_tab - 1, 0))

		elif (
			event.is_action_pressed("move_down")
			or event.is_action_pressed("interact")
		):
			# Ein leerer Tab darf nie den Fokus verlieren.
			if not writer.dialogue_choice.active:
				if event.is_action_pressed("interact") and writer.is_processing() and (not writer.halted or not writer.ending):
					return
				_reject_unavailable_tab()
			elif active_tab == 1 and not _observation_available(0):
				_reject_unavailable_tab()
			elif active_tab == 2 and battle_memory_choices.is_empty():
				_reject_unavailable_tab()
			else:
				tab_focused = false
				_refresh_tabs()

		else:
			return

		get_viewport().set_input_as_handled()
		return


	# OBSERVE: Nie auf eine gesperrte Zeile bewegen.
	if (
		active_tab == 1
		and observation_detail_index == -1
		and writer.dialogue_choice.active
		and event.is_action_pressed("move_down")
	):
		var current_index := (
			writer.dialogue_choice.get_selected_index()
		)

		if not _observation_available(current_index + 1):
			_reject_unavailable_tab()
			get_viewport().set_input_as_handled()
			return

	
	if event.is_action_pressed("move_up"):
		if writer.dialogue_choice.active and not tab_focused:
			var command := writer.dialogue_choice.command
			if command.get_selected_option() != "" and writer.dialogue_choice.get_selected_index() >= command.columns:
				return
		tab_focused = true
		_refresh_tabs()
		get_viewport().set_input_as_handled()
		return


# ==================================================
# BATTLE GRAPHICS
# ==================================================

func _draw() -> void:
	draw_rect(
		Rect2(0, 0, 320, 240),
		_battle_background_color()
	)

	# Animate the existing drawing groups, not duplicate battle widgets.
	var entrance := 1.0 - opening_progress
	draw_set_transform(Vector2(0, -180.0 * entrance))
	_draw_enemy()

	draw_set_transform(Vector2(-110.0 * entrance, 0))
	_draw_hp_bar(
		7,
		player_conviction,
		_rally_bar_color(
			"player",
			Color(0.35, 0.85, 0.55)
		)
	)

	draw_set_transform(Vector2(110.0 * entrance, 0))
	_draw_hp_bar(
		304,
		enemy_conviction,
		_rally_bar_color(
			"enemy",
			Color(0.95, 0.38, 0.42)
		)
	)


	var player_percent := "%d%%" % roundi(player_conviction)
	var enemy_percent := "%d%%" % roundi(enemy_conviction)

	draw_set_transform(Vector2(-110.0 * entrance, 0))
	_print(
		player_percent,
		Vector2(2, 21),
		WHITE
	)

	_print(
		"ARI",
		Vector2(43, 21),
		_name_color("player")
	)

	draw_set_transform(Vector2(110.0 * entrance, 0))
	_print(
		_enemy_name(),
		Vector2(212, 21),
		_name_color("enemy")
	)

	_print(
		enemy_percent,
		Vector2(
			318.0 - enemy_percent.length() * 8.0,
			21
		),
		_enemy_will_color()
	)
	draw_set_transform(Vector2.ZERO)

func _enemy_will_color() -> Color:
	return WHITE


func _battle_background_color() -> Color:
	return BG
	
	

	
	

func _name_color(side: String) -> Color:
	if phase == "intermission" and next_turn == side:
		var blink_step := int(
			PauseClock.now_msec() / 260.0
		)

		if blink_step % 2 == 0:
			return GOLD

	return WHITE


func _handle_dev_battle_shortcut(key: InputEventKey) -> bool:
	if not GameConfig.dev_mode:
		return false

	if not key.shift_pressed or key.physical_keycode != KEY_8:
		return false

	get_viewport().set_input_as_handled()

	# Bereits laufende Endsequenzen nicht unterbrechen.
	if phase in ["ended", "mother_escalation", "mother_fading"]:
		return true

	enemy_conviction = 0.0

	defend_active = false
	argue_active = false
	defend_bonus_pending = false
	counter_timer_started = false

	damage_side = "enemy"
	next_turn = "player"

	phase = "result_pause"

	_show_message(
		"[DEV] %s hat keinen Willen mehr!" % _enemy_name()
	)

	queue_redraw()

	return true


func _draw_enemy() -> void:
	var t := float(PauseClock.now_msec()) / 1000.0

	var shake := Vector2.ZERO

	
	if phase in [
		"enemy_shaking",
		"mother_escalation",
		"mother_fading"
	]:
		shake = Vector2(
			roundf(sin(t * 105.0) * 5.0),
			roundf(cos(t * 91.0) * 4.0)
		)


	# Muettoh: animierte Körperteile.
	if String(opponent.get("visual", "")) == "muettoh":
		var animation_time := float(
			PauseClock.now_msec() - enemy_animation_start
		) / 1000.0

		MuettohVisual.draw(
			self,
			Vector2(160, 80),
			animation_time,
			shake
		)

		return

	# Standardgegner (Hollow).
	var texture: Texture2D = (
		opponent.get("sprite") as Texture2D
	)

	if texture == null:
		return

	var bob := Vector2(
		roundf(sin(t * 1.25) * 1.0),
		roundf(sin(t * 1.85) * 2.0)
	)

	bob += shake

	var image_size := texture.get_size() * 3.0

	var image_position := (
		Vector2(160, 80)
		+ bob
		- image_size / 2.0
	)

	draw_texture_rect(
		texture,
		Rect2(image_position, image_size),
		false
	)



func _draw_hp_bar(
	x: float,
	_conviction: float,
	fill_color: Color
) -> void:
	var visual := (
		player_will_visual
		if x < 160.0
		else enemy_will_visual
	)

	draw_rect(
		Rect2(x, 30, 9, 99),
		WHITE
	)

	draw_rect(
		Rect2(x + 1, 31, 7, 97),
		Color(0.16, 0.16, 0.16)
	)

	var main_height := roundf(
		97.0 * visual.x / 100.0
	)

	var trail_height := roundf(
		97.0 * visual.y / 100.0
	)

	# Heller, verzögerter Schadensbalken.
	if trail_height > main_height:
		var trail_color := fill_color.lerp(
			Color.WHITE,
			will_trail_brightness
		)

		draw_rect(
			Rect2(
				x + 1,
				128.0 - trail_height,
				7,
				trail_height
			),
			trail_color
		)

	# Eigentlicher WILL-Balken.
	draw_rect(
		Rect2(
			x + 1,
			128.0 - main_height,
			7,
			main_height
		),
		fill_color
	)


func _begin_enemy_shake() -> void:
	phase = "enemy_shaking"
	shake_left = 0.42
	queue_redraw()
	



func _enemy_reply() -> void:
	var chain: Array = current_argument.get("chain", [])

	# Bereits verwendete Gegenargumente
	# dürfen nicht erneut ausgegeben werden.
	if chain_step >= chain.size():
		
		_fail(
			"enemy",
			"%s hatte keinen Konter!" % _enemy_name()
		)

		return

	var step: Dictionary = chain[chain_step]

	exchanges += 1

	_open_counter(
		step,
		"%s: %s" % [
			_enemy_name(),
			String(step.get("reply", ""))
		]
	)



func _show_intermission_message() -> void:
	if next_turn == "player":
		_show_choices(
			"Du bist am Zug.&Wähle dein Vorgehen.",
			_start_mode_options()
		)
		return

	_stop_writer()
	_reset_writer_layout()

	writer.single_choice_bottom_right = true

	var messages: Array[String] = [
		"* %s ist am Zug.&Beobachten, erinnern, weiter.\\C1" % _enemy_name()
	]

	var choice_sets: Array = [
		{
			"id": "battle_proceed",
			"options": ["Weiter"]
		}
	]

	writer.start(messages, choice_sets)


func _print(
	value: String,
	pos: Vector2,
	color: Color
) -> void:
	for i in range(value.length()):
		draw_char(
			FONT,
			Vector2(
				pos.x + float(i) * DialogueWriter.DEFAULT_HSPACE,
				pos.y
			),
			value.substr(i, 1),
			FONT_SIZE,
			color
		)


# ==================================================
# SHARED ARGUMENT MODES, LONG CHOICES AND MEMORY
# ==================================================

func _start_mode_options() -> Array[String]:
	var options: Array[String] = []
	if not player_arguments.is_empty():
		options.append("ARGUE")
	if not enemy_arguments.is_empty():
		options.append("DEFEND")
	return options


func _battle_pages(value: String, max_chars: int = 29) -> Array[String]:
	var lines: Array[String] = []
	for raw in value.replace("&", "\n").split("\n"):
		var line := ""
		for word in String(raw).split(" ", false):
			if not line.is_empty() and line.length() + word.length() + 1 > max_chars:
				lines.append(line)
				line = String(word)
			else:
				if not line.is_empty():
					line += " "
				line += String(word)
		lines.append(line)
	var result: Array[String] = []
	for i in range(0, lines.size(), 3):
		result.append("&".join(PackedStringArray(lines.slice(i, i + 3))))
	return result


func _show_vertical_battle_choices(prompt: String, options: Array, set_id: String = "battle") -> void:
	_stop_writer()
	_reset_writer_layout()
	if options.is_empty():
		return
	writer.battle_long_choices = options.size() > 1
	writer.single_choice_bottom_right = options.size() == 1
	var messages: Array[String] = []
	if not prompt.is_empty():
		if options.size() == 1:
			messages.append("* " + prompt + "\\C1")
		else:
			for page in _battle_pages(prompt):
				messages.append("* " + page + "/")
	if options.size() > 1 or prompt.is_empty():
		messages.append("\\C%d" % options.size())
	writer.start(messages, [{"id": set_id, "options": options}])


func _reset_battle_memories() -> void:
	battle_memory_used.clear()
	battle_memory_choices.clear()
	used_start_argument_ids.clear()
	battle_memory_return_phase = ""


func _memory_argument_available(argument: Dictionary) -> bool:
	if argument.is_empty():
		return false
	var id := String(argument.get("id", ""))
	if id.is_empty() or used_start_argument_ids.has(id):
		return false
	for entry in player_arguments:
		if String(entry.get("id", "")) == id:
			return false
	return true


func _show_items() -> void:
	battle_memory_choices.clear()
	var options: Array[String] = []
	for value in opponent.get("memories", []):
		var memory: Dictionary = value
		var id := String(memory.get("id", ""))
		if battle_memory_used.has(id):
			continue
		if bool(memory.get("requires_spent_argument", false)) and used_start_argument_ids.is_empty():
			continue
		var argument: Dictionary = memory.get("argument", {})
		var heal := float(memory.get("heal", 0.0))
		var can_add := _memory_argument_available(argument)
		if heal <= 0.0 and not can_add:
			continue
		var label := String(memory.get("name", "Erinnerung"))
		if heal > 0.0:
			label += " (+%d%% WILLE)" % roundi(heal)
		if can_add:
			label += " (+1 Argument)"
		battle_memory_choices.append(memory)
		options.append(label)
	if options.is_empty():
		_show_message("Keine Erinnerungen übrig.")
		return
	options.append("Zurück")
	_show_vertical_battle_choices("", options, "battle_memory")


func _use_battle_memory(index: int) -> void:
	if index < 0 or index >= battle_memory_choices.size():
		phase = battle_memory_return_phase
		_switch_battle_tab(0)
		return
	phase = "memory_notice"
	var memory: Dictionary = battle_memory_choices[index]
	var id := String(memory.get("id", ""))
	var argument: Dictionary = memory.get("argument", {})
	var can_add := _memory_argument_available(argument)
	var before := player_conviction
	var restored := minf(maxf(0.0, 100.0 - before), maxf(0.0, float(memory.get("heal", 0.0))))
	if battle_memory_used.has(id) or (restored <= 0.0 and not can_add):
		_show_message("Dein Wille ist bei 100%!" if not battle_memory_used.has(id) else "Erinnerung bereits genutzt.")
		return
	battle_memory_used.append(id)
	if restored > 0.0:
		player_conviction = minf(100.0, before + restored)
	if can_add:
		player_arguments.append(argument.duplicate(true))
		_roll_argument_offer()
	var messages: Array[String] = []
	var description := String(memory.get("description", ""))
	if not description.is_empty():
		for page in _battle_pages(description):
			messages.append("* " + page + "/")
	if restored > 0.0:
		messages.append("* \\c#50FF75+%d%% WILLE\\c0 regeneriert!/" % roundi(restored))
	if can_add:
		for page in _battle_pages("Neues Startargument: " + String(argument.get("text", ""))):
			messages.append("* " + page + "/")
	messages[messages.size() - 1] += "%"
	_stop_writer()
	_reset_writer_layout()
	writer.start(messages)


func _return_from_battle_memory() -> void:
	phase = battle_memory_return_phase
	active_tab = 2
	tab_focused = true
	_show_items()
	_refresh_tabs()


# ==========================================
# BATTLE OPENING / PRESENTATION
# ==========================================

func play_opening(snapshot: Image, opponent_id: String) -> void:
	opening_active = true
	opening_progress = 0.0
	opponent = BattleData.get_opponent(opponent_id)
	enemy_animation_start = PauseClock.now_msec()

	var controls: Array = [battle_panel, writer, timer_background, timer_fill]
	controls.append_array(tab_panels)
	var origins: Array[Vector2] = []
	for control in controls:
		var point: Vector2 = control.position
		origins.append(point)
		control.position = point + Vector2(0, 125)

	queue_redraw()

	if snapshot != null and not snapshot.is_empty():
		var overlay := TextureRect.new()
		overlay.texture = ImageTexture.create_from_image(snapshot)
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay.size = Vector2(320, 240)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		overlay.z_index = 200
		var material_instance := ShaderMaterial.new()
		material_instance.shader = OpeningShader
		overlay.material = material_instance
		add_child(overlay)

		var update_warp := func(value: float) -> void:
			material_instance.set_shader_parameter("amount", value)
		var warp := create_tween()
		warp.tween_method(update_warp, 0.0, 1.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		warp.tween_property(overlay, "modulate:a", 0.0, 0.22)
		await warp.finished
		overlay.queue_free()

	var update_entrance := func(value: float) -> void:
		opening_progress = value
		for i in range(controls.size()):
			controls[i].position = origins[i] + Vector2(0, 125 * (1.0 - value))
		queue_redraw()
	var entrance := create_tween()
	entrance.tween_method(update_entrance, 0.0, 1.0, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await entrance.finished

	for i in range(controls.size()):
		controls[i].position = origins[i]
	opening_progress = 1.0
	opening_active = false
	queue_redraw()
