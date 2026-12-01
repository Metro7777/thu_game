class_name PartyFollowController
extends Node

const Log_party_follow_controller = preload("res://system/game_log.gd")

@export_range(12.0, 64.0, 1.0) var spacing := 26.0
@export_range(180.0, 600.0, 1.0) var catch_up_speed := 300.0
@export_range(1, 10) var max_followers := 5

var player: CharacterBody2D

var followers: Array[CharacterBody2D] = []
var trail: Array[Vector2] = []
var joining: Dictionary = {}


func _ready() -> void:
	# Ari soll sich vor dem PartyController bewegen.
	process_physics_priority = 10

	player = (
		get_tree().get_first_node_in_group("player")
		as CharacterBody2D
	)

	if player == null:
		Log_party_follow_controller.error(["[PARTY] Player not found."])

	set_physics_process(false)


# ==========================================
# PARTY LIFECYCLE
# ==========================================

func start_tracking() -> void:
	if not is_instance_valid(player):
		return

	followers.clear()
	joining.clear()
	trail.clear()

	trail.append(player.global_position)

	set_physics_process(true)

	Log_party_follow_controller.info(["[PARTY] Tracking started."])


func stop_tracking() -> void:
	set_physics_process(false)

	followers.clear()
	joining.clear()
	trail.clear()

	Log_party_follow_controller.info(["[PARTY] Tracking stopped."])


func add_follower(follower: CharacterBody2D) -> void:
	if not is_physics_processing():
		return

	if not is_instance_valid(follower):
		return

	if followers.has(follower):
		return

	if followers.size() >= max_followers:
		Log_party_follow_controller.warning(["[PARTY] Maximum followers reached."])
		return

	followers.append(follower)
	joining[follower] = true

	# Gefundene Kinder sollen Ari nicht blockieren.
	follower.collision_layer = 0
	follower.collision_mask = 0

	var interaction := (
		follower.get_node_or_null("InteractionArea")
		as Interactable
	)

	if interaction != null:
		interaction.set_interaction_enabled(false)

	Log_party_follow_controller.info([
		"[PARTY] %s joined! Position: %d"
		% [follower.name, followers.size()]
	])


# ==========================================
# MOVEMENT
# ==========================================

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	_record_player_position()

	for i in range(followers.size()):
		var follower := followers[i]

		if not is_instance_valid(follower):
			continue

		# Jedes Kind läuft weiter hinten auf Aris Route.
		var distance_behind := float(i + 1) * spacing
		var target := _position_on_trail(distance_behind)

		if joining.has(follower):
			# Neues Kind schliesst zur Party auf.
			follower.global_position = (
				follower.global_position.move_toward(
					target,
					catch_up_speed * delta
				)
			).round()

			if follower.global_position.distance_to(target) <= 2.0:
				joining.erase(follower)
		else:
			# Sobald eingereiht, folgt es exakt
			# der gespeicherten Spielerroute.
			follower.global_position = target.round()

	_trim_trail()


# ==========================================
# PLAYER TRAIL
# ==========================================

func _record_player_position() -> void:
	var current_position := player.global_position

	if trail.is_empty():
		trail.append(current_position)
		return

	if trail[0].distance_to(current_position) < 0.01:
		return

	trail.push_front(current_position)


func _position_on_trail(
	distance_behind: float
) -> Vector2:
	if trail.is_empty():
		return player.global_position

	var traveled := 0.0

	for i in range(1, trail.size()):
		var a := trail[i - 1]
		var b := trail[i]

		var segment_length := a.distance_to(b)

		if segment_length <= 0.0:
			continue

		if traveled + segment_length >= distance_behind:
			var remaining := distance_behind - traveled
			var weight := remaining / segment_length

			return a.lerp(b, weight)

		traveled += segment_length

	# Ari ist noch nicht weit genug gelaufen.
	return trail[trail.size() - 1]


func _trim_trail() -> void:
	var max_length := (
		float(max_followers + 1) * spacing
		+ 60.0
	)

	var traveled := 0.0

	for i in range(1, trail.size()):
		traveled += trail[i - 1].distance_to(
			trail[i]
		)

		if traveled >= max_length:
			trail.resize(i + 1)
			return
			
func pause_tracking() -> void:
	set_physics_process(false)


func handoff_to(
	new_leader: CharacterBody2D,
	direction_behind: Vector2
) -> void:
	if not is_instance_valid(new_leader):
		return

	player = new_leader

	joining.clear()
	trail.clear()

	var direction := direction_behind.normalized()

	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT

	# Initiale Historie passend zur neuen Formation.
	for i in range(max_followers + 2):
		trail.append(
			player.global_position
			+ direction * spacing * float(i)
		)

	set_physics_process(true)

	Log_party_follow_controller.info([
		"[PARTY] New leader: %s"
		% new_leader.name
	])
