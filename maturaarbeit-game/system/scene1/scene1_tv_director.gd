
extends Node

const Log_scene1_tv_director = preload("res://system/game_log.gd")

signal answer_selected(index: int)

const CHOICE_ADDRESS := "stage:scene1_tv"
const MOVEMENT_LOCK: StringName = &"scene1_tv"

const TEACHER_SCENE: PackedScene = preload(
	"res://actors/scene_1/NPC/Teacher.tscn"
)


const MOTHER_TEXTURE: Texture2D = preload(
	"res://textures/sprites/mother.png"
)

const CAR_RIDE := preload(
	"res://system/scene1/environment/city_car_ride.gd"
)

const MOTHER_SPEED := 160.0
const TEACHER_SPEED := 160.0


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

@onready var player_camera: Camera2D = (
	ari.get_node("Camera2D") as Camera2D
)

@onready var party_follow: PartyFollowController = (
	room.get_node("PartyFollowController")
	as PartyFollowController
)


var tv_interaction: Interactable
var teacher: Node2D

var group_ready := false
var tv_started := false

var tv_camera: Camera2D
var mother: CharacterBody2D
var mother_interaction: Interactable

var mother_trip_started := false

var original_ari_collision_layer := 1
var original_ari_collision_mask := 1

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


func _marker(marker_name: String) -> Marker2D:
	var marker := tv_markers.get_node_or_null(
		NodePath(marker_name)
	) as Marker2D

	if marker == null:
		Log_scene1_tv_director.error([
			"[SCENE 1] Missing TvMarkers/%s"
			% marker_name
		])

	return marker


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
			Log_scene1_tv_director.warning([
				"[SCENE 1 TV] Missing actor or marker: %s"
				% CHILD_NAMES[i]
			])
			continue

		actor.global_position = marker.global_position
		actor.show()

		var tv := room.get_node_or_null("Tv") as Node2D

		if tv != null:
			WalkingAnimator.face_actor(
				actor,
				tv.global_position
			)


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

	Log_scene1_tv_director.info(["[SCENE 1 TV] Children seated at television."])
	

func _focus_tv_camera() -> void:
	var center := _marker("tvroomcenter")

	if center == null:
		return

	if is_instance_valid(tv_camera):
		return

	tv_camera = Camera2D.new()
	tv_camera.name = "Scene1TVFocusCamera"

	room.add_child(tv_camera)

	tv_camera.zoom = player_camera.zoom
	tv_camera.global_position = center.global_position
	tv_camera.position_smoothing_enabled = false

	tv_camera.make_current()
	player_camera.enabled = false

	Log_scene1_tv_director.info(["[SCENE 1] TV camera fixed."])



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
	
	_focus_tv_camera()


	_run_tv_story()


# ==========================================
# TV STORY
# ==========================================


func _run_tv_story() -> void:
	# Ari bleibt exakt dort stehen,
	# wo der Spieler die TV-Gruppe aktiviert hat.
	# Keine automatische Positionsaenderung.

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
		Stats.mother_signal_b = true
		Stats.mother_waited = true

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

	await _start_mother_pickup()


func _start_mother_pickup() -> void:
	var final_marker := _marker("Ari_final")

	if final_marker == null:
		return

	# Erst schwarzblenden, dann teleportieren.
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE

	layer.add_child(black)
	black.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var fade := create_tween()
	fade.tween_property(
		black,
		"modulate:a",
		1.0,
		0.5
	)

	await fade.finished

	if not is_inside_tree():
		return

	# Ari und die Erzieherin erscheinen
	# am Eingang des Kindergartens.
	ari.global_position = final_marker.global_position
	ari.velocity = Vector2.ZERO

	if is_instance_valid(teacher):
		teacher.global_position = (
			ari.global_position + Vector2(-32.0, 0.0)
		)

		# Ab hier blockiert die Erzieherin
		# den Weg nach links physisch.
		teacher.collision_layer = 1
		teacher.collision_mask = 1

	_create_mother()

	# TV-Kamera aufloesen und Ari
	# wieder mit seiner eigenen Kamera zeigen.
	player_camera.enabled = true
	player_camera.offset = Vector2.ZERO
	player_camera.make_current()
	player_camera.reset_smoothing()
	player_camera.force_update_scroll()

	if is_instance_valid(tv_camera):
		tv_camera.queue_free()
		tv_camera = null

	var reveal := create_tween()
	reveal.tween_property(
		black,
		"modulate:a",
		0.0,
		0.5
	)

	await reveal.finished

	if not is_inside_tree():
		return

	layer.queue_free()

	# Der Spieler geht selbst zur Mutter.
	ari.release_movement_lock(MOVEMENT_LOCK)

	Log_scene1_tv_director.info(["[SCENE 1] Mother waiting for Ari."])


func _create_mother() -> void:
	var spawn := _marker("mother_wait")

	if spawn == null:
		return

	mother = CharacterBody2D.new()
	mother.name = "Mother"

	room.get_node("Actors").add_child(mother)

	var sprite := WalkingAnimator.new()
	sprite.name = "Sprite2D"
	sprite.texture = preload("res://textures/sprites/mother_spritesheet.png")
	sprite.hframes = 3
	sprite.vframes = 4
	sprite.frame = 1
	sprite.position = Vector2(0.0, -20.0)

	mother.add_child(sprite)

	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()

	rectangle.size = MOTHER_TEXTURE.get_size()
	collision.shape = rectangle
	collision.position = sprite.position

	mother.add_child(collision)

	mother.global_position = spawn.global_position

	mother_interaction = Interactable.new()
	mother_interaction.name = "InteractionArea"
	mother_interaction.collision_layer = 0
	mother_interaction.collision_mask = 1

	var interaction_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 48.0

	interaction_shape.shape = circle
	mother_interaction.add_child(interaction_shape)

	mother.add_child(mother_interaction)

	mother_interaction.interacted.connect(
		_on_mother_interacted
	)
	

func _on_mother_interacted() -> void:
	if mother_trip_started:
		return

	if not is_instance_valid(mother):
		return

	mother_trip_started = true
	if MusicDirector.current_track == "hide_and_seek":
		MusicDirector.fade_out(1.5)


	mother_interaction.set_interaction_enabled(false)
	ari.request_movement_lock(MOVEMENT_LOCK)

	_run_mother_trip()


func _run_mother_trip() -> void:
	var corner := _marker("mother_corner")
	var finish := _marker("mother_finish")

	if corner == null or finish == null:
		ari.release_movement_lock(MOVEMENT_LOCK)
		return

	# Aktuelle Kollisionswerte merken.
	original_ari_collision_layer = ari.collision_layer
	original_ari_collision_mask = ari.collision_mask

	# Die bisherige Kinder-Party wird beendet.
	party_follow.stop_tracking()

	# Neue Party: Mutter fuehrt, Ari folgt.
	party_follow.start_tracking()

	party_follow.handoff_to(
		mother,
		ari.global_position - mother.global_position
	)

	party_follow.add_follower(ari)

	Log_scene1_tv_director.info(["[SCENE 1] Ari joined mother's party."])

	# --------------------------------------
	# 1. Mutter laeuft zur Ecke
	# --------------------------------------

	var distance_corner := (
		mother.global_position.distance_to(
			corner.global_position
		)
	)

	var corner_tween := create_tween()

	corner_tween.tween_property(
		mother,
		"global_position",
		corner.global_position,
		maxf(distance_corner / MOTHER_SPEED, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	await corner_tween.finished

	if not is_inside_tree():
		return

	# --------------------------------------
	# 2. Schwarzblende beginnt
	#    auf dem letzten Wegstueck
	# --------------------------------------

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

	var distance_finish := (
		mother.global_position.distance_to(
			finish.global_position
		)
	)

	var finish_tween := create_tween()

	finish_tween.tween_property(
		mother,
		"global_position",
		finish.global_position,
		maxf(distance_finish / MOTHER_SPEED, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	var blackout_tween := create_tween()

	blackout_tween.tween_property(
		dark_rect,
		"modulate:a",
		1.0,
		0.7
	).set_trans(Tween.TRANS_SINE)

	await finish_tween.finished

	if not is_inside_tree():
		return

	if blackout_tween.is_running():
		await blackout_tween.finished

	if not is_inside_tree():
		return

	party_follow.stop_tracking()

	# Ari bekommt seine normale Kollision
	# vor dem naechsten Raum zurueck.
	ari.collision_layer = original_ari_collision_layer
	ari.collision_mask = original_ari_collision_mask

	Log_scene1_tv_director.info(["[SCENE 1] Mother reached final marker."])

	await _show_car_cutscene()



# ==========================================
# TEACHER
# ==========================================


func _bring_teacher() -> void:
	var spawn := _marker("teacherspawn")

	if spawn == null:
		return

	teacher = (
		TEACHER_SCENE.instantiate()
		as CharacterBody2D
	)

	if teacher == null:
		Log_scene1_tv_director.error(["[SCENE 1] Teacher is not a CharacterBody2D."])
		return

	room.get_node("Actors").add_child(teacher)

	teacher.global_position = spawn.global_position

	# Waehrend der TV-Cutscene soll sie
	# nicht an Kindern haengen bleiben.
	teacher.collision_layer = 0
	teacher.collision_mask = 0

	# Volle Sprite-Kollision vorbereiten.
	var visual := teacher.get_node("Sprite2D") as Sprite2D
	var collision := (
		teacher.get_node("CollisionShape2D")
		as CollisionShape2D
	)

	var rectangle := collision.shape as RectangleShape2D

	if visual.texture != null and rectangle != null:
		rectangle.size = visual.texture.get_size()
		collision.position = visual.position

	# Die Erzieherin geht RECHTS neben Ari.
	var target := (
		ari.global_position + Vector2(32.0, 0.0)
	)

	var distance := (
		teacher.global_position.distance_to(target)
	)

	var tween := create_tween()

	tween.tween_property(
		teacher,
		"global_position",
		target,
		maxf(distance / TEACHER_SPEED, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	if not is_inside_tree():
		return

	Log_scene1_tv_director.info(["[SCENE 1] Teacher arrived beside Ari."])



# ==========================================
# DIALOGUE HELPERS
# ==========================================

func _say(dialogue_id: String) -> void:
	if not is_inside_tree():
		return

	dialogue_box.start_dialogue(dialogue_id)

	await dialogue_box.writer.finished
	await PauseClock.next_frame(get_tree())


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
	await PauseClock.next_frame(get_tree())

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



func _show_car_cutscene() -> void:
	# Der Kindergarten ist bereits schwarz.

	var car_layer := CanvasLayer.new()
	car_layer.name = "CarRideLayer"
	car_layer.layer = 101
	add_child(car_layer)

	# Pseudo-3D-Stadtfahrt

	var car_view := CAR_RIDE.new()
	car_view.name = "CityCarRide"
	car_layer.add_child(car_view)

	# Schwarzblende

	var cover := ColorRect.new()
	cover.size = Vector2(320, 240)
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE

	car_layer.add_child(cover)

	var reveal := create_tween()

	reveal.tween_property(
		cover,
		"color:a",
		0.0,
		0.6
	)

	await reveal.finished

	cover.queue_free()

	if not is_inside_tree():
		return

	# Bestehendes Dialogsystem

	original_dialogue_layer = dialogue_box.layer
	dialogue_box.layer = 102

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
		Stats.mother_signal_b = true
		Stats.mother_help_refused = true

	dialogue_box.layer = original_dialogue_layer
	original_dialogue_layer = -1

	var main := get_tree().current_scene

	if main != null and main.has_method("finish_subscene"):
		main.call("finish_subscene", "tv_scene")

	var loader := (
		get_tree().get_first_node_in_group("level_loader")
	)

	if loader != null:
		var shop_scene := load(
			"res://Levels/room_2_0.tscn"
		) as PackedScene

		loader.call_deferred(
			"transition_to_room",
			shop_scene,
			&"default",
			0.9,
			0.8,
			0.3
		)


func _exit_tree() -> void:
	
	if is_instance_valid(player_camera):
		player_camera.enabled = true
		player_camera.offset = Vector2.ZERO
		player_camera.make_current()

	if is_instance_valid(party_follow):
		if mother_trip_started:
			party_follow.stop_tracking()

	if is_instance_valid(ari) and mother_trip_started:
		ari.collision_layer = original_ari_collision_layer
		ari.collision_mask = original_ari_collision_mask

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
