
class_name Stage4Director
extends Node


signal children_escape_finished


const MOVEMENT_LOCK: StringName = &"stage4_alarm"

@export var camera_seconds := 0.7
@export var tv_kid_speed := 260.0
@export var escape_speed := 420.0
@export var escape_max_delay := 1.0
@export var rvlin_exit_speed := 420.0
@export var ari_follow_speed := 230.0
@export var ari_inside_speed := 180.0
@export var follow_delay := 0.18
@export var fade_seconds := 0.7
@export var blackout_seconds := 3.0



@onready var tv_kid: Sprite2D = (
	get_node_or_null("../Actors/TvKid") as Sprite2D
)

@onready var spawn_marker: Marker2D = (
	get_node_or_null("../SpawnPoints/tvkidspawn") as Marker2D
)

@onready var final_marker: Marker2D = (
	get_node_or_null("../Keypoints/final") as Marker2D
)

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

@onready var inside_spawn: Marker2D = (
	get_node_or_null("../SpawnPoints/buildinginsidespawn")
	as Marker2D
)

@onready var inside_finish: Marker2D = (
	get_node_or_null("../Keypoints/buildinginsidefinish")
	as Marker2D
)


var inside_walk_waiting := false
var inside_walk_skip_requested := false

var player_camera: Camera2D
var focus_camera: Camera2D
var camera_return_position := Vector2.ZERO

var escape_started := false
var escape_remaining := 0

var running := false
var entering := false

var transition_running := false

var transition_camera: Camera2D
var blackout_layer: CanvasLayer
var blackout_rect: ColorRect

var black_wait_active := false
var black_wait_skipped := false

var original_dialogue_layer := -1


func _ready() -> void:
	if tv_kid != null:
		tv_kid.hide()

	if is_instance_valid(ari):
		player_camera = (
			ari.get_node_or_null("Camera2D") as Camera2D
		)


func get_camera_target() -> Vector2:
	if final_marker == null:
		return Vector2.ZERO

	return (
		final_marker.global_position
		+ Vector2(0.0, -20.0)
	)


func begin_alarm() -> void:
	if running:
		return

	if (
		tv_kid == null
		or spawn_marker == null
		or final_marker == null
		or dialogue_box == null
		or not is_instance_valid(ari)
	):
		push_error(
			"[STAGE 4] Missing actor, marker or dialogue."
		)
		return

	running = true
	entering = false

	ari.call(
		"request_movement_lock",
		MOVEMENT_LOCK
	)

	# Der vorherige Dialog muss zuerst
	# vollständig abgewickelt werden.
	call_deferred("_start_shout_dialogue")


func _start_shout_dialogue() -> void:
	if not running or not is_inside_tree():
		return

	if dialogue_box.active:
		push_warning(
			"[STAGE 4] Dialogue still active before BRUBS."
		)
		return

	print("[STAGE 4] BRUBS!")

	dialogue_box.start_dialogue(
		"scene1_stage4_tv_shout"
	)


func start_entrance() -> void:
	if not running or entering:
		return

	entering = true
	_run_entrance()


func _run_entrance() -> void:
	if not is_instance_valid(player_camera):
		push_error("[STAGE 4] Player camera missing.")
		finish_alarm()
		return

	# Eigene Kamera für die Cutscene.
	focus_camera = Camera2D.new()
	focus_camera.name = "Stage4FocusCamera"

	get_parent().add_child(focus_camera)

	focus_camera.zoom = player_camera.zoom
	camera_return_position = (
		player_camera.get_screen_center_position()
	)

	focus_camera.global_position = camera_return_position


	focus_camera.make_current()

	print("[STAGE 4] Camera moving to final.")

	var camera_tween := create_tween()

	camera_tween.tween_property(
		focus_camera,
		"global_position",
		get_camera_target(),
		camera_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await camera_tween.finished

	if not is_inside_tree() or not running:
		return

	# Erst nach dem Kameraschwenk erscheint das Kind.
	tv_kid.global_position = spawn_marker.global_position
	tv_kid.show()

	print("[STAGE 4] TV kid entering!")

	var travel_distance: float = (
		tv_kid.global_position.distance_to(
			final_marker.global_position
		)
	)

	var travel_duration: float = (
		travel_distance / maxf(tv_kid_speed, 1.0)
	)

	
	var arrival_tween := create_tween()

	arrival_tween.tween_property(
		tv_kid,
		"global_position",
		final_marker.global_position + Vector2(0.0, -40.0),
		travel_duration
	).set_trans(
		Tween.TRANS_LINEAR
	)


	await arrival_tween.finished

	if not is_inside_tree() or not running:
		return

	print("[STAGE 4] TV kid arrived!")

	dialogue_box.start_dialogue(
		"scene1_stage4_tv_alarm"
	)


func finish_alarm() -> void:
	if not running:
		return

	running = false
	entering = false

	_return_camera_to_ari()


func _return_camera_to_ari() -> void:
	if is_instance_valid(focus_camera):
		print("[STAGE 4] Camera returning to Ari.")

		var camera_tween := create_tween()

		camera_tween.tween_property(
			focus_camera,
			"global_position",
			camera_return_position,
			camera_seconds
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_IN_OUT
		)

		await camera_tween.finished

	if is_instance_valid(player_camera):
		player_camera.make_current()

	if is_instance_valid(focus_camera):
		focus_camera.queue_free()
		focus_camera = null

	if is_instance_valid(ari):
		ari.call(
			"release_movement_lock",
			MOVEMENT_LOCK
		)

	print("[STAGE 4] TV alarm sequence completed!")
	start_escape()


func start_escape() -> void:
	if escape_started:
		return

	if not is_instance_valid(tv_kid):
		return

	if not is_instance_valid(spawn_marker):
		return

	escape_started = true

	var hiders: Array[CharacterBody2D] = []

	for i in range(1, 6):
		var hider := get_node_or_null(
			"../Actors/Hider%d" % i
		) as CharacterBody2D

		if hider == null:
			push_warning(
				"[STAGE 4] Missing Hider%d" % i
			)
			continue

		hiders.append(hider)

	escape_remaining = hiders.size() + 1

	print("[STAGE 4] Children escaping!")

	_escape_tv_kid()

	for hider in hiders:
		var delay := randf_range(
			0.0,
			escape_max_delay
		)

		_escape_hider(hider, delay)


func _escape_tv_kid() -> void:
	var distance := tv_kid.global_position.distance_to(
		spawn_marker.global_position
	)

	var duration := distance / maxf(
		escape_speed,
		1.0
	)

	var tween := create_tween()

	tween.tween_property(
		tv_kid,
		"global_position",
		spawn_marker.global_position,
		duration
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	if not is_inside_tree():
		return

	tv_kid.hide()
	_mark_escape_finished()


func _escape_hider(
	hider: CharacterBody2D,
	delay: float
) -> void:
	if not is_instance_valid(hider):
		return

	# Die Kinder blockieren einander nicht.
	hider.collision_layer = 0
	hider.collision_mask = 0

	var interaction := (
		hider.get_node_or_null("InteractionArea")
		as Interactable
	)

	if interaction != null:
		interaction.set_interaction_enabled(false)

	var distance := hider.global_position.distance_to(
		spawn_marker.global_position
	)

	var duration := distance / maxf(
		escape_speed,
		1.0
	)

	var tween := create_tween()

	tween.tween_interval(delay)

	tween.tween_property(
		hider,
		"global_position",
		spawn_marker.global_position,
		duration
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	if not is_inside_tree():
		return

	if not is_instance_valid(hider):
		return

	hider.hide()

	_mark_escape_finished()


func _mark_escape_finished() -> void:
	escape_remaining -= 1

	if escape_remaining > 0:
		return

	print("[STAGE 4] All children escaped!")

	children_escape_finished.emit()

# ==========================================
# STAGE 4: BUILDING TRANSITION
# ==========================================

func run_building_transition(
	rvlin: CharacterBody2D
) -> void:
	if transition_running:
		return

	if (
		not is_instance_valid(rvlin)
		or not is_instance_valid(ari)
		or not is_instance_valid(player_camera)
		or not is_instance_valid(dialogue_box)
		or spawn_marker == null
		or inside_spawn == null
		or inside_finish == null
	):
		push_error(
			"[STAGE 4] Building transition dependencies missing."
		)
		return

	transition_running = true

	ari.request_movement_lock(MOVEMENT_LOCK)

	print("[STAGE 4] Building transition started.")

	# --------------------------------------
	# 1. Kamera von Ari entkoppeln
	# --------------------------------------

	transition_camera = Camera2D.new()
	transition_camera.name = "BuildingTransitionCamera"

	get_parent().add_child(transition_camera)

	transition_camera.zoom = player_camera.zoom
	transition_camera.global_position = (
		player_camera.get_screen_center_position()
	)

	transition_camera.make_current()
	# Aris eigene Kamera darf waehrend der
	# Cutscene nicht wieder aktiv werden.
	player_camera.enabled = false


	# --------------------------------------
	# 2. Rvlin rennt voraus
	# --------------------------------------

	rvlin.collision_layer = 0
	rvlin.collision_mask = 0

	var exit_target: Vector2 = (
		spawn_marker.global_position
	)

	var rvlin_distance: float = (
		rvlin.global_position.distance_to(exit_target)
	)

	var rvlin_tween := create_tween()

	rvlin_tween.tween_property(
		rvlin,
		"global_position",
		exit_target,
		maxf(
			rvlin_distance / maxf(rvlin_exit_speed, 1.0),
			0.01
		)
	).set_trans(Tween.TRANS_LINEAR)

	# --------------------------------------
	# 3. Ari folgt mit kurzem Abstand
	# --------------------------------------

	var follow_target: Vector2 = (
		exit_target + Vector2(0.0, 45.0)
	)

	var follow_distance: float = (
		ari.global_position.distance_to(follow_target)
	)

	var ari_tween := create_tween()

	ari_tween.tween_interval(follow_delay)

	ari_tween.tween_property(
		ari,
		"global_position",
		follow_target,
		maxf(
			follow_distance / maxf(ari_follow_speed, 1.0),
			0.01
		)
	).set_trans(Tween.TRANS_LINEAR)

	await rvlin_tween.finished

	if not is_inside_tree():
		return

	rvlin.hide()

	print("[STAGE 4] Rvlin disappeared.")

	await ari_tween.finished

	if not is_inside_tree():
		return

	print("[STAGE 4] Ari reached entrance.")

	# --------------------------------------
	# 4. Schwarzblende
	# --------------------------------------

	_create_blackout()

	var fade_out := create_tween()

	fade_out.tween_property(
		blackout_rect,
		"modulate:a",
		1.0,
		fade_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await fade_out.finished

	if not is_inside_tree():
		return

	print("[STAGE 4] Screen black.")

	# Drei Sekunden warten.
	# Beliebige Taste kann die Wartezeit abkuerzen.
	await _wait_in_black(blackout_seconds)

	if not is_inside_tree():
		return

	# --------------------------------------
	# 5. Dialog auf schwarzem Hintergrund
	# --------------------------------------

	original_dialogue_layer = dialogue_box.layer

	# DialogueBox ueber dem schwarzen Overlay.
	dialogue_box.layer = blackout_layer.layer + 1

	dialogue_box.start_dialogue(
		"scene1_stage4_good_friend"
	)

	await dialogue_box.writer.finished

	if not is_inside_tree():
		return

	# Einen Frame fuer den Abschluss der DialogueBox.
	await get_tree().process_frame

	if not is_inside_tree():
		return

	dialogue_box.layer = original_dialogue_layer
	original_dialogue_layer = -1

	# --------------------------------------
	# 6. Weltwechsel hinter schwarzem Bild
	# --------------------------------------

	
	# Ari erscheint am Eingang des Innenraums.
	ari.global_position = inside_spawn.global_position
	ari.velocity = Vector2.ZERO

	# Kamera schaut FEST auf den Zielpunkt.
	transition_camera.global_position = (
		inside_finish.global_position
	)

	transition_camera.offset = Vector2.ZERO
	transition_camera.position_smoothing_enabled = false

	# Kameraposition sofort uebernehmen.
	transition_camera.make_current()
	transition_camera.force_update_scroll()

	print(
		"[STAGE 4] Interior camera fixed at: ",
		transition_camera.get_screen_center_position()
	)

	print("[STAGE 4] Interior camera positioned.")

	# --------------------------------------
	# 7. Wieder einblenden
	# --------------------------------------

	var fade_in := create_tween()

	fade_in.tween_property(
		blackout_rect,
		"modulate:a",
		0.0,
		fade_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await fade_in.finished

	if not is_inside_tree():
		return

	# --------------------------------------
	# 8. Ari laeuft durch das Gebaeude
	# --------------------------------------

	# Nach der Schwarzblende:
	# 1 Sekunde warten ODER Tastendruck.
	await _wait_before_inside_walk()

	if not is_inside_tree():
		return

	# Kamera bleibt weiterhin auf dem Zielpunkt.
	transition_camera.global_position = (
		inside_finish.global_position
	)

	transition_camera.force_update_scroll()

	print("[STAGE 4] Ari walking inside.")

	var inside_distance: float = (
		ari.global_position.distance_to(
			inside_finish.global_position
		)
	)

	var inside_tween := create_tween()

	inside_tween.tween_property(
		ari,
		"global_position",
		inside_finish.global_position,
		maxf(
			inside_distance / maxf(ari_inside_speed, 1.0),
			0.01
		)
	).set_trans(Tween.TRANS_LINEAR)

	await inside_tween.finished

	if not is_inside_tree():
		return

	# --------------------------------------
	# 9. Kamera an Ari zurueckgeben
	# --------------------------------------

	var camera_tween := create_tween()

	camera_tween.tween_property(
		transition_camera,
		"global_position",
		ari.global_position,
		0.3
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

	await camera_tween.finished

	if not is_inside_tree():
		return

	
	# Erst jetzt folgt die Kamera Ari wieder.
	player_camera.enabled = true
	player_camera.make_current()
	player_camera.reset_smoothing()
	player_camera.force_update_scroll()


	if is_instance_valid(transition_camera):
		transition_camera.queue_free()
		transition_camera = null

	if is_instance_valid(blackout_layer):
		blackout_layer.queue_free()
		blackout_layer = null
		blackout_rect = null

	ari.release_movement_lock(MOVEMENT_LOCK)

	transition_running = false

	print("[STAGE 4] Interior transition completed!")


# ==========================================
# BLACKOUT
# ==========================================

func _create_blackout() -> void:
	blackout_layer = CanvasLayer.new()
	blackout_layer.name = "Stage4Blackout"
	blackout_layer.layer = 100

	add_child(blackout_layer)

	blackout_rect = ColorRect.new()
	blackout_rect.name = "BlackScreen"
	blackout_rect.color = Color.BLACK

	blackout_rect.modulate = Color(
		1.0, 1.0, 1.0, 0.0
	)

	blackout_rect.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	blackout_layer.add_child(blackout_rect)

	blackout_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


# ==========================================
# SKIPPABLE BLACK WAIT
# ==========================================

func _wait_before_inside_walk() -> void:
	inside_walk_skip_requested = false
	inside_walk_waiting = true

	var deadline: int = (
		Time.get_ticks_msec() + 1000
	)

	while (
		is_inside_tree()
		and not inside_walk_skip_requested
		and Time.get_ticks_msec() < deadline
	):
		await get_tree().process_frame

	inside_walk_waiting = false

func _wait_in_black(seconds: float) -> void:
	black_wait_skipped = false
	black_wait_active = true

	var deadline: int = (
		Time.get_ticks_msec()
		+ int(seconds * 1000.0)
	)

	while (
		is_inside_tree()
		and not black_wait_skipped
		and Time.get_ticks_msec() < deadline
	):
		await get_tree().process_frame

	black_wait_active = false



func _input(event: InputEvent) -> void:
	var key := event as InputEventKey

	if key == null:
		return

	if not key.pressed or key.echo:
		return

	# Tastendruck waehrend des Blackscreens.
	if black_wait_active:
		black_wait_skipped = true
		get_viewport().set_input_as_handled()
		return

	# Tastendruck nach dem Einblenden.
	if inside_walk_waiting:
		inside_walk_skip_requested = true
		get_viewport().set_input_as_handled()
		return



func _exit_tree() -> void:
	if (
		original_dialogue_layer >= 0
		and is_instance_valid(dialogue_box)
	):
		dialogue_box.layer = original_dialogue_layer
		original_dialogue_layer = -1

	# Sicherheitsnetz bei einem Room-Reset.
	if is_instance_valid(player_camera):
		player_camera.make_current()

	if is_instance_valid(ari):
		ari.call(
			"release_movement_lock",
			MOVEMENT_LOCK
		)
