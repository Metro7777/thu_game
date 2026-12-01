
class_name PlayerRecovery
extends Node

const Log_player_recovery = preload("res://system/game_log.gd")


# ==========================================
# SIGNALS / CONFIGURATION
# ==========================================

signal finished(message: String)

const SEARCH_RADIUS := 160
const SEARCH_STEP := 4

const DIRECTIONS := [
	Vector2.UP,
	Vector2.DOWN,
	Vector2.LEFT,
	Vector2.RIGHT
]


# ==========================================
# STATE
# ==========================================

var pending := false

var ari: CharacterBody2D
var room: Node2D

var body_shape: CollisionShape2D

var tile_layers: Array[TileMapLayer] = []


# ==========================================
# REQUEST
# ==========================================

func request_check() -> void:
	pending = true


func _physics_process(_delta: float) -> void:
	if not pending:
		return

	pending = false

	_check_player()


# ==========================================
# PLAYER CHECK
# ==========================================

func _check_player() -> void:
	ari = (
		get_tree().get_first_node_in_group("player")
		as CharacterBody2D
	)

	var loader := (
		get_tree().get_first_node_in_group("level_loader")
	)

	if not is_instance_valid(ari) or loader == null:
		finished.emit("Momentan gibt es nichts zu tun.")
		return

	room = loader.get("current_room") as Node2D

	if not is_instance_valid(room):
		finished.emit("Folge der aktuellen Sequenz.")
		return

	if room.name in ["room_0_0", "room_0_1"]:
		finished.emit(_get_dev_room_hint())
		return

	# Story-Locks niemals einfach entfernen.

	var locks: Dictionary = ari.get("movement_locks")

	if not locks.is_empty():
		finished.emit(
			"Ari befindet sich in einer laufenden Sequenz."
		)
		return

	body_shape = (
		ari.get_node_or_null("CollisionShape2D")
		as CollisionShape2D
	)

	if (
		body_shape == null
		or body_shape.shape == null
		or body_shape.disabled
	):
		finished.emit(
			"Aris Position konnte nicht sicher geprüft werden."
		)
		return

	_collect_tile_layers()

	if tile_layers.is_empty():
		finished.emit(_get_story_hint())
		return

	var origin := ari.global_position

	if (
		_is_position_free(origin)
		and _can_move_from(origin)
	):
		finished.emit(_get_story_hint())
		return

	# ---------- ARI IS STUCK ----------

	var destination := _find_nearest_free_position(
		origin
	)

	if destination == Vector2.INF:
		finished.emit(
			"Keine sichere Position in der Nähe gefunden."
		)
		return

	ari.velocity = Vector2.ZERO
	ari.global_position = destination.round()

	Log_player_recovery.info([
		"[RECOVERY] Ari moved from ",
		origin,
		" to ",
		ari.global_position
	])

	finished.emit(
		"Ari wurde an eine freie Position versetzt."
	)


# ==========================================
# TILE VALIDATION
# ==========================================

func _collect_tile_layers() -> void:
	tile_layers.clear()

	for node in room.find_children(
		"*",
		"TileMapLayer",
		true,
		false
	):
		var layer := node as TileMapLayer

		if layer != null and layer.enabled:
			tile_layers.append(layer)


func _has_tile_at(point: Vector2) -> bool:
	for layer in tile_layers:
		var cell := layer.local_to_map(
			layer.to_local(point)
		)

		if layer.get_cell_source_id(cell) != -1:
			return true

	return false


# ==========================================
# STORY BOUNDARIES
# ==========================================

func _is_story_position_allowed(
	point: Vector2
) -> bool:
	# Bestehende Camera-Bounds respektieren.

	if bool(ari.get("screen_bounds_enabled")):
		var bounds: Rect2 = ari.get("screen_bounds")

		if not bounds.has_point(point):
			return false

	# Supermarkt-Begrenzungen.

	if String(room.name) == "room_2_0":
		var main := get_tree().current_scene

		if main != null:
			var subscene := String(
				main.get("active_subscene_id")
			)

			var local_point := room.to_local(point)

			if subscene == "shopping":
				if local_point.x < -850.0:
					return false

				if local_point.y <= -600.0:
					return false

			elif subscene == "post_shopping":
				if local_point.x < 160.0:
					return false

	return true


# ==========================================
# COLLISION VALIDATION
# ==========================================

func _is_position_free(point: Vector2) -> bool:
	if not _has_tile_at(point):
		return false

	if not _is_story_position_allowed(point):
		return false

	var query := PhysicsShapeQueryParameters2D.new()

	query.shape = body_shape.shape

	var shape_transform := body_shape.global_transform

	shape_transform.origin += (
		point - ari.global_position
	)

	query.transform = shape_transform
	query.collision_mask = ari.collision_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [ari.get_rid()]

	var space := ari.get_world_2d().direct_space_state

	return space.intersect_shape(
		query,
		1
	).is_empty()


func _can_move_from(point: Vector2) -> bool:
	var transform := ari.global_transform
	transform.origin = point

	for direction in DIRECTIONS:
		var motion: Vector2 = direction * 4.0

		if not _is_story_position_allowed(
			point + motion
		):
			continue

		if not _has_tile_at(point + motion):
			continue

		if not ari.test_move(transform, motion):
			return true

	return false


# ==========================================
# NEAREST SAFE POSITION
# ==========================================

func _find_nearest_free_position(
	origin: Vector2
) -> Vector2:
	var best := Vector2.INF
	var best_distance := INF

	for y in range(
		-SEARCH_RADIUS,
		SEARCH_RADIUS + 1,
		SEARCH_STEP
	):
		for x in range(
			-SEARCH_RADIUS,
			SEARCH_RADIUS + 1,
			SEARCH_STEP
		):
			var offset := Vector2(x, y)
			var distance := offset.length_squared()

			if distance >= best_distance:
				continue

			if distance > SEARCH_RADIUS * SEARCH_RADIUS:
				continue

			var candidate := (origin + offset).round()

			if not _is_position_free(candidate):
				continue

			if not _can_move_from(candidate):
				continue

			best = candidate
			best_distance = distance

	return best


# ==========================================
# STORY HINTS
# ==========================================


func _get_dev_room_hint() -> String:
	if GameConfig.dev_mode:
		return (
			"Du bist literally der Dev, wieso fragst du mich bro... "
			+ "Oder bist du gar nicht der Dev?!"
		)

	return (
		"W-Wie bist du hier überhaupt hergekommen, wtf?! "
		+ "I guess restarte dein Spiel oder so?"
	)


func _get_story_hint() -> String:
	var main := get_tree().current_scene

	if main == null:
		return "Folge der aktuellen Handlung."

	var subscene := String(
		main.get("active_subscene_id")
	)

	match subscene:
		"hide_and_seek":
			return _get_hide_and_seek_hint()

		"tv_scene":
			return "Gehe zu den anderen Kindern und folge der Handlung im Kindergarten."

		"shopping":
			var shopping := (
				room.get_node_or_null("ShoppingItems")
				as Scene2ItemsController
			)

			if is_instance_valid(shopping):
				return shopping.get_shopping_hint()

			return "Folge deiner Mutter."

		"post_shopping":
			return "Gehe in Richtung Kasse und sieh dich dort um."

		"vacuum_first":
			return "Sauge den Staub in der Wohnung auf."

		"electronics_story":
			return "Untersuche die elektronischen Geräte in der Wohnung."

		"vacuum_second":
			return "Sauge den Staub auf und kehre anschliessend zurück."

		"father_final":
			return "Folge der aktuellen Handlung zuhause."

		"bye_home":
			return "Verlasse dein Zuhause und finde den Weg zum Bahnhof."

		"station":
			return "Sieh dich am Bahnhof um und halte nach dem Zug Ausschau."

		"finale":
			return "Geniesse die Fahrt."

		_:
			return "Sieh dich um und interagiere mit deiner Umgebung."


func _get_hide_and_seek_hint() -> String:
	if not is_instance_valid(room):
		return "Sieh dich im Kindergarten um."

	var stage := room.get_node_or_null(
		"HideAndSeekStageController"
	) as StageController

	if stage == null:
		return "Sieh dich im Kindergarten um."

	match stage.current_stage:
		0, 1:
			return "Sprich mit Revi."

		2:
			var found: Dictionary = room.get(
				"found_hiders"
			)

			return (
				"Suche die versteckten Kinder, indem du "
				+ "auffällige Objekte untersuchst.\n"
				+ "Durchsuche auch Büsche und Pflanzen."
				+ "\n\nGefunden: %d/5" % found.size()
			)

		3:
			return "Warte auf Revi oder folge ihm zurück zum Treffpunkt."

		4:
			return "Folge Revi und den anderen Kindern."

	return "Sieh dich im Kindergarten um."
