
extends Control

signal finished

const BattleData = preload(
	"res://system/battle/argument_battle_data.gd"
)
const FONT: Font = preload(
	"res://fonts/8bitoperator_jve.ttf"
)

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
var selected := 0

var message := ""
var time_left := 0.0
var time_total := 1.0

var pause_left := 0.0
var pause_action := ""
var next_turn := ""


func _ready() -> void:
	size = Vector2(320, 240)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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

	_start_turn("player")


func _start_turn(side: String) -> void:
	exchanges = 0
	chain_step = 0
	selected = 0
	active_tab = 0

	if side == "player":
		if player_arguments.is_empty():
			_end_battle(false, "Ari has no arguments left!")
			return
	else:
		if enemy_arguments.is_empty():
			_end_battle(true, "Enemy has no arguments left!")
			return

	round_number += 1

	if side == "player":
		phase = "argument"
		message = "Your turn. Choose an argument."
	else:
		var index := randi_range(
			0,
			enemy_arguments.size() - 1
		)

		current_argument = enemy_arguments[index]
		enemy_arguments.remove_at(index)

		message = "HOLLOW: " + String(
			current_argument.get("text", "")
		)

		var chain: Array = current_argument.get("chain", [])

		if chain.is_empty():
			_fail("enemy", "HOLLOW has no counter.")
			return

		_open_counter(chain[0])

	queue_redraw()


func _choose_argument() -> void:
	if selected < 0 or selected >= player_arguments.size():
		return

	current_argument = player_arguments[selected]
	player_arguments.remove_at(selected)

	selected = 0
	exchanges = 0
	chain_step = 0

	message = "ARI: " + String(
		current_argument.get("text", "")
	)

	phase = "pause"
	pause_left = 0.8
	pause_action = "enemy_reply"
	queue_redraw()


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

	message = "HOLLOW: " + String(
		step.get("reply", "")
	)

	_open_counter(step)


func _open_counter(step: Dictionary) -> void:
	counter_options = (
		step.get("choices", []) as Array
	).duplicate()

	correct_counter = int(step.get("correct", 0))

	if counter_options.is_empty():
		_fail("enemy", "No counter is available.")
		return

	selected = 0
	active_tab = 0
	phase = "counter"

	# Die Reaktionszeit sinkt bei jeder erfolgreichen Rallye.
	time_total = maxf(
		1.2,
		6.0 * pow(0.80, float(exchanges) / 2.0)
	)
	time_left = time_total

	queue_redraw()


func _choose_counter() -> void:
	if selected < 0 or selected >= counter_options.size():
		return

	if selected != correct_counter:
		_fail("player", "HOLLOW: That makes no sense!")
		return

	message = "ARI: " + String(counter_options[selected])
	exchanges += 1
	chain_step += 1

	phase = "pause"
	pause_left = 0.65
	pause_action = "enemy_reply"

	queue_redraw()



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
	# Eskalierender Schaden statt linearer Zunahme.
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
		# Beispielhafte Auswirkungen von Hollow-Eigenschaften.
		if _trait_active("AUTHORITY"):
			damage = ceilf(damage * 0.85)

		if _trait_active("ANNOYED"):
			damage = ceilf(damage * 0.75)

		enemy_conviction = maxf(
			0.0,
			enemy_conviction - damage
		)
		next_turn = "player"

	message = "%s  (-%d%%)" % [reason, int(damage)]

	if player_conviction < 15.0:
		_end_battle(false, "Ari lost his conviction!")
		return

	if enemy_conviction < 15.0:
		_end_battle(true, "HOLLOW lost its conviction!")
		return

	phase = "pause"
	pause_left = 1.4
	pause_action = "next_turn"

	queue_redraw()


func _end_battle(player_won: bool, reason: String) -> void:
	phase = "ended"

	if player_won:
		message = "YOU WIN! " + reason
	else:
		message = "YOU LOSE! " + reason

	queue_redraw()


func _process(delta: float) -> void:
	if phase == "counter":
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
		finished.emit()
		get_viewport().set_input_as_handled()
		return

	if phase == "ended":
		if event.is_action_pressed("dialog_advance"):
			finished.emit()

		get_viewport().set_input_as_handled()
		return

	if phase == "pause":
		get_viewport().set_input_as_handled()
		return

	if key.keycode == KEY_TAB and phase == "argument":
		active_tab = 1 - active_tab
		selected = 0

	elif active_tab == 0:
		if event.is_action_pressed("move_left"):
			_move_selection(-1)
		elif event.is_action_pressed("move_right"):
			_move_selection(1)
		elif event.is_action_pressed("move_up"):
			_move_selection(-2)
		elif event.is_action_pressed("move_down"):
			_move_selection(2)
		elif event.is_action_pressed("dialog_advance"):
			if phase == "argument":
				_choose_argument()
			elif phase == "counter":
				_choose_counter()

	queue_redraw()
	get_viewport().set_input_as_handled()


func _move_selection(direction: int) -> void:
	var count := 0

	if phase == "argument":
		count = player_arguments.size()
	elif phase == "counter":
		count = counter_options.size()

	if direction == -1 and selected % 2 == 0:
		return

	if direction == 1 and selected % 2 == 1:
		return

	var target := selected + direction

	if target >= 0 and target < count:
		selected = target


func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 240), BG)

	_draw_enemy()
	_draw_hp_bar(7, player_conviction, Color(0.35, 0.85, 0.55))
	_draw_hp_bar(304, enemy_conviction, Color(0.95, 0.38, 0.42))

	_print(
		"ARI %d%%" % int(player_conviction),
		Vector2(22, 17),
		WHITE,
		10
	)

	_print(
		"HOLLOW %d%%" % int(enemy_conviction),
		Vector2(239, 17),
		WHITE,
		10
	)

	_print(
		"ROUND %d  CHAIN %d" % [round_number, exchanges],
		Vector2(195, 142),
		WHITE,
		9
	)

	_draw_dialogue_box()


func _draw_enemy() -> void:
	var texture: Texture2D = opponent.get("sprite") as Texture2D

	if texture == null:
		return

	# Exakt 4x. Kein automatisches Resizing.
	var image_size := texture.get_size() * 4.0
	var image_position := Vector2(160, 82) - image_size / 2.0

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
	draw_rect(Rect2(x, 23, 9, 106), WHITE)
	draw_rect(
		Rect2(x + 1, 24, 7, 104),
		Color(0.16, 0.16, 0.16)
	)

	var filled := 104.0 * clampf(conviction / 100.0, 0.0, 1.0)

	draw_rect(
		Rect2(x + 1, 128.0 - filled, 7, filled),
		fill_color
	)


func _draw_dialogue_box() -> void:
	var black := Color(0.04, 0.04, 0.04)

	draw_rect(Rect2(16, 151, 288, 80), black)
	draw_rect(Rect2(16, 151, 288, 80), WHITE, false, 2.0)

	var tab_names := ["ARGUE", "OBSERVE"]
	var tab_positions := [24.0, 105.0]
	var tab_widths := [78.0, 91.0]

	for i in range(2):
		var x: float = tab_positions[i]
		var w: float = tab_widths[i]
		var is_active := active_tab == i

		if phase == "counter":
			is_active = i == 0

		var top := 136.0 if is_active else 143.0
		var rect := Rect2(x, top, w, 153.0 - top)

		draw_rect(rect, black)
		draw_rect(rect, WHITE, false, 2.0)

		if is_active:
			# Entfernt die untere Trennlinie des aktiven Tabs.
			draw_rect(
				Rect2(x + 2, 150, w - 4, 5),
				black
			)

		_print(
			tab_names[i],
			Vector2(x + 9, top + 12),
			GOLD if is_active else WHITE,
			11
		)

	if active_tab == 1 and phase == "argument":
		_draw_observe()
	else:
		_draw_argue()



func _draw_observe() -> void:
	var traits: Array = opponent.get("traits", [])

	for i in range(3):
		var y := 174.0 + float(i) * 18.0

		if i >= traits.size():
			_print("[???]", Vector2(29, y), WHITE, 10)
			continue

		var trait_data: Dictionary = traits[i]

		if round_number < int(trait_data.get("round", 999)):
			_print("[???]", Vector2(29, y), WHITE, 10)
			continue

		var line := "%s: %s" % [
			String(trait_data.get("name", "")),
			String(trait_data.get("description", ""))
		]

		_print(line, Vector2(29, y), GOLD, 10)

	_print("TAB: BACK", Vector2(29, 225), WHITE, 9)



func _draw_argue() -> void:
	_print(_shorten(message, 48), Vector2(29, 173), WHITE, 10)

	if phase == "ended":
		_print(
			"E / ENTER: EXIT",
			Vector2(29, 204),
			GOLD,
			11
		)
		return

	if phase == "pause":
		return

	var available: Array = []

	if phase == "argument":
		available = player_arguments
	elif phase == "counter":
		available = counter_options

	for i in range(mini(available.size(), 4)):
		var label := ""

		if phase == "argument":
			var entry: Dictionary = available[i]
			label = String(entry.get("text", ""))
		else:
			label = String(available[i])

		var col := i % 2
		var line := floori(float(i) / 2.0)

		var x := 29.0 + float(col) * 137.0
		var y := 192.0 + float(line) * 18.0

		var prefix := "> " if i == selected else "  "

		_print(
			prefix + _shorten(label, 19),
			Vector2(x, y),
			GOLD if i == selected else WHITE,
			10
		)

	if phase == "counter":
		var fraction := clampf(time_left / time_total, 0.0, 1.0)

		draw_rect(
			Rect2(29, 220, 262, 4),
			Color(0.25, 0.25, 0.25)
		)

		draw_rect(
			Rect2(29, 220, 262.0 * fraction, 4),
			Color(0.95, 0.56, 0.27)
		)


func _print(
	value: String,
	pos: Vector2,
	color: Color,
	font_size: int
) -> void:
	draw_string(
		FONT,
		pos,
		value,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)


func _shorten(value: String, maximum: int) -> String:
	if value.length() <= maximum:
		return value

	return value.substr(0, maximum - 3) + "..."
