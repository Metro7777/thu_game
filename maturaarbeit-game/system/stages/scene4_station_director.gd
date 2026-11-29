
extends Node2D

const LOCK := &"station_intro"

const HEAD := preload(
	"res://textures/other/train_head_headlight.png"
)

const WAGON := preload(
	"res://textures/other/train_wagon.png"
)

const REAR := preload(
	"res://textures/other/train_head_backlight.png"
)

const DOOR_CLOSED := preload(
	"res://textures/other/train_doubledoors_closed.png"
)

const DOOR_SINGLE := preload(
	"res://textures/other/train_doubledoors_singledoor.png"
)

const IVStory = preload(
	"res://system/stages/scene3_electronics_story.gd"
)

const IV_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]

const BOUNDARY_LOCK := &"station_boundary"

var dialogue_box: DialogueBox
var iv
var iv_voice: AudioStreamPlayer

var platform_ready := false
var boundary_busy := false
var return_attempts := 0
var return_resolved := false

var arrival_started := false

@export_group("Train Doors")

@export var door_outward_distance := 3.0
@export var door_open_distance := 20.0

@export var door_unlock_time := 0.15
@export var door_outward_time := 0.30
@export var door_slide_time := 0.65
@export var door_brake_time := 0.15

var door_pairs: Array[Node2D] = []
var doors_open := false

@export var stairs_speed := 90.0
@export var train_wait := 12.0
@export var arrival_duration := 5.0

var ari: CharacterBody2D
var train: Node2D

var train_start: Marker2D
var train_stop: Marker2D
var stairs_top: Marker2D

var started := false
var train_arrived := false


func _ready() -> void:
	var room := get_parent()

	ari = get_tree().get_first_node_in_group(
		"player"
	) as CharacterBody2D

	train_start = room.get_node(
		"Trainline/1"
	) as Marker2D

	train_stop = room.get_node(
		"Trainline/2"
	) as Marker2D

	stairs_top = room.get_node(
		"Waypoints/treppe_oben"
	) as Marker2D

	var main := get_tree().current_scene

	main.connect(
		"subscene_start_requested",
		_on_subscene_started
	)
	
	dialogue_box = get_tree().get_first_node_in_group(
		"dialogue_box"
	) as DialogueBox

	iv_voice = AudioStreamPlayer.new()
	iv_voice.volume_db = -3.0

	add_child(iv_voice)

	iv = IVStory.new()
	add_child(iv)
	iv.setup(self)

func _play_iv_blip() -> void:
	iv_voice.stream = IV_BLIPS.pick_random()

	iv_voice.pitch_scale = maxf(
		0.1,
		0.567 + randf_range(-0.067, 0.067)
	)

	iv_voice.play()


func _on_subscene_started(
	subscene_id: String
) -> void:
	if subscene_id != "station":
		return

	if started:
		return

	started = true

	call_deferred("_run_station")


# ==========================================
# STATION INTRO
# ==========================================

func _run_station() -> void:
	ari.call("request_movement_lock", LOCK)

	ari.set(
		"facing_direction",
		Vector2i.LEFT
	)

	await _walk_upstairs()

	platform_ready = true

	ari.call("release_movement_lock", LOCK)

	# Wartezeit läuft nur während freier Bewegung.
	var remaining := train_wait

	while not arrival_started and remaining > 0.0:
		await get_tree().process_frame

		if boundary_busy or dialogue_box.active:
			continue

		remaining -= get_process_delta_time()

	# Normale Zugeinfahrt, falls der Spieler
	# nicht zur Unterführung zurückkehrt.
	if not arrival_started:
		_begin_train_arrival()

func _begin_train_arrival() -> void:
	if arrival_started:
		return

	arrival_started = true

	_create_train()

	call_deferred("_finish_train_arrival")


func _finish_train_arrival() -> void:
	await _arrive_train()

	train_arrived = true

	print("[STATION] Train arrived.")

	await get_tree().create_timer(0.6).timeout

	await _open_train_doors()

func _walk_upstairs() -> void:
	var target := stairs_top.global_position

	while ari.global_position.distance_to(target) > 1.0:
		await get_tree().physics_frame

		var difference := (
			target - ari.global_position
		)

		var step := difference.limit_length(
			stairs_speed
			* get_physics_process_delta_time()
		)

		var collision := ari.move_and_collide(step)

		if collision != null:
			push_warning(
				"[STATION] Stairs movement blocked."
			)
			return

	ari.global_position = target
	ari.velocity = Vector2.ZERO


# ==========================================
# TRAIN GENERATION
# ==========================================

func _create_train() -> void:
	train = Node2D.new()
	train.name = "Train"
	train.z_index = -1

	add_child(train)

	train.global_position = (
		train_start.global_position
	)

	var textures: Array[Texture2D] = [
		HEAD,
		WAGON,
		WAGON,
		WAGON,
		REAR
	]

	var offset := 0.0

	for i in range(textures.size()):
		var texture := textures[i]

		var carriage := Sprite2D.new()

		carriage.name = "Carriage%d" % (i + 1)
		carriage.texture = texture
		carriage.centered = false

		carriage.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST
		)

		offset += float(texture.get_width())

		carriage.position = Vector2(
			-offset,
			-float(texture.get_height())
		)

		train.add_child(carriage)
		match i:
			0:
				_add_train_door(
					carriage,
					Vector2(24, 21)
				)

			1, 2, 3:
				_add_train_door(
					carriage,
					Vector2(24, 21)
				)

				_add_train_door(
					carriage,
					Vector2(264, 21)
				)

			4:
				_add_train_door(
					carriage,
					Vector2(181, 21)
				)

	print(
		"[STATION] Train generated: ",
		offset,
		" px."
	)

func _add_train_door(
	carriage: Sprite2D,
	door_position: Vector2
) -> void:
	var door := Node2D.new()

	door.position = door_position
	door.z_index = 1

	carriage.add_child(door)

	var mechanism := Node2D.new()
	mechanism.name = "Mechanism"

	door.add_child(mechanism)

	# Vollständig geschlossene Tür.
	var closed := Sprite2D.new()
	closed.name = "Closed"
	closed.texture = DOOR_CLOSED
	closed.centered = false

	mechanism.add_child(closed)

	# Einzelnen Türflügel ausschneiden.
	var leaf_texture := AtlasTexture.new()

	leaf_texture.atlas = DOOR_SINGLE
	leaf_texture.region = Rect2(20, 0, 20, 49)
	leaf_texture.filter_clip = true

	# Linker Türflügel.
	var left := Sprite2D.new()
	left.name = "Left"
	left.texture = leaf_texture
	left.centered = false
	left.flip_h = true
	left.position = Vector2.ZERO

	mechanism.add_child(left)

	# Rechter Türflügel.
	var right := Sprite2D.new()
	right.name = "Right"
	right.texture = leaf_texture
	right.centered = false
	right.position = Vector2(20, 0)

	mechanism.add_child(right)

	left.hide()
	right.hide()

	door_pairs.append(door)
	
func _open_train_doors() -> void:
	if doors_open or door_pairs.is_empty():
		return

	# PHASE 1: Entriegelung.
	await get_tree().create_timer(
		door_unlock_time
	).timeout

	# PHASE 2: Gesamte Tür fährt heraus.
	var outward := create_tween()
	outward.set_parallel(true)

	for door in door_pairs:
		var mechanism := door.get_node(
			"Mechanism"
		) as Node2D

		outward.tween_property(
			mechanism,
			"position:y",
			door_outward_distance,
			door_outward_time
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_IN_OUT
		)

	await outward.finished

	# Geschlossene Textur durch Türflügel ersetzen.
	for door in door_pairs:
		door.get_node("Mechanism/Closed").hide()
		door.get_node("Mechanism/Left").show()
		door.get_node("Mechanism/Right").show()

	# PHASE 3: Langsam beginnen und beschleunigen.
	var slide := create_tween()
	slide.set_parallel(true)

	for door in door_pairs:
		var left := door.get_node(
			"Mechanism/Left"
		) as Sprite2D

		var right := door.get_node(
			"Mechanism/Right"
		) as Sprite2D

		slide.tween_property(
			left,
			"position:x",
			-door_open_distance * 0.8,
			door_slide_time
		).set_trans(
			Tween.TRANS_QUAD
		).set_ease(
			Tween.EASE_IN
		)

		slide.tween_property(
			right,
			"position:x",
			20.0 + door_open_distance * 0.8,
			door_slide_time
		).set_trans(
			Tween.TRANS_QUAD
		).set_ease(
			Tween.EASE_IN
		)

	await slide.finished

	# PHASE 4: Am Endanschlag abbremsen.
	var brake := create_tween()
	brake.set_parallel(true)

	for door in door_pairs:
		var left := door.get_node(
			"Mechanism/Left"
		) as Sprite2D

		var right := door.get_node(
			"Mechanism/Right"
		) as Sprite2D

		brake.tween_property(
			left,
			"position:x",
			-door_open_distance,
			door_brake_time
		).set_trans(
			Tween.TRANS_QUAD
		).set_ease(
			Tween.EASE_OUT
		)

		brake.tween_property(
			right,
			"position:x",
			20.0 + door_open_distance,
			door_brake_time
		).set_trans(
			Tween.TRANS_QUAD
		).set_ease(
			Tween.EASE_OUT
		)

	await brake.finished

	doors_open = true

	print("[STATION] All doors opened.")
	
# ==========================================
# TRAIN ARRIVAL
# ==========================================

func _arrive_train() -> void:
	var tween := create_tween()

	tween.tween_property(
		train,
		"global_position",
		train_stop.global_position,
		arrival_duration
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_OUT
	)

	await tween.finished

func _exit_tree() -> void:
	if is_instance_valid(ari):
		ari.call("release_movement_lock", LOCK)

		ari.call(
			"release_movement_lock",
			BOUNDARY_LOCK
		)

func _physics_process(_delta: float) -> void:
	if not platform_ready:
		return

	if boundary_busy or dialogue_box.active:
		return

	if not is_instance_valid(ari):
		return

	var locks: Dictionary = ari.get("movement_locks")

	if not locks.is_empty():
		return

	var room := get_parent() as Node2D
	var point := room.to_local(ari.global_position)

	# Rechte Seite: Rückkehr zur Treppe.
	if point.x >= -60.0:
		_trigger_boundary("right", Vector2.LEFT)

	# Linkes Bahnsteigende.
	elif point.x <= -614.0:
		_trigger_boundary("left", Vector2.RIGHT)

	# Untere Bahnsteigkante.
	elif point.y >= -4.0:
		_trigger_boundary("bottom", Vector2.UP)


func _trigger_boundary(
	side: String,
	direction: Vector2
) -> void:
	boundary_busy = true

	ari.call(
		"request_movement_lock",
		BOUNDARY_LOCK
	)

	call_deferred(
		"_handle_boundary",
		side,
		direction
	)


func _handle_boundary(
	side: String,
	direction: Vector2
) -> void:
	await _boundary_knockback(direction)

	match side:
		"left":
			await iv.talk([
				"Wir brauchen nicht weiter als das zu laufen, der Zug wird gleich hier halten."
			])

		"bottom":
			await iv.talk([
				"Vorsicht! Nicht zu nah an der Bahnsteigkante stehen, Ari!"
			])

		"right":
			await _return_to_stairs()

	ari.call(
		"release_movement_lock",
		BOUNDARY_LOCK
	)

	boundary_busy = false


func _boundary_knockback(direction: Vector2) -> void:
	var remaining := 28.0
	var push_speed := 240.0

	while remaining > 0.0:
		await get_tree().physics_frame

		var distance := minf(
			remaining,
			push_speed * get_physics_process_delta_time()
		)

		var collision := ari.move_and_collide(
			direction * distance
		)

		remaining -= distance

		if collision != null:
			break

	ari.velocity = Vector2.ZERO
	

func _return_to_stairs() -> void:
	return_attempts += 1

	if return_resolved:
		await iv.talk([
			"Ari, es gibt kein Zurück mehr."
		])
		return

	# ERSTER VERSUCH
	if return_attempts == 1:
		await iv.talk([
			"Du willst zurück?",
			"Ari, es gibt kein Zurück mehr."
		])
		return

	# ZWEITER VERSUCH
	var choice: int = await _station_choice(
		[
			"Du willst zurück?",
			"Ari, es gibt kein Zurück mehr."
		],
		[
			"Noch kann ich zurück.",
			"Kein Zurück mehr. Auf den Zug warten."
		]
	)

	# CHOICE 2
	if choice == 1:
		await _accept_departure()
		return

	# CHOICE 1
	var second_choice: int = await _station_choice(
		[
			"Du willst \\T5ernsthaft\\T0 zurück?",
			"Ari, du willst zurück zu deiner Mutter...",
			"Welche dich wie eine willenlose Marionette behandelt?",
			"Welche all dein Wille und Wünsche egal sind?",
			"Willst du wirklich zurück zu einem Vater...",
			"Welcher in deiner Abwesenheiten deine Werke zerstört?",
			"Welcher bereit ist, ALLES zu opfern, nur um dich gesperrt zu halten?",
			"Ist es wirklich das, was du willst, Ari?",
			"Die Rückkehr in ein Haus mit Käfigstangen?"
		],
		[
			"Ich will zurück.",
			"Du hast recht. Kein Zurück."
		]
	)

	# CHOICE 4
	if second_choice == 1:
		await _accept_departure()
		return

	# CHOICE 3
	await _bird_story()


func _accept_departure() -> void:
	return_resolved = true

	await iv.talk([
		"Genau die richtige Einstellung, Ari!",
		"Es gibt keinen Grund, zurückzublicken.",
		"Du bist in sicherer Hand. Oder eben in sicherer Stimme, HA HA HA."
	])

	if not arrival_started:
		_begin_train_arrival()

		await iv.talk([
			"Oh, Ari! Der Zug kommt!"
		])


func _bird_story() -> void:
	return_resolved = true

	await iv.talk([
		"A R I . . .",
		"...",
		"Das erinnert mich an eine Geschichte.",
		"Es war ein mal ein kleiner Vogel, der in seinem Käfig aufwuchs.",
		"Je größer er wurde, desto mehr schränkte ihn sein eigener Käfig ein.",
		"Doch er konnte nichts dagegen tun. So lange nicht.",
		"Nicht bis irgendwann jemand erschien, um ihm zu helfen.",
		"Der Jemand befreite den Vogel aus dem Käfig...",
		"Doch das erste Gefühl der Freiheit schüchterte den Vogel ein!",
		"Er kehrte zurück in sein Nest... In sein Käfig."
	])

	if not arrival_started:
		_begin_train_arrival()

		await iv.talk([
			"Oh, Ari, der Zug!"
		])


func _station_choice(
	pages: Array,
	options: Array
) -> int:
	var writer: DialogueWriter = dialogue_box.writer

	var old_long_choices := writer.battle_long_choices

	writer.battle_long_choices = true

	var answer: int = await iv.talk(
		pages,
		options
	)

	writer.battle_long_choices = old_long_choices

	return answer
