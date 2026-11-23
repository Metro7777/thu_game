
extends Control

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

var opponent: Dictionary = {}

var player_arguments: Array = []
var enemy_arguments: Array = []

var player_conviction := 100.0
var enemy_conviction := 100.0

var round_number := 0
var exchanges := 0
var chain_step := 0

var current_argument: Dictionary = {}
var counter_options: Array = []
var correct_counter := 0

var phase := ""
var active_tab := 0

var time_left := 0.0
var time_total := 1.0
var counter_timer_started := false

var pause_left := 0.0
var pause_action := ""
var next_turn := ""

var writer: DialogueWriter
var battle_panel: Panel
var seam_mask: ColorRect



func _ready() -> void:
	size = Vector2(320, 240)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_create_dialogue_ui()



func _create_dialogue_ui() -> void:
	var template := DIALOGUE_SCENE.instantiate()

	battle_panel = template.get_node("Panel") as Panel
	writer = template.get_node("DialogueWriter") as DialogueWriter

	template.remove_child(battle_panel)
	template.remove_child(writer)
	template.free()

	# Originalpanel mit originaler StyleBox.
	battle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(battle_panel)

	# Verdeckt den oberen Panel-Rahmen
	# unter dem jeweils aktiven Tab.
	seam_mask = ColorRect.new()
	seam_mask.color = Color.BLACK
	seam_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(seam_mask)

	add_child(writer)

	writer.choice_selected.connect(_on_choice_selected)

	_refresh_tab_seam()



func start(opponent_id: String) -> void:
	opponent = BattleData.get_opponent(opponent_id)

	if opponent.is_empty():
		push_error("Unknown battle opponent: " + opponent_id)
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

	_start_turn("player")


func _stop_writer() -> void:
	# Wichtig bei Tab-Wechsel und Zeitablauf:
	# Keine alten Choices im Writer zurücklassen.
	writer.dialogue_choice.stop()
	writer.choice_typing = false
	writer.set_process(false)
	writer.set_process_unhandled_input(false)
	writer.visible_characters.clear()
	writer.queue_redraw()





func _start_turn(side: String) -> void:
	exchanges = 0
	chain_step = 0
	counter_timer_started = false

	active_tab = 0
	_refresh_tab_seam()

	if side == "player":
		if player_arguments.is_empty():
			_end_battle(false, "Ari has no arguments left!")
			return
	else:
		if enemy_arguments.is_empty():
			_end_battle(true, "HOLLOW has no arguments left!")
			return

	round_number += 1

	if side == "player":
		phase = "argument"
		_show_argument_menu()
	else:
		var index := randi_range(
			0,
			enemy_arguments.size() - 1
		)

		current_argument = enemy_arguments[index]
		enemy_arguments.remove_at(index)

		var chain: Array = current_argument.get("chain", [])

		if chain.is_empty():
			_fail("enemy", "HOLLOW has no counter.")
			return

		phase = "counter"

		_open_counter(
			chain[0],
			"HOLLOW: " + String(current_argument.get("text", ""))
		)

	queue_redraw()


func _show_argument_menu() -> void:
	phase = "argument"

	var options: Array = []

	for entry_variant in player_arguments:
		var entry: Dictionary = entry_variant
		options.append(String(entry.get("text", "")))

	_show_choices("Choose an argument.", options)


func _on_choice_selected(
	_choice_set: int,
	option_index: int,
	_option: String
) -> void:
	if phase != "argument" and phase != "counter":
		return

	var previous_phase := phase
	phase = "resolving"
	counter_timer_started = false

	# Erst nach dem internen Abschluss der Writer-Choice
	# die nächste Battle-Aktion ausführen.
	call_deferred(
		"_resolve_selection",
		previous_phase,
		option_index
	)


func _resolve_selection(
	previous_phase: String,
	index: int
) -> void:
	if previous_phase == "argument":
		if index >= player_arguments.size():
			_show_argument_menu()
			return

		_choose_argument(index)

	elif previous_phase == "counter":
		_choose_counter(index)


func _choose_argument(index: int) -> void:
	current_argument = player_arguments[index]
	player_arguments.remove_at(index)

	exchanges = 0
	chain_step = 0

	phase = "pause"
	pause_left = 1.5
	pause_action = "enemy_reply"

	_show_message(
		"ARI: " + String(current_argument.get("text", ""))
	)


func _enemy_reply() -> void:
	var success_chance := clampf(
		0.88 - 0.055 * float(exchanges),
		0.3,
		0.95
	)

	if _trait_active("FURIOUS"):
		success_chance -= 0.2

	if randf() > success_chance:
		_fail("enemy", "HOLLOW fails to counter!")
		return

	var chain: Array = current_argument.get("chain", [])

	if chain.is_empty():
		_fail("enemy", "HOLLOW has no counter.")
		return

	var step: Dictionary = chain[
		chain_step % chain.size()
	]

	exchanges += 1

	_open_counter(
		step,
		"HOLLOW: " + String(step.get("reply", ""))
	)


func _open_counter(
	step: Dictionary,
	prompt: String
) -> void:
	counter_options = (
		step.get("choices", []) as Array
	).duplicate()

	correct_counter = int(step.get("correct", 0))

	if counter_options.is_empty():
		_fail("enemy", "No counter available.")
		return

	active_tab = 0
	_refresh_tab_seam()

	phase = "counter"
	counter_timer_started = false

	time_total = maxf(
		1.2,
		6.0 * pow(0.80, float(exchanges) / 2.0)
	)
	time_left = time_total

	_show_choices(prompt, counter_options)


func _choose_counter(index: int) -> void:
	if index >= counter_options.size():
		_fail("player", "Invalid counter!")
		return

	if index != correct_counter:
		_fail("player", "HOLLOW: That makes no sense!")
		return

	var answer := String(counter_options[index])

	exchanges += 1
	chain_step += 1

	phase = "pause"
	pause_left = 1.2
	pause_action = "enemy_reply"

	_show_message("ARI: " + answer)


func _trait_active(trait_name: String) -> bool:
	var traits: Array = opponent.get("traits", [])

	for trait_variant in traits:
		var trait_data: Dictionary = trait_variant

		if (
			String(trait_data.get("name", "")) == trait_name
			and round_number >= int(trait_data.get("round", 999))
		):
			return true

	return false


func _fail(side: String, reason: String) -> void:
	# Exponentiell ansteigender Rallye-Schaden.
	var damage := ceilf(
		6.0 * pow(1.55, float(maxi(0, exchanges - 1)))
	)

	if side == "player":
		player_conviction = maxf(
			0.0,
			player_conviction - damage
		)
		next_turn = "enemy"
	else:
		if _trait_active("AUTHORITY"):
			damage = ceilf(damage * 0.85)

		if _trait_active("ANNOYED"):
			damage = ceilf(damage * 0.75)

		enemy_conviction = maxf(
			0.0,
			enemy_conviction - damage
		)
		next_turn = "player"

	if player_conviction < 15.0:
		_end_battle(false, "Ari lost his conviction!")
		return

	if enemy_conviction < 15.0:
		_end_battle(true, "HOLLOW lost its conviction!")
		return

	phase = "pause"
	counter_timer_started = false
	pause_left = 1.8
	pause_action = "next_turn"

	_show_message(
		"%s (-%d%%)" % [reason, int(damage)]
	)

	queue_redraw()


func _end_battle(player_won: bool, reason: String) -> void:
	phase = "ended"
	counter_timer_started = false

	if player_won:
		_show_message("YOU WIN! " + reason)
	else:
		_show_message("YOU LOSE! " + reason)

	queue_redraw()


func _process(delta: float) -> void:
	if phase == "counter":
		# Die Zeit beginnt erst, wenn die Choices
		# vollständig getippt und anwählbar sind.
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
				_fail("player", "HOLLOW: Too slow!")

	elif phase == "pause":
		pause_left -= delta

		if pause_left <= 0.0:
			if pause_action == "enemy_reply":
				_enemy_reply()
			elif pause_action == "next_turn":
				_start_turn(next_turn)

	queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return

	if key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finished.emit()
		return

	if phase == "ended":
		if event.is_action_pressed("dialog_advance"):
			get_viewport().set_input_as_handled()
			finished.emit()
		return

	# Tab-Wechsel nur ausserhalb laufender Rallyes.
	if key.keycode == KEY_TAB and phase == "argument":
		active_tab = 1 - active_tab
		_refresh_tab_seam()

		if active_tab == 1:
			_show_observe()
		else:
			_show_argument_menu()

		get_viewport().set_input_as_handled()
		queue_redraw()



func _show_observe() -> void:
	_stop_writer()

	var lines: Array[String] = []
	var traits: Array = opponent.get("traits", [])

	for i in range(3):
		if i >= traits.size():
			lines.append("[???]")
			continue

		var trait_data: Dictionary = traits[i]

		if round_number < int(trait_data.get("round", 999)):
			lines.append("[???]")
		else:
			lines.append(
				"\\c#FFD166%s: %s\\c0" % [
					String(trait_data.get("name", "")),
					String(trait_data.get("description", ""))
				]
			)

	# Die Beschreibungen sind länger als
	# die normalen 33 Zeichen pro Zeile.
	writer.position = Vector2(22, 170)
	writer.charline = 40

	var messages: Array[String] = [
		"&".join(lines) + "/%"
	]

	writer.start(messages)

	# Gleiche 16-px-Font, aber für OBSERVE
	# etwas engerer Zeichenabstand.
	writer.hspace = 7.0


func _draw_tabs() -> void:
	var names := ["ARGUE", "OBSERVE"]
	var positions := [24.0, 109.0]
	var widths := [78.0, 91.0]

	# Exakt die StyleBox des normalen DialogueBox-Panels.
	var style: StyleBox = battle_panel.get_theme_stylebox("panel")

	for i in range(2):
		var is_active := active_tab == i

		var x: float = positions[i]
		var w: float = widths[i]

		# Aktiver Reiter ragt höher heraus.
		var top := 128.0 if is_active else 136.0

		draw_style_box(
			style,
			Rect2(
				x,
				top,
				w,
				163.0 - top
			)
		)

		_print(
			names[i],
			Vector2(x + 10, top + 19),
			GOLD if is_active else WHITE,
			FONT_SIZE
		)

	# Steuerung direkt sichtbar.
	if phase == "argument":
		_print(
			"TAB: SWITCH",
			Vector2(209, 149),
			WHITE,
			FONT_SIZE
		)


func _refresh_tab_seam() -> void:
	if seam_mask == null:
		return

	if active_tab == 0:
		seam_mask.position = Vector2(27, 160)
		seam_mask.size = Vector2(72, 3)
	else:
		seam_mask.position = Vector2(112, 160)
		seam_mask.size = Vector2(85, 3)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), BG)

	_draw_enemy()

	_draw_hp_bar(
		7,
		player_conviction,
		Color(0.35, 0.85, 0.55)
	)

	_draw_hp_bar(
		304,
		enemy_conviction,
		Color(0.95, 0.38, 0.42)
	)

	
	
	_print(
		"ARI",
		Vector2(22, 17),
		WHITE,
		FONT_SIZE
	)

	_print(
		"ROUND %d" % round_number,
		Vector2(125, 17),
		WHITE,
		FONT_SIZE
	)

	_print(
		"HOLLOW",
		Vector2(239, 17),
		WHITE,
		FONT_SIZE
	)



	_draw_tabs()

	if phase == "counter" and counter_timer_started:
		var fraction := clampf(
			time_left / time_total,
			0.0,
			1.0
		)

		draw_rect(
			Rect2(29, 235, 262, 3),
			Color(0.25, 0.25, 0.25)
		)

		draw_rect(
			Rect2(29, 235, 262.0 * fraction, 3),
			Color(0.95, 0.56, 0.27)
		)


func _draw_enemy() -> void:
	var texture: Texture2D = (
		opponent.get("sprite") as Texture2D
	)

	if texture == null:
		return

	# Sanfte, unendliche Bewegung.
	# Pixelpositionen bleiben ganzzahlig.
	var t := float(Time.get_ticks_msec()) / 1000.0

	var bob := Vector2(
		roundf(sin(t * 1.25) * 1.0),
		roundf(sin(t * 1.85) * 2.0)
	)

	# Exakt 3x, ohne automatisches Resize.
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
	conviction: float,
	fill_color: Color
) -> void:
	draw_rect(
		Rect2(x, 23, 9, 106),
		WHITE
	)

	draw_rect(
		Rect2(x + 1, 24, 7, 104),
		Color(0.16, 0.16, 0.16)
	)

	var filled := (
		104.0 * clampf(conviction / 100.0, 0.0, 1.0)
	)

	draw_rect(
		Rect2(x + 1, 128.0 - filled, 7, filled),
		fill_color
	)

func _reset_writer_layout() -> void:
	writer.position = Vector2(29, 170)
	writer.charline = DialogueWriter.DEFAULT_CHARLINE


func _show_message(value: String) -> void:
	_stop_writer()
	_reset_writer_layout()

	var messages: Array[String] = [
		"* " + value + "/%"
	]

	writer.start(messages)


func _show_choices(prompt: String, options: Array) -> void:
	_stop_writer()
	_reset_writer_layout()

	var display_options: Array[String] = []

	for option in options:
		display_options.append(
			_shorten(String(option), 15)
		)

	# Vorläufiger Platzhalter für die
	# mindestens zwei Choices des Writers.
	if display_options.size() == 1:
		display_options.append("...")

	if display_options.size() < 2:
		return

	var messages: Array[String] = [
		"* " + prompt + "/",
		"\\C%d" % display_options.size()
	]

	var choice_sets: Array = [
		{
			"id": "battle",
			"options": display_options
		}
	]

	writer.start(messages, choice_sets)



func _print(
	value: String,
	pos: Vector2,
	color: Color,
	_font_size: int
) -> void:
	for i in range(value.length()):
		var character := value.substr(i, 1)

		draw_char(
			FONT,
			Vector2(
				pos.x + float(i) * DialogueWriter.DEFAULT_HSPACE,
				pos.y
			),
			character,
			FONT_SIZE,
			color
		)




func _shorten(value: String, maximum: int) -> String:
	if value.length() <= maximum:
		return value

	return value.substr(0, maximum - 3) + "..."
