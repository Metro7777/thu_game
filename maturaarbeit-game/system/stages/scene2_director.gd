
extends Node

signal shopping_level_changed(level: int)
signal level_four_finished

signal checkout_wait_reached
signal mother_move_resolved


const MOTHER_SCENE: PackedScene = preload(
	"res://actors/scene_2/Mother.tscn"
)

const PRELUDE_LOCK: StringName = &"scene2_prelude"


@export var prelude_speed := 95.0
@export var mother_speed := 55.0
@export var normal_pause := 3.5
@export var shelf_extra_pause := 1.5

@export var axis_tolerance := 20.0

@onready var room: Node2D = get_parent() as Node2D
@onready var points: Node2D = room.get_node(
	"HaltPoints"
) as Node2D

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

var mother: CharacterBody2D

var party_follow: PartyFollowController
var original_ari_collision_layer: int = 1
var original_ari_collision_mask: int = 1


var shopping_items: Scene2ItemsController

var level := 1
var completed_items := 0
var level_change_requested := false
var shopping_done := false

var after_shopping: Scene2AfterShopping
var active_mother_tween: Tween
var checkout_started := false

var navigation := AStar2D.new()
var markers: Dictionary = {}
var current_id := -1
var previous_id := -1

var east_bonus := 0.0
var skip_next_pause := false
var started := false



func _ready() -> void:
	var main_scene := get_tree().current_scene

	if main_scene == null:
		push_error("[SCENE 2] Main scene not found.")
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
			print("[SCENE 2] Shopping subscene activated!")
			_start_scene()

		"post_shopping":
			print("[SCENE 2] Post-Shopping DEV start!")
			_start_post_shopping()






func _walk_prelude(target: Marker2D) -> void:
	var duration: float = maxf(
		mother.global_position.distance_to(
			target.global_position
		) / prelude_speed,
		0.01
	)

	var tween := create_tween()

	tween.tween_property(
		mother,
		"global_position",
		target.global_position,
		duration
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished


func _build_level_graph(new_level: int) -> void:
	level = new_level

	navigation.clear()
	markers.clear()

	var level_node := points.get_node_or_null(
		"Level%d" % level
	)

	if level_node == null:
		push_error("[SCENE 2] Missing Level%d." % level)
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

	print(
		"[SCENE 2] Level %d: %d markers connected."
		% [level, markers.size()]
	)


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
			await get_tree().create_timer(0.2).timeout
			continue

		var target: Marker2D = markers[next_id]

		await _move_mother_to(target)

		
		if not is_inside_tree() or shopping_done:
			return


		previous_id = current_id
		current_id = next_id

		if level_change_requested:
			continue

		if skip_next_pause:
			skip_next_pause = false
			continue

		
		# Regalpunkte: Mutter bleibt garantiert stehen.
		# Normale Punkte: weiterhin 75 % Pausenwahrscheinlichkeit.
		var at_shelf := target.name.ends_with("_s")

		if at_shelf or randf() < 0.75:
			var duration: float = normal_pause

			if at_shelf:
				duration += shelf_extra_pause
				print("[SCENE 2] Mother browsing shelf.")

			await get_tree().create_timer(
				duration
			).timeout


	print("[SCENE 2] Normal mother movement stopped.")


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



func _move_mother_to(target: Marker2D) -> void:
	if not is_instance_valid(mother):
		return

	var distance: float = mother.global_position.distance_to(
		target.global_position
	)

	var tween := create_tween()
	active_mother_tween = tween

	tween.tween_property(
		mother,
		"global_position",
		target.global_position,
		maxf(distance / mother_speed, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	tween.finished.connect(_on_mother_move_finished)

	await mother_move_resolved

	if active_mother_tween == tween:
		active_mother_tween = null


func _on_mother_move_finished() -> void:
	mother_move_resolved.emit()


func _stop_mother_movement() -> void:
	if active_mother_tween == null:
		return

	if active_mother_tween.is_running():
		active_mother_tween.kill()
		active_mother_tween = null

		# Wartende Bewegungsfunktion freigeben.
		mother_move_resolved.emit()



# Wird nach der Abgabe eines Items aufgerufen.

func item_delivered() -> void:
	if shopping_done or level_change_requested:
		return

	completed_items += 1

	print(
		"[SCENE 2] Items delivered: %d/4"
		% completed_items
	)

	if completed_items >= 4:
		shopping_done = true

		_stop_mother_movement()

		level_four_finished.emit()
	else:
		level_change_requested = true



func _advance_level() -> void:
	var next_level := level + 1

	if next_level > 4:
		return

	var next_start := points.get_node_or_null(
		"Level%d/1" % next_level
	) as Marker2D

	if next_start == null:
		push_error("[SCENE 2] Next level start missing.")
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
		push_error(
			"[SCENE 2] No reachable _f for Level%d."
			% level
		)
		return

	# Zum gewaehlten Finishpoint laufen.
	for i in range(1, best_path.size()):
		var marker: Marker2D = markers[int(best_path[i])]
		await _move_mother_to(marker)

	# Anschliessend direkt zum naechsten Level/1.
	await _move_mother_to(next_start)

	if not is_inside_tree():
		return

	_build_level_graph(next_level)

	current_id = _find_marker_id("1")
	previous_id = -1
	east_bonus = 0.0
	level_change_requested = false

	shopping_level_changed.emit(level)

	print("[SCENE 2] Entered Level %d." % level)
	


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
		push_error("[SCENE 2] Required markers missing.")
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
		push_error("[SCENE 2] Mother scene invalid.")
		started = false
		return

	room.add_child(mother)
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

	print("[SCENE 2] Mother leads party. Ari follows.")

	# Prelude: Mutter fuehrt Ari durch den Eingang.
	await _walk_prelude(prelude_end)
	await _walk_prelude(level_start)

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

	print(
		"[SCENE 2] Ari collision restored: layer=%d mask=%d"
		% [ari.collision_layer, ari.collision_mask]
	)


	party_follow.queue_free()
	party_follow = null

	ari.release_movement_lock(PRELUDE_LOCK)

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

	print("[SCENE 2] Prelude complete. Shopping begins.")

	_movement_loop()


func begin_checkout_route() -> void:
	if checkout_started:
		return

	checkout_started = true
	_run_checkout_route()


func _run_checkout_route() -> void:
	var checkout := room.get_node_or_null("Checkout")

	if checkout == null:
		push_error("[SCENE 2] Checkout node missing.")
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
		push_error("[SCENE 2] Checkout markers 1-3 missing.")
		checkout_started = false
		return

	if current_id < 0:
		push_error("[SCENE 2] Invalid current Level 4 marker.")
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
		push_error(
			"[SCENE 2] No reachable Level 4 finish."
		)
		checkout_started = false
		return

	print("[SCENE 2] Mother heading to checkout.")

	# Vom aktuellen Level zum Finishpoint.
	for id in best_route:
		var marker: Marker2D = markers[int(id)]

		await _move_mother_to(marker)

		if not is_inside_tree():
			return

	# Feste Route: 1 -> 2 -> 3.
	await _move_mother_to(checkout_1)

	if not is_inside_tree():
		return

	await _move_mother_to(checkout_2)

	if not is_inside_tree():
		return

	await _move_mother_to(checkout_3)

	if not is_inside_tree():
		return

	# Hier bleibt Mutter in der Kassenschlange stehen.
	print("[SCENE 2] Mother waiting at Checkout/3.")

	checkout_wait_reached.emit()
	
	
func _start_post_shopping() -> void:
	if started:
		return

	# Start direkt am Ende von Level 4.
	var start_marker := (
		points.get_node_or_null("Level4/10_f")
		as Marker2D
	)

	if start_marker == null or not is_instance_valid(ari):
		push_error("[SCENE 2] Post-Shopping start missing.")
		return

	_build_level_graph(4)
	current_id = _find_marker_id("10_f")

	if current_id < 0:
		push_error("[SCENE 2] Finish marker not in graph.")
		return

	mother = MOTHER_SCENE.instantiate() as CharacterBody2D

	if mother == null:
		push_error("[SCENE 2] Mother scene invalid.")
		return

	started = true
	completed_items = 4
	shopping_done = true
	level_change_requested = false
	previous_id = -1

	room.add_child(mother)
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

	print("[SCENE 2] Shopping skipped. Starting story.")

	
	after_shopping.start(true)

	

func _exit_tree() -> void:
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
