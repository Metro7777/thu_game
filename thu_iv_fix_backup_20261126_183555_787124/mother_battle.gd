
extends "res://system/battle/argument_battle.gd"


const ESCALATION_RED := Color("#FF3030")
const IV_VOICE_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]

@export var iv_pitch_variation := 0.067
@export var iv_typing_delay := 0.12
@export var iv_voice_pitch := 0.567
@export var iv_voice_volume := -7.0
@export var iv_voice_sound: AudioStream

const IVIntroScript = preload(
	"res://system/stages/scene2_5_iv.gd"
)

const IVBattleScript = preload(
	"res://system/battle/iv_battle.gd"
)

var iv_battle_controller: Control

var iv_intro_controller: Node2D
var escalation_heal_target := 0.0
var escalation_last_page := -1
var escalation_bar_width := 9.0
var iv_suppressed_will := false
var escalation_heal_tween: Tween
var escalation_shake_offset := Vector2.ZERO
var escalation_shake_timer := 0.0

var red_words_layer: Node2D
var final_word_offset := Vector2.ZERO

var allow_abort := true

var wut_active := false
var wut_notice_pending := false

var initial_opening := ""
var mother_effects: Array = []
var rally_damage := 0.0
var pending_ultimatum_damage := 0.0

var used_memories: Array[String] = []
var memory_choices: Array = []
var memory_return_phase := ""
var iv_word_frozen := false
var iv_shattering := false
var iv_shatter_progress := 0.0

var iv_shards: Array[Dictionary] = []
var iv_greeting: Label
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

	# Rote Wörter werden ÜBER der Schwarzblende
	# nochmals gezeichnet.
	red_words_layer = Node2D.new()
	red_words_layer.z_index = 101

	add_child(red_words_layer)

	red_words_layer.draw.connect(
		_draw_escalation_words
	)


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
	iv_suppressed_will = (
		opening_argument_id == "suppression"
	)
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
	rally_damage = 0.0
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

	if phase != "counter":
		return

	# 20% weniger Zeit pro Konterschritt.
	time_total = maxf(
		1.2,
		6.0 * pow(0.8, float(chain_step))
	)

	# UNGEDULD reduziert die Zeit zusätzlich.
	if _trait_active("UNGEDULD"):
		time_total *= 0.8

	time_left = time_total



func _choose_counter(index: int) -> void:
	if index < 0 or index >= mother_effects.size():
		_fail("player", "Ungültiger Konter!", 10.0)
		return

	var effect: Dictionary = mother_effects[index]

	var damage := float(
		effect.get("damage", 0)
	)

	var ultimatum := String(
		effect.get("ultimatum", "")
	)

	# WUT sofort aktivieren.
	if bool(effect.get("wut", false)):
		if not wut_active:
			wut_active = true
			wut_notice_pending = true

	# Ultimatum beendet die Rallye.
	if not ultimatum.is_empty():
		_start_ultimatum(ultimatum)
		return

	# Erfolgreicher Konter.
	if damage > 0.0:
		exchanges += 1
		chain_step += 1

		var chain: Array = current_argument.get(
			"chain", []
		)

		# Mutter hat weitere Gegenargumente.
		if chain_step < chain.size():
			rally_damage += damage

			_begin_enemy_thinking()
			return

		# Mutter hat keine Gegenargumente mehr.
		# Erst jetzt wird Schaden ausgeteilt.
		_fail(
			"enemy",
			"MUTTER hat keine Konter mehr!",
			damage
		)
		return

	# Wirkungsloser Konter beendet die Rallye.
	_fail(
		"player",
		"KEINE WIRKUNG!&MUTTER: Das ist kein Grund.",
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
	if phase in ["ended", "result_pause", "defend_result"]:
		return

	var damage := fixed_damage

	# Mutters regulärer Schaden schwankt.
	if side == "player" and fixed_damage <= 10.0:
		damage = float(randi_range(14, 22))

	elif damage < 0.0:
		damage = 2.0

	# Ari gewinnt die Rallye.
	if side == "enemy":
		damage += rally_damage

	rally_damage = 0.0

	# WUT deaktiviert DEFEND.
	if (
		wut_active
		and seen_observations.has("WUT")
	):
		defend_active = false

	super._fail(side, reason, damage)

func _advance_from_result_pause() -> void:
	# ARGUE- oder DEFEND-Bonus auswerten.
	if defend_bonus_pending:
		_apply_defend_bonus()
		return

	# Kampfendbedingungen.
	if (
		enemy_conviction <= 50.0
		or player_conviction < 40.0
	):
		_begin_escalation()
		return

	defend_active = false
	argue_active = false

	_refill_mother_arguments()

	if player_arguments.is_empty():
		next_turn = "enemy"

	# Neue Observation.
	if wut_notice_pending or round_number == 2:
		wut_notice_pending = false

		phase = "observation_notice"

		_show_message(
			"Neue Beobachtung!" +
			"&Schau unter \\c#FF9F1COBSERVE\\c0 nach."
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
			"%s (+%d%% WILLE)" % [
				String(memory["name"]),
				int(memory["heal"])
			]
		)

	if options.is_empty():
		_show_message(
			"Keine Erinnerungen übrig."
		)
		return

	options.append("Zurück")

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
			"Dein Wille ist bei 100%!"
		)
		return

	var memory: Dictionary = memory_choices[index]
	var id := String(memory["id"])

	if id in used_memories:
		_show_message("Erinnerung bereits genutzt.")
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
		"* \\c#50FF75+%d%% WILLE\\c0 regeneriert!" % restored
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
	argue_active = false
	defend_bonus_pending = false

	rejection_left = 0.0

	escalation_heal_target = enemy_conviction
	escalation_last_page = -1
	escalation_bar_width = 9.0
	final_word_offset = Vector2.ZERO

	var pages: Array[String] = []

	for value in opponent.get("escalation", []):
		pages.append(
			"\\T5* " + String(value)
		)

	_show_mother_pages(pages)

	writer.skippable = false



func _on_mother_page_started(index: int) -> void:
	if phase != "mother_escalation":
		return

	# Jede Dialogseite heilt Mutter genau einmal.
	if index <= escalation_last_page:
		return

	escalation_last_page = index

	# Kein Maximum! WILL darf über 100% steigen.
	escalation_heal_target += float(
		randi_range(9, 11)
	)

	if (
		escalation_heal_tween != null
		and escalation_heal_tween.is_valid()
	):
		escalation_heal_tween.kill()

	escalation_heal_tween = create_tween()

	escalation_heal_tween.tween_property(
		self,
		"enemy_conviction",
		escalation_heal_target,
		0.6
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT
	)

	# Fortschritt der gesamten Eskalation.
	var total_pages: int = maxi(
		1,
		opponent.get("escalation", []).size()
	)

	var progress := clampf(
		float(index + 1) / float(total_pages),
		0.0,
		1.0
	)

	var darkness := 0.8 * pow(progress, 1.6)

	_fade_to(darkness, 0.7)

	red_words_layer.queue_redraw()


func _is_escalating() -> bool:
	return phase in [
		"mother_escalation",
		"mother_fading"
	]


func _overflow_red() -> Color:
	var t := float(Time.get_ticks_msec()) / 1000.0

	var pulse := (
		sin(t * TAU * 1.8) + 1.0
	) * 0.5

	return Color("#851010").lerp(
		ESCALATION_RED,
		pulse
	)


func _enemy_will_color() -> Color:
	if _is_escalating() and enemy_conviction > 100.0:
		return _overflow_red()

	return super._enemy_will_color()


func _name_color(side: String) -> Color:
	if (
		side == "enemy"
		and _is_escalating()
		and enemy_conviction > 100.0
	):
		return _overflow_red()

	return super._name_color(side)


func _draw_hp_bar(
	x: float,
	conviction: float,
	fill_color: Color
) -> void:
	# Aris Balken und normale Battle-Zustände
	# unverändert lassen.
	if x < 160.0 or not _is_escalating():
		super._draw_hp_bar(
			x,
			conviction,
			fill_color
		)
		return

	var bar_color := fill_color

	# OVERFLOW: über 100%.
	if conviction > 100.0:
		bar_color = _overflow_red()

	# HYPEROVERFLOW: über 120%.
	if conviction > 120.0:
		var t := float(Time.get_ticks_msec()) / 1000.0

		var hue := fposmod(
			t * 0.85,
			1.0
		)

		var pulse := 0.8 + 0.2 * sin(
			t * TAU * 1.8
		)

		bar_color = Color.from_hsv(
			hue,
			0.9,
			pulse
		)

	var width := roundf(
		escalation_bar_width
	)

	# Der rechte Rand bleibt fest.
	# Der Balken wächst nach LINKS.
	var left := x + 9.0 - width

	draw_rect(
		Rect2(left, 30, width, 99),
		WHITE
	)

	draw_rect(
		Rect2(left + 1, 31, width - 2, 97),
		Color(0.16, 0.16, 0.16)
	)

	var filled := 97.0 * clampf(
		conviction / 100.0,
		0.0,
		1.0
	)

	draw_rect(
		Rect2(
			left + 1,
			128.0 - filled,
			width - 2,
			filled
		),
		bar_color
	)



func _process(delta: float) -> void:
	super._process(delta)

	if not _is_escalating():
		return

	# WILL-Balken verbreitern.
	var target_width := 9.0

	if enemy_conviction > 120.0:
		target_width = minf(
			64.0,
			13.0 + (enemy_conviction - 120.0) * 0.65
		)

	escalation_bar_width = move_toward(
		escalation_bar_width,
		target_width,
		delta * 12.0
	)

	# Zufällige Positionssprünge.
	escalation_shake_timer -= delta

	if escalation_shake_timer <= 0.0:
		escalation_shake_timer = 0.065

		var range_x := 3.0
		var range_y := 2.0

		if enemy_conviction > 100.0:
			range_x = 18.0
			range_y = 5.0

		if enemy_conviction > 120.0:
			range_x = minf(
				78.0,
				24.0 + (enemy_conviction - 120.0) * 0.8
			)

			range_y = minf(
				20.0,
				6.0 + (enemy_conviction - 120.0) * 0.2
			)

		escalation_shake_offset = Vector2(
			randf_range(-range_x, range_x),
			randf_range(-range_y, range_y)
		).round()

	if is_instance_valid(red_words_layer):
		red_words_layer.queue_redraw()

	queue_redraw()


func _draw_enemy() -> void:
	if not _is_escalating():
		super._draw_enemy()
		return

	var t := float(Time.get_ticks_msec()) / 1000.0

	var amplitude := 5.0
	var frequency := 105.0

	# Über 100%: deutlich stärkerer Shake.
	if enemy_conviction > 100.0:
		amplitude = 9.0
		frequency = 130.0

	# Über 120%: zunehmender Kontrollverlust.
	if enemy_conviction > 120.0:
		amplitude = minf(
			22.0,
			12.0 + (enemy_conviction - 120.0) * 0.15
		)

		frequency = 155.0

	var shake := Vector2(
		roundf(sin(t * frequency) * amplitude),
		roundf(cos(t * frequency * 0.87) * amplitude * 0.8)
	)

	shake += escalation_shake_offset

	var animation_time := float(
		Time.get_ticks_msec() - enemy_animation_start
	) / 1000.0

	MuettohVisual.draw(
		self,
		Vector2(160, 80),
		animation_time,
		shake
	)
	
func _prepare_iv_shards() -> void:
	iv_shards.clear()

	for entry in writer.visible_characters:
		if bool(entry.get("line_break", false)):
			continue

		var character := String(
			entry.get("character", "")
		)

		if character.is_empty():
			continue

		var color: Color = entry.get(
			"color",
			Color.WHITE
		)

		if not color.is_equal_approx(ESCALATION_RED):
			continue

		var glyph_position: Vector2 = entry["position"]

		var origin := (
			writer.position
			+ glyph_position
			+ final_word_offset
		).round()

		var direction := Vector2(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		).normalized()

		if direction.length_squared() < 0.01:
			direction = Vector2.UP

		iv_shards.append({
			"character": character,
			"origin": origin,
			"velocity": direction * randf_range(
				300.0,
				500.0
			),
			"rotation": randf_range(-9.0, 9.0)
		})

func _draw_iv_shards() -> void:
	var progress := iv_shatter_progress

	for shard in iv_shards:
		var origin: Vector2 = shard["origin"]
		var velocity: Vector2 = shard["velocity"]
		var rotation_speed: float = shard["rotation"]

		var flight_position := (
			origin
			+ velocity * progress
			+ Vector2(0, 65.0 * progress * progress)
		)

		var color := ESCALATION_RED

		color.a = 1.0 - pow(progress, 2.0)

		red_words_layer.draw_set_transform(
			flight_position,
			rotation_speed * progress
		)

		red_words_layer.draw_char(
			FONT,
			Vector2.ZERO,
			String(shard["character"]),
			FONT_SIZE,
			color
		)

	red_words_layer.draw_set_transform(
		Vector2.ZERO
	)


func _draw_escalation_words() -> void:
	if iv_shattering:
		_draw_iv_shards()
		return
	if not _is_escalating():
		return

	var t := float(Time.get_ticks_msec()) / 1000.0

	var glow_strength := 0.85 + sin(t * 4.0) * 0.15

	var word_shake := Vector2.ZERO

	# Letztes Wort zittert auch während
	# seiner Bewegung zum Bildschirmzentrum.
	if phase == "mother_fading" and not iv_word_frozen:
		word_shake = Vector2(
			roundf(sin(t * 93.0) * 2.0),
			roundf(cos(t * 71.0) * 1.5)
		)

	# Zuerst sämtliche Glow-Schichten zeichnen,
	# danach die eigentlichen Buchstaben.
	for radius in [3, 2, 1, 0]:
		for entry in writer.visible_characters:
			if bool(entry.get("line_break", false)):
				continue

			var character := String(
				entry.get("character", "")
			)

			if character.is_empty():
				continue

			var color: Color = entry.get(
				"color",
				Color.WHITE
			)

			if not color.is_equal_approx(ESCALATION_RED):
				continue

			var glyph_position: Vector2 = entry["position"]

			var draw_position := (
				writer.position
				+ glyph_position
				+ final_word_offset
				+ word_shake
			).round()

			# Eigentlicher Buchstabe.
			if radius == 0:
				red_words_layer.draw_char(
					FONT,
					draw_position,
					character,
					FONT_SIZE,
					ESCALATION_RED
				)
				continue

			# Transparenter roter Glow.
			var glow_color := ESCALATION_RED

			glow_color.a = (
				0.22 / float(radius)
			) * glow_strength

			for direction in [
				Vector2.LEFT,
				Vector2.RIGHT,
				Vector2.UP,
				Vector2.DOWN,
				Vector2(-1, -1),
				Vector2(1, -1),
				Vector2(-1, 1),
				Vector2(1, 1)
			]:
				red_words_layer.draw_char(
					FONT,
					draw_position + direction * float(radius),
					character,
					FONT_SIZE,
					glow_color
				)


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

	# Alles ausser den roten Buchstaben
	# verschwindet vollständig.
	_fade_to(1.0, 1.8)

	await fade_tween.finished

	# Positionen der letzten roten Buchstaben.
	var red_positions: Array[Vector2] = []

	for entry in writer.visible_characters:
		if not entry.has("position"):
			continue

		var color: Color = entry.get(
			"color",
			Color.WHITE
		)

		if color.is_equal_approx(ESCALATION_RED):
			var glyph_position: Vector2 = entry["position"]

			red_positions.append(
				writer.position + glyph_position
			)

	# Das letzte Wort langsam in die Mitte
	# des schwarzen Bildschirms bewegen.
	if not red_positions.is_empty():
		var first: Vector2 = red_positions.front()
		var last: Vector2 = red_positions.back()

		var word_center: Vector2 = (
			first + last
		) * 0.5 + Vector2(4, 0)

		var target := Vector2(160, 126) - word_center

		var word_tween := create_tween()

		word_tween.tween_property(
			self,
			"final_word_offset",
			target,
			3.5
		).set_trans(Tween.TRANS_SINE).set_ease(
			Tween.EASE_IN_OUT
		)

		await word_tween.finished

	# ENTTAEUSCHUNG bleibt zitternd sichtbar.
	await get_tree().create_timer(4.0).timeout

	# Ploetzlicher Stillstand.
	iv_word_frozen = true
	red_words_layer.queue_redraw()

	await get_tree().create_timer(1.0).timeout

	# Das Wort zerspringt.
	_prepare_iv_shards()

	iv_shattering = true
	iv_shatter_progress = 0.0

	var shatter_tween := create_tween()

	shatter_tween.tween_property(
		self,
		"iv_shatter_progress",
		1.0,
		1.3
	).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)

	await shatter_tween.finished

	red_words_layer.hide()

	iv_shattering = false
	phase = "iv_intro"

	# Zwei Sekunden vollstaendige Dunkelheit.
	await get_tree().create_timer(2.0).timeout

	_start_iv_intro()

func start_iv_voice_test() -> void:
	start("muettoh_preview")

	_stop_writer()

	phase = "iv_intro"

	writer.set_process_unhandled_input(false)

	fade_rect.color = Color.BLACK
	red_words_layer.hide()

	_show_iv_greeting(
		"Lorem ipsum dolor sit amet.\n" +
		"Consectetur adipiscing elit.\n" +
		"Sed do eiusmod tempor."
	)
	
	
func _start_iv_intro() -> void:
	_stop_writer()

	iv_intro_controller = IVIntroScript.new()
	iv_intro_controller.set(
		"suppressed_will",
		iv_suppressed_will
	)

	iv_intro_controller.set(
		"voice_pitch", iv_voice_pitch
	)

	iv_intro_controller.set(
		"pitch_variation", iv_pitch_variation
	)

	iv_intro_controller.set(
		"typing_delay", iv_typing_delay
	)

	iv_intro_controller.set(
		"voice_volume", iv_voice_volume
	)

	add_child(iv_intro_controller)
	iv_intro_controller.connect(
		"battle_requested",
		_start_iv_battle,
		CONNECT_ONE_SHOT
	)
	iv_intro_controller.call("start")
	


func _start_iv_battle() -> void:
	phase = "iv_battle"

	# Introduction vollständig deaktivieren.
	iv_intro_controller.hide()
	iv_intro_controller.set_process(false)

	_stop_writer()

	iv_battle_controller = IVBattleScript.new()

	iv_battle_controller.z_index = 104

	iv_battle_controller.set(
		"allow_abort", allow_abort
	)

	iv_battle_controller.set(
		"voice_pitch", iv_voice_pitch
	)

	iv_battle_controller.set(
		"pitch_variation", iv_pitch_variation
	)

	iv_battle_controller.set(
		"voice_volume", iv_voice_volume
	)

	iv_battle_controller.set(
		"typing_delay", iv_typing_delay
	)

	add_child(iv_battle_controller)

	iv_battle_controller.connect(
		"finished",
		_on_iv_scene_finished,
		CONNECT_ONE_SHOT
	)

	iv_battle_controller.call(
		"start_tutorial"
	)




func _on_iv_scene_finished() -> void:
	battle_result = "escalation"
	finished.emit()

func _show_iv_greeting(value: String = "Hallo Ari.") -> void:
	iv_greeting = Label.new()

	iv_greeting.name = "IVGreeting"
	iv_greeting.position = Vector2.ZERO
	iv_greeting.size = Vector2(320, 240)

	iv_greeting.text = value
	iv_greeting.visible_characters = 0

	iv_greeting.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	iv_greeting.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	iv_greeting.add_theme_font_override(
		"font",
		FONT
	)

	iv_greeting.add_theme_font_size_override(
		"font_size",
		FONT_SIZE
	)

	iv_greeting.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	iv_greeting.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	iv_greeting.z_index = 102

	add_child(iv_greeting)

	var voice := AudioStreamPlayer.new()

	voice.name = "IVVoice"
	voice.volume_db = iv_voice_volume

	add_child(voice)

	for i in range(iv_greeting.text.length()):
		iv_greeting.visible_characters = i + 1

		var character := iv_greeting.text.substr(i, 1)

		if not character in [
			" ", "\n", ".", ",", "!", "?", ":", ";"
		]:
			voice.stream = IV_VOICE_BLIPS.pick_random()

			voice.pitch_scale = maxf(
				0.1,
				iv_voice_pitch + randf_range(
					-iv_pitch_variation,
					iv_pitch_variation
				)
			)

			voice.play()

		await get_tree().create_timer(
			iv_typing_delay
		).timeout

		if not is_inside_tree():
			return


func start_iv_preview() -> void:
	start("muettoh_preview")

	enemy_conviction = 50.0

	_begin_escalation()

# ==========================================
# INPUT EXTENSIONS
# ==========================================

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return
	if phase == "iv_battle":
		return
	if phase == "iv_intro":
		if key.keycode == KEY_ESCAPE and allow_abort:
			super._input(event)
			return

		if is_instance_valid(iv_intro_controller):
			iv_intro_controller.call(
				"handle_input",
				event
			)

		get_viewport().set_input_as_handled()
		return
		
	if _handle_dev_battle_shortcut(key):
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
