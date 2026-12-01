
extends Node

const Log_scene2_director = preload("res://system/game_log.gd")

signal shopping_level_changed(level: int)
signal level_four_finished

signal checkout_wait_reached


const MOTHER_SCENE: PackedScene = preload(
	"res://actors/scene_2/Mother.tscn"
)

const PRELUDE_LOCK: StringName = &"scene2_prelude"
const SHOPPING_NORTH_LIMIT := -600.0
const SHOPPING_RETURN_Y := -580.0
const NORTH_WARNING_LOCK := &"scene2_north_warning"
const LEVEL_TRANSITION_LOCK := &"scene2_level_transition"
const SHOPPING_WEST_LIMIT := -850.0
const CHECKOUT_WEST_LIMIT := 160.0
const ICE_TEA_TRIGGER_Y := -580.0

const WEST_WARNING_LOCK := &"scene2_west_warning"

const WEST_PUSH_DISTANCE := 18.0

var shopping_transition_active := false
var north_warning_active := false

@export var prelude_speed := 190.0
@export var mother_speed := 55.0
@export var normal_pause := 3.5
@export var shelf_extra_pause := 1.5
@export var axis_tolerance := 20.0

@onready var room: Node2D = get_parent() as Node2D

@onready var ice_tea_interaction := (
	room.get_node_or_null(
		"IceTeaDisplay/InteractionArea"
	) as Interactable
)

@onready var points: Node2D = room.get_node(
	"HaltPoints"
) as Node2D

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

var mother: CharacterBody2D
var checkout_rush := false
var party_follow: PartyFollowController
var original_ari_collision_layer: int = 1
var original_ari_collision_mask: int = 1
var west_warning_active := false

var shopping_items: Scene2ItemsController
var target_waypoint_id := -1
var level := 1
var completed_items := 0
var level_change_requested := false
var level_intro_played := false
var shopping_done := false

var after_shopping: Scene2AfterShopping
var mother_move_serial := 0
const MOTHER_ROUTE_STEP := 10.0
var mother_route_grid: AStarGrid2D
var checkout_started := false

var navigation := AStar2D.new()
var markers: Dictionary = {}
var current_id := -1
var previous_id := -1

var east_bonus := 0.0
var skip_next_pause := false
var started := false



func _ready() -> void:
	if is_instance_valid(ari):
		ari.connect(
			"movement_resolved",
			_on_ari_movement_resolved
		)
	if ice_tea_interaction != null:
		ice_tea_interaction.set_interaction_enabled(false)
		ice_tea_interaction.interacted.connect(
			_on_ice_tea_interacted
	)
	var main_scene := get_tree().current_scene

	if main_scene == null:
		Log_scene2_director.error(["[SCENE 2] Main scene not found."])
		return

	main_scene.connect(
		"subscene_start_requested",
		Callable(self, "_on_subscene_start_requested")
	)


	# Normaler Story-Einstieg in den Supermarkt.
	# Dev-Subscene-Resets bleiben davon ausgenommen.
	if not bool(main_scene.get("subscene_transitioning")):
		main_scene.set("active_subscene_id", "shopping")
		call_deferred("_start_scene")

func _is_subscene(id: String) -> bool:
	var main := get_tree().current_scene

	return (
		main != null
		and String(main.get("active_subscene_id")) == id
	)


func _on_ice_tea_interacted() -> void:
	if not _is_subscene("post_shopping"):
		return

	if not is_instance_valid(after_shopping):
		return

	if not checkout_started:
		return

	after_shopping.request_ice_tea_preboss()
func _on_story_shopping_finished() -> void:
	var main_scene := get_tree().current_scene

	if main_scene != null:
		main_scene.call(
			"advance_subscene_to",
			"shopping",
			"post_shopping"
	)


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	# Alte Director-Instanzen nach einem Room-Reset
	# duerfen keine Subscenes mehr starten.
	if not is_inside_tree() or is_queued_for_deletion():
		return

	match subscene_id:
		"shopping":
			Log_scene2_director.info(["[SCENE 2] Shopping subscene activated!"])
			_start_scene()

		"post_shopping":
			Log_scene2_director.info(["[SCENE 2] Post-Shopping DEV start!"])
			_start_post_shopping()






func _walk_prelude(target: Marker2D) -> bool:
	return await _walk_mother_collision_safe(target.global_position, prelude_speed)


func _build_level_graph(new_level: int) -> void:
	level = new_level

	navigation.clear()
	markers.clear()

	var level_node := points.get_node_or_null(
		"Level%d" % level
	)

	if level_node == null:
		Log_scene2_director.error(["[SCENE 2] Missing Level%d." % level])
		return

	var next_id := 1

	for child in level_node.get_children():
		var marker := child as Marker2D

		if marker == null:
			continue

		navigation.add_point(
			next_id,
			marker.global_position
		)

		markers[next_id] = marker
		next_id += 1

	# Naechste Nachbarn entlang der vier
	# Himmelsrichtungen miteinander verbinden.
	for key in markers.keys():
		var from_id: int = int(key)
		var from_marker: Marker2D = markers[from_id]

		for direction in range(4):
			var nearest_id := -1
			var nearest_distance := INF

			for other_key in markers.keys():
				var to_id: int = int(other_key)

				if to_id == from_id:
					continue

				var other: Marker2D = markers[to_id]
				var delta := (
					other.global_position
					- from_marker.global_position
				)

				var valid := false

				match direction:
					0: # Nord
						valid = (
							delta.y < -1.0
							and absf(delta.x) <= axis_tolerance
						)
					1: # Ost
						valid = (
							delta.x > 1.0
							and absf(delta.y) <= axis_tolerance
						)
					2: # Sued
						valid = (
							delta.y > 1.0
							and absf(delta.x) <= axis_tolerance
						)
					3: # West
						valid = (
							delta.x < -1.0
							and absf(delta.y) <= axis_tolerance
						)

				if not valid:
					continue

				var distance: float = delta.length()

				if distance < nearest_distance:
					nearest_distance = distance
					nearest_id = to_id

			if nearest_id < 0:
				continue

			if not navigation.are_points_connected(
				from_id,
				nearest_id
			):
				navigation.connect_points(
					from_id,
					nearest_id
				)

	Log_scene2_director.info([
		"[SCENE 2] Level %d: %d markers connected."
		% [level, markers.size()]
	])


func _find_marker_id(marker_name: String) -> int:
	for key in markers.keys():
		var id: int = int(key)
		var marker: Marker2D = markers[id]

		if marker.name == marker_name:
			return id

	return -1


func _movement_loop() -> void:
	while is_inside_tree() and not shopping_done:
		if level_change_requested:
			await _advance_level()
			continue

		var next_id := _choose_next_point()

		if next_id < 0:
			await PauseClock.next_frame(get_tree())
			continue

		var target: Marker2D = markers[next_id]

		target_waypoint_id = next_id

		var reached := await _move_mother_to(target)

		target_waypoint_id = -1

		if not is_inside_tree() or shopping_done:
			return

		# Bei Item-Abgabe wurde die Bewegung
		# vorzeitig unterbrochen.
		if level_change_requested:
			continue

		if not reached:
			await PauseClock.timer(get_tree(), 0.5).timeout
			continue

		previous_id = current_id
		current_id = next_id

		if skip_next_pause:
			skip_next_pause = false
			continue

		var at_shelf := target.name.ends_with("_s")

		if at_shelf or randf() < 0.75:
			var duration: float = normal_pause

			if at_shelf:
				duration += shelf_extra_pause

			# Unterbrechbare Wartezeit.
			var elapsed := 0.0

			while elapsed < duration:
				if shopping_done or level_change_requested:
					break

				await PauseClock.next_frame(get_tree())

				if not is_inside_tree():
					return

				elapsed += get_process_delta_time()

	Log_scene2_director.info(["[SCENE 2] Normal mother movement stopped."])

func _choose_next_point() -> int:
	if current_id < 0:
		return -1

	var connected := navigation.get_point_connections(
		current_id
	)

	if connected.is_empty():
		return -1

	var choices: Array[int] = []

	for id in connected:
		choices.append(int(id))

	# Nicht sofort umkehren, solange
	# noch andere Wege vorhanden sind.
	if choices.size() > 1:
		choices.erase(previous_id)

	var current: Marker2D = markers[current_id]
	var forward: Array[int] = []
	var west: Array[int] = []

	for id in choices:
		var marker: Marker2D = markers[id]
		var difference := (
			marker.global_position
			- current.global_position
		)

		if difference.x < -axis_tolerance:
			west.append(id)
		else:
			forward.append(id)

	# West nur, wenn keine andere Richtung bleibt.
	if not forward.is_empty():
		choices = forward
	else:
		choices = west
		skip_next_pause = true

	if choices.is_empty():
		return -1

	var weights: Array[float] = []
	var total := 0.0

	for id in choices:
		var marker: Marker2D = markers[id]
		var delta := (
			marker.global_position
			- current.global_position
		)

		var weight := 1.0

		if delta.x > axis_tolerance:
			weight = 3.0 + east_bonus
		elif level == 4 and delta.y < -1.0:
			# Level 4: Ost UND Nord priorisieren.
			weight = 3.0

		weights.append(weight)
		total += weight

	var roll := randf() * total
	var selected: int = int(choices.back())

	for i in range(choices.size()):
		roll -= weights[i]

		if roll <= 0.0:
			selected = choices[i]
			break

	var chosen_marker: Marker2D = markers[selected]
	var dx: float = (
		chosen_marker.global_position.x
		- current.global_position.x
	)

	if dx > axis_tolerance:
		east_bonus = 0.0
	else:
		# 50 Prozent zusaetzliches Gewicht fuer
		# die naechste moegliche Ostentscheidung.
		east_bonus += 0.5

	return selected



# ==========================================
# COLLISION-SAFE MOTHER MOVEMENT
# ==========================================

func _mother_segment_clear(start_position: Vector2, target: Vector2) -> bool:
	var pose := mother.global_transform
	pose.origin = start_position
	return not mother.test_move(pose, target - start_position, null, 0.08, true)


func _mother_walkable(target: Vector2) -> bool:
	return _mother_segment_clear(target, target)


func _mother_safe_marker(target: Vector2) -> Vector2:
	if _mother_walkable(target):
		return target

	# Some shelf markers sit slightly inside a collider. Use the closest
	# clear foot position without changing the authored marker graph.
	for radius in [4.0, 8.0, 12.0, 16.0, 20.0, 30.0, 40.0]:
		for direction in range(16):
			var candidate := target + Vector2.RIGHT.rotated(
				TAU * float(direction) / 16.0
			) * float(radius)
			if _mother_walkable(candidate):
				return candidate
	return target


func _build_mother_route_grid() -> void:
	var tiles := room.get_node("TileMapLayer") as TileMapLayer
	var used := tiles.get_used_rect()
	var first := tiles.to_global(tiles.map_to_local(used.position))
	var last := tiles.to_global(tiles.map_to_local(used.end - Vector2i.ONE))
	var low := Vector2i((first / MOTHER_ROUTE_STEP).floor())
	var high := Vector2i((last / MOTHER_ROUTE_STEP).ceil())

	mother_route_grid = AStarGrid2D.new()
	mother_route_grid.region = Rect2i(low, high - low + Vector2i.ONE)
	mother_route_grid.cell_size = Vector2.ONE * MOTHER_ROUTE_STEP
	mother_route_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	mother_route_grid.update()

	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			var point := Vector2(cell) * MOTHER_ROUTE_STEP
			if not _mother_walkable(point):
				mother_route_grid.set_point_solid(cell, true)


func _mother_grid_anchor(point: Vector2) -> Vector2i:
	var center := Vector2i((point / MOTHER_ROUTE_STEP).round())
	var best := center
	var best_distance := INF
	for y in range(-4, 5):
		for x in range(-4, 5):
			var cell := center + Vector2i(x, y)
			if not mother_route_grid.is_in_boundsv(cell):
				continue
			if mother_route_grid.is_point_solid(cell):
				continue
			var world_point := Vector2(cell) * MOTHER_ROUTE_STEP
			var distance := point.distance_squared_to(world_point)
			if distance < best_distance and _mother_segment_clear(point, world_point):
				best = cell
				best_distance = distance
	if best_distance == INF:
		return Vector2i(2147483647, 2147483647)
	return best


func _mother_route(target: Vector2) -> PackedVector2Array:
	var origin := mother.global_position
	if _mother_segment_clear(origin, target):
		return PackedVector2Array([target])

	if mother_route_grid == null:
		_build_mother_route_grid()

	var start_cell := _mother_grid_anchor(origin)
	var end_cell := _mother_grid_anchor(target)
	if not mother_route_grid.is_in_boundsv(start_cell) or not mother_route_grid.is_in_boundsv(end_cell):
		return PackedVector2Array()

	# Validate grid edges as swept body movements too. Thin colliders
	# can lie between two otherwise free grid points.
	for attempt in range(16):
		var raw := mother_route_grid.get_point_path(start_cell, end_cell)
		if raw.is_empty():
			return PackedVector2Array()
		raw.append(target)
		var route := PackedVector2Array()
		var cursor := origin
		var index := 0
		var invalid := false
		while index < raw.size():
			var next := raw.size() - 1
			while next >= index and not _mother_segment_clear(cursor, raw[next]):
				next -= 1
			if next < index:
				var blocked := Vector2i((raw[index] / MOTHER_ROUTE_STEP).round())
				if blocked == start_cell or blocked == end_cell or not mother_route_grid.is_in_boundsv(blocked):
					return PackedVector2Array()
				mother_route_grid.set_point_solid(blocked, true)
				invalid = true
				break
			cursor = raw[next]
			route.append(cursor)
			index = next + 1
		if not invalid:
			return route
	return PackedVector2Array()


func _walk_mother_collision_safe(target: Vector2, speed: float) -> bool:
	mother_move_serial += 1
	var serial := mother_move_serial
	await PauseClock.next_physics(get_tree())
	if not is_inside_tree() or serial != mother_move_serial or not is_instance_valid(mother):
		return false

	var safe_target := _mother_safe_marker(target)
	if not _mother_walkable(safe_target):
		Log_scene2_director.warning(["[SCENE 2] Mother target obstructed: ", target])
		return false

	# Replan if an obstruction appears after route construction.
	for attempt in range(3):
		var route := _mother_route(safe_target)
		if route.is_empty():
			break

		var blocked := false
		for waypoint in route:
			WalkingAnimator.face_actor(mother, waypoint)
			while mother.global_position.distance_to(waypoint) > 0.1:
				if serial != mother_move_serial or not is_inside_tree():
					return false
				var remaining := waypoint - mother.global_position
				var rate := speed * (6.0 if checkout_rush else 1.0)
				var motion := remaining.limit_length(rate * get_physics_process_delta_time())
				var collision := mother.move_and_collide(motion)
				if collision != null:
					# Never force the body through the obstruction.
					mother_route_grid = null
					blocked = true
					break
				await PauseClock.next_physics(get_tree())
				if not is_inside_tree() or not is_instance_valid(mother) or serial != mother_move_serial:
					return false
			if blocked:
				break

		if not blocked:
			mother.velocity = Vector2.ZERO
			return true

		await PauseClock.next_physics(get_tree())
		if not is_inside_tree() or not is_instance_valid(mother) or serial != mother_move_serial:
			return false

	mother.velocity = Vector2.ZERO
	Log_scene2_director.warning(["[SCENE 2] No collision-free route to ", target])
	return false


func _move_mother_to(
	target: Marker2D,
	speed_multiplier: float = 1.0
) -> bool:
	if not is_instance_valid(mother):
		return false
	return await _walk_mother_collision_safe(
		target.global_position,
		mother_speed * speed_multiplier
	)


func _stop_mother_movement() -> void:
	mother_move_serial += 1
	if is_instance_valid(mother):
		mother.velocity = Vector2.ZERO


# Wird nach der Abgabe eines Items aufgerufen.

func item_delivered() -> void:
	if shopping_done or level_change_requested:
		return

	completed_items += 1

	# Aktuell angesteuerten Waypoint als
	# Ausgangspunkt der neuen Route verwenden.
	if target_waypoint_id >= 0:
		previous_id = current_id
		current_id = target_waypoint_id
		target_waypoint_id = -1

	Log_scene2_director.info([
		"[SCENE 2] Items delivered: %d/4"
		% completed_items
	])

	if completed_items >= 4:
		shopping_done = true
		_stop_mother_movement()
		level_four_finished.emit()
	else:
		level_change_requested = true
		shopping_transition_active = true

		ari.request_movement_lock(
			LEVEL_TRANSITION_LOCK
		)

		_stop_mother_movement()
		
		
func _advance_level() -> void:
	var next_level := level + 1

	if next_level > 4:
		return

	var next_start := points.get_node_or_null(
		"Level%d/1" % next_level
	) as Marker2D

	if next_start == null:
		Log_scene2_director.error(["[SCENE 2] Next level start missing."])
		return

	# Mehrere _f-Marker sind alternative
	# Ausgaenge, keine sequenzielle Route.
	var best_path := PackedInt64Array()
	var best_score := INF

	for key in markers.keys():
		var finish_id: int = int(key)
		var finish: Marker2D = markers[finish_id]

		if not finish.name.ends_with("_f"):
			continue

		var connection := (
			next_start.global_position
			- finish.global_position
		)

		# _f -> naechstes Level/1
		# muss eine gerade Verbindung sein.
		if (
			absf(connection.x) > axis_tolerance
			and absf(connection.y) > axis_tolerance
		):
			continue

		var route := navigation.get_id_path(
			current_id,
			finish_id
		)

		if route.is_empty():
			continue

		var score := connection.length()

		for i in range(1, route.size()):
			score += navigation.get_point_position(
				int(route[i - 1])
			).distance_to(
				navigation.get_point_position(
					int(route[i])
				)
			)

		if score < best_score:
			best_score = score
			best_path = route

	if best_path.is_empty():
		Log_scene2_director.error([
			"[SCENE 2] No reachable _f for Level%d."
			% level
		])
		return

	shopping_transition_active = true

	ari.request_movement_lock(
		LEVEL_TRANSITION_LOCK
	)

	# Dialog 1: Reaktion auf das abgegebene Item.
	if not level_intro_played:
		await _say_shopping("scene2_level%d_intro" % next_level)
		level_intro_played = true

	if not is_inside_tree():
		return

	# Mutter uebernimmt kurzzeitig die Party.
	_begin_shopping_follow()

	# Gemeinsam zum Finishpoint laufen.
	for i in range(best_path.size()):
		var marker: Marker2D = markers[int(best_path[i])]

		if not await _move_mother_to(marker, 3.5):
			await _abort_level_route()
			return

		if not is_inside_tree():
			return

	# Gemeinsam zum Startpunkt des naechsten Levels.
	if not await _move_mother_to(next_start, 3.5):
		await _abort_level_route()
		return

	if not is_inside_tree():
		return

	# Mutter gibt die Party wieder frei.
	_end_shopping_follow()

	_build_level_graph(next_level)

	current_id = _find_marker_id("1")
	previous_id = -1
	east_bonus = 0.0

	# Zweiter Dialog inklusive neuer Item-Bubble.
	await _show_level_request(next_level)

	if not is_inside_tree():
		return

	level_change_requested = false
	level_intro_played = false

	shopping_level_changed.emit(level)

	shopping_transition_active = false

	ari.release_movement_lock(
		LEVEL_TRANSITION_LOCK
	)

	Log_scene2_director.info(["[SCENE 2] Entered Level %d." % level])
	


func _abort_level_route() -> void:
	_end_shopping_follow()
	shopping_transition_active = false
	ari.release_movement_lock(LEVEL_TRANSITION_LOCK)
	Log_scene2_director.error(["[SCENE 2] Level transition blocked; retrying safely."])
	await PauseClock.timer(get_tree(), 1.0).timeout


func _start_scene() -> void:
	if started:
		return

	started = true

	var prelude_start := (
		points.get_node_or_null("Prelude/1")
		as Marker2D
	)

	var prelude_end := (
		points.get_node_or_null("Prelude/2")
		as Marker2D
	)

	var level_start := (
		points.get_node_or_null("Level1/1")
		as Marker2D
	)

	if (
		prelude_start == null
		or prelude_end == null
		or level_start == null
		or ari == null
	):
		Log_scene2_director.error(["[SCENE 2] Required markers missing."])
		started = false
		return

	mother = MOTHER_SCENE.instantiate() as CharacterBody2D
	
	mother.collision_layer = 1
	mother.collision_mask = 1
	
	var bubble := mother.get_node_or_null(
		"ItemBubble"
	) as Node2D

	if bubble != null:
		bubble.hide()


	if mother == null:
		Log_scene2_director.error(["[SCENE 2] Mother scene invalid."])
		started = false
		return

	room.add_child(mother)
	# The child must not be able to trap the story NPC against a shelf.
	mother.add_collision_exception_with(ari)
	mother.global_position = prelude_start.global_position

	# Aris urspruengliche Kollisionswerte sichern.
	original_ari_collision_layer = ari.collision_layer
	original_ari_collision_mask = ari.collision_mask

	# Ari steht hinter der Mutter und wird gesperrt,
	# solange sie die Party anfuehrt.
	ari.request_movement_lock(PRELUDE_LOCK)
	ari.global_position = (
		prelude_start.global_position + Vector2(0, -32)
	)

	# Bereits existierendes Party-System verwenden.
	party_follow = PartyFollowController.new()
	party_follow.name = "PartyFollowController"
	room.add_child(party_follow)

	party_follow.start_tracking()

	party_follow.handoff_to(
		mother,
		ari.global_position - mother.global_position
	)

	party_follow.add_follower(ari)

	Log_scene2_director.info(["[SCENE 2] Mother leads party. Ari follows."])

	# Prelude: Mutter fuehrt Ari durch den Eingang.
	shopping_transition_active = true

	if not await _walk_prelude(prelude_end) or not await _walk_prelude(level_start):
		Log_scene2_director.error(["[SCENE 2] Prelude route blocked."])
		party_follow.stop_tracking()
		ari.collision_layer = original_ari_collision_layer
		ari.collision_mask = original_ari_collision_mask
		ari.release_movement_lock(PRELUDE_LOCK)
		return

	if not is_inside_tree():
		return

	party_follow.stop_tracking()

	# Ari.tscn verwendet standardmaessig Layer 1 / Mask 1.
	# Nicht die eventuell bereits kaputten Werte restaurieren.
	ari.collision_layer = 1
	ari.collision_mask = 1

	var ari_shape := (
		ari.get_node_or_null("CollisionShape2D")
		as CollisionShape2D
	)

	if ari_shape != null:
		ari_shape.set_deferred("disabled", false)

	Log_scene2_director.info([
		"[SCENE 2] Ari collision restored: layer=%d mask=%d"
		% [ari.collision_layer, ari.collision_mask]
	])


	party_follow.queue_free()
	party_follow = null

	# Eigentliche Einkaufsphase beginnt.
	_build_level_graph(1)
	current_id = _find_marker_id("1")

	
	shopping_items = Scene2ItemsController.new()
	shopping_items.name = "ShoppingItems"
	room.add_child(shopping_items)

	shopping_items.setup(
		room,
		mother,
		ari,
		self
	)

	
	after_shopping = Scene2AfterShopping.new()
	after_shopping.name = "AfterShopping"
	room.add_child(after_shopping)

	after_shopping.setup(
		room,
		mother,
		ari,
		self
	)
	level_four_finished.connect(
		_on_story_shopping_finished
	)
	level_four_finished.connect(
		after_shopping.start
	)
	shopping_items.delivery_pending = true

	if Stats.mother_help_refused:
		await _say_shopping("scene2_level1_intro")
	else:
		await _say_shopping("scene2_level1_intro_agreed")

	if not is_inside_tree():
		return

	await _show_level_request(1)

	if not is_inside_tree():
		return

	shopping_items.delivery_pending = false
	shopping_transition_active = false

	ari.release_movement_lock(PRELUDE_LOCK)

	Log_scene2_director.info(["[SCENE 2] Prelude complete. Shopping begins."])
	Log_scene2_director.info(["[SCENE 2] Ari locks: ", ari.movement_locks])

	_movement_loop()

func begin_checkout_route() -> void:
	if checkout_started:
		return

	checkout_started = true
	_run_checkout_route()


func _run_checkout_route() -> void:
	var checkout := room.get_node_or_null("Checkout")

	if checkout == null:
		Log_scene2_director.error(["[SCENE 2] Checkout node missing."])
		checkout_started = false
		return

	var checkout_1 := (
		checkout.get_node_or_null("1") as Marker2D
	)

	var checkout_2 := (
		checkout.get_node_or_null("2") as Marker2D
	)

	var checkout_3 := (
		checkout.get_node_or_null("3") as Marker2D
	)

	if (
		checkout_1 == null
		or checkout_2 == null
		or checkout_3 == null
	):
		Log_scene2_director.error(["[SCENE 2] Checkout markers 1-3 missing."])
		checkout_started = false
		return

	if current_id < 0:
		Log_scene2_director.error(["[SCENE 2] Invalid current Level 4 marker."])
		checkout_started = false
		return

	# Besten erreichbaren Level-4-Finish-Marker finden.
	var best_route := PackedInt64Array()
	var best_distance: float = INF

	for key in markers.keys():
		var finish_id: int = int(key)
		var finish: Marker2D = markers[finish_id]

		if not finish.name.ends_with("_f"):
			continue

		# Finish -> Checkout/1 muss eine gerade
		# Verbindung in X- oder Y-Richtung haben.
		var connection := (
			checkout_1.global_position
			- finish.global_position
		)

		if (
			absf(connection.x) > axis_tolerance
			and absf(connection.y) > axis_tolerance
		):
			continue

		var route: PackedInt64Array = (
			navigation.get_id_path(current_id, finish_id)
		)

		if route.is_empty():
			continue

		var distance: float = (
			mother.global_position.distance_to(
				navigation.get_point_position(
					int(route[0])
				)
			)
		)

		for i in range(1, route.size()):
			var from_position := (
				navigation.get_point_position(
					int(route[i - 1])
				)
			)

			var to_position := (
				navigation.get_point_position(
					int(route[i])
				)
			)

			distance += from_position.distance_to(
				to_position
			)

		distance += connection.length()

		if distance < best_distance:
			best_distance = distance
			best_route = route

	if best_route.is_empty():
		Log_scene2_director.error([
			"[SCENE 2] No reachable Level 4 finish."
		])
		checkout_started = false
		return

	Log_scene2_director.info(["[SCENE 2] Mother heading to checkout."])

	# Vom aktuellen Level zum Finishpoint.
	for id in best_route:
		var marker: Marker2D = markers[int(id)]

		if not await _move_mother_to(marker):
			checkout_started = false
			return

		if not is_inside_tree():
			return

	# Feste Route: 1 -> 2 -> 3.
	if not await _move_mother_to(checkout_1, 1.25):
		checkout_started = false
		return

	if not is_inside_tree():
		return

	if not await _move_mother_to(checkout_2, 1.25):
		checkout_started = false
		return

	if not is_inside_tree():
		return

	if not await _move_mother_to(checkout_3, 1.25):
		checkout_started = false
		return

	if not is_inside_tree():
		return

	# Hier bleibt Mutter in der Kassenschlange stehen.
	Log_scene2_director.info(["[SCENE 2] Mother waiting at Checkout/3."])

	checkout_wait_reached.emit()
	
func rush_to_checkout() -> void:
	checkout_rush = true
	begin_checkout_route()
	
func _say_shopping(dialogue_id: String) -> void:
	var box := (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	if box == null:
		Log_scene2_director.error(["[SHOPPING] DialogueBox missing."])
		return

	while box.active:
		await PauseClock.next_frame(get_tree())

		if not is_inside_tree():
			return

	box.set_interacting_actor(mother)
	box.start_dialogue(dialogue_id)

	if not box.active:
		Log_scene2_director.error([
			"[SHOPPING] Dialogue failed: " + dialogue_id
		])
		return

	while box.active:
		await PauseClock.next_frame(get_tree())

		if not is_inside_tree():
			return

	Log_scene2_director.info(["[SHOPPING] Dialogue finished: " + dialogue_id])


func _show_level_request(target_level: int) -> void:
	shopping_items.show_story_request(
		target_level - 1
	)

	await _say_shopping(
		"scene2_level%d_request" % target_level
	)

	if not is_inside_tree():
		return

	shopping_items.finish_story_request(
		target_level - 1
	)

func _begin_shopping_follow() -> void:
	if is_instance_valid(party_follow):
		return

	ari.request_movement_lock(
		LEVEL_TRANSITION_LOCK
	)

	party_follow = PartyFollowController.new()
	party_follow.name = "ShoppingPartyFollow"

	room.add_child(party_follow)

	party_follow.start_tracking()

	party_follow.handoff_to(
		mother,
		ari.global_position - mother.global_position
	)

	party_follow.add_follower(ari)


func _end_shopping_follow() -> void:
	if is_instance_valid(party_follow):
		party_follow.stop_tracking()
		party_follow.queue_free()
		party_follow = null

	ari.collision_layer = 1
	ari.collision_mask = 1

	var ari_shape := (
		ari.get_node_or_null("CollisionShape2D")
		as CollisionShape2D
	)

	if ari_shape != null:
		ari_shape.set_deferred("disabled", false)

func _start_post_shopping() -> void:
	if started:
		return

	# Start direkt am Ende von Level 4.
	var start_marker := (
		points.get_node_or_null("Level4/10_f")
		as Marker2D
	)

	if start_marker == null or not is_instance_valid(ari):
		Log_scene2_director.error(["[SCENE 2] Post-Shopping start missing."])
		return

	_build_level_graph(4)
	current_id = _find_marker_id("10_f")

	if current_id < 0:
		Log_scene2_director.error(["[SCENE 2] Finish marker not in graph."])
		return

	mother = MOTHER_SCENE.instantiate() as CharacterBody2D

	if mother == null:
		Log_scene2_director.error(["[SCENE 2] Mother scene invalid."])
		return

	started = true
	completed_items = 4
	shopping_done = true
	level_change_requested = false
	previous_id = -1

	room.add_child(mother)
	mother.add_collision_exception_with(ari)
	mother.global_position = start_marker.global_position
	mother.collision_layer = 1
	mother.collision_mask = 1

	# Ari steht bereits neben Mutter.
	ari.global_position = (
		start_marker.global_position + Vector2(-32, 0)
	)

	ari.collision_layer = 1
	ari.collision_mask = 1

	
	after_shopping = Scene2AfterShopping.new()
	after_shopping.name = "AfterShopping"

	# ZUERST in den SceneTree haengen.
	room.add_child(after_shopping)

	# ERST DANACH setup() aufrufen.
	after_shopping.setup(
		room,
		mother,
		ari,
		self
	)

	Log_scene2_director.info(["[SCENE 2] Shopping skipped. Starting story."])

	
	after_shopping.start(true)

func _process(_delta: float) -> void:
	var box := (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	if box == null:
		return

	# Eistee nur während Post-Shopping interaktiv.
	if is_instance_valid(ice_tea_interaction):
		var enabled := false

		if is_instance_valid(after_shopping):
			enabled = (
				_is_subscene("post_shopping")
				and checkout_started
				and not box.active
				and not after_shopping.ice_tea_trigger_requested
				and not after_shopping.pre_bossfight_started
			)

		ice_tea_interaction.set_interaction_enabled(enabled)

	# Nördliche Shopping-Grenze.
	if not _is_subscene("shopping"):
		return
	if shopping_transition_active:
		return

	if not is_instance_valid(shopping_items):
		return

	if (
		shopping_done
		or north_warning_active
		or west_warning_active
	):
		return

	if box.active or not is_instance_valid(ari):
		return

	if room.to_local(ari.global_position).y <= SHOPPING_NORTH_LIMIT:
		_run_north_warning(box)
# ==========================================
# WESTERN MOVEMENT RESTRICTIONS
# ==========================================

func _on_ari_movement_resolved() -> void:
	if west_warning_active or north_warning_active:
		return

	if shopping_transition_active:
		return

	if not is_instance_valid(ari):
		return

	var box := (
		get_tree().get_first_node_in_group(
			"dialogue_box"
		) as DialogueBox
	)

	if box == null or box.active:
		return

	var local_position := room.to_local(
		ari.global_position
	)

	# ---------- SHOPPING LEVEL 1-4 ----------

	if _is_subscene("shopping"):
		if not is_instance_valid(shopping_items):
			return

		if shopping_done:
			return

		if local_position.x < SHOPPING_WEST_LIMIT:
			_run_west_warning(
				box,
				SHOPPING_WEST_LIMIT,
				"scene2_west_warning"
			)

		return

	# ---------- AFTER SHOPPING ----------

	if not _is_subscene("post_shopping"):
		return

	if not is_instance_valid(after_shopping):
		return

	if not after_shopping.post_shopping_intro_finished:
		return

	if (
		after_shopping.pre_bossfight_started
		or after_shopping.ice_tea_trigger_requested
	):
		return

	if local_position.x >= CHECKOUT_WEST_LIMIT:
		return

	# Oberhalb von Y -580 entdeckt Ari den Eistee.

	if local_position.y < ICE_TEA_TRIGGER_Y:
		_run_west_warning(
			box,
			CHECKOUT_WEST_LIMIT,
			"scene2_ice_tea_discovery",
			true
		)
	else:
		_run_west_warning(
			box,
			CHECKOUT_WEST_LIMIT,
			"scene2_checkout_warning"
		)


func _run_west_warning(
	box: DialogueBox,
	limit: float,
	dialogue_id: String,
	discover_ice_tea: bool = false
) -> void:
	west_warning_active = true

	ari.request_movement_lock(
		WEST_WARNING_LOCK
	)

	# Ari darf die Grenze nicht überschreiten.

	var target := room.to_local(
		ari.global_position
	)

	target.x = limit

	ari.global_position = room.to_global(target)
	ari.velocity = Vector2.ZERO

	# Ari stößt sich nach rechts zurück.
	# Kollisionen bleiben dabei aktiv.

	WalkingAnimator.face_actor(
		ari,
		ari.global_position + Vector2.RIGHT
	)

	for i in range(6):
		await PauseClock.next_physics(get_tree())

		if not is_inside_tree():
			return

		if not is_instance_valid(ari):
			return

		var motion := room.to_global(
			Vector2(WEST_PUSH_DISTANCE / 6.0, 0)
		) - room.global_position

		if ari.move_and_collide(motion) != null:
			break

	# Eistee verwendet die gemeinsame
	# Discovery-Sequenz.

	if discover_ice_tea:
		west_warning_active = false

		if is_instance_valid(after_shopping):
			after_shopping.request_ice_tea_preboss()

		ari.release_movement_lock(
			WEST_WARNING_LOCK
		)

		return

	# Normaler Begrenzungsdialog.

	box.set_interacting_actor(null)
	box.start_dialogue(dialogue_id)

	if box.active:
		await box.writer.finished

	if not is_inside_tree():
		return

	ari.release_movement_lock(
		WEST_WARNING_LOCK
	)

	west_warning_active = false
	
func _run_north_warning(box: DialogueBox) -> void:
	north_warning_active = true

	ari.request_movement_lock(NORTH_WARNING_LOCK)

	box.start_dialogue("scene2_north_warning")

	await box.writer.finished
	await PauseClock.next_frame(get_tree())

	if not is_inside_tree() or not is_instance_valid(ari):
		return

	var target := room.to_local(ari.global_position)
	target.y = SHOPPING_RETURN_Y

	var tween := create_tween()

	tween.tween_property(
		ari,
		"global_position",
		room.to_global(target),
		0.65
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	await tween.finished

	ari.release_movement_lock(NORTH_WARNING_LOCK)

	north_warning_active = false


func _exit_tree() -> void:
	if is_instance_valid(ari):
		ari.release_movement_lock(
			WEST_WARNING_LOCK
		)
		ari.release_movement_lock(NORTH_WARNING_LOCK)
	var main_scene := get_tree().current_scene

	if main_scene == null:
		return

	var callback := Callable(
		self,
		"_on_subscene_start_requested"
	)

	if main_scene.is_connected(
		"subscene_start_requested",
		callback
	):
		main_scene.disconnect(
			"subscene_start_requested",
			callback
		)
	if is_instance_valid(ari):
		ari.release_movement_lock(LEVEL_TRANSITION_LOCK)
		ari.release_movement_lock(PRELUDE_LOCK)

		if is_instance_valid(party_follow):
			party_follow.stop_tracking()
			ari.collision_layer = 1
			ari.collision_mask = 1

			var shape := ari.get_node_or_null(
				"CollisionShape2D"
			) as CollisionShape2D

			if shape != null:
				shape.set_deferred("disabled", false)
