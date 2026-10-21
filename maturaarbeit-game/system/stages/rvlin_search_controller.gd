
class_name RvlinSearchController
extends Node

signal reunion_ready(third_was_seen: bool)

const SPOT_MARKERS := {
	"Hider1": "mülltonne",
	"Hider2": "gebüsch",
	"Hider3": "geräteschuppen",
	"Hider4": "garten",
	"Hider5": "baum"
}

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


func start_search() -> void:
	if active:
		return

	active = true
	serial += 1
	visits.clear()
	current_hider = ""

	print("[RVLIN SEARCH] Stage 2 started.")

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


func _on_screen(
	world_position: Vector2,
	margin: float = 24.0
) -> bool:
	var screen_position: Vector2 = (
		get_viewport().get_canvas_transform()
		* world_position
	)

	var viewport_size := get_viewport().get_visible_rect().size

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
			await get_tree().physics_frame

			if not _valid(token):
				return false

			if dialogue_box.active:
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
				push_warning(
					"[RVLIN SEARCH] Path blocked near %s" % target
				)
				return false

	rvlin.velocity = Vector2.ZERO
	return true


func _leave_screen(token: int) -> bool:
	interaction.set_interaction_enabled(false)

	if not _on_screen(rvlin.global_position):
		_hide_rvlin()
		return true

	for attempt in range(4):
		if not _valid(token):
			return false

		var destination := _find_offscreen_destination()

		if destination.distance_to(rvlin.global_position) < 10.0:
			break

		var reached: bool = await _walk_to(
			destination,
			running_speed,
			token
		)

		if not _valid(token):
			return false

		if not _on_screen(rvlin.global_position):
			_hide_rvlin()
			return true

		if not reached:
			break

	push_warning("[RVLIN SEARCH] Could not leave camera view.")
	return false


func _available_spots() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var found: Dictionary = room.get("found_hiders")

	for hider_id in SPOT_MARKERS.keys():
		if found.has(hider_id):
			continue

		# Muelltonne und Schuppen bei 2 Funden ausschliessen.
		if found.size() >= 2 and hider_id in ["Hider1", "Hider3"]:
			continue

		var marker_name: String = SPOT_MARKERS[hider_id]
		var marker := room.get_node_or_null(
			"Marker/%s" % marker_name
		) as Marker2D

		if marker == null:
			continue

		for offset in OFFSETS:
			var position: Vector2 = marker.global_position + offset

			if _on_screen(position, 52.0):
				continue

			if stage3.get_grid_path(position, position).is_empty():
				continue

			candidates.append({
				"hider_id": hider_id,
				"position": position
			})

	return candidates


func _run_patrol(token: int, exit_first: bool) -> void:
	if exit_first:
		var escaped: bool = await _leave_screen(token)

		if not _valid(token):
			return

		if not escaped:
			await get_tree().create_timer(1.0).timeout

			if _valid(token):
				_run_patrol(token, true)

			return

	while _valid(token):
		var candidates := _available_spots()

		if candidates.is_empty():
			await get_tree().create_timer(1.2).timeout
			continue

		var selected: Dictionary = candidates[
			rng.randi_range(0, candidates.size() - 1)
		]

		current_hider = String(selected["hider_id"])
		rvlin.global_position = selected["position"]

		_show_rvlin()
		interaction.set_interaction_enabled(true)

		print("[RVLIN SEARCH] Searching near %s" % current_hider)

		var duration := rng.randf_range(
			min_patrol_time,
			max_patrol_time
		)

		var end_time := Time.get_ticks_msec() + int(
			duration * 1000.0
		)

		while _valid(token) and Time.get_ticks_msec() < end_time:
			var marker_name: String = SPOT_MARKERS[current_hider]

			var marker := room.get_node(
				"Marker/%s" % marker_name
			) as Marker2D

			var offset: Vector2 = OFFSETS[
				rng.randi_range(0, OFFSETS.size() - 1)
			]

			var destination := marker.global_position + offset

			await _walk_to(
				destination,
				patrol_speed,
				token
			)

			if not _valid(token):
				return

			await get_tree().create_timer(
				rng.randf_range(0.4, 1.0)
			).timeout

		if not _valid(token):
			return

		var escaped: bool = await _leave_screen(token)

		if not _valid(token):
			return

		if not escaped:
			await get_tree().create_timer(1.0).timeout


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

	serial += 1
	interaction.set_interaction_enabled(false)
	rvlin.velocity = Vector2.ZERO

	_hint_routine(serial, hider_id, previous_visits)


func _hint_dialogue_id(
	hider_id: String,
	previous_visits: int
) -> String:
	var name: String = SPOT_MARKERS[hider_id]

	if previous_visits > 0:
		return "scene1_rvlin_%s_second" % name

	if hider_id == "Hider3":
		var found: Dictionary = room.get("found_hiders")
		return "scene1_rvlin_shed_%d" % mini(found.size(), 2)

	return "scene1_rvlin_%s_first" % name


func _speak(dialogue_id: String, token: int) -> void:
	if not _valid(token):
		return

	if dialogue_box.active:
		return

	dialogue_box.start_dialogue(dialogue_id)

	# Wartet auch auf nachgelagerte Choice-Dialoge.
	var idle_frames := 0

	while _valid(token) and idle_frames < 3:
		await get_tree().process_frame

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

	if previous_visits > 0:
		await _speak("scene1_rvlin_goodbye", token)
	else:
		# Nach dem ersten Hinweis bleibt Rvlin kurz da.
		await get_tree().create_timer(2.0).timeout

	if not _valid(token):
		return

	_run_patrol(token, true)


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
		print("[RVLIN SEARCH] Rvlin noticed the discovery!")

		# Dieselbe bewaehrte A*-Verfolgung wie Stage 3.
		var reached: bool = await stage3._approach_ari()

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
		_run_patrol(token, not escaped)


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

	print(
		"[RVLIN SEARCH] Ready for reunion. "
		+ "Third seen: %s" % saw_it
	)

	reunion_ready.emit(saw_it)
