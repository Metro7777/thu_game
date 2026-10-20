class_name Stage3Director
extends Node

signal reunion_dialogue_finished
signal ari_reached_circle

const WAIT_TIME := 4.0
const RUN_SPEED := 420.0
const RETURN_SPEED := 260.0

const APPROACH_DISTANCE := 44.0
const APPROACH_TIMEOUT := 18.0

const GROUP_JOIN_TIME := 1.0
const CIRCLE_TIME := 0.8
const CIRCLE_RADIUS := 55.0

const RETURN_DIALOGUE := "scene1_rvlin_return"

@onready var room: Node2D = get_parent()

@onready var actors: Node2D = (
	$"../Actors"
)

@onready var rvlin: CharacterBody2D = (
	$"../Actors/Rvlin_seeker"
)

@onready var final_point: Marker2D = (
	$"../Keypoints/final"
)

@onready var party_follow: PartyFollowController = (
	$"../PartyFollowController"
)

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

@onready var rvlin_agent: NavigationAgent2D = (
	$"../Actors/Rvlin_seeker/NavigationAgent2D"
)

var sequence_running := false

var approach_trace := PackedVector2Array()

var circle_ready := false
var circle_gap_position := Vector2.ZERO

var original_collisions: Dictionary = {}


func _ready() -> void:
	for child in actors.get_children():
		var npc := child as CharacterBody2D

		if npc == null:
			continue

		original_collisions[npc] = {
			"layer": npc.collision_layer,
			"mask": npc.collision_mask
		}


# ==========================================
# START
# ==========================================

func start_reunion() -> void:
	if sequence_running:
		return

	sequence_running = true

	print("[STAGE 3] Reunion countdown started.")

	_run_reunion()


func _run_reunion() -> void:
	await get_tree().create_timer(WAIT_TIME).timeout

	if not is_inside_tree():
		return

	if not is_instance_valid(ari):
		return

	if not is_instance_valid(rvlin):
		return

	print("[STAGE 3] Rvlin preparing return.")

	# Die zwei noch nicht gefundenen Kinder
	# warten bereits am Treffpunkt.
	_place_remaining_hiders()

	# Rvlin startet beim Treffpunkt.
	rvlin.global_position = final_point.global_position

	# Warten, bis die Navigation synchronisiert ist.
	await get_tree().physics_frame

	if not is_inside_tree():
		return

	print("[STAGE 3] Rvlin is returning!")

	var reached: bool = await _approach_ari()

	if not is_inside_tree():
		return

	if not reached:
		push_warning(
			"[STAGE 3] Rvlin could not reach Ari."
		)
		return

	print("[STAGE 3] Rvlin reached Ari.")

	await _show_return_dialogue()

	if not is_inside_tree():
		return

	print("[STAGE 3] Return dialogue completed.")

	reunion_dialogue_finished.emit()

	await _transfer_party()

	if not is_inside_tree():
		return

	print("[STAGE 3] Returning to finishpoint.")

	var returned: bool = await _return_to_finishpoint()

	if not is_inside_tree():
		return

	if not returned:
		return

	print("[STAGE 3] Finishpoint reached.")

	await _arrange_circle()

	if not is_inside_tree():
		return

	circle_ready = true

	print("[STAGE 3] Circle ready. Waiting for Ari.")


# ==========================================
# NAVIGATION TO ARI
# ==========================================

func _approach_ari() -> bool:
	approach_trace.clear()
	approach_trace.append(rvlin.global_position)

	var navigation_map: RID = rvlin_agent.get_navigation_map()

	if NavigationServer2D.map_get_iteration_id(navigation_map) == 0:
		push_warning("[STAGE 3] Navigation map not ready.")
		return false

	# Abstand, ab dem ein Wegpunkt als erreicht gilt.
	rvlin_agent.path_desired_distance = 16.0
	rvlin_agent.target_desired_distance = APPROACH_DISTANCE
	rvlin_agent.avoidance_enabled = false

	rvlin_agent.target_position = ari.global_position

	var deadline := (
		Time.get_ticks_msec()
		+ int(APPROACH_TIMEOUT * 1000.0)
	)

	var next_target_update := Time.get_ticks_msec() + 600
	var stuck_time := 0.0

	while is_inside_tree() and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame

		if not is_inside_tree():
			return false

		if not is_instance_valid(ari):
			return false

		if not is_instance_valid(rvlin):
			return false

		# Ari erreicht?
		if rvlin.global_position.distance_to(
			ari.global_position
		) <= APPROACH_DISTANCE:
			rvlin.velocity = Vector2.ZERO
			return true

		var now := Time.get_ticks_msec()

		# Aris Zielposition nur bei deutlicher
		# Bewegung und nicht in jedem Frame erneuern.
		if now >= next_target_update:
			if rvlin_agent.target_position.distance_to(
				ari.global_position
			) >= 48.0:
				rvlin_agent.target_position = ari.global_position

			next_target_update = now + 600

		# Navigation hat keinen weiteren Weg.
		if rvlin_agent.is_navigation_finished():
			rvlin.velocity = Vector2.ZERO

			push_warning(
				"[STAGE 3] Navigation ended before reaching Ari."
			)
			return false

		var target: Vector2 = (
			rvlin_agent.get_next_path_position()
		)

		var previous_position := rvlin.global_position

		rvlin.velocity = (
			rvlin.global_position.direction_to(target)
			* RUN_SPEED
		)

		rvlin.move_and_slide()

		# Prüfen, ob Rvlin tatsächlich vorwärtskommt.
		var movement := (
			previous_position.distance_to(
				rvlin.global_position
			)
		)

		if movement < 0.5:
			stuck_time += get_physics_process_delta_time()
		else:
			stuck_time = 0.0

		# Nicht endlos gegen dieselbe Wand laufen.
		if stuck_time >= 0.8:
			rvlin.velocity = Vector2.ZERO

			push_warning(
				"[STAGE 3] RVLIN STUCK! Position: %s | Next: %s"
				% [rvlin.global_position, target]
			)

			return false

		# Tatsächlich zurückgelegte Route speichern.
		if approach_trace[
			approach_trace.size() - 1
		].distance_to(rvlin.global_position) >= 1.0:
			approach_trace.append(
				rvlin.global_position
			)

	rvlin.velocity = Vector2.ZERO

	push_warning("[STAGE 3] Approach timed out.")

	return false


# ==========================================
# DIALOGUE
# ==========================================

func _show_return_dialogue() -> void:
	if dialogue_box == null:
		return

	if dialogue_box.active:
		push_warning(
			"[STAGE 3] DialogueBox already active."
		)
		return

	var screen_position := (
		get_viewport().get_canvas_transform()
		* rvlin.global_position
	)

	var screen_middle := (
		get_viewport().get_visible_rect().size.y
		/ 2.0
	)

	# Steht Rvlin unten, kommt die Box nach oben.
	dialogue_box.set_position_above(
		screen_position.y > screen_middle
	)

	dialogue_box.start_dialogue(RETURN_DIALOGUE)

	await dialogue_box.writer.finished

	if not is_inside_tree():
		return

	dialogue_box.set_position_above(false)


# ==========================================
# PARTY HANDOFF
# ==========================================

func _transfer_party() -> void:
	# Aris Begleiter kurz anhalten.
	party_follow.pause_tracking()

	var direction_behind := Vector2.RIGHT

	if approach_trace.size() >= 2:
		var last_index := approach_trace.size() - 1

		direction_behind = (
			approach_trace[last_index]
			- approach_trace[last_index - 1]
		).normalized()

	if direction_behind == Vector2.ZERO:
		direction_behind = Vector2.RIGHT

	var tween := create_tween()
	tween.set_parallel(true)

	# Alle gefundenen Kinder reihen sich
	# innerhalb einer Sekunde bei Rvlin ein.
	for i in range(party_follow.followers.size()):
		var follower := party_follow.followers[i]

		var target := (
			rvlin.global_position
			+ direction_behind
			* party_follow.spacing
			* float(i + 1)
		)

		tween.tween_property(
			follower,
			"global_position",
			target,
			GROUP_JOIN_TIME
		)

	await tween.finished

	if not is_inside_tree():
		return

	party_follow.handoff_to(
		rvlin,
		direction_behind
	)

	print("[STAGE 3] Party transferred to Rvlin.")


# ==========================================
# RETURN ALONG RECORDED PATH
# ==========================================

func _return_to_finishpoint() -> bool:
	# Rvlin soll seinen Hinweg exakt
	# in umgekehrter Reihenfolge ablaufen.

	if approach_trace.size() < 2:
		return true

	rvlin.velocity = Vector2.ZERO

	# Der Rückweg ist bereits bekannt.
	# Deshalb wird keine neue Navigation benötigt.
	for i in range(
		approach_trace.size() - 2,
		-1,
		-1
	):
		var target: Vector2 = approach_trace[i]

		while (
			is_inside_tree()
			and rvlin.global_position.distance_to(target) > 0.5
		):
			await get_tree().physics_frame

			if not is_inside_tree():
				return false

			rvlin.global_position = (
				rvlin.global_position.move_toward(
					target,
					RETURN_SPEED
					* get_physics_process_delta_time()
				)
			)

	rvlin.global_position = final_point.global_position

	return true


# ==========================================
# REMAINING HIDERS
# ==========================================

func _place_remaining_hiders() -> void:
	var remaining_index := 0

	for child in actors.get_children():
		var hider := child as CharacterBody2D

		if hider == null:
			continue

		if not String(hider.name).begins_with("Hider"):
			continue

		# Gefundene Kinder folgen noch Ari.
		if party_follow.followers.has(hider):
			continue

		# Die anderen beiden warten bei Rvlin.
		var offset := Vector2(
			-30.0 + float(remaining_index) * 60.0,
			24.0
		)

		hider.global_position = (
			final_point.global_position + offset
		)

		hider.collision_layer = 0
		hider.collision_mask = 0

		remaining_index += 1

	print(
		"[STAGE 3] %d remaining hiders at finishpoint."
		% remaining_index
	)


# ==========================================
# CIRCLE FORMATION
# ==========================================

func _arrange_circle() -> void:
	party_follow.pause_tracking()

	var participants: Array[CharacterBody2D] = [rvlin]

	for child in actors.get_children():
		var hider := child as CharacterBody2D

		if hider == null:
			continue

		if String(hider.name).begins_with("Hider"):
			participants.append(hider)

	if participants.size() != 6:
		push_warning(
			"[STAGE 3] Expected 6 NPCs, got %d."
			% participants.size()
		)
		return

	var center := final_point.global_position

	var gap_direction := (
		ari.global_position - center
	).normalized()

	if gap_direction == Vector2.ZERO:
		gap_direction = Vector2.DOWN

	# Die freie Position zeigt in Aris Richtung.
	var gap_angle := gap_direction.angle()

	circle_gap_position = (
		center
		+ gap_direction * CIRCLE_RADIUS
	)

	var tween := create_tween()
	tween.set_parallel(true)

	# Sieben Kreispositionen:
	# Eine fuer Ari und sechs fuer die NPCs.
	for i in range(participants.size()):
		var angle := (
			gap_angle
			+ TAU * float(i + 1) / 7.0
		)

		var target := (
			center
			+ Vector2.RIGHT.rotated(angle)
			* CIRCLE_RADIUS
		)

		var npc := participants[i]

		npc.collision_layer = 0
		npc.collision_mask = 0

		tween.tween_property(
			npc,
			"global_position",
			target,
			CIRCLE_TIME
		)

	await tween.finished
	
	if not is_inside_tree():
		return

	for npc in participants:
		if not is_instance_valid(npc):
			continue

		var settings: Dictionary = original_collisions.get(
			npc, {}
		)

		if settings.is_empty():
			continue

		npc.collision_layer = int(settings["layer"])
		npc.collision_mask = int(settings["mask"])

	print("[STAGE 3] NPC collisions restored!")


# ==========================================
# ARI ENTERS CIRCLE
# ==========================================

func _physics_process(_delta: float) -> void:
	if not circle_ready:
		return

	if not is_instance_valid(ari):
		return

	if (
		ari.global_position.distance_to(
			circle_gap_position
		) <= 14.0
	):
		circle_ready = false

		print("[STAGE 3] Ari joined the circle!")

		ari_reached_circle.emit()
