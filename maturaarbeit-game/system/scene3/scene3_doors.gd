
class_name Scene3Doors
extends Node2D


# ==========================================
# CONFIGURATION
# ==========================================

const OPEN_TEXTURE := preload(
	"res://textures/aridoor_open.png"
)

const CLOSED_TEXTURE := preload(
	"res://textures/aridoor_closed.png"
)

const DOOR_LOCK := &"scene3_doors"


# ==========================================
# STATE
# ==========================================

var director
var ari: CharacterBody2D
var box: DialogueBox

var ari_door: Sprite2D
var door_collision: CollisionShape2D
var ari_interaction: Interactable

var corridor_interactions: Array[Interactable] = []

var door_closed := false
var door_destroyed := false
var boards_started := false
var first_refusal_seen := false

var return_armed := false
var returned_from_vacuum := false

var seen_parent_rooms: Dictionary = {}
var parent_thought_seen := false

var busy := false


# ==========================================
# INITIALIZATION
# ==========================================

func setup(scene_director: Node) -> void:
	director = scene_director
	ari = director.ari
	box = director.dialogue_box

	ari_door = director.room.get_node(
		"AridoorOpen"
	) as Sprite2D

	_create_ari_door_collision()

	ari_interaction = _create_interaction(
		ari_door,
		Vector2(0, 30)
	)

	ari_interaction.interacted.connect(
		_on_ari_door_interacted
	)

	_create_return_trigger()

	var door_names := [
		"HomedoorClosed",
		"HomedoorClosed2",
		"HomedoorClosed3"
	]

	for i in range(door_names.size()):
		var door := director.room.get_node(
			door_names[i]
		) as Sprite2D

		var interaction := _create_interaction(
			door,
			Vector2(0, 40)
		)

		interaction.interacted.connect(
			_on_corridor_door_interacted.bind(i)
		)

		corridor_interactions.append(interaction)

	set_ari_door_closed(false)


func _create_interaction(
	door: Sprite2D,
	offset: Vector2
) -> Interactable:
	var interaction := Interactable.new()

	interaction.collision_layer = 0
	interaction.collision_mask = 1

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()

	circle.radius = 42.0
	collision.shape = circle

	interaction.add_child(collision)
	add_child(interaction)

	interaction.global_position = (
		door.global_position + offset
	)

	return interaction


func _create_ari_door_collision() -> void:
	var body := StaticBody2D.new()

	body.name = "AriDoorCollision"
	body.collision_layer = 1
	body.collision_mask = 0

	door_collision = CollisionShape2D.new()

	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(40, 20)

	door_collision.shape = rectangle
	door_collision.disabled = true

	body.add_child(door_collision)
	add_child(body)

	body.global_position = (
		ari_door.global_position
		+ Vector2(0, 20)
	)


func _create_return_trigger() -> void:
	var trigger := Area2D.new()

	trigger.name = "AriRoomReturnTrigger"
	trigger.collision_layer = 0
	trigger.collision_mask = 1

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = Vector2(40, 16)
	collision.shape = rectangle

	trigger.add_child(collision)
	add_child(trigger)

	trigger.global_position = (
		ari_door.global_position
		+ Vector2(0, 60)
	)

	trigger.body_entered.connect(
		_on_room_entered
	)


# ==========================================
# DOOR MANAGEMENT
# ==========================================

func set_ari_door_closed(closed: bool) -> void:
	if door_destroyed:
		return

	door_closed = closed

	ari_door.texture = (
		CLOSED_TEXTURE if closed else OPEN_TEXTURE
	)

	door_collision.set_deferred(
		"disabled",
		not closed
	)

	ari_interaction.set_interaction_enabled(closed)


func close_for_boards() -> void:
	if boards_started:
		return

	boards_started = true
	set_ari_door_closed(true)


func begin_vacuum_second() -> void:
	return_armed = false

	set_corridor_enabled(false)


func set_corridor_enabled(enabled: bool) -> void:
	for interaction in corridor_interactions:
		interaction.set_interaction_enabled(enabled)


func arm_return_close() -> void:
	if not returned_from_vacuum:
		return_armed = true


func close_after_return() -> void:
	if door_destroyed:
		return

	return_armed = false
	returned_from_vacuum = true

	set_ari_door_closed(true)


func _on_room_entered(body: Node2D) -> void:
	if body != ari or not return_armed:
		return

	close_after_return()


func destroy_ari_door() -> void:
	door_destroyed = true
	door_closed = false
	return_armed = false

	ari_door.hide()

	door_collision.set_deferred(
		"disabled",
		true
	)

	ari_interaction.set_interaction_enabled(false)


# ==========================================
# DIALOGUE
# ==========================================

func _can_interact() -> bool:
	if busy or box.active:
		return false

	if director.dialogue_busy:
		return false

	return ari.movement_locks.is_empty()


func _play_generic(dialogue_id: String) -> void:
	box.start_dialogue(dialogue_id)

	while box.active:
		await PauseClock.next_frame(get_tree())


func _on_ari_door_interacted() -> void:
	if not door_closed or not _can_interact():
		return

	busy = true
	ari.request_movement_lock(DOOR_LOCK)

	if returned_from_vacuum:
		await _play_generic(
			"scene3_door_returned"
		)

	elif not first_refusal_seen:
		first_refusal_seen = true

		await director._play_iv_dialogue(
			"scene3_door_iv_refuse"
		)

	else:
		await _play_generic(
			"scene3_door_closed"
		)

	ari.release_movement_lock(DOOR_LOCK)
	busy = false


func _on_corridor_door_interacted(index: int) -> void:
	if not _can_interact():
		return

	busy = true
	ari.request_movement_lock(DOOR_LOCK)

	match index:
		0, 1:
			var dialogue_id := (
				"scene3_door_mother"
				if index == 0
				else "scene3_door_father"
			)

			await _play_generic(dialogue_id)

			seen_parent_rooms[index] = true

			if (
				seen_parent_rooms.size() == 2
				and not parent_thought_seen
			):
				parent_thought_seen = true

				await _play_generic(
					"scene3_parent_rooms_thought"
				)

		2:
			await _play_generic(
				"scene3_door_outside"
			)

			await director._play_iv_dialogue(
				"scene3_door_outside_iv"
			)

	ari.release_movement_lock(DOOR_LOCK)
	busy = false


func _exit_tree() -> void:
	if is_instance_valid(ari):
		ari.release_movement_lock(DOOR_LOCK)
