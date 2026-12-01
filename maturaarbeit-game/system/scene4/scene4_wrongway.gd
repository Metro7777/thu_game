
extends Node2D

const Log_scene4_wrongway = preload("res://system/game_log.gd")

const LOCK := &"scene4_wrongway"
const STATION_PATH := "res://Levels/room_4_1.tscn"

const DOOR_OPEN := preload("res://textures/aridoor_open.png")
const DOOR_CLOSED := preload("res://textures/aridoor_closed.png")

@export_group("Scene 4 Story")

@export var station_light_radius := 400
@export var station_light_energy := 1.5
@export var station_dialogue_radius := 200.0

@export var hiding_speed := 520.0

var gassemeiden: int = 0
var gasse_attempts: int = 0

var station_announced := false
var station_loading := false
var scene4_ready := false
var engeweg_oben: Area2D
var alley_resolved := false
var bahnhof: Marker2D
var deckung: Marker2D
var engeweg_unten: Area2D
var house_door: Sprite2D
var door_blocker: StaticBody2D

const IVStory = preload(
	"res://system/dialogue/iv_story.gd"
)

const IV_PATH := "res://textures/dialogue/innervoice/"

const CAT_EYES := preload(IV_PATH + "iv_eyes_pupilcat.png")
const HORROR_MOUTH := preload(IV_PATH + "iv_mouth_horror.png")
const HORROR_TALK := preload(IV_PATH + "iv_mouth_horror2.png")


const FIRST_WARNINGS: Array[String] = [
	"Falsche Richtung!",
	"Stopp! Andere Richtung!",
	"Nicht da lang, Ari...",
	"Da geht's nicht zum Bahnhof, Ari!",
	"Halt! Das ist die falsche Strasse!"
]

@export var knockback_distance := 48.0
@export var knockback_speed := 240.0

@export_group("IV Voice")

@export var voice_pitch := 0.567
@export var pitch_variation := 0.067
@export var voice_volume := -3.0

var ari: CharacterBody2D
var dialogue_box: DialogueBox
var iv_voice: AudioStreamPlayer
var iv

var attempts: Dictionary = {}
var busy := false
var horror_active := false


func _ready() -> void:
	ari = get_tree().get_first_node_in_group(
		"player"
	) as CharacterBody2D

	dialogue_box = get_tree().get_first_node_in_group(
		"dialogue_box"
	) as DialogueBox

	if ari == null or dialogue_box == null:
		Log_scene4_wrongway.error(["[WRONGWAY] Ari or DialogueBox missing."])
		return

	# Bestehende IV-Stimme.
	iv_voice = AudioStreamPlayer.new()
	iv_voice.volume_db = voice_volume
	add_child(iv_voice)

	# Bestehende IV-Dialoglogik wiederverwenden.
	iv = IVStory.new()
	add_child(iv)
	iv.setup(self)

	# Jeden Strassenausgang einzeln registrieren.
	for child in get_children():
		if child is Area2D:
			var area := child as Area2D

			attempts[area] = 0

			area.body_entered.connect(
				_on_wrongway_entered.bind(area)
			)

			Log_scene4_wrongway.info(["[WRONGWAY] Registered: ", area.name])
	_setup_scene4()


func _play_iv_blip() -> void:
	IVVoice.play(iv_voice, voice_pitch, pitch_variation)


# ==========================================
# WRONGWAY DETECTION
# ==========================================

func _on_wrongway_entered(
	body: Node2D,
	area: Area2D
) -> void:
	if not scene4_ready:
		return
	if body != ari:
		return

	if busy or dialogue_box.active:
		return

	busy = true

	var count: int = int(attempts.get(area, 0)) + 1
	attempts[area] = count

	# Bewegungsrichtung VOR dem Movement-Lock sichern.
	var direction := ari.get_real_velocity().normalized()

	if direction.is_zero_approx():
		direction = Input.get_vector(
			"move_left",
			"move_right",
			"move_up",
			"move_down"
		).normalized()

	if direction.is_zero_approx():
		direction = Vector2(ari.get("facing_direction"))

	ari.call("request_movement_lock", LOCK)

	Log_scene4_wrongway.info([
		"[WRONGWAY] ",
		area.name,
		" | Attempt ",
		count
	])

	call_deferred(
		"_handle_wrongway",
		area,
		direction,
		count
	)


func _handle_wrongway(
	area: Area2D,
	direction: Vector2,
	count: int
) -> void:
	await _knockback(area, direction)
	await _play_warning(count)

	if horror_active:
		return

	ari.call("release_movement_lock", LOCK)
	busy = false


# ==========================================
# KNOCKBACK
# ==========================================

func _knockback(
	area: Area2D,
	direction: Vector2
) -> void:
	var remaining := knockback_distance

	while remaining > 0.0:
		await PauseClock.next_physics(get_tree())

		var distance := minf(
			remaining,
			knockback_speed * get_physics_process_delta_time()
		)

		var collision := ari.move_and_collide(
			-direction * distance
		)

		remaining -= distance

		if collision != null:
			break

	# Sicherstellen, dass Ari den Trigger verlassen hat.
	for i in range(12):
		await PauseClock.next_physics(get_tree())

		if not area.overlaps_body(ari):
			break

		var collision := ari.move_and_collide(
			-direction * 4.0
		)

		if collision != null:
			break


# ==========================================
# IV WARNINGS
# ==========================================

func _play_warning(count: int) -> void:
	match count:
		1:
			await iv.talk([FIRST_WARNINGS.pick_random()])

		2:
			await iv.talk(["Nein! Was machst du?!"])

		3:
			await iv.talk([
				"Ich hab dir gesagt, dass es da nicht lang geht!"
			])

		4:
			await iv.talk(["Falsche Richtung!"])

		5:
			await iv.talk([
				"F A L S C H E   R I C H T U N G ! ! !"
			])

		6, 7:
			await iv.talk(["Nein! Was machst du?!"])

		8, 9:
			await iv.talk(["..."])

		10:
			await iv.talk([
				"Ari.",
				"Es ist egal, wie oft du noch versuchst, dort langzugehen."
			])

			iv.talk([
				"\\T7ICH WERDE DICH NICHT DURCHLASSEN!"
			])

			_set_creepy_face()

			await dialogue_box.writer.finished

		11:
			await iv.talk(["..."])

		12:
			await iv.talk([
				"Du bist gar nicht Ari, oder?",
				"Wenn schon, dann benimm dich jetzt gefälligst."
			])

		13:
			await _fourth_wall_break()

		_:
			await iv.talk(["..."])


func _set_creepy_face() -> void:
	iv.expression_eyes = CAT_EYES
	iv.expression_mouth = HORROR_MOUTH
	iv.expression_talk = HORROR_TALK

	iv.eyes.texture = CAT_EYES
	iv._set_mouth(HORROR_MOUTH)

	# Kein Blinzeln während des Cat-Stares.
	iv.blink_elapsed = -100000.0


# ==========================================
# ATTEMPT 13 - FOURTH WALL BREAK
# ==========================================

func _fourth_wall_break() -> void:
	horror_active = true

	await iv.talk([
		"Ich sehe dich.",
		"Durch den Bildschirm."
	])

	var username := _get_computer_username()

	if username.is_empty():
		get_tree().quit()
		return

	var writer: DialogueWriter = dialogue_box.writer

	# Langsamer, zentrierter Benutzername.
	iv.talk([
		"\\s0\\ac\\T1" + username
	])

	_set_creepy_face()

	# Text innerhalb des Bereichs rechts vom Porträt zentrieren.
	writer.alignment_offset_x += 30.0

	# Weder Typing-Skip noch Weiterklicken erlauben.
	writer.skippable = false
	writer.set_process_unhandled_input(false)

	await _wait_until_halted()

	# Username fünf Sekunden lang stehen lassen.
	await PauseClock.timer(get_tree(), 5.0).timeout

	# Erste Lach-Dialogseite.
	_start_laugh_page()

	await _wait_until_halted()

	# Beim ersten Seitenumbruch beginnt der Horror.
	await _start_crashout()

func _start_crashout() -> void:
	horror_active = true

	_start_laugh_page()

	await _wait_until_halted()

	_laugh_forever()

	await _window_chaos()

func _get_computer_username() -> String:
	var username := ""

	for variable in ["USERNAME", "USER", "LOGNAME"]:
		username = OS.get_environment(variable).strip_edges()

		if not username.is_empty():
			break

	# Verhindert, dass Sonderzeichen des Benutzernamens
	# als DialogueWriter-Befehle interpretiert werden.
	for character in ["\\", "&", "/", "^", "\n", "\r"]:
		username = username.replace(character, " ")

	return username.strip_edges()


func _wait_until_halted() -> void:
	while not dialogue_box.writer.halted:
		await PauseClock.next_frame(get_tree())


# ==========================================
# ENDLESS LAUGHTER
# ==========================================

func _start_laugh_page() -> void:
	var writer: DialogueWriter = dialogue_box.writer

	var line := "A".repeat(25)

	var pages: Array[String] = [
		"\\s0\\T5" + line + "&" + line + "&" + line + "/"
	]

	writer.start(pages)

	writer.skippable = false
	writer.set_process_unhandled_input(false)

	_set_creepy_face()


func _laugh_forever() -> void:
	while horror_active and is_inside_tree():
		_start_laugh_page()
		await _wait_until_halted()


# ==========================================
# WINDOW CHAOS
# ==========================================

func _window_chaos() -> void:
	var window := get_window()

	window.mode = Window.MODE_WINDOWED

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# macOS benötigt gegebenenfalls etwas Zeit,
	# um den Fullscreen-Modus zu verlassen.
	for i in range(30):
		if window.mode == Window.MODE_WINDOWED:
			break

		await PauseClock.timer(get_tree(), 0.1).timeout

	if window.mode != Window.MODE_WINDOWED:
		get_tree().quit()
		return

	var usable := DisplayServer.screen_get_usable_rect(
		window.current_screen
	)

	var target_size := Vector2i(640, 480)

	if usable.size.x < 700 or usable.size.y < 540:
		target_size = Vector2i(320, 240)

	window.size = target_size

	await PauseClock.timer(get_tree(), 0.5).timeout

	if window.size != target_size:
		get_tree().quit()
		return

	while horror_active and is_inside_tree():
		if window.mode != Window.MODE_WINDOWED:
			get_tree().quit()
			return

		usable = DisplayServer.screen_get_usable_rect(
			window.current_screen
		)

		var available := usable.size - window.size - Vector2i(56, 56)

		if available.x <= 0 or available.y <= 0:
			get_tree().quit()
			return

		var before := window.position

		var target := usable.position + Vector2i(
			randi_range(28, available.x + 28),
			randi_range(28, available.y + 28)
		)

		if (target - before).length() < 40.0:
			target.x = usable.position.x + 28

			if absi(target.x - before.x) < 40:
				target.x += available.x

		window.position = target

		await PauseClock.timer(get_tree(), 0.25).timeout

		# Falls das Betriebssystem das Verschieben verhindert.
		if (window.position - before).length() < 8.0:
			get_tree().quit()
			return


func _input(event: InputEvent) -> void:
	if horror_active and event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			get_tree().quit()


func _exit_tree() -> void:
	if is_instance_valid(ari):
		ari.call("release_movement_lock", LOCK)
		

# ==========================================
# SCENE 4 - INITIALIZATION
# ==========================================

func _setup_scene4() -> void:
	var room := get_parent().get_parent()

	bahnhof = room.get_node_or_null(
		"Waypoints/bahnhof"
	) as Marker2D

	deckung = room.get_node_or_null(
		"Waypoints/deckung"
	) as Marker2D

	engeweg_unten = room.get_node_or_null(
		"PosDetect/Engeweg_unten"
	) as Area2D
	
	engeweg_oben = room.get_node_or_null(
		"PosDetect/Engeweg_oben"
	) as Area2D

	if is_instance_valid(engeweg_oben):
		engeweg_oben.body_entered.connect(
			_on_engeweg_oben_entered
		)

	house_door = room.get_node_or_null(
		"ArisDoor"
	) as Sprite2D
	
	door_blocker = room.find_child(
		"DoorBlocker",
		true,
		false
	) as StaticBody2D

	if is_instance_valid(door_blocker):
		door_blocker.collision_layer = 0
		door_blocker.collision_mask = 0

	if is_instance_valid(bahnhof):
		_create_station_light()
	else:
		Log_scene4_wrongway.warning(["[SCENE 4] Bahnhof waypoint missing."])

	if is_instance_valid(engeweg_unten):
		engeweg_unten.body_entered.connect(
			_on_engeweg_entered
		)

	if is_instance_valid(house_door):
		house_door.texture = DOOR_OPEN

	var main := get_tree().current_scene

	main.connect(
		"subscene_start_requested",
		_on_subscene_start_requested
	)
	
	
func _on_engeweg_oben_entered(body: Node2D) -> void:
	if body != ari:
		return

	if not scene4_ready:
		return

	if busy or dialogue_box.active or horror_active:
		return

	if alley_resolved or gassemeiden == 0:
		return

	busy = true
	alley_resolved = true
	gassemeiden = 0

	# Unteren Gassentrigger permanent deaktivieren.
	if is_instance_valid(engeweg_unten):
		engeweg_unten.set_deferred("monitoring", false)

	ari.call("request_movement_lock", LOCK)

	call_deferred("_resolve_alley")


func _resolve_alley() -> void:
	await iv.talk([
		"Schon wieder diese Gasse...",
		"Aber ich glaub, der von vorhin ist jetzt weg.",
		"...",
		"Beeil dich zum Bahnhof, Ari."
	])

	ari.call("release_movement_lock", LOCK)

	busy = false

	Log_scene4_wrongway.info(["[GASSE] Resolved. Lower trigger disabled."])


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	if subscene_id != "bye_home":
		return

	if scene4_ready or busy:
		return

	busy = true

	call_deferred("_scene4_intro")
	
# ==========================================
# HOUSE INTRO
# ==========================================

func _scene4_intro() -> void:
	var main := get_tree().current_scene

	while bool(main.get("subscene_transitioning")):
		await PauseClock.next_frame(get_tree())

	ari.call("request_movement_lock", LOCK)

	var room := get_parent().get_parent()

	var exit_marker := room.get_node_or_null(
		"Waypoints/haustuer_ausgang"
	) as Marker2D

	# Haustür geöffnet.
	if is_instance_valid(house_door):
		house_door.texture = DOOR_OPEN

	await PauseClock.timer(get_tree(), 0.5).timeout

	# Ari verlässt das Haus.
	if is_instance_valid(exit_marker):
		await _move_ari_to(
			exit_marker.global_position,
			100.0
		)

	await PauseClock.timer(get_tree(), 0.4).timeout

	# Ari dreht sich zur Haustür um.
	ari.set("facing_direction", Vector2i.UP)

	await PauseClock.timer(get_tree(), 0.3).timeout

	# Haustür schliessen.
	if is_instance_valid(house_door):
		house_door.texture = DOOR_CLOSED
	if is_instance_valid(door_blocker):
		door_blocker.collision_layer = 1

		for child in door_blocker.get_children():
			if child is CollisionShape2D:
				child.set_deferred("disabled", false)

	await PauseClock.timer(get_tree(), 0.8).timeout

		# IV spricht.
	var writer: DialogueWriter = dialogue_box.writer

	writer.message_started.connect(
		_on_intro_message_started
	)

	await iv.talk([
		"Wir werden uns so nicht mehr behandeln lassen, Ari.",
		"Es ist Zeit, dich von deinem Zuhause für eine Weile zu verabschieden.",
		"...",
		"Ich weiss, es muss sich schwer anfühlen.",
		"Aber du machst das Richtige.",
		"Für dich. Für mi-",
		"I-Ich meine, okay, laufen wir mal los.",
		"Bald geht die Sonne auf, wir müssen den ersten Zug erwischen.",
		"...",
		"Auf zum Bahnhof, Ari!"
	])

	writer.message_started.disconnect(
		_on_intro_message_started
	)

	ari.set("facing_direction", Vector2i.DOWN)

	ari.call("release_movement_lock", LOCK)

	busy = false
	scene4_ready = true

	Log_scene4_wrongway.info(["[SCENE 4] Intro finished."])

# ==========================================
# STATION LIGHT
# ==========================================

func _create_station_light() -> void:
	var resolution := 200
	var center := Vector2(99.5, 99.5)

	var image := Image.create_empty(
		resolution,
		resolution,
		false,
		Image.FORMAT_RGBA8
	)

	image.fill(Color.TRANSPARENT)

	for x in range(resolution):
		for y in range(resolution):
			var distance := Vector2(x, y).distance_to(center)

			var pixel_color := Color.TRANSPARENT

			if distance <= 15.0:
				pixel_color = Color("#FFFFFF")

			elif distance <= 25.0:
				pixel_color = Color("#FFFBE9EB")

			elif distance <= 35.0:
				pixel_color = Color("#FFF5CFD4")

			elif distance <= 45.0:
				pixel_color = Color("#FFF0B2B8")

			elif distance <= 55.0:
				pixel_color = Color("#FFE58F9C")

			elif distance <= 65.0:
				pixel_color = Color("#FFDA7380")

			elif distance <= 75.0:
				pixel_color = Color("#F5C65A63")

			elif distance <= 85.0:
				pixel_color = Color("#E5AF4447")

			elif distance <= 95.0:
				pixel_color = Color("#CE96372B")

			elif distance <= 100.0:
				pixel_color = Color("#BA822B14")

			image.set_pixel(x, y, pixel_color)

	var texture := ImageTexture.create_from_image(image)

	var light := Sprite2D.new()

	light.name = "StationLight"
	light.texture = texture
	light.centered = true

	light.scale = Vector2.ONE * (
		station_light_radius * 2.0 / float(resolution)
	)

	light.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	light.z_index = 50

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;
render_mode unshaded;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = COLOR;

	float visible_pixel = step(0.001, base.a);

	COLOR = vec4(
		mix(base.rgb, vec3(1.0), flash_amount),
		mix(base.a, 1.0, flash_amount) * visible_pixel
	);
}
"""

	var station_light_material := ShaderMaterial.new()
	station_light_material.shader = shader

	station_light_material.set_shader_parameter(
		"flash_amount",
		0.0
	)

	light.material = station_light_material

	bahnhof.add_child(light)

	Log_scene4_wrongway.info(["[SCENE 4] Pixelated station light created."])


# ==========================================
# STATION DETECTION
# ==========================================

func _process(_delta: float) -> void:
	if not scene4_ready:
		return

	if busy or horror_active or station_loading:
		return

	if dialogue_box.active:
		return

	if not is_instance_valid(ari):
		return

	var locks: Dictionary = ari.get("movement_locks")

	if not locks.is_empty():
		return

	# IV entdeckt den Bahnhof.
	if not station_announced:
		if is_instance_valid(bahnhof):
			var distance := ari.global_position.distance_to(
				bahnhof.global_position
			)

			if distance <= station_dialogue_radius:
				station_announced = true
				busy = true

				ari.call("request_movement_lock", LOCK)

				call_deferred("_announce_station")
				return

	# Bahnhof betreten.
	# Bahnhof betreten, sobald Ari den Lichtkern erreicht.
	if not is_instance_valid(bahnhof):
		return

	var core_radius := float(station_light_radius) * 0.15

	var core_distance := ari.global_position.distance_to(
		bahnhof.global_position
	)

	if core_distance <= core_radius:
		if not ResourceLoader.exists(STATION_PATH):
			return

		var light := bahnhof.get_node_or_null(
			"StationLight"
		) as Sprite2D

		if not is_instance_valid(light):
			return

		var station_light_material := light.material as ShaderMaterial

		if station_light_material == null:
			return

		station_loading = true
		busy = true

		ari.call("request_movement_lock", LOCK)

		var main := get_tree().current_scene

		main.call_deferred(
			"enter_scene4_station",
			station_light_material
		)


func _announce_station() -> void:
	await iv.talk([
		"Ah! Da ist auch schon der Bahnhof!",
		"Los, Ari, nichts wie rein mit uns da!"
	])

	ari.call("release_movement_lock", LOCK)

	busy = false


# ==========================================
# ALLEY DETECTION
# ==========================================

func _on_engeweg_entered(body: Node2D) -> void:
	if alley_resolved:
		return
	if body != ari:
		return

	if not scene4_ready:
		return

	if busy or dialogue_box.active or horror_active:
		return

	if not is_instance_valid(deckung):
		Log_scene4_wrongway.warning(["[SCENE 4] Deckung waypoint missing."])
		return

	busy = true

	gasse_attempts += 1

	var direction := ari.get_real_velocity().normalized()

	if direction.is_zero_approx():
		direction = Vector2(ari.get("facing_direction"))

	ari.call("request_movement_lock", LOCK)

	Log_scene4_wrongway.info([
		"[GASSE] Attempt ",
		gasse_attempts,
		" | gassemeiden = ",
		gassemeiden
	])

	call_deferred("_handle_alley", direction)


func _handle_alley(direction: Vector2) -> void:
	if gassemeiden == 0:

		# ERSTE BEGEGNUNG
		await _alley_warning()

		await _move_ari_to(
			deckung.global_position,
			hiding_speed
		)

		await iv.talk(
			[
				"...",
				"Du hörst jemandes Klapperstiefel in der Gasse."
			],
			[],
			false,
			false,
			false,
			false
		)

		await iv.talk([
			"Vielleicht ist es eine bessere Idee, die Gasse vorerst zu meiden.",
			"Wir müssen einen Umweg finden!"
		])

		gassemeiden = 1

		Log_scene4_wrongway.info(["[GASSE] gassemeiden = 1"])

	elif gasse_attempts == 2:

		# ZWEITE BEGEGNUNG
		await _move_ari_to(
			deckung.global_position,
			hiding_speed
		)

		await iv.talk([
			"Spinnst du?! Jemand hätte uns sehen können.",
			"Beeil dich zum Bahnhof, wir haben nicht viel Zeit."
		])

	else:

		# Weitere Versuche: normaler Rückstoss.
		await _knockback(
			engeweg_unten,
			direction
		)

		# Falls Ari noch in der Area steckt,
		# zurück zum sicheren Deckungspunkt.
		await PauseClock.next_physics(get_tree())

		if engeweg_unten.overlaps_body(ari):
			await _move_ari_to(
				deckung.global_position,
				hiding_speed
			)

		match gasse_attempts:
			20:
				await iv.talk([
					"Ari, geht's dir gut?"
				])

			50:
				await _alley_crashout()
				return

			_:
				await iv.talk(
					[
						"Schlechte Idee. Finde einen Umweg."
					],
					[],
					false,
					false,
					false,
					false
				)

	ari.call("release_movement_lock", LOCK)

	busy = false


# ==========================================
# FIRST WARNING - AUTOMATIC DISMISS
# ==========================================

func _alley_warning() -> void:
	iv.talk([
		"!!!",
		"Pass auf, da ist jemand!"
	])

	var serial: int = iv.local_talk_serial

	call_deferred(
		"_auto_close_last_page",
		serial,
		1.25
	)

	await dialogue_box.writer.finished


func _auto_close_last_page(
	serial: int,
	delay: float
) -> void:
	var writer: DialogueWriter = dialogue_box.writer

	# Warten, bis die letzte Dialogseite
	# vollständig geschrieben wurde.
	while dialogue_box.active:
		if int(iv.local_talk_serial) != serial:
			return

		if writer.halted and writer.ending:
			break

		await PauseClock.next_frame(get_tree())

	if not dialogue_box.active:
		return

	await PauseClock.timer(get_tree(), delay).timeout

	# Falls der Spieler bereits Interact gedrückt hat,
	# nicht versehentlich den nächsten Dialog schliessen.
	if int(iv.local_talk_serial) != serial:
		return

	if dialogue_box.active and writer.halted and writer.ending:
		writer._finish()


# ==========================================
# AUTOMATIC ARI MOVEMENT
# ==========================================

func _move_ari_to(
	target: Vector2,
	move_speed: float
) -> void:
	while ari.global_position.distance_to(target) > 1.0:
		await PauseClock.next_physics(get_tree())

		var difference := target - ari.global_position

		var direction := difference.normalized()

		if absf(direction.x) > absf(direction.y):
			ari.set(
				"facing_direction",
				Vector2i(int(signf(direction.x)), 0)
			)
		else:
			ari.set(
				"facing_direction",
				Vector2i(0, int(signf(direction.y)))
			)

		var step := difference.limit_length(
			move_speed * get_physics_process_delta_time()
		)

		var collision := ari.move_and_collide(step)

		if collision != null:
			Log_scene4_wrongway.warning([
				"[SCENE 4] Automatic movement obstructed."
			])

			# Nur beim Verstecken notfalls direkt
			# auf den sicheren Marker versetzen.
			if is_instance_valid(deckung):
				if target.is_equal_approx(deckung.global_position):
					ari.global_position = target

			return

	ari.global_position = target
	ari.velocity = Vector2.ZERO


# ==========================================
# ALLEY ATTEMPT 50
# ==========================================

func _alley_crashout() -> void:
	horror_active = true

	var username := _get_computer_username()

	var pages: Array[String] = [
		"Okay, der Zug ist abgefahren.",
		"Ari, du hast- Wobei nein."
	]

	if not username.is_empty():
		pages.append(
			username
			+ " du hast \\T3glatt\\T0 versagt."
		)

	iv.talk(pages)

	var writer: DialogueWriter = dialogue_box.writer

	# Pupilcat auf jeder Dialogseite beibehalten.
	writer.message_started.connect(
		_on_creepy_message_started
	)

	_set_creepy_face()

	await writer.finished

	writer.message_started.disconnect(
		_on_creepy_message_started
	)

	if username.is_empty():
		get_tree().quit()
		return

	await _start_crashout()


func _on_creepy_message_started(
	_message_index: int
) -> void:
	_set_creepy_face()

func _on_intro_message_started(
	message_index: int
) -> void:
	var writer: DialogueWriter = dialogue_box.writer

	var page: String = writer.messages[message_index]

	if not page.begins_with("Für dich. Für mi-"):
		return

	# Diese Dialogseite darf nicht geskippt werden.
	writer.set_process_unhandled_input(false)

	# Warten, bis IV den Satz ausgesprochen hat.
	while not writer.halted:
		await PauseClock.next_frame(get_tree())

	# Abrupter Abbruch.
	await PauseClock.timer(get_tree(), 0.08).timeout

	if not dialogue_box.active:
		return

	if writer.msg_no != message_index:
		return

	iv_voice.stop()

	# Sofort zur nächsten Dialogseite wechseln.
	writer._next_message()

	# Normale Dialogsteuerung wiederherstellen.
	writer.set_process_unhandled_input(true)
