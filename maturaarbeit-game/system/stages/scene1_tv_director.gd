
extends Node

signal answer_selected(index: int)

const CHOICE_ADDRESS := "stage:scene1_tv"
const MOVEMENT_LOCK: StringName = &"scene1_tv"

const TEACHER_SCENE: PackedScene = preload(
	"res://actors/scene_1/NPC/Teacher.tscn"
)

const PLACEHOLDER_TEXTURE: Texture2D = preload(
	"res://textures/sprites/hollow_npc.png"
)

const CHILD_NAMES := [
	"Rvlin_seeker",
	"Hider1",
	"Hider2",
	"Hider3",
	"Hider4",
	"Hider5",
	"TvKid"
]

const CHILD_SPOTS := [
	"rvlin",
	"spot1",
	"spot2",
	"spot3",
	"spot4",
	"spot5",
	"spot6"
]

@onready var room: Node2D = get_parent() as Node2D

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

@onready var choice_manager: ChoiceManager = (
	get_tree().get_first_node_in_group("choice_manager")
	as ChoiceManager
)

@onready var stage4: Stage4Director = (
	get_parent().get_node("Stage4Director")
	as Stage4Director
)

@onready var tv_markers: Node2D = (
	get_parent().get_node("TvMarkers")
	as Node2D
)

var tv_interaction: Interactable
var teacher: Node2D

var group_ready := false
var tv_started := false

var original_dialogue_layer := -1


func _ready() -> void:
	if choice_manager != null:
		choice_manager.register_receiver(
			CHOICE_ADDRESS,
			self
		)

	stage4.interior_entered.connect(
		_on_interior_entered
	)


# ==========================================
# TV GROUP
# ==========================================

func _on_interior_entered() -> void:
	if group_ready:
		return

	group_ready = true

	for i in range(CHILD_NAMES.size()):
		var actor := room.get_node_or_null(
			"Actors/" + CHILD_NAMES[i]
		) as Node2D

		var marker := tv_markers.get_node_or_null(
			NodePath(CHILD_SPOTS[i])
		) as Marker2D

		if actor == null or marker == null:
			push_warning(
				"[SCENE 1 TV] Missing actor or marker: %s"
				% CHILD_NAMES[i]
			)
			continue

		actor.global_position = marker.global_position
		actor.show()

		if actor is CollisionObject2D:
			var collision_actor := actor as CollisionObject2D
			collision_actor.collision_layer = 0
			collision_actor.collision_mask = 0

		var interaction := (
			actor.get_node_or_null("InteractionArea")
			as Interactable
		)

		if interaction != null:
			interaction.set_interaction_enabled(false)

	_create_tv_interaction()

	print("[SCENE 1 TV] Children seated at television.")


func _create_tv_interaction() -> void:
	tv_interaction = Interactable.new()
	tv_interaction.name = "TVKidsInteraction"
	tv_interaction.collision_layer = 0
	tv_interaction.collision_mask = 1

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()

	circle.radius = 135.0
	shape.shape = circle

	tv_interaction.add_child(shape)
	room.add_child(tv_interaction)

	tv_interaction.global_position = (
		tv_markers.global_position
	)

	tv_interaction.interacted.connect(
		_on_tv_group_interacted
	)


func _on_tv_group_interacted() -> void:
	if tv_started:
		return

	if stage4.transition_running:
		return

	if dialogue_box.active:
		return

	tv_started = true
	tv_interaction.set_interaction_enabled(false)

	ari.request_movement_lock(MOVEMENT_LOCK)

	_run_tv_story()


# ==========================================
# TV STORY
# ==========================================

func _run_tv_story() -> void:
	# Ari setzt sich zur Gruppe.
	var seat := (
		tv_markers.global_position
		+ Vector2(0.0, 135.0)
	)

	var distance := ari.global_position.distance_to(seat)

	var tween := create_tween()

	tween.tween_property(
		ari,
		"global_position",
		seat,
		maxf(distance / 180.0, 0.01)
	).set_trans(Tween.TRANS_SINE)

	await tween.finished

	if not is_inside_tree():
		return

	await _say("scene1_tv_opening")

	var comment: int = await _ask(
		"* Ari:",
		["Mitkommentieren", "Schweigen"]
	)

	if comment == 0:
		Stats.social += 2.0
		await _say("scene1_tv_comment")
	else:
		Stats.stoicism += 5.0
		await _say("scene1_tv_silence")

	await _say("scene1_tv_advert")
	await _say("scene1_tv_reactions")

	await _bring_teacher()

	await _say("scene1_tv_teacher")

	var first_answer: int = await _ask(
		"* Ari:",
		["Aufstehen", "Bleiben"]
	)

	if first_answer == 0:
		Stats.conformism += 2.0
	else:
		Stats.mother_signal_b = true

		await _say("scene1_tv_teacher_repeat")

		var second_answer: int = await _ask(
			"* Ari:",
			["Aufstehen", "Bleiben"]
		)

		if second_answer == 0:
			Stats.fatalism += 2.0
		else:
			Stats.apathy += 2.0

			await _say("scene1_tv_teacher_sigh")

			if is_instance_valid(teacher):
				var approach := create_tween()

				approach.tween_property(
					teacher,
					"global_position",
					ari.global_position + Vector2(20.0, 0.0),
					0.65
				)

				await approach.finished

	await _run_departure()


# ==========================================
# TEACHER
# ==========================================

func _bring_teacher() -> void:
	teacher = TEACHER_SCENE.instantiate() as Node2D

	room.get_node("Actors").add_child(teacher)

	var visual := Sprite2D.new()
	visual.name = "Sprite2D"
	visual.texture = PLACEHOLDER_TEXTURE
	visual.position = Vector2(0.0, -20.0)

	teacher.add_child(visual)

	var entry_marker := room.get_node(
		"SpawnPoints/buildinginsidespawn"
	) as Marker2D

	teacher.global_position = entry_marker.global_position

	var target := (
		tv_markers.global_position
		+ Vector2(135.0, 100.0)
	)

	var tween := create_tween()

	tween.tween_property(
		teacher,
		"global_position",
		target,
		0.7
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished


# ==========================================
# DIALOGUE HELPERS
# ==========================================

func _say(dialogue_id: String) -> void:
	if not is_inside_tree():
		return

	dialogue_box.start_dialogue(dialogue_id)

	await dialogue_box.writer.finished
	await get_tree().process_frame


func _ask(
	prompt: String,
	options: Array[String]
) -> int:
	var packets: Array[Dictionary] = []

	for i in range(options.size()):
		packets.append({
			"from": "choice:scene1_tv",
			"to": CHOICE_ADDRESS,
			"action": "answer",
			"payload": {
				"index": i
			}
		})

	dialogue_box.start_runtime_choices(
		prompt,
		options,
		packets
	)

	var answer: int = await answer_selected

	await dialogue_box.writer.finished
	await get_tree().process_frame

	return answer


func receive_choice_packet(packet: Dictionary) -> void:
	if String(packet.get("action", "")) != "answer":
		return

	var payload: Dictionary = packet.get("payload", {})

	answer_selected.emit(
		int(payload.get("index", -1))
	)


# ==========================================
# SCENE 1 END / CAR DIALOGUE
# ==========================================

func _run_departure() -> void:
	# Level-1-Uebergang: Blackscreen statt
	# aufwendiger Abhol-/Autofahrt-Cutscene.

	var dark_layer := CanvasLayer.new()
	dark_layer.layer = 100
	add_child(dark_layer)

	var dark_rect := ColorRect.new()
	dark_rect.color = Color.BLACK
	dark_rect.modulate.a = 0.0
	dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	dark_layer.add_child(dark_rect)

	dark_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var fade := create_tween()

	fade.tween_property(
		dark_rect,
		"modulate:a",
		1.0,
		0.7
	)

	await fade.finished

	if not is_inside_tree():
		return

	original_dialogue_layer = dialogue_box.layer
	dialogue_box.layer = 101

	await _say("scene1_car_intro")

	var help: int = await _ask(
		"* Mutter beim Einkaufen helfen?",
		["Ja", "Nein"]
	)

	if help == 0:
		Stats.conformism += 2.0
	else:
		Stats.mother_signal_b = true
		await _say("scene1_car_refusal")

	dialogue_box.layer = original_dialogue_layer
	original_dialogue_layer = -1

	ari.release_movement_lock(MOVEMENT_LOCK)

	var main := get_tree().current_scene

	if main != null and main.has_method("finish_subscene"):
		main.call("finish_subscene", "tv_scene")

	var loader := (
		get_tree().get_first_node_in_group("level_loader")
	)

	if loader != null:
		loader.call_deferred(
			"load_room_from_path",
			"res://Levels/room_2_0.tscn",
			&"default"
		)


func _exit_tree() -> void:
	if (
		original_dialogue_layer >= 0
		and is_instance_valid(dialogue_box)
	):
		dialogue_box.layer = original_dialogue_layer

	if is_instance_valid(ari):
		ari.release_movement_lock(MOVEMENT_LOCK)

	if (
		is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			CHOICE_ADDRESS,
			self
		)
