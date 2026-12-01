
extends Node2D

const Log_scene4_station_director = preload("res://system/game_log.gd")

const LOCK := &"station_intro"
@onready var station_rain: Node = (
	get_parent().get_node("Rain")
)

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
	"res://system/dialogue/iv_story.gd"
)

const BOARDING_LOCK := &"station_boarding"

const IV_WINK := preload(
	"res://textures/dialogue/innervoice/iv_eyes_big_wink.png"
)

const ARRIVAL_LOCK := &"station_arrival"

@export_group("Train Boarding")

@export var boarding_speed := 30.0
@export var boarding_depth := 15.0

@export var interior_color := Color("#0B102B")

@export var departure_duration := 3.5

var boarding_started := false

var departure_camera: Camera2D

var original_ari_material: Material
var original_ari_mask: int
var boarding_visuals_saved := false

var original_dialogue_layer := -1


const BOUNDARY_LOCK := &"station_boundary"

var dialogue_box: DialogueBox
var iv
var iv_voice: AudioStreamPlayer

var platform_ready := false
var boundary_busy := false
var return_attempts := 0
var return_resolved := false

var arrival_started := false
var revi_dialogue_shown := false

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
	IVVoice.play(iv_voice, 0.567, 0.067)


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

	var additions := get_parent().get_node(
		"BahnsteigAdditions"
	) as Sprite2D

	additions.z_index = -1

	platform_ready = true
	station_rain.call(
		"fade_rain_to",
		0.15,
		train_wait
	)

	ari.call("release_movement_lock", LOCK)

	# Wartezeit läuft nur während freier Bewegung.
	var remaining := train_wait

	while not arrival_started and remaining > 0.0:
		await PauseClock.next_frame(get_tree())

		if boundary_busy or dialogue_box.active:
			continue

		remaining -= get_process_delta_time()

		if (
			not revi_dialogue_shown
			and train_wait - remaining >= 3.5
		):
			await _revi_encouragement()

	# Normale Zugeinfahrt, falls der Spieler
	# nicht zur Unterführung zurückkehrt.
	if not arrival_started:
		_begin_train_arrival()

func _revi_encouragement() -> void:
	if revi_dialogue_shown:
		return

	revi_dialogue_shown = true
	ari.call("request_movement_lock", LOCK)

	await iv.talk([
		"Ari, weisst du, was mir gerade einfällt?",
		"Revi lebt doch in Tigergard!",
		"Du könntest ihn endlich wieder besuchen!",
		"Ihr seid schliesslich für immer beste Freunde, nicht wahr?",
		"Ein Wiedersehen nach all den Jahren wäre doch ganz nett, findest du nicht?",
		"Siehst du, Ari?",
		"Vielleicht ist es gar nicht so schlimm, von zuhause wegzugehen.",
		"Vielleicht ist es sogar der Anfang von etwas Schönem."
	])

	ari.call("release_movement_lock", LOCK)


func _begin_train_arrival() -> void:
	if arrival_started:
		return

	arrival_started = true
	station_rain.call(
		"fade_rain_to",
		0.0,
		arrival_duration
	)

	_create_train()

	call_deferred("_finish_train_arrival")


func _finish_train_arrival() -> void:
	await _arrive_train()

	train_arrived = true
	station_rain.call(
		"fade_rain_to",
		0.0,
		0.0
	)

	station_rain.hide()

	Log_scene4_station_director.info(["[STATION] Train arrived."])

	_announce_train_boarding()

	await PauseClock.timer(get_tree(), 0.6).timeout

	await _open_train_doors()
	
	
func _announce_train_boarding() -> void:
	ari.call(
		"request_movement_lock",
		ARRIVAL_LOCK
	)

	# Einen eventuell laufenden IV-Dialog
	# zuerst vollständig beenden lassen.
	while boundary_busy or dialogue_box.active:
		await PauseClock.next_frame(get_tree())

	await iv.talk([
		"Ari, steig in den Zug ein."
	])

	ari.call(
		"release_movement_lock",
		ARRIVAL_LOCK
	)


func _walk_upstairs() -> void:
	var target := stairs_top.global_position

	while ari.global_position.distance_to(target) > 1.0:
		await PauseClock.next_physics(get_tree())

		var difference := (
			target - ari.global_position
		)

		var step := difference.limit_length(
			stairs_speed
			* get_physics_process_delta_time()
		)

		var collision := ari.move_and_collide(step)

		if collision != null:
			Log_scene4_station_director.warning([
				"[STATION] Stairs movement blocked."
			])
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

	Log_scene4_station_director.info([
		"[STATION] Train generated: ",
		offset,
		" px."
	])

func _add_train_door(
	carriage: Sprite2D,
	door_position: Vector2
) -> void:
	var door := Node2D.new()

	door.position = door_position + Vector2(0, -1)
	door.z_index = 0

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
	await PauseClock.timer(get_tree(),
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

	Log_scene4_station_director.info(["[STATION] All doors opened."])
	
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
		ari.call("release_movement_lock", BOUNDARY_LOCK)
		ari.call("release_movement_lock", BOARDING_LOCK)
		ari.call(
			"release_movement_lock",
			ARRIVAL_LOCK
		)

		if boarding_visuals_saved:
			ari.show()
			ari.collision_mask = original_ari_mask

			var sprite := ari.get_node_or_null(
				"Sprite2D"
			) as Sprite2D

			if is_instance_valid(sprite):
				sprite.material = original_ari_material

			var camera := ari.get_node_or_null(
				"Camera2D"
			) as Camera2D

			if is_instance_valid(camera):
				camera.make_current()

	if (
		original_dialogue_layer != -1
		and is_instance_valid(dialogue_box)
	):
		dialogue_box.layer = original_dialogue_layer

func _physics_process(_delta: float) -> void:
	if boarding_started:
		return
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
	
	if _try_board_train():
		return

	# Rechte Seite: Rückkehr zur Treppe.
	if point.x >= -60.0:
		_trigger_boundary("right", Vector2.LEFT)

	# Linkes Bahnsteigende.
	elif point.x <= -614.0:
		_trigger_boundary("left", Vector2.RIGHT)

	# Untere Bahnsteigkante.
	elif point.y >= -4.0:
		_trigger_boundary("bottom", Vector2.UP)

func _try_board_train() -> bool:
	if not doors_open:
		return false

	if not Input.is_action_pressed("move_up"):
		return false

	for door in door_pairs:
		var entrance := door.global_position + Vector2(
			20.0,
			49.0
		)

		var difference := (
			ari.global_position - entrance
		)

		if absf(difference.x) > 14.0:
			continue

		if difference.y < -2.0 or difference.y > 16.0:
			continue

		boarding_started = true

		ari.call(
			"request_movement_lock",
			BOARDING_LOCK
		)

		call_deferred(
			"_board_train",
			entrance
		)

		return true

	return false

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
				"Wir brauchen nicht weiterzulaufen. Der Zug wird gleich hier halten."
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
		await PauseClock.next_physics(get_tree())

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
	if train_arrived:
		await iv.talk([
			"Ari, steig in den Zug ein."
		])
		return

	if arrival_started:
		await iv.talk([
			"Oh, Ari! Der Zug kommt!"
		])
		return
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
			"Der dein Wille und deine Wünsche egal sind?",
			"Willst du wirklich zurück zu einem Vater...",
			"Welcher in deiner Abwesenheit deine Werke zerstört?",
			"Welcher bereit ist, ALLES zu opfern, nur um dich eingesperrt zu halten?",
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
		await _revi_encouragement()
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
		"Es war einmal ein kleiner Vogel, der in seinem Käfig aufwuchs.",
		"Je grösser er wurde, desto mehr schränkte ihn sein eigener Käfig ein.",
		"Doch er konnte nichts dagegen tun. So lange nicht.",
		"Nicht bis irgendwann jemand erschien, um ihm zu helfen.",
		"Der Jemand befreite den Vogel aus dem Käfig...",
		"Doch das erste Gefühl der Freiheit schüchterte den Vogel ein!",
		"Er kehrte zurück in sein Nest... In seinen Käfig."
	])

	if not arrival_started:
		await _revi_encouragement()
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

func _freeze_station_camera() -> void:
	var camera := ari.get_node(
		"Camera2D"
	) as Camera2D

	departure_camera = Camera2D.new()
	departure_camera.name = "DepartureCamera"

	add_child(departure_camera)

	departure_camera.global_position = (
		camera.get_screen_center_position()
	)

	departure_camera.zoom = camera.zoom

	departure_camera.make_current()
	departure_camera.reset_smoothing()
	
func _board_train(entrance: Vector2) -> void:
	var sprite := ari.get_node(
		"Sprite2D"
	) as Sprite2D

	original_ari_material = sprite.material
	original_ari_mask = ari.collision_mask
	boarding_visuals_saved = true

	_freeze_station_camera()

	# Nur während des kontrollierten Einstiegs
	# darf Ari die Bahnsteigkollision passieren.
	ari.collision_mask = 0

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;
render_mode unshaded;

uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cabin_color : source_color;

void fragment() {
	COLOR.rgb = mix(
		COLOR.rgb,
		cabin_color.rgb,
		darkness
	);
}
"""

	var boarding_material := ShaderMaterial.new()
	boarding_material.shader = shader

	boarding_material.set_shader_parameter(
		"cabin_color",
		interior_color
	)

	boarding_material.set_shader_parameter(
		"darkness",
		0.0
	)

	sprite.material = boarding_material

	ari.set(
		"facing_direction",
		Vector2i.UP
	)

	# Zuerst exakt vor der Tür ausrichten.
	var alignment_target := Vector2(
		entrance.x,
		ari.global_position.y
	)

	await _walk_boarding_to(
		alignment_target,
		boarding_material,
		entrance.y
	)

	# Anschliessend in den Zug hineinlaufen.
	var inside_target := entrance + Vector2(
		0.0,
		-boarding_depth
	)

	await _walk_boarding_to(
		inside_target,
		boarding_material,
		entrance.y
	)

	boarding_material.set_shader_parameter(
		"darkness",
		1.0
	)

	# Ari ist nun vollständig im Innenraum.
	ari.hide()

	await _close_train_doors()

	await PauseClock.timer(get_tree(),
		0.8
	).timeout

	await _depart_train()

	await _station_ending()
	
func _walk_boarding_to(
	target: Vector2,
	boarding_material: ShaderMaterial,
	entrance_y: float
) -> void:
	var cursor := ari.global_position

	while cursor.distance_to(target) > 0.1:
		await PauseClock.next_physics(get_tree())

		cursor = cursor.move_toward(
			target,
			boarding_speed
			* get_physics_process_delta_time()
		)

		ari.global_position = cursor.round()

		var entered_pixels := floorf(
			entrance_y - ari.global_position.y
		)

		var darkness := clampf(
			entered_pixels / boarding_depth,
			0.0,
			1.0
		)

		boarding_material.set_shader_parameter(
			"darkness",
			darkness
		)

	ari.global_position = target.round()
	ari.velocity = Vector2.ZERO
	
func _close_train_doors() -> void:
	if not doors_open:
		return

	doors_open = false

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
			0.0,
			door_slide_time + door_brake_time
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_IN_OUT
		)

		slide.tween_property(
			right,
			"position:x",
			20.0,
			door_slide_time + door_brake_time
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_IN_OUT
		)

	await slide.finished

	var inward := create_tween()
	inward.set_parallel(true)

	for door in door_pairs:
		door.get_node("Mechanism/Left").hide()
		door.get_node("Mechanism/Right").hide()
		door.get_node("Mechanism/Closed").show()

		var mechanism := door.get_node(
			"Mechanism"
		) as Node2D

		inward.tween_property(
			mechanism,
			"position:y",
			0.0,
			door_outward_time
		).set_trans(
			Tween.TRANS_SINE
		).set_ease(
			Tween.EASE_IN_OUT
		)

	await inward.finished

	Log_scene4_station_director.info(["[STATION] Doors closed."])
	
func _depart_train() -> void:
	var train_length := float(
		HEAD.get_width()
		+ WAGON.get_width() * 3
		+ REAR.get_width()
	)

	var target := train.global_position + Vector2(
		train_length + 80.0,
		0.0
	)

	var departure := create_tween()

	departure.tween_property(
		train,
		"global_position",
		target,
		departure_duration
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_IN
	)

	await departure.finished

	train.hide()

	Log_scene4_station_director.info(["[STATION] Train departed."])
	
func _station_ending() -> void:
	# Leere IV-Dialogbox öffnen.
	iv.talk([""])

	var writer: DialogueWriter = dialogue_box.writer

	# Interact selbst verarbeiten, damit die Box
	# nicht sofort geschlossen wird.
	writer.set_process_unhandled_input(false)

	while not writer.halted:
		await PauseClock.next_frame(get_tree())

	# Bereits gehaltene Interact-Taste ignorieren.
	while Input.is_action_pressed("interact"):
		await PauseClock.next_frame(get_tree())

	# Auf einen neuen Interact warten.
	while not Input.is_action_just_pressed("interact"):
		await PauseClock.next_frame(get_tree())

	# IV zwinkert.
	iv.expression_eyes = IV_WINK
	iv.eyes.texture = IV_WINK

	# Automatisches Blinzeln vorübergehend verhindern.
	iv.blink_elapsed = -10000.0

	await PauseClock.timer(get_tree(),
		1.45
	).timeout

	await _station_blackout()
	

func _station_blackout() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StationBlackout"
	layer.layer = 130

	add_child(layer)

	var black := ColorRect.new()

	black.color = Color(0, 0, 0, 0)
	black.size = get_viewport_rect().size
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE

	layer.add_child(black)

	var fade := create_tween()

	fade.tween_property(
		black,
		"color:a",
		1.0,
		0.8
	)

	await fade.finished

	dialogue_box.writer._finish()

	await PauseClock.next_frame(get_tree())

	await PauseClock.timer(get_tree(), 0.8).timeout

	var main := get_tree().current_scene

	# Schwarzblende muss Roomwechsel überleben.
	layer.reparent(main)

	Log_scene4_station_director.info(["[STATION] Departure completed."])

	main.call_deferred(
		"enter_scene4_finale",
		layer,
		black
	)
