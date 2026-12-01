extends Node2D

const GameLog = preload("res://system/game_log.gd")

signal subscene_start_requested(subscene_id: String)
signal subscene_terminated(subscene_id: String)
signal scene3_requested
signal electronics_closed(completed: bool)

@export var scene3_room: PackedScene = preload(
	"res://Levels/room_3_0.tscn"
)
const DEV_ADDRESS := "dev"
const MotherBattleScript = preload(
	"res://system/battle/mother_battle.gd"
)
const ArgumentBattleScript = preload(
	"res://system/battle/argument_battle.gd"
)

const BATTLE_LOCK: StringName = &"argument_battle"
const ELECTRONICS_LOCK: StringName = &"electronics"

const ELECTRONICS_SCENE = preload(
	"res://objects/minigames/electronics_minigame.tscn"
	
)

const CALCULATOR_SCENE = preload(
	"res://objects/minigames/calculator_minigame.tscn"
)

const NAME_INTRO := preload(
	"res://system/intro/name_intro_director.gd"
)

# Maximal drei Subscenes pro Room.
const SUBSCENES_BY_ROOM := {
	"room_1_0": [
		{
			"id": "hide_and_seek",
			"name": "Hide n Seek"
		},
		{
			"id": "tv_scene",
			"name": "TV Scene"
		}
	],
	
	"room_2_0": [
		{
			"id": "shopping",
			"name": "Shopping"
		},
		{
			"id": "post_shopping",
			"name": "Post-Shopping"
		}
	],
	
	"room_3_0": [
		{
			"id": "vacuum_first",
			"name": "Vacuum I"
		},
		{
			"id": "electronics_story",
			"name": "Electronics"
		},
		{
			"id": "vacuum_second",
			"name": "Vacuum II"
		},
		{
			"id": "father_final",
			"name": "Father"
		}
	],
	
	"room_4_0": [
		{
			"id": "bye_home",
			"name": "Bye Home"
		}
	],
	"room_4_1": [
		{
			"id": "station",
			"name": "Station"
		}
	],
	"room_4_2": [
		{
			"id": "finale",
			"name": "Finale"
		}
	]
}



@onready var ari: CharacterBody2D = $Ari
@onready var dialogue_box: DialogueBox = $DialogueBox
@onready var manager: ChoiceManager = $ChoiceManager
@onready var level_loader: Node = $LevelLoader

var active_subscene_id := ""
var subscene_transitioning := false
var scene3_repair_hesitated := false
var argument_battle_layer: CanvasLayer = null
var electronics_layer: CanvasLayer = null


# ==========================================
# INITIALIZATION / CLEANUP
# ==========================================

func _ready() -> void:
	manager.register_receiver(DEV_ADDRESS, self)

	dialogue_box.movement_lock_requested.connect(
		Callable(ari, "request_movement_lock")
	)

	dialogue_box.movement_lock_released.connect(
		Callable(ari, "release_movement_lock")
	)

	
	if GameConfig.start_with_intro:
		subscene_transitioning = true

		ari.request_movement_lock(
			&"name_intro"
		)

		call_deferred("_start_name_intro")


func _exit_tree() -> void:
	if manager != null and is_instance_valid(manager):
		manager.unregister_receiver(
			DEV_ADDRESS,
			self
		)




# ==========================================
# STARTUP / STORY TRANSITIONS
# ==========================================

func _start_name_intro() -> void:
	var intro = NAME_INTRO.new()

	intro.name = "NameIntro"

	add_child(intro)

	await intro.completed

	if (
		GameConfig.dev_mode
		and String(intro.typed_name).to_upper() == "DEV"
	):
		await _start_dev_room_from_intro(intro)
		return


	_log_subscene(
		"Transition: Name Intro -> Kindergarten"
	)

	var kindergarten := load(
		"res://Levels/room_1_0.tscn"
	) as PackedScene

	if kindergarten == null:
		GameLog.error([
			"[INTRO] Kindergarten could not be loaded."
		])
		return

	# subscene_transitioning ist weiterhin true.
	# Dadurch startet das Versteckspiel noch nicht.
	await level_loader.load_room(
		kindergarten,
		&"default"
	)

	await PauseClock.next_frame(get_tree())

	# Die Dialogbox erscheint über der Schwarzblende.
	var old_dialogue_layer := dialogue_box.layer

	dialogue_box.layer = 131

	var messages: Array[String] = [
		"* Ari!/",
		"* Komm da raus!/%"
	]

	dialogue_box.start_local_dialogue(messages)

	await dialogue_box.writer.finished

	await PauseClock.next_frame(get_tree())

	# Jetzt beginnt der reguläre Kindergarten-Ablauf.
	active_subscene_id = "hide_and_seek"

	_log_subscene(
		"STARTED: hide_and_seek"
	)

	await intro.reveal_world()

	dialogue_box.layer = old_dialogue_layer

	subscene_start_requested.emit(
		"hide_and_seek"
	)

	intro.queue_free()

	ari.release_movement_lock(
		&"name_intro"
	)

	subscene_transitioning = false

	_log_subscene(
		"Name Intro -> Kindergarten completed."
	)


func _start_dev_room_from_intro(
	intro: CanvasLayer
) -> void:
	_log_subscene(
		"DEV name detected. Loading Dev Room."
	)

	var dev_room := load(
		"res://Levels/room_0_0.tscn"
	) as PackedScene

	if dev_room == null:
		GameLog.error(["[DEV] Dev Room not found."])

		intro.queue_free()

		ari.release_movement_lock(
			&"name_intro"
		)

		subscene_transitioning = false
		return

	active_subscene_id = ""

	await level_loader.load_room(
		dev_room,
		&"default"
	)

	await PauseClock.next_frame(get_tree())

	await intro.call("reveal_world")

	intro.queue_free()

	ari.release_movement_lock(
		&"name_intro"
	)

	subscene_transitioning = false

	_log_subscene(
		"Name Intro -> Dev Room completed."
	)

func finish_scene3_transition(
	white_layer: CanvasLayer,
	white: ColorRect
) -> void:
	ari.request_movement_lock(
		&"scene4_transition"
	)

	active_subscene_id = ""

	await level_loader.call(
		"load_room_from_path",
		"res://Levels/room_4_0.tscn",
		&"default"
	)

	await PauseClock.next_frame(get_tree())

	var fade := create_tween()

	fade.tween_property(
		white,
		"color:a",
		0.0,
		1.8
	)

	await fade.finished

	white_layer.queue_free()

	ari.release_movement_lock(
		&"scene4_transition"
	)

	subscene_transitioning = false

	GameLog.info(["[SCENE 3.5] Finished."])
	GameLog.info(["[SCENE 4] Entered."])
	
	active_subscene_id = "bye_home"

	subscene_start_requested.emit("bye_home")


func enter_scene4_station(
	light_material: ShaderMaterial
) -> void:
	if subscene_transitioning:
		return

	var station := load(
		"res://Levels/room_4_1.tscn"
	) as PackedScene

	if station == null:
		GameLog.error(["[SCENE 4] Station could not be loaded."])

		ari.release_movement_lock(
			&"scene4_wrongway"
		)

		return

	subscene_transitioning = true

	ari.request_movement_lock(
		&"station_transition"
	)

	# Persistente Weissblende.
	var white_layer := CanvasLayer.new()
	white_layer.name = "StationWhiteout"
	white_layer.layer = 130

	add_child(white_layer)

	var white := ColorRect.new()

	white.color = Color(1, 1, 1, 0)
	white.size = get_viewport().get_visible_rect().size
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE

	white_layer.add_child(white)

	# Alle Lichtringe innerhalb von 0.8 Sekunden
	# vollständig aufleuchten lassen.
	var flash := create_tween()
	flash.set_parallel(true)

	flash.tween_property(
		light_material,
		"shader_parameter/flash_amount",
		1.0,
		0.8
	)

	# Auch eventuell sichtbare Bildschirmecken
	# vollständig weiss werden lassen.
	flash.tween_property(
		white,
		"color:a",
		1.0,
		0.2
	).set_delay(0.6)

	await flash.finished

	white.color = Color.WHITE

	await PauseClock.next_frame(get_tree())

	# Roomwechsel erst bei komplett weissem Bild.
	finish_subscene("bye_home")

	await level_loader.load_room(
		station,
		&"default"
	)

	await PauseClock.next_frame(get_tree())

	# Bahnhof aus dem Weissbild einblenden.
	var fade := create_tween()

	fade.tween_property(
		white,
		"color:a",
		0.0,
		0.8
	)

	await fade.finished

	white_layer.queue_free()

	ari.release_movement_lock(
		&"station_transition"
	)

	subscene_transitioning = false
	active_subscene_id = "station"

	subscene_start_requested.emit("station")

	GameLog.info(["[SCENE 4] Station entered."])


func enter_scene4_finale(
	black_layer: CanvasLayer,
	black: ColorRect
) -> void:
	if subscene_transitioning:
		return

	var finale := load(
		"res://Levels/room_4_2.tscn"
	) as PackedScene

	if finale == null:
		GameLog.error(["[FINALE] Room could not be loaded."])

		black_layer.queue_free()
		return

	subscene_transitioning = true

	ari.request_movement_lock(
		&"finale_transition"
	)

	_log_subscene(
		"Transition: Station -> Finale"
	)

	finish_subscene("station")

	await level_loader.load_room(
		finale,
		&"default"
	)

	await PauseClock.next_frame(get_tree())

	active_subscene_id = "finale"

	subscene_start_requested.emit("finale")

	var fade := create_tween()

	fade.tween_property(
		black,
		"color:a",
		0.0,
		1.5
	)

	await fade.finished

	black_layer.queue_free()

	ari.release_movement_lock(
		&"finale_transition"
	)

	subscene_transitioning = false

	_log_subscene("Finale entered.")




# ==========================================
# SUBSCENE LIFECYCLE
# ==========================================

func start_subscene(subscene_id: String) -> void:
	if subscene_transitioning:
		return

	var room: Node2D = level_loader.current_room

	if not is_instance_valid(room):
		return

	var available: Array = SUBSCENES_BY_ROOM.get(
		room.name,
		[]
	)

	var valid := false

	for entry_variant in available:
		var entry: Dictionary = entry_variant

		if String(entry["id"]) == subscene_id:
			valid = true
			break

	if not valid:
		GameLog.warning([
			"[SUBSCENE] Invalid subscene: %s"
			% subscene_id
		])
		return

	subscene_transitioning = true

	_log_subscene(
		"START requested: %s"
		% subscene_id
	)

	# Jeder Start beginnt mit einem vollständigen Room-Reset.
	var reset_successful: bool = await _reset_current_room()

	if not reset_successful:
		subscene_transitioning = false
		return

	active_subscene_id = subscene_id
	subscene_transitioning = false

	_log_subscene(
		"STARTED: %s"
		% subscene_id
	)

	subscene_start_requested.emit(subscene_id)


func advance_subscene_to(
	from_id: String,
	to_id: String
) -> void:
	if active_subscene_id != from_id:
		return

	active_subscene_id = to_id

	_log_subscene(
		"CONTINUED: %s -> %s"
		% [from_id, to_id]
	)


func terminate_subscene(subscene_id: String) -> void:
	if subscene_transitioning:
		return

	if active_subscene_id != subscene_id:
		GameLog.warning([
			"[SUBSCENE] Cannot terminate inactive subscene: %s"
			% subscene_id
		])
		return

	subscene_transitioning = true

	_log_subscene(
		"TERMINATE requested: %s"
		% subscene_id
	)

	var reset_successful: bool = await _reset_current_room()

	subscene_transitioning = false

	if not reset_successful:
		return

	_log_subscene("State: IDLE")


func finish_subscene(subscene_id: String) -> void:
	if active_subscene_id != subscene_id:
		return

	active_subscene_id = ""

	_log_subscene(
		"FINISHED naturally: %s"
		% subscene_id
	)


func _reset_current_room() -> bool:
	var room: Node2D = level_loader.current_room

	if not is_instance_valid(room):
		GameLog.warning(["[SUBSCENE] No room to reset."])
		return false


	var room_path: String = room.scene_file_path

	if room_path.is_empty():
		GameLog.error(["[SUBSCENE] Room has no scene file path."])
		return false

	var room_scene := load(room_path) as PackedScene

	if room_scene == null:
		GameLog.error([
			"[SUBSCENE] Cannot reload room: %s"
			% room_path
		])
		return false

	_log_subscene("Resetting room: %s" % room.name)

	if not active_subscene_id.is_empty():
		subscene_terminated.emit(active_subscene_id)

	active_subscene_id = ""

	# Entfernt die alte Room-Instanz und erstellt sie neu.
	await level_loader.load_room(
		room_scene,
		&"default"
	)

	if not is_instance_valid(level_loader.current_room):
		GameLog.error(["[SUBSCENE] Room reset failed."])
		return false

	_log_subscene("Reset completed.")

	return true




# ==========================================
# DEV INPUT / MENUS
# ==========================================

func _input(event: InputEvent) -> void:
	if not GameConfig.dev_mode:
		return

	# Electronics dev mode
	if is_instance_valid(electronics_layer):
		if event is InputEventKey:
			var elec_key := event as InputEventKey

			if (
				elec_key.pressed
				and not elec_key.echo
				and elec_key.physical_keycode == KEY_ESCAPE
			):
				_dev_end_electronics()
				get_viewport().set_input_as_handled()

		return

	if is_instance_valid(argument_battle_layer):
		return

	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return

	if dialogue_box.active or subscene_transitioning:
		return

	match key.physical_keycode:
		KEY_1:
			if not key.shift_pressed:
				return

			_dev_start_argument_battle("iv_voice_test")
			
		KEY_2:
			if not key.shift_pressed:
				return

			_dev_start_finale_cover()

		KEY_0:
			if not key.shift_pressed:
				return

			dialogue_box.start_dialogue("dev_shortcut")

		KEY_9:
			if not key.shift_pressed and not key.meta_pressed:
				return

			_dev_show_subscene_menu()

		_:
			return

	get_viewport().set_input_as_handled()


func _dev_show_subscene_menu() -> void:
	var room: Node2D = level_loader.current_room

	if not is_instance_valid(room):
		_dev_no_subscene()
		return

	var subscenes: Array = SUBSCENES_BY_ROOM.get(
		room.name,
		[]
	)

	_log_subscene("Checking room: %s" % room.name)

	if subscenes.is_empty():
		_dev_no_subscene()
		return

	if subscenes.size() > 4:
		GameLog.error(["[SUBSCENE] Maximum of 4 subscenes exceeded."])
		return

	var options: Array[String] = []
	var packets: Array[Dictionary] = []

	for entry_variant in subscenes:
		var entry: Dictionary = entry_variant

		var subscene_id := String(entry["id"])
		var subscene_name := String(entry["name"])

		var is_active := (
			subscene_id == active_subscene_id
		)

		if is_active:
			options.append("Terminate subscene")
		else:
			options.append(subscene_name)

		packets.append({
			"from": "dev:subscene_menu",
			"to": DEV_ADDRESS,
			"action": (
				"terminate_subscene"
				if is_active
				else "start_subscene"
			),
			"payload": {
				"subscene_id": subscene_id
			}
		})

	# DialogueWriter benötigt 2 bis 4 Choices.
	# Bei weniger als 4 Subscenes ist Platz für Cancel.
	if options.size() < 4:
		options.append("Cancel")
		packets.append({})

	_log_subscene(
		"Available subscenes: %d"
		% subscenes.size()
	)

	dialogue_box.start_runtime_choices(
		"* Select subscene:",
		options,
		packets
	)


func _dev_no_subscene() -> void:
	_log_subscene("No possible subscene found.")

	dialogue_box.start_dialogue(
		"dev_subscene_missing"
	)


func _dev_handle_subscene_action(
	action: String,
	subscene_id: String
) -> void:
	match action:
		"start_subscene":
			start_subscene(subscene_id)

		"terminate_subscene":
			terminate_subscene(subscene_id)


func _dev_load_room(
	room_number: int,
	room_variant: int = -1
) -> void:
	if subscene_transitioning:
		return


	if room_number < 0:
		_show_missing_room()
		return

	# Alle Varianten des ausgewählten Rooms suchen.
	if room_variant == -1:
		var variants: Array[int] = []

		var prefix := "room_%d_" % room_number

		for file in ResourceLoader.list_directory(
			"res://Levels"
		):
			if not file.begins_with(prefix):
				continue

			if not file.ends_with(".tscn"):
				continue

			var suffix := file.trim_prefix(
				prefix
			).trim_suffix(".tscn")

			if suffix.is_valid_int():
				variants.append(int(suffix))

		variants.sort()

		if variants.is_empty():
			_show_missing_room()
			return

		if variants.size() == 1:
			room_variant = variants[0]

		else:
			_dev_select_room_variant(
				room_number,
				variants
			)
			return

	var room_path := (
		"res://Levels/room_%d_%d.tscn"
		% [room_number, room_variant]
	)

	if not ResourceLoader.exists(room_path):
		_show_missing_room()
		return

	var room_scene := load(room_path) as PackedScene

	if room_scene == null:
		_show_missing_room()
		return

	subscene_transitioning = true

	_log_subscene(
		"Loading room: %s" % room_path
	)

	if not active_subscene_id.is_empty():
		subscene_terminated.emit(active_subscene_id)

	active_subscene_id = ""

	await level_loader.load_room(
		room_scene,
		&"default"
	)

	subscene_transitioning = false


func _dev_select_room_variant(
	room_number: int,
	variants: Array[int]
) -> void:
	var options: Array[String] = []
	var packets: Array[Dictionary] = []

	if variants.size() > 4:
		GameLog.warning([
			"[DEV] More than four room variants."
		])
		return

	for variant in variants:
		options.append(
			"%d.%d" % [room_number, variant]
		)

		packets.append({
			"from": "dev:room_variant",
			"to": DEV_ADDRESS,
			"action": "load_room",
			"payload": {
				"room_number": room_number,
				"room_variant": variant
			}
		})

	if options.size() < 4:
		options.append("Cancel")
		packets.append({})

	dialogue_box.start_runtime_choices(
		"* Select room %d:" % room_number,
		options,
		packets
	)


func _show_missing_room() -> void:
	GameLog.info(["[DEV] Room does not exist."])

	dialogue_box.start_dialogue(
		"dev_room_missing"
	)


func _dev_start_finale_cover() -> void:
	if not GameConfig.dev_mode:
		return

	if dialogue_box.active or subscene_transitioning:
		return

	if is_instance_valid(electronics_layer):
		return

	if is_instance_valid(argument_battle_layer):
		return

	if has_node("FinaleCoverPreview"):
		return

	var cover_script := load(
		"res://objects/dev/finale_cover_preview.gd"
	) as Script

	if cover_script == null:
		GameLog.warning(["[FINALE COVER] Script not found."])
		return

	var preview := cover_script.new() as CanvasLayer
	preview.name = "FinaleCoverPreview"
	add_child(preview)




# ==========================================
# CHOICE PACKETS
# ==========================================

func receive_choice_packet(packet: Dictionary) -> void:
	if not GameConfig.dev_mode:
		return

	var action := String(
		packet.get("action", "")
	)

	match action:
		"load_room":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var room_number := int(
				payload.get("room_number", -1)
			)

			var room_variant := int(
				payload.get("room_variant", -1)
			)

			call_deferred(
				"_dev_load_room",
				room_number,
				room_variant
			)

		"start_subscene", "terminate_subscene":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var subscene_id := String(
				payload.get("subscene_id", "")
			)

			call_deferred(
				"_dev_handle_subscene_action",
				action,
				subscene_id
			)
			
		"start_argument_battle":
			var payload: Dictionary = packet.get("payload", {})

			call_deferred(
				"_dev_start_argument_battle",
				String(payload.get("opponent_id", "hollow"))
			)

		"start_electronics":
			call_deferred("_dev_start_electronics")

		_:
			GameLog.warning([
				"[DEV] Unknown action: %s"
				% action
			])




# ==========================================
# BATTLE LIFECYCLE
# ==========================================

func _dev_start_argument_battle(
	opponent_id: String,
	opening_argument_id: String = "",
	story_battle: bool = false
) -> void:

	if is_instance_valid(argument_battle_layer):
		return

	if dialogue_box.active:
		return

	argument_battle_layer = CanvasLayer.new()
	argument_battle_layer.name = "ArgumentBattleLayer"
	argument_battle_layer.layer = 100

	add_child(argument_battle_layer)
	ari.request_movement_lock(BATTLE_LOCK)

	# Capture a rendered frame after dialogue has closed, before battle UI exists.
	var snapshot: Image = null
	var animate_opening := opponent_id == "mother"
	if animate_opening and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if not is_instance_valid(argument_battle_layer):
			return
		snapshot = get_viewport().get_texture().get_image()

	var battle: Control

	if opponent_id in [
		"mother",
		"muettoh_preview",
		"iv_scene",
		"iv_voice_test"
	]:
		battle = MotherBattleScript.new()
		battle.set("allow_abort", not story_battle)
	else:
		battle = ArgumentBattleScript.new()

	argument_battle_layer.add_child(battle)

	battle.connect(
		"finished",
		Callable(
			self,
			"_on_argument_battle_finished"
		).bind(battle, story_battle),
		CONNECT_ONE_SHOT
	)

	if animate_opening:
		await battle.call("play_opening", snapshot, opponent_id)
		if not is_instance_valid(battle) or not is_instance_valid(argument_battle_layer):
			return

	if opponent_id == "iv_voice_test":
		battle.call("start_iv_voice_test")
	elif opponent_id == "iv_scene":
		battle.call("start_iv_preview")
	else:
		battle.call(
			"start",
			opponent_id,
			opening_argument_id
		)

	GameLog.info(["[BATTLE] Started: ", opponent_id])


func start_story_mother_battle(
	accusation: String
) -> void:
	var opening := accusation

	if opening == "none":
		opening = ""

	_dev_start_argument_battle(
		"mother",
		opening,
		true
	)


func _on_argument_battle_finished(
	battle: Control,
	_story_battle: bool
) -> void:
	if String(battle.get("battle_result")) == "scene3_ready":
		# Schwarzblende während des Roomwechsels
		# aufrechterhalten.
		var black := ColorRect.new()

		black.position = Vector2.ZERO
		black.size = Vector2(320, 240)
		black.color = Color.WHITE
		black.z_index = 100

		argument_battle_layer.add_child(black)

		battle.hide()

		if scene3_room != null:
			active_subscene_id = ""

			await level_loader.call(
				"load_room",
				scene3_room,
				&"default"
			)

			await PauseClock.next_frame(get_tree())

		else:
			scene3_requested.emit()

			GameLog.warning([
				"[STORY] Scene 3 room not assigned yet."
			])

		# Langsames Einblenden des nächsten Rooms.
		var tween := create_tween()

		tween.tween_property(
			black,
			"color:a",
			0.0,
			1.8
		)

		await tween.finished

	_dev_end_argument_battle()


func _dev_end_argument_battle() -> void:
	ari.release_movement_lock(BATTLE_LOCK)

	if is_instance_valid(argument_battle_layer):
		argument_battle_layer.queue_free()

	argument_battle_layer = null

	GameLog.info(["[BATTLE] Returned to game."])




# ==========================================
# ELECTRONICS LIFECYCLE
# ==========================================

func start_story_electronics(
	calculator_mode: bool = false,
	story_handler: Callable = Callable()
) -> bool:
	return _open_electronics(
		calculator_mode,
		story_handler
	)


func _open_electronics(
	calculator_mode: bool,
	story_handler: Callable = Callable()
) -> bool:
	if is_instance_valid(electronics_layer):
		return false

	if is_instance_valid(argument_battle_layer):
		return false

	if dialogue_box.active or subscene_transitioning:
		return false

	var scene := (
		CALCULATOR_SCENE
		if calculator_mode
		else ELECTRONICS_SCENE
	)

	var minigame := scene.instantiate()

	if not minigame.has_signal("finished"):
		GameLog.error(["[ELEC] Minigame script missing."])
		minigame.free()
		return false

	electronics_layer = CanvasLayer.new()
	electronics_layer.name = "ElectronicsLayer"
	electronics_layer.layer = 100

	add_child(electronics_layer)

	ari.request_movement_lock(ELECTRONICS_LOCK)

	minigame.connect(
		"finished",
		_on_electronics_finished,
		CONNECT_ONE_SHOT
	)
	minigame.set(
		"story_handler",
		story_handler
	)
	electronics_layer.add_child(minigame)

	GameLog.info(["[ELEC] Minigame started."])

	return true


func _on_electronics_finished() -> void:
	_close_electronics(true)


func _dev_end_electronics() -> void:
	if dialogue_box.active:
		return

	_close_electronics(false)


func _close_electronics(completed: bool) -> void:
	if not is_instance_valid(electronics_layer):
		return

	electronics_layer.hide()
	electronics_layer.queue_free()
	electronics_layer = null

	ari.release_movement_lock(ELECTRONICS_LOCK)

	electronics_closed.emit(completed)

	GameLog.info(["[ELEC] Returned to game."])




# ==========================================
# LOGGING
# ==========================================

func _log_subscene(message: String) -> void:
	GameLog.info(["[SUBSCENE] ", message])
