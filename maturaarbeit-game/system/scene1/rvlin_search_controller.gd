
class_name RvlinSearchController
extends Node

const Log_rvlin_search_controller = preload("res://system/game_log.gd")

signal reunion_ready(third_was_seen: bool)


const MOVEMENT_GROUPS := {
	"Hider1": "mülltonne",
	"Hider2": "busch",
	"Hider3": "schuppen",
	"Hider4": "garten",
	"Hider5": "baum"
}

const SPOT_MARKERS := {
	"Hider1": "mülltonne",
	"Hider2": "gebüsch",
	"Hider3": "geräteschuppen",
	"Hider4": "garten",
	"Hider5": "baum"
}

const OFFSCREEN_MARGIN := 48.0
const SPOT_CHANGE_DELAY := 10.0
const POINT_REACHED_DISTANCE := 4.0

@onready var movement_root: Node2D = (
	$"../RvlinSearchMovements"
)

var first_spot_pending := true
var current_point := 1
var next_point := 1
var point_wait := 0.0
var offscreen_elapsed := 0.0
var last_spot_wait_reason: String = ""


const OFFSETS := [
	Vector2(40, 0),
	Vector2(-40, 0),
	Vector2(0, 40),
	Vector2(0, -40),
	Vector2(60, 20),
	Vector2(-60, 20)
]

@export var patrol_speed := 65.0
@export var running_speed := 340.0
@export var min_patrol_time := 5.0
@export var max_patrol_time := 9.0

@onready var room: Node2D = get_parent()
@onready var rvlin: CharacterBody2D = $"../Actors/Rvlin_seeker"
@onready var interaction: Interactable = (
	$"../Actors/Rvlin_seeker/InteractionArea"
)
@onready var stage3: Stage3Director = $"../Stage3Director"
@onready var wait_marker: Marker2D = $"../Marker/wait"
@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)
@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

var rng := RandomNumberGenerator.new()

var active := false
var serial := 0
var current_hider := ""
var visits: Dictionary = {}

var original_layer := 1
var original_mask := 1


func _ready() -> void:
	rng.randomize()

	original_layer = rvlin.collision_layer
	original_mask = rvlin.collision_mask
	_register_palm_exceptions()



func start_search() -> void:
	if active:
		return

	active = true
	serial += 1
	visits.clear()
	current_hider = ""
	first_spot_pending = true
	current_point = 1
	next_point = 1
	point_wait = 0.0
	offscreen_elapsed = 0.0


	Log_rvlin_search_controller.info(["[RVLIN SEARCH] Stage 2 started."])

	_run_patrol(serial, true)


func stop_search() -> void:
	active = false
	serial += 1
	interaction.set_interaction_enabled(false)
	rvlin.velocity = Vector2.ZERO


func _valid(token: int) -> bool:
	return (
		active
		and serial == token
		and is_inside_tree()
		and is_instance_valid(rvlin)
		and is_instance_valid(ari)
	)



func _movement_marker(
	hider_id: String,
	point_number: int
) -> Marker2D:
	if not MOVEMENT_GROUPS.has(hider_id):
		return null

	var group_name: String = MOVEMENT_GROUPS[hider_id]

	return movement_root.get_node_or_null(
		"%s/%d" % [group_name, point_number]
	) as Marker2D


func _spot_offscreen(hider_id: String) -> bool:
	# Alle vier Punkte muessen ausserhalb
	# des sichtbaren Kamerabereichs liegen.
	for i in range(1, 5):
		var marker := _movement_marker(hider_id, i)

		if marker == null:
			return false

		if _on_screen(marker.global_position, 48.0):
			return false

	return true


func _available_spots() -> Array[String]:
	var result: Array[String] = []
	var found: Dictionary = room.get("found_hiders")

	for key in MOVEMENT_GROUPS.keys():
		var hider_id := String(key)

		if found.has(hider_id):
			continue

		if found.size() >= 2 and hider_id in [
			"Hider1", "Hider3"
		]:
			continue

		if not _spot_offscreen(hider_id):
			continue

		result.append(hider_id)

	return result


func _report_spot_wait(reason: String) -> void:
	if last_spot_wait_reason == reason:
		return

	last_spot_wait_reason = reason

	Log_rvlin_search_controller.info([
		"[RVLIN SEARCH] Waiting: %s"
		% reason
	])



func _change_spot() -> bool:
	var candidates := _available_spots()
	var chosen_hider := ""

	if first_spot_pending:
		if not candidates.has("Hider3"):
			_report_spot_wait(
				"Initial shed spot not available."
			)
			return false

		chosen_hider = "Hider3"
	else:
		candidates.erase(current_hider)

		if candidates.is_empty():
			_report_spot_wait(
				"No eligible offscreen spot."
			)
			return false

		chosen_hider = candidates[
			rng.randi_range(0, candidates.size() - 1)
		]

	var marker := _movement_marker(chosen_hider, 1)

	if marker == null:
		_report_spot_wait(
			"Missing marker for %s" % chosen_hider
		)
		return false

	var previous_hider := current_hider

	current_hider = chosen_hider
	first_spot_pending = false
	last_spot_wait_reason = ""

	rvlin.global_position = marker.global_position

	current_point = 1
	next_point = 1
	point_wait = rng.randf_range(0.25, 1.75)
	offscreen_elapsed = 0.0

	_show_rvlin()
	interaction.set_interaction_enabled(true)

	Log_rvlin_search_controller.info([
		"[RVLIN SEARCH] Spot: %s -> %s | Position: %s"
		% [
			previous_hider,
			current_hider,
			rvlin.global_position
		]
	])

	return true



func _set_ari_collision_ignored(ignore: bool) -> void:
	if not is_instance_valid(ari):
		return
	if not is_instance_valid(rvlin):
		return

	if ignore:
		rvlin.add_collision_exception_with(ari)
		ari.add_collision_exception_with(rvlin)
	else:
		rvlin.remove_collision_exception_with(ari)
		ari.remove_collision_exception_with(rvlin)



func _update_marker_patrol(delta: float) -> void:
	if point_wait > 0.0:
		point_wait = maxf(0.0, point_wait - delta)
		rvlin.velocity = Vector2.ZERO
		return

	# Noch kein naechster Punkt gewaehlt?
	if next_point == current_point:
		if current_point == 1:
			next_point = 2
		elif current_point == 4:
			next_point = 3
		else:
			# Exakt 50 % +1 und 50 % -1.
			var step := (
				1 if rng.randi_range(0, 1) == 0 else -1
			)
			next_point = current_point + step

	var marker := _movement_marker(
		current_hider,
		next_point
	)

	if marker == null:
		rvlin.velocity = Vector2.ZERO
		return

	var destination := marker.global_position

	rvlin.velocity = (
		rvlin.global_position.direction_to(destination)
		* patrol_speed
	)

	rvlin.move_and_slide()

	if rvlin.global_position.distance_to(
		destination
	) <= POINT_REACHED_DISTANCE:
		current_point = next_point
		rvlin.velocity = Vector2.ZERO
		point_wait = rng.randf_range(0.25, 1.75)


func _on_screen(
	world_position: Vector2,
	margin: float = OFFSCREEN_MARGIN
) -> bool:
	var screen_position: Vector2 = (
		get_viewport().get_canvas_transform()
		* world_position
	)

	var viewport_size: Vector2 = (
		get_viewport().get_visible_rect().size
	)

	return (
		screen_position.x >= -margin
		and screen_position.y >= -margin
		and screen_position.x <= viewport_size.x + margin
		and screen_position.y <= viewport_size.y + margin
	)



func _hide_rvlin() -> void:
	rvlin.hide()
	rvlin.velocity = Vector2.ZERO
	rvlin.collision_layer = 0
	rvlin.collision_mask = 0
	interaction.set_interaction_enabled(false)


func _show_rvlin() -> void:
	rvlin.show()
	rvlin.collision_layer = original_layer
	rvlin.collision_mask = original_mask


func _find_offscreen_destination() -> Vector2:
	var best := rvlin.global_position
	var best_length := INF

	for radius in [200.0, 300.0, 420.0, 540.0]:
		for i in range(12):
			var angle := TAU * float(i) / 12.0

			var candidate: Vector2 = (
				rvlin.global_position
				+ Vector2.RIGHT.rotated(angle) * float(radius)
			)

			if _on_screen(candidate, 48.0):
				continue

			var path := stage3.get_grid_path(
				rvlin.global_position,
				candidate
			)

			if path.size() < 2:
				continue

			var path_length := 0.0

			for j in range(1, path.size()):
				path_length += path[j - 1].distance_to(path[j])

			if path_length < best_length:
				best_length = path_length
				best = candidate

	return best


func _walk_to(
	destination: Vector2,
	speed: float,
	token: int
) -> bool:
	var path := stage3.get_grid_path(
		rvlin.global_position,
		destination
	)

	if path.is_empty():
		return false

	for i in range(1, path.size()):
		var target: Vector2 = path[i]
		var stuck_time := 0.0

		while rvlin.global_position.distance_to(target) > 8.0:
			await PauseClock.next_physics(get_tree())

			if not _valid(token):
				return false



			if dialogue_box.active or bool(
				room.get("inspection_running")
			):
				rvlin.velocity = Vector2.ZERO
				continue


			var previous := rvlin.global_position

			rvlin.velocity = (
				rvlin.global_position.direction_to(target)
				* speed
			)

			rvlin.move_and_slide()

			var movement := previous.distance_to(
				rvlin.global_position
			)

			if movement < 0.3:
				stuck_time += get_physics_process_delta_time()
			else:
				stuck_time = 0.0

			if stuck_time >= 1.0:
				rvlin.velocity = Vector2.ZERO
				Log_rvlin_search_controller.warning([
					"[RVLIN SEARCH] Path blocked near %s" % target
				])
				return false

	rvlin.velocity = Vector2.ZERO
	return true



func _leave_screen(token: int) -> bool:
	interaction.set_interaction_enabled(false)
	_set_ari_collision_ignored(true)

	var escaped := false

	if not _on_screen(rvlin.global_position):
		escaped = true
	else:
		for attempt in range(4):
			if not _valid(token):
				break

			var destination := _find_offscreen_destination()

			if destination.distance_to(
				rvlin.global_position
			) < 10.0:
				break

			await _walk_to(
				destination,
				running_speed,
				token
			)

			if not _valid(token):
				break

			if not _on_screen(rvlin.global_position):
				escaped = true
				break

	if escaped and _valid(token):
		_hide_rvlin()

	# Auch bei Abbruch oder Fehlschlag aufraeumen.
	_set_ari_collision_ignored(false)

	if not escaped and _valid(token):
		Log_rvlin_search_controller.warning([
			"[RVLIN SEARCH] Could not leave camera view."
		])

	return escaped and _valid(token)




func _run_patrol(token: int, exit_first: bool) -> void:
	if exit_first:
		var escaped: bool = await _leave_screen(token)

		if not _valid(token):
			return

		if not escaped:
			Log_rvlin_search_controller.warning([
				"[RVLIN SEARCH] Cannot leave camera."
			])
			return

		offscreen_elapsed = 0.0

		# Start Childhood after Revi leaves the opening scene.
		if MusicDirector.current_track != "hide_and_seek":
			MusicDirector.play_track("hide_and_seek", room, -10.0, 0.8)

	while _valid(token):
		await PauseClock.next_physics(get_tree())

		if not _valid(token):
			return

		var delta: float = get_physics_process_delta_time()

		# Kein Patrouillieren waehrend Dialogen.

		if dialogue_box.active or bool(
			room.get("inspection_running")
		):

			rvlin.velocity = Vector2.ZERO
			offscreen_elapsed = 0.0
			continue

		# ===================================
		# RVLIN IST VERSTECKT
		# ===================================
		# Die alte Weltposition ist irrelevant.
		# Deshalb KEIN _on_screen()-Check hier!
		if not rvlin.visible:
			rvlin.velocity = Vector2.ZERO

			# Erster Spot sofort, ansonsten
			# den Offscreen-Cooldown abwarten.
			if current_hider.is_empty():
				_change_spot()
				continue

			offscreen_elapsed += delta

			if offscreen_elapsed >= SPOT_CHANGE_DELAY:
				if _change_spot():
					offscreen_elapsed = 0.0

			continue

		# ===================================
		# RVLIN IST SICHTBAR / AKTIV
		# ===================================
		var is_offscreen: bool = not _on_screen(
			rvlin.global_position,
			OFFSCREEN_MARGIN
		)

		if is_offscreen:
			offscreen_elapsed += delta
		else:
			# Sichtkontakt setzt den Timer zurueck.
			offscreen_elapsed = 0.0

		var found: Dictionary = room.get("found_hiders")

		# Ein bereits gefundenes Versteck
		# darf Rvlin nicht weiter untersuchen.
		if found.has(current_hider):
			rvlin.velocity = Vector2.ZERO
			interaction.set_interaction_enabled(false)

			if is_offscreen:
				_hide_rvlin()
				offscreen_elapsed = SPOT_CHANGE_DELAY

			continue

		# Normaler Spotwechsel erst nach
		# 10 Sekunden ununterbrochen offscreen.
		if (
			is_offscreen
			and offscreen_elapsed >= SPOT_CHANGE_DELAY
		):
			_hide_rvlin()

			# Der Countdown ist bereits vorbei.
			# Naechsten Frame neuen Spot suchen.
			offscreen_elapsed = SPOT_CHANGE_DELAY
			continue

		# Normale Bewegung zwischen 1, 2, 3, 4.
		_update_marker_patrol(delta)




# ==========================================
# HINT DIALOGUES
# ==========================================

func on_rvlin_interacted() -> void:
	if not active or current_hider.is_empty():
		return

	if dialogue_box.active:
		return

	var hider_id := current_hider

	var previous_visits := int(visits.get(hider_id, 0))
	visits[hider_id] = previous_visits + 1
	offscreen_elapsed = 0.0

	serial += 1
	interaction.set_interaction_enabled(false)
	rvlin.velocity = Vector2.ZERO

	_hint_routine(serial, hider_id, previous_visits)



func _hint_dialogue_id(
	hider_id: String,
	previous_visits: int
) -> String:
	var spot_name: String = SPOT_MARKERS[hider_id]

	if previous_visits > 0:
		return "scene1_rvlin_%s_second" % spot_name

	if hider_id == "Hider3":
		var found: Dictionary = room.get("found_hiders")
		return "scene1_rvlin_shed_%d" % mini(found.size(), 2)

	return "scene1_rvlin_%s_first" % spot_name



func _speak(dialogue_id: String, token: int) -> void:
	if not _valid(token):
		return

	if dialogue_box.active:
		return

	dialogue_box.start_dialogue(dialogue_id)

	# Wartet auch auf nachgelagerte Choice-Dialoge.
	var idle_frames := 0

	while _valid(token) and idle_frames < 3:
		await PauseClock.next_frame(get_tree())

		if dialogue_box.active or (
			not dialogue_box.pending_dialogue_id.is_empty()
		):
			idle_frames = 0
		else:
			idle_frames += 1



func _hint_routine(
	token: int,
	hider_id: String,
	previous_visits: int
) -> void:
	var dialogue_id := _hint_dialogue_id(
		hider_id,
		previous_visits
	)

	await _speak(dialogue_id, token)

	if not _valid(token):
		return

	# Timer bei jeder Interaktion zuruecksetzen.
	offscreen_elapsed = 0.0

	
	if previous_visits == 0:
		# Erster Dialog beendet.
		# Rvlin bleibt am Spot und ist erneut ansprechbar.
		offscreen_elapsed = 0.0

		interaction.set_interaction_enabled(true)

		_run_patrol(token, false)
		return


	# Zweiter Dialog:
	# Verabschiedung und OFFSCREEN wegrennen.
	await _speak("scene1_rvlin_goodbye", token)

	if not _valid(token):
		return

	var escaped: bool = await _leave_screen(token)

	
	if not _valid(token):
		return

	if escaped:
		# Rvlin hat sich verabschiedet.
		# Er darf jetzt zum naechsten
		# unsichtbaren Suchort wechseln.
		offscreen_elapsed = SPOT_CHANGE_DELAY
	
	else:
		offscreen_elapsed = 0.0

		# Weglaufen fehlgeschlagen.
		# Rvlin muss wieder ansprechbar sein.
		interaction.set_interaction_enabled(true)

		Log_rvlin_search_controller.warning([
			"[RVLIN SEARCH] Goodbye exit failed. "
			+ "Interaction restored."
		])


	_run_patrol(token, false)




# ==========================================
# FOUND-HIDER REACTION
# ==========================================

func notify_hider_found(
	_hider_id: String,
	is_third: bool
) -> void:
	if not active:
		return

	var saw_it := (
		rvlin.visible
		and _on_screen(rvlin.global_position)
	)

	serial += 1
	interaction.set_interaction_enabled(false)

	_found_routine(serial, saw_it, is_third)


func _found_routine(
	token: int,
	saw_it: bool,
	is_third: bool
) -> void:
	if saw_it:
		Log_rvlin_search_controller.info(["[RVLIN SEARCH] Rvlin noticed the discovery!"])

		# Dieselbe bewaehrte A*-Verfolgung wie Stage 3.

		var reached: bool = await stage3._approach_ari(
			Callable(self, "_valid").bind(token)
		)


		if not _valid(token):
			return

		if reached:
			await _speak("scene1_rvlin_found", token)

		if not _valid(token):
			return

	var escaped: bool = await _leave_screen(token)

	if not _valid(token):
		return

	
	if is_third:
		_prepare_reunion_wait(saw_it, escaped)
	else:
		if escaped:
			offscreen_elapsed = SPOT_CHANGE_DELAY
		else:
			offscreen_elapsed = 0.0

		_run_patrol(token, not escaped)


func force_reunion_now() -> void:
	if not active:
		return

	var was_hidden := not rvlin.visible

	stop_search()

	if was_hidden:
		rvlin.global_position = (
			wait_marker.global_position
		)

	_show_rvlin()

	rvlin.velocity = Vector2.ZERO

	reunion_ready.emit(false)


func _prepare_reunion_wait(
	saw_it: bool,
	escaped: bool
) -> void:
	if escaped:
		rvlin.global_position = wait_marker.global_position

	_show_rvlin()
	interaction.set_interaction_enabled(false)

	active = false
	serial += 1

	Log_rvlin_search_controller.info([
		"[RVLIN SEARCH] Ready for reunion. "
		+ "Third seen: %s" % saw_it
	])

	reunion_ready.emit(saw_it)


# ==========================================
# COLLISION MANAGEMENT
# ==========================================

func _register_palm_exceptions() -> void:
	var palms := room.get_node_or_null("Palms")

	if palms == null:
		return

	for child in palms.get_children():
		var palm := child as StaticBody2D

		if palm != null:
			rvlin.add_collision_exception_with(palm)
