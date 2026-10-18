extends Node

signal reunion_dialogue_finished

const WAIT_TIME := 4.0
const APPROACH_TIME := 1.2
const RETURN_DIALOGUE := "scene1_rvlin_return"

@onready var room: Node2D = get_parent()

@onready var rvlin: CharacterBody2D = (
	$"../Actors/Rvlin_seeker"
)

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

var sequence_running := false


func start_reunion() -> void:
	if sequence_running:
		return

	sequence_running = true

	print("[STAGE 3] Reunion countdown started.")

	_run_reunion()


func _run_reunion() -> void:
	# Ari kann noch vier Sekunden herumlaufen.
	await get_tree().create_timer(WAIT_TIME).timeout

	if not is_inside_tree():
		return

	if not is_instance_valid(ari):
		return

	if not is_instance_valid(rvlin):
		return

	print("[STAGE 3] Rvlin is returning!")

	# Die sichtbaren Bildschirmgrenzen in Weltkoordinaten.
	var canvas_inverse := (
		get_viewport().get_canvas_transform().affine_inverse()
	)

	var viewport_size := get_viewport().get_visible_rect().size

	var screen_left := canvas_inverse * Vector2.ZERO
	var screen_right := canvas_inverse * Vector2(
		viewport_size.x,
		0.0
	)

	# Rvlin erscheint ausserhalb des rechten Bildschirmrands.
	var spawn_position := Vector2(
		screen_right.x + 48.0,
		ari.global_position.y
	)

	rvlin.global_position = spawn_position

	# Er läuft bis in Aris Nähe.
	var arrival_position := ari.global_position + Vector2(
		48.0,
		0.0
	)

	var tween := create_tween()

	tween.tween_property(
		rvlin,
		"global_position",
		arrival_position,
		APPROACH_TIME
	)

	await tween.finished

	if not is_inside_tree():
		return

	print("[STAGE 3] Rvlin reached Ari.")

	if dialogue_box == null:
		return

	dialogue_box.start_dialogue(RETURN_DIALOGUE)

	await dialogue_box.writer.finished

	if not is_inside_tree():
		return

	print("[STAGE 3] Return dialogue completed.")

	reunion_dialogue_finished.emit()
