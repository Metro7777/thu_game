
class_name Stage4Director
extends Node

const MOVEMENT_LOCK: StringName = &"stage4_alarm"

@export var arrival_seconds := 0.8

@onready var tv_kid: Sprite2D = (
	$"../Actors/TvKid"
)

@onready var spawn_marker: Marker2D = (
	$"../Stage4Markers/TVKidSpawn"
)

@onready var shout_marker: Marker2D = (
	$"../Stage4Markers/TVKidShout"
)

@onready var ari: Node = (
	get_tree().get_first_node_in_group("player")
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

@onready var final_marker: Marker2D = (
	$"../Keypoints/final"
)

func get_camera_target() -> Vector2:
	return (
		final_marker.global_position
		+ Vector2(0.0, -20.0)
	)



var running := false


func _ready() -> void:
	if tv_kid != null:
		tv_kid.hide()


func begin_alarm() -> void:
	if running:
		return

	if (
		tv_kid == null
		or spawn_marker == null
		or shout_marker == null
		or dialogue_box == null
		or not is_instance_valid(ari)
	):
		push_error(
			"[STAGE 4] Missing actor, marker or dialogue."
		)
		return

	running = true

	ari.call(
		"request_movement_lock",
		MOVEMENT_LOCK
	)

	_run_alarm()


func _run_alarm() -> void:
	tv_kid.global_position = spawn_marker.global_position
	tv_kid.show()

	print("[STAGE 4] TV kid entering!")

	var tween := create_tween()

	tween.tween_property(
		tv_kid,
		"global_position",
		shout_marker.global_position,
		arrival_seconds
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_OUT
	)

	await tween.finished

	if not is_inside_tree():
		return

	print("[STAGE 4] TV kid arrived!")

	dialogue_box.start_dialogue(
		"scene1_stage4_tv_alarm"
	)


func finish_alarm() -> void:
	if not running:
		return

	running = false

	if is_instance_valid(ari):
		ari.call(
			"release_movement_lock",
			MOVEMENT_LOCK
		)

	print("[STAGE 4] TV alarm sequence completed!")
