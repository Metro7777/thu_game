class_name Stage3Director
extends Node

const Log_reunion_director = preload("res://system/game_log.gd")

signal reunion_dialogue_finished
signal ari_reached_circle
signal circle_formed


const WAIT_TIME := 4.0
const RUN_SPEED := 420.0
const RETURN_SPEED := 260.0


const APPROACH_DISTANCE := 44.0
const APPROACH_TIMEOUT := 18.0
const APPROACH_REPATH_LIMIT := 4
const APPROACH_STALL_TIME := 1.0
const APPROACH_RECOVERY_RADIUS := 4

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

	Log_reunion_director.info([
		"[STAGE 3] Reunion countdown: %.1f"
		% reunion_wait_seconds
	])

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
			Log_reunion_director.info(["[STAGE 3] Ari spotted Rvlin early!"])
			break

		elapsed += get_physics_process_delta_time()


	if not is_inside_tree():
		return

	if not is_instance_valid(ari):
		return

	if not is_instance_valid(rvlin):
		return

	Log_reunion_director.info(["[STAGE 3] Rvlin preparing return."])

	# Die zwei noch nicht gefundenen Kinder
	# warten bereits am Treffpunkt.
	_place_remaining_hiders()

	# Warten, bis die Navigation synchronisiert ist.
	await PauseClock.next_physics(get_tree())

	if not is_inside_tree():
		return

	Log_reunion_director.info(["[STAGE 3] Rvlin is returning!"])

	var reached: bool = await _approach_ari()

	if not is_inside_tree():
		return

	if not reached:
		# Stage 3 is mandatory. Never abandon it because an NPC path failed.
		Log_reunion_director.warning(["[STAGE 3] Pursuit failed; recovering reunion."])
		while dialogue_box.active or bool(room.get("inspection_running")):
			await PauseClock.next_frame(get_tree())
			if not is_inside_tree():
				return
		if not is_instance_valid(rvlin) or not is_instance_valid(ari):
			return
		_recover_reunion_position()

	Log_reunion_director.info(["[STAGE 3] Rvlin reached Ari."])

	await _show_return_dialogue()

	if not is_inside_tree():
		return

	Log_reunion_director.info(["[STAGE 3] Return dialogue completed."])

	reunion_dialogue_finished.emit()

	await _transfer_party()

	if not is_inside_tree():
		return

	Log_reunion_director.info(["[STAGE 3] Returning to finishpoint."])

	var returned: bool = await _return_to_finishpoint()

	if not is_inside_tree():
		return

	if not returned:
		# Last-resort recovery for a blocked return route. The existing circle
		# formation takes care of positioning all six NPCs afterwards.
		Log_reunion_director.warning(["[STAGE 3] Return route failed; recovering at finishpoint."])
		party_follow.pause_tracking()
		rvlin.velocity = Vector2.ZERO
		rvlin.global_position = final_point.global_position

	Log_reunion_director.info(["[STAGE 3] Finishpoint reached."])

	await _arrange_circle()

	if not is_inside_tree():
		return

	circle_ready = true

	Log_reunion_director.info(["[STAGE 3] Circle ready. Waiting for Ari."])
	circle_formed.emit()



# ==========================================
# NAVIGATION TO ARI
# ==========================================

func _approach_ari(still_valid: Callable = Callable()) -> bool:
	approach_trace.clear()
	approach_trace.append(rvlin.global_position)

	# Refresh the grid, including doors which may have changed since Stage 2.
	if not _build_path_grid():
		return false

	var path: Array[Vector2i] = []
	var path_index := 0
	var last_goal := Vector2i(999999, 999999)
	var repath_timer := 0.0
	var elapsed := 0.0
	var stalled := 0.0
	var retries := 0
	var best_distance := INF

	Log_reunion_director.info(["[RVLIN] A* pursuit started."])

	while is_inside_tree():
		await PauseClock.next_physics(get_tree())

		if not is_inside_tree():
			return false
		if still_valid.is_valid() and not bool(still_valid.call()):
			return false
		if not is_instance_valid(ari) or not is_instance_valid(rvlin):
			return false

		var delta := get_physics_process_delta_time()
		elapsed += delta

		if rvlin.global_position.distance_to(ari.global_position) <= APPROACH_DISTANCE:
			rvlin.velocity = Vector2.ZERO
			Log_reunion_director.info(["[RVLIN] Ari reached!"])
			return true

		if elapsed >= APPROACH_TIMEOUT:
			rvlin.velocity = Vector2.ZERO
			Log_reunion_director.warning(["[RVLIN] Pursuit timed out after %.1f seconds." % elapsed])
			return false

		var start := _world_to_cell(rvlin.global_position)
		var goal := _world_to_cell(ari.global_position)
		if not path_grid.is_in_boundsv(start) or not path_grid.is_in_boundsv(goal):
			rvlin.velocity = Vector2.ZERO
			Log_reunion_director.warning(["[RVLIN] Pursuit endpoint outside navigation grid."])
			return false

		repath_timer -= delta
		if path.is_empty() or path_index >= path.size() or (repath_timer <= 0.0 and goal != last_goal):
			path = _find_approach_path(start, ari.global_position)
			path_index = 1 if path.size() > 1 else 0
			last_goal = goal
			repath_timer = 0.35
			best_distance = INF
			stalled = 0.0

			if path.is_empty():
				rvlin.velocity = Vector2.ZERO
				Log_reunion_director.warning(["[RVLIN] No reachable approach cell near Ari."])
				return false

		while path_index < path.size():
			if rvlin.global_position.distance_to(_cell_to_world(path[path_index])) > 2.0:
				break
			path_index += 1
			best_distance = INF
			stalled = 0.0

		if path_index >= path.size():
			continue

		var target := _cell_to_world(path[path_index])
		var before := rvlin.global_position
		var distance := before.distance_to(target)
		# Never overshoot a waypoint at high running speed / low FPS.
		rvlin.velocity = before.direction_to(target) * minf(RUN_SPEED, distance / maxf(delta, 0.0001))
		rvlin.move_and_slide()

		var remaining := rvlin.global_position.distance_to(target)
		if remaining < best_distance - 0.25:
			best_distance = remaining
			stalled = 0.0
		else:
			stalled += delta

		if approach_trace[approach_trace.size() - 1].distance_to(rvlin.global_position) >= 1.0:
			approach_trace.append(rvlin.global_position)

		if stalled >= APPROACH_STALL_TIME:
			retries += 1
			rvlin.velocity = Vector2.ZERO
			var blocked_cell := path[path_index]
			Log_reunion_director.warning(["[RVLIN] Blocked waypoint %s; replan %d/%d." % [blocked_cell, retries, APPROACH_REPATH_LIMIT]])

			if retries >= APPROACH_REPATH_LIMIT:
				return false

			# Ignore this physically obstructed waypoint for the current search.
			if blocked_cell != _world_to_cell(rvlin.global_position):
				path_grid.set_point_solid(blocked_cell, true)
			path.clear()
			best_distance = INF
			stalled = 0.0

	return false


func _approach_candidates(world_target: Vector2) -> Array[Vector2i]:
	var center := _world_to_cell(world_target)
	var candidates: Array[Vector2i] = []

	for y in range(-APPROACH_RECOVERY_RADIUS, APPROACH_RECOVERY_RADIUS + 1):
		for x in range(-APPROACH_RECOVERY_RADIUS, APPROACH_RECOVERY_RADIUS + 1):
			var cell := center + Vector2i(x, y)
			if not path_grid.is_in_boundsv(cell) or path_grid.is_point_solid(cell):
				continue
			var distance := _cell_to_world(cell).distance_to(world_target)
			if distance > APPROACH_DISTANCE:
				continue
			# Keep the target outside Ari's own collision footprint.
			if distance < 24.0:
				continue
			candidates.append(cell)

	candidates.sort_custom(func(left: Vector2i, right: Vector2i) -> bool:
		return _cell_to_world(left).distance_squared_to(world_target) < _cell_to_world(right).distance_squared_to(world_target))
	return candidates


func _find_approach_path(start: Vector2i, world_target: Vector2) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# A real actor can stand at a tile edge even when the center is blocked.
	var start_was_solid := path_grid.is_point_solid(start)
	var candidates := _approach_candidates(world_target)
	if start_was_solid:
		path_grid.set_point_solid(start, false)

	for candidate in candidates:
		var route := path_grid.get_id_path(start, candidate)
		if not route.is_empty():
			result = route
			break

	if start_was_solid:
		path_grid.set_point_solid(start, true)
	return result


func _recover_reunion_position() -> void:
	# Rare fallback, after all real path attempts fail. Choose a free tile
	# beside Ari instead of putting Rvlin inside the hut or on top of Ari.
	_build_path_grid()
	var candidates := _approach_candidates(ari.global_position)
	var destination := final_point.global_position
	if not candidates.is_empty():
		destination = _cell_to_world(candidates[0])

	rvlin.velocity = Vector2.ZERO
	rvlin.global_position = destination
	approach_trace.clear()
	approach_trace.append(destination)
	Log_reunion_director.info(["[STAGE 3] Recovery position: ", destination])


func _build_path_grid() -> bool:
	if tiles == null or tiles.tile_set == null:
		Log_reunion_director.error(["[RVLIN] TileMapLayer missing."])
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
				path_grid.set_point_solid(cell, true)
				blocked += 1
				continue

			# Physics layer 0 of the TileSet.
			if data.get_collision_polygons_count(0) > 0:
				path_grid.set_point_solid(cell, true)
				blocked += 1

	blocked += _mark_static_obstacles(used)
	grid_ready = true

	Log_reunion_director.info(["[RVLIN] A* grid ready. Blocked cells: %d" % blocked])
	return true


func _mark_static_obstacles(used: Rect2i) -> int:
	# The hut, shed, tree and trash can are independent StaticBody2Ds.
	# TileMap collision data alone does not describe them.
	var blocked := 0
	var palms := room.get_node_or_null("Palms")
	var settings: Dictionary = original_collisions.get(rvlin, {})
	var actor_mask := int(settings.get("mask", 1))

	for child in room.find_children("*", "CollisionShape2D", true, false):
		var collider := child as CollisionShape2D
		var body := collider.get_parent() as StaticBody2D
		if body == null or collider.disabled or (body.collision_layer & actor_mask) == 0:
			continue
		# The existing search controller intentionally ignores palm collisions.
		if palms != null and palms.is_ancestor_of(collider):
			continue
		var rectangle := collider.shape as RectangleShape2D
		if rectangle == null:
			continue

		# Account for Rvlin's 16x8 foot collider, centered at (0,-4).
		var half := rectangle.size * 0.5 + Vector2(9.0, 5.0)
		var bounds := Rect2(-half, half * 2.0)
		var world_bounds := Rect2(collider.to_global(bounds.position), Vector2.ZERO)
		for corner in [Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]:
			world_bounds = world_bounds.expand(collider.to_global(corner))

		world_bounds = world_bounds.grow(10.0)
		var first := _world_to_cell(world_bounds.position)
		var last := _world_to_cell(world_bounds.end)

		for y in range(maxi(used.position.y, first.y), mini(used.end.y, last.y + 1)):
			for x in range(maxi(used.position.x, first.x), mini(used.end.x, last.x + 1)):
				var cell := Vector2i(x, y)
				if path_grid.is_point_solid(cell):
					continue
				var foot_center := _cell_to_world(cell) + Vector2(0, -4)
				if bounds.has_point(collider.to_local(foot_center)):
					path_grid.set_point_solid(cell, true)
					blocked += 1

	return blocked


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

	Log_reunion_director.info(["[STAGE 3] Party transferred to Rvlin."])


# ==========================================
# RETURN ALONG RECORDED PATH
# ==========================================

func _return_to_finishpoint() -> bool:
	# Rvlin soll seinen Hinweg exakt
	# in umgekehrter Reihenfolge ablaufen.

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

	
	# Rebuild without temporary failed-waypoint exclusions from the pursuit.
	_build_path_grid()
	var final_route := get_grid_path(
		rvlin.global_position,
		final_point.global_position
	)

	if final_route.is_empty():
		Log_reunion_director.warning([
			"[STAGE 3] No A* route from wait to final."
		])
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

	Log_reunion_director.info([
		"[STAGE 3] %d remaining hiders at finishpoint."
		% remaining_index
	])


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
		Log_reunion_director.warning([
			"[STAGE 3] Expected 6 NPCs, got %d."
			% participants.size()
		])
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
	Log_reunion_director.info(["[STAGE 3] NPC collisions restored!"])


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
		Log_reunion_director.error([
			"[STAGE 4 DEV] Expected 6 NPCs."
		])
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
	Log_reunion_director.info([
		"[STAGE 4 DEV] Circle and Ari positioned."
	])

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
	Log_reunion_director.info(["[STAGE 3] Ari joined the circle!"])
	ari_reached_circle.emit()


func _exit_tree() -> void:
	if circle_walk_active and is_instance_valid(ari):
		ari.release_movement_lock(CIRCLE_WALK_LOCK)
