class_name Stage3Director
extends Node

signal reunion_dialogue_finished
signal ari_reached_circle
signal circle_formed


const WAIT_TIME := 4.0
const RUN_SPEED := 420.0
const RETURN_SPEED := 260.0


const APPROACH_DISTANCE := 44.0
const APPROACH_TIMEOUT := 18.0

const GROUP_JOIN_TIME := 1.0
const CIRCLE_TIME := 0.8
const CIRCLE_RADIUS := 55.0
const CIRCLE_ENTRY_Y := -180.0
const CIRCLE_ENTRY_MAX_X := 360.0
const CIRCLE_WALK_LOCK := &"reunion_circle"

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

@onready var tiles: TileMapLayer = $"../TileMapLayer"


var reunion_wait_seconds := WAIT_TIME

var path_grid: AStarGrid2D = AStarGrid2D.new()
var grid_ready := false

var sequence_running := false

var approach_trace := PackedVector2Array()

var circle_ready := false
var circle_walk_active := false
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

func skip_reunion_wait() -> void:
	if not sequence_running:
		return

	reunion_wait_seconds = 0.0


func start_reunion(wait_seconds: float = WAIT_TIME) -> void:
	if sequence_running:
		return

	reunion_wait_seconds = wait_seconds
	sequence_running = true

	print(
		"[STAGE 3] Reunion countdown: %.1f"
		% reunion_wait_seconds
	)

	_run_reunion()



func _run_reunion() -> void:
	
	var elapsed := 0.0

	while elapsed < reunion_wait_seconds:
		await PauseClock.next_physics(get_tree())

		if not is_inside_tree():
			return

		var screen_position: Vector2 = (
			get_viewport().get_canvas_transform()
			* rvlin.global_position
		)

		var viewport_size := (
			get_viewport().get_visible_rect().size
		)

		var visible_now := (
			rvlin.visible
			and screen_position.x >= 0.0
			and screen_position.y >= 0.0
			and screen_position.x <= viewport_size.x
			and screen_position.y <= viewport_size.y
		)

		if visible_now:
			print("[STAGE 3] Ari spotted Rvlin early!")
			break

		elapsed += get_physics_process_delta_time()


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

	# Warten, bis die Navigation synchronisiert ist.
	await PauseClock.next_physics(get_tree())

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
	circle_formed.emit()



# ==========================================
# NAVIGATION TO ARI
# ==========================================

func _approach_ari(
	still_valid: Callable = Callable()
) -> bool:
	approach_trace.clear()
	approach_trace.append(rvlin.global_position)

	if not grid_ready:
		if not _build_path_grid():
			return false

	var path: Array[Vector2i] = []
	var path_index := 0
	var last_goal := Vector2i(999999, 999999)

	var repath_timer := 0.0
	var stuck_timer := 0.0

	print("[RVLIN] A* pursuit started.")

	while is_inside_tree():
		await PauseClock.next_physics(get_tree())

		if still_valid.is_valid():
			if not bool(still_valid.call()):
				return false

		if not is_inside_tree():
			return false

		if not is_instance_valid(ari):
			return false

		if not is_instance_valid(rvlin):
			return false

		var delta := get_physics_process_delta_time()

		# Ari gefunden.
		if rvlin.global_position.distance_to(
			ari.global_position
		) <= APPROACH_DISTANCE:
			rvlin.velocity = Vector2.ZERO
			print("[RVLIN] Ari reached!")
			return true

		var start := _world_to_cell(rvlin.global_position)
		var goal := _world_to_cell(ari.global_position)

		if not path_grid.is_in_boundsv(start):
			push_warning("[RVLIN] Rvlin outside A* grid.")
			return false

		if not path_grid.is_in_boundsv(goal):
			push_warning("[RVLIN] Ari outside A* grid.")
			return false

		if path_grid.is_point_solid(start):
			push_warning("[RVLIN] Rvlin inside blocked cell.")
			return false

		if path_grid.is_point_solid(goal):
			push_warning("[RVLIN] Ari inside blocked cell.")
			return false

		repath_timer -= delta

		var goal_movement: int = (
			absi(goal.x - last_goal.x)
			+ absi(goal.y - last_goal.y)
		)

		# Nur bei Bedarf neu berechnen:
		# - Kein Weg vorhanden
		# - Weg abgeschlossen
		# - Ari hat sich deutlich bewegt
		if (
			path.is_empty()
			or path_index >= path.size()
			or (
				repath_timer <= 0.0
				and goal_movement >= 2
			)
		):
			path = path_grid.get_id_path(start, goal)

			if path.is_empty():
				push_warning("[RVLIN] No A* path to Ari.")
				return false

			# Startzelle ueberspringen.
			path_index = 1 if path.size() > 1 else 0

			last_goal = goal
			repath_timer = 0.5

		# Bereits erreichte Wegpunkte ueberspringen.
		while path_index < path.size():
			var point := _cell_to_world(path[path_index])

			if rvlin.global_position.distance_to(point) > 9.0:
				break

			path_index += 1

		if path_index >= path.size():
			continue

		var target := _cell_to_world(path[path_index])
		var previous := rvlin.global_position

		rvlin.velocity = (
			rvlin.global_position.direction_to(target)
			* RUN_SPEED
		)

		rvlin.move_and_slide()

		# Nur zur Fehlerdiagnose.
		var movement := previous.distance_to(
			rvlin.global_position
		)

		if movement < 0.5:
			stuck_timer += delta
		else:
			stuck_timer = 0.0

		if stuck_timer >= 1.0:
			rvlin.velocity = Vector2.ZERO

			push_warning(
				"[RVLIN] Grid/path collision mismatch. "
				+ "Position: %s Target: %s"
				% [rvlin.global_position, target]
			)
			return false

		# Tatsächlich gelaufenen Weg speichern.
		if approach_trace[
			approach_trace.size() - 1
		].distance_to(rvlin.global_position) >= 1.0:
			approach_trace.append(
				rvlin.global_position
			)

	rvlin.velocity = Vector2.ZERO
	return false


func _build_path_grid() -> bool:
	if tiles == null or tiles.tile_set == null:
		push_error("[RVLIN] TileMapLayer missing.")
		return false

	var used: Rect2i = tiles.get_used_rect()

	if used.size.x <= 0 or used.size.y <= 0:
		return false

	path_grid.region = used
	path_grid.cell_size = Vector2(tiles.tile_set.tile_size)
	path_grid.diagonal_mode = (
		AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	)
	path_grid.update()

	var blocked := 0

	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var cell := Vector2i(x, y)
			var data: TileData = tiles.get_cell_tile_data(cell)

			if data == null:
				continue

			# Physics-Layer 0 deiner TileSet-Ressource.
			if data.get_collision_polygons_count(0) > 0:
				path_grid.set_point_solid(cell, true)
				blocked += 1

	grid_ready = true

	print("[RVLIN] A* grid ready. Blocked cells: %d" % blocked)
	return true


func _world_to_cell(world_position: Vector2) -> Vector2i:
	return tiles.local_to_map(
		tiles.to_local(world_position)
	)



func get_grid_path(
	from_position: Vector2,
	to_position: Vector2
) -> PackedVector2Array:
	var result := PackedVector2Array()

	if not grid_ready:
		if not _build_path_grid():
			return result

	var start := _world_to_cell(from_position)
	var goal := _world_to_cell(to_position)

	if not path_grid.is_in_boundsv(start):
		return result

	if not path_grid.is_in_boundsv(goal):
		return result

	if path_grid.is_point_solid(start):
		return result

	if path_grid.is_point_solid(goal):
		return result

	var cell_path: Array[Vector2i] = (
		path_grid.get_id_path(start, goal)
	)

	for cell in cell_path:
		result.append(_cell_to_world(cell))

	return result



func _cell_to_world(cell: Vector2i) -> Vector2:
	return tiles.to_global(
		tiles.map_to_local(cell)
	)


func _rvlin_has_line_of_sight() -> bool:
	if not is_instance_valid(ari) or not is_instance_valid(rvlin):
		return false

	var excluded: Array[RID] = [
		rvlin.get_rid(),
		ari.get_rid()
	]

	var ray := PhysicsRayQueryParameters2D.create(
		rvlin.global_position,
		ari.global_position,
		rvlin.collision_mask,
		excluded
	)

	var hit: Dictionary = (
		rvlin.get_world_2d()
		.direct_space_state
		.intersect_ray(ray)
	)

	return hit.is_empty()


# ==========================================
# DIALOGUE
# ==========================================

func _show_return_dialogue() -> void:
	if dialogue_box == null:
		return

	# Laufende Versteckdialoge abschliessen lassen.
	await PauseClock.next_frame(get_tree())

	while (
		dialogue_box.active
		or bool(get_parent().get("inspection_running"))
	):
		await PauseClock.next_frame(get_tree())

		if not is_inside_tree():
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
	WalkingAnimator.face_actor(
		rvlin,
		ari.global_position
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
			await PauseClock.next_physics(get_tree())

			if not is_inside_tree():
				return false

			rvlin.global_position = (
				rvlin.global_position.move_toward(
					target,
					RETURN_SPEED
					* get_physics_process_delta_time()
				)
			)

	
	var final_route := get_grid_path(
		rvlin.global_position,
		final_point.global_position
	)

	if final_route.is_empty():
		push_warning(
			"[STAGE 3] No A* route from wait to final."
		)
		return false

	for i in range(1, final_route.size()):
		var target: Vector2 = final_route[i]

		while (
			is_inside_tree()
			and rvlin.global_position.distance_to(target) > 6.0
		):
			await PauseClock.next_physics(get_tree())

			if not is_inside_tree():
				return false

			rvlin.global_position = (
				rvlin.global_position.move_toward(
					target,
					RETURN_SPEED
					* get_physics_process_delta_time()
				)
			)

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
		hider.show()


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

	for npc in participants:
		WalkingAnimator.face_actor(npc, center)
	print("[STAGE 3] NPC collisions restored!")


func snap_circle_for_dev() -> bool:
	if not GameConfig.dev_mode:
		return false

	if not is_instance_valid(ari):
		return false

	if not is_instance_valid(rvlin):
		return false

	var participants: Array[CharacterBody2D] = [rvlin]

	for child in actors.get_children():
		var hider := child as CharacterBody2D

		if hider == null:
			continue

		if String(hider.name).begins_with("Hider"):
			participants.append(hider)

	if participants.size() != 6:
		push_error(
			"[STAGE 4 DEV] Expected 6 NPCs."
		)
		return false

	party_follow.stop_tracking()
	circle_ready = false

	var center := final_point.global_position
	var gap_direction := Vector2.DOWN
	var gap_angle := gap_direction.angle()

	circle_gap_position = (
		center + gap_direction * CIRCLE_RADIUS
	)

	ari.global_position = circle_gap_position
	ari.velocity = Vector2.ZERO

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
		npc.velocity = Vector2.ZERO
		npc.global_position = target
		npc.show()
		WalkingAnimator.face_actor(npc, center)

	WalkingAnimator.face_actor(ari, center)
	print(
		"[STAGE 4 DEV] Circle and Ari positioned."
	)

	return true

# ==========================================
# ARI ENTERS CIRCLE
# ==========================================

func _physics_process(_delta: float) -> void:
	if not circle_ready or circle_walk_active:
		return

	if not is_instance_valid(ari):
		return

	var point := ari.global_position
	if (point.y < CIRCLE_ENTRY_Y and point.x <= CIRCLE_ENTRY_MAX_X
		or point.distance_to(circle_gap_position) <= 14.0):
		_walk_ari_into_circle()


func _walk_ari_into_circle() -> void:
	circle_ready = false
	circle_walk_active = true
	ari.request_movement_lock(CIRCLE_WALK_LOCK)

	# Reuse the reunion navigation grid, then align to the exact gap.
	var route := get_grid_path(ari.global_position, circle_gap_position)
	var walk := create_tween()
	walk.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var previous := ari.global_position

	for i in range(1, route.size()):
		var point := route[i]
		walk.tween_property(ari, "global_position", point,
			maxf(previous.distance_to(point) / 180.0, 0.01))
		previous = point

	walk.tween_property(ari, "global_position", circle_gap_position,
		maxf(previous.distance_to(circle_gap_position) / 180.0, 0.01))
	await walk.finished

	if not is_instance_valid(ari) or not is_inside_tree():
		return

	ari.global_position = circle_gap_position
	circle_walk_active = false
	WalkingAnimator.face_actor(ari, final_point.global_position)
	ari.release_movement_lock(CIRCLE_WALK_LOCK)
	print("[STAGE 3] Ari joined the circle!")
	ari_reached_circle.emit()


func _exit_tree() -> void:
	if circle_walk_active and is_instance_valid(ari):
		ari.release_movement_lock(CIRCLE_WALK_LOCK)
