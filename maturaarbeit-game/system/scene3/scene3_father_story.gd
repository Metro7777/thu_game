
extends Node

const Log_scene3_father_story = preload("res://system/game_log.gd")

signal sequence_finished


const FATHER_TEXTURE := preload(
	"res://textures/sprites/father_spritesheet.png"
)

const FATHER_ARMS_UP_TEXTURE := preload("res://textures/sprites/father_armsup.png")

const COUNTDOWN_MUSIC := preload(
	"res://audio/music/one_minute_left.mp3"
)

const DUST_TEXTURE := preload(
	"res://textures/tilemaps/dust.png"
)

const IV_CAT_EYES := preload(
	"res://textures/dialogue/innervoice/iv_eyes_pupilcat.png"
)

const LOCK: StringName = &"scene3_father"

const FATHER_SPEED := 160.0
const FATHER_RUN_SPEED := 280.0
const ARI_RUN_SPEED := 260.0

const MUSIC_LOOP_START := 13.55
const MUSIC_END := 25.39

const VACUUM_EXIT_LOCK := &"vacuum_exit_warning"

const INITIAL_FINE_DUST_GOAL := 12
const FINE_DUST_PASSES := 3
const TABLE_CHOICE_TIME := 2.0

enum Stage {
	IDLE,
	FIRST_CONFRONTATION,
	VACUUM_SECOND,
	RESCUE,
	WAIT_FOR_CALCBOARD,
	FINAL_CONFRONTATION,
	DONE
}

var stage := Stage.IDLE

var director
var story

var room: Node2D
var ari: CharacterBody2D
var box: DialogueBox
var tile_map: TileMapLayer

var father: CharacterBody2D
var party: PartyFollowController

var party_attached := false
var original_collision_layer := 0
var original_collision_mask := 0

var waypoints: Dictionary = {}

var fine_dust: Array[Sprite2D] = []
var floor_positions: Array[Vector2] = []

var dust_contacts: Dictionary = {}

var cleaned_fine_dust := 0
var initial_dust_goal := INITIAL_FINE_DUST_GOAL

var extra_dust: Sprite2D
var extra_dust_pending := false
var extra_dust_level := 0

var cleanliness := 90.0

var music: AudioStreamPlayer
var timer_running := false
var timer_duration := 0.0
var timer_elapsed := 0.0
var warning_given := false

var timer_bar: ColorRect
var timer_label: Label

var resisting := false
var resistance_presses := 0

var timer_pause_phase := 0.0
var exit_warning_running := false

# ==========================================
# INITIALIZATION / CLEANUP
# ==========================================

func setup(scene_director: Node) -> void:
	director = scene_director

	room = director.room
	ari = director.ari
	box = director.dialogue_box
	tile_map = director.tile_map

	story = director._get_electronics_story()

	for i in range(1, 5):
		var marker := room.get_node_or_null(
			"FatherWaypoints/%d" % i
		) as Marker2D

		if marker == null:
			Log_scene3_father_story.error([
				"[FATHER] Missing waypoint %d" % i
			])
			return

		waypoints[i] = marker

	party = PartyFollowController.new()
	party.name = "FatherParty"

	add_child(party)

	music = AudioStreamPlayer.new()
	music.stream = COUNTDOWN_MUSIC
	music.bus = &"Music"
	music.volume_db = -3.0

	add_child(music)

	music.finished.connect(_on_music_finished)


func _exit_tree() -> void:
	if is_instance_valid(music):
		music.stop()

	if is_instance_valid(ari):
		_leave_father_party()

		ari.release_movement_lock(LOCK)

		ari.release_movement_lock(VACUUM_EXIT_LOCK)





# ==========================================
# FATHER MOVEMENT
# ==========================================

func _wp(index: int) -> Vector2:
	var marker: Marker2D = waypoints[index]

	return marker.global_position


func _spawn_father(index: int) -> void:
	if is_instance_valid(father):
		father.queue_free()

	father = CharacterBody2D.new()
	father.name = "Father"

	# Geskriptete Bewegung ohne Blockaden.
	father.collision_layer = 0
	father.collision_mask = 0

	var visual := WalkingAnimator.new()

	visual.name = "Sprite2D"
	visual.texture = FATHER_TEXTURE
	visual.hframes = 3
	visual.vframes = 4
	visual.frame = 1

	visual.position.y = (
		-float(FATHER_TEXTURE.get_height()) / 8.0
	)

	father.add_child(visual)
	room.add_child(father)

	father.global_position = _wp(index)


func _set_father_arms_up(enabled: bool) -> void:
	if not is_instance_valid(father):
		return
	var visual := father.get_node_or_null("Sprite2D") as WalkingAnimator
	if visual == null:
		return
	visual.set_physics_process(false)
	visual.frame = 0
	visual.hframes = 1 if enabled else 3
	visual.vframes = 1 if enabled else 4
	visual.texture = FATHER_ARMS_UP_TEXTURE if enabled else FATHER_TEXTURE
	visual.position.y = -float(visual.texture.get_height()) / (2.0 if enabled else 8.0)
	if not enabled:
		visual.last_position = father.global_position
		visual.visual_direction = Vector2i.DOWN
		visual._reset_walk()
		visual.frame = 1
		visual.set_physics_process(true)


func _walk(
	actor: Node2D,
	target: Vector2,
	speed: float
) -> void:
	var distance := actor.global_position.distance_to(
		target
	)

	if distance <= 0.5:
		return

	var tween := create_tween()

	tween.set_process_mode(
		Tween.TWEEN_PROCESS_PHYSICS
	)

	tween.tween_property(
		actor,
		"global_position",
		target,
		maxf(distance / speed, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished


func _walk_father_route(
	route: Array,
	speed: float
) -> void:
	for index in route:
		await _walk(
			father,
			_wp(int(index)),
			speed
		)


func _join_father_party() -> void:
	if party_attached:
		return

	original_collision_layer = ari.collision_layer
	original_collision_mask = ari.collision_mask

	party.stop_tracking()
	party.start_tracking()

	party.handoff_to(
		father,
		ari.global_position - father.global_position
	)

	party.add_follower(ari)

	party_attached = true


func _leave_father_party() -> void:
	if not party_attached:
		return

	party.stop_tracking()

	ari.collision_layer = original_collision_layer
	ari.collision_mask = original_collision_mask

	party_attached = false




# ==========================================
# DIALOGUE
# ==========================================

func _dad(
	lines: Array,
	options: Array = [],
	slow: bool = false
) -> int:
	var messages: Array[String] = []

	for line in lines:
		var formatted := (
			box.writer.markup.format_message(
				String(line),
				32
			)
		)

		var rows := formatted.split("&", true)

		for i in range(0, rows.size(), 3):
			var page := "&".join(
				rows.slice(
					i,
					mini(i + 3, rows.size())
				)
			)

			var text_type := "\\TL" if slow else "\\TF"

			messages.append(
				text_type
				+ "\\c#FF2020"
				+ page
				+ "\\c0\\T0"
			)

	var answer: int = await story.talk(
		messages,
		options,
		false,
		false,
		false,
		false
	)

	return answer


func _dad_shout(line: String) -> void:
	await story.talk(
		["\\T9\\c#FF2020" + line + "\\c0\\T0"],
		[],
		false,
		false,
		true,
		false
	)


func _iv(lines: Array) -> void:
	await story.talk(lines)


func _play_centered_iv(
	parent: CanvasLayer,
	messages: Array[String],
	text_color: Color,
	rate_multiplier: float = 1.0,
	can_skip: bool = true
) -> void:
	await box.play_presented(messages, [], {
		"layer": parent.layer + 1,
		"center_vertical": true,
		"charline": 36,
		"color": text_color,
		"rate": rate_multiplier,
		"skippable": can_skip,
		"blip": Callable(director, "_play_iv_blip")
	})




# ==========================================
# FIRST CONFRONTATION / SECOND VACUUM
# ==========================================

func start() -> void:
	if stage != Stage.IDLE:
		return

	if waypoints.size() != 4:
		return

	stage = Stage.FIRST_CONFRONTATION

	ari.request_movement_lock(LOCK)

	_spawn_father(1)

	await _walk(
		father,
		director.doors.ari_door.global_position
			+ Vector2(0, -32),
		FATHER_RUN_SPEED
	)

	director.doors.set_ari_door_closed(false)


	await _walk_father_route(
		[2],
		FATHER_RUN_SPEED
	)

	await _dad(
		["Sag mal, spinnst du?!"],
		["Warum?", "Zuhören"]
	)

	var answer := await _dad(
		[
			"NENNST DU DAS \"FERTIG\"?!",
			"ICH HAB DIR GESAGT, DU SOLLST STAUBSAUGEN!",
			"UND WAS SEHE ICH!",
			"DAS KLEINE MISTSTÜCK BESCHÄFTIGT SICH WIEDER MIT MÜLL UND MIST, HARDVERDAMMT!"
		],
		[
			"Aber ich hab doch gestaubsaugt!",
			"Du hast meine Sachen zerstört!"
		]
	)

	if answer == 0:
		await _dad_shout("WWWAAAS????!!!")

		await _dad([
			"DU NENNST DAS GESTAUBSAUGT?!",
			"ICH NENNE DAS TODESLUST!",
			"BEWEG DEINEN ARSCH SOFORT INS WOHNZIMMER!"
		])

	else:
		await _dad([
			"DEINE SACHEN?!",
			"DAS IST ALLES MEINS!"
		])

		for line in [
			"MEIN HAUS!",
			"MEINE ZIMMER!",
			"MEINE SCHALTKREISE!",
			"MEIN ALLES!",
			"SELBST DEIN LEBEN GEHÖRT MIR!",
			"ICH HAB DICH GROSSGEZOGEN!"
		]:
			await _dad_shout(line)

		await _dad(
			["Du bist mir A L L E S schuldig, Ari."],
			[],
			true
		)

		await _dad([
			"Das Geringste, was du tun kannst, ist es, gefälligst ordentlich zu staubsaugen.",
			"Du kommst jetzt sofort mit und machst es richtig!"
		])

	# Staub für Vaters Demonstration vorbereiten.

	_prepare_fine_dust()

	# Ari zuerst zum inneren Waypoint führen.
	await _walk(
		ari,
		_wp(2),
		FATHER_SPEED
	)

	_join_father_party()

	# Erst loslaufen, sobald Ari eingereiht ist.
	while party.joining.has(ari):
		await PauseClock.next_physics(get_tree())

		if not is_inside_tree():
			return


	await _walk_father_route(
		[2, 1, 3, 4],
		FATHER_SPEED
	)

	await _vacuum_second_intro()


func _collect_floor_positions() -> void:
	floor_positions.clear()

	var polygon := PackedVector2Array()

	for marker in director.dust_markers.get_children():
		if marker is Marker2D:
			polygon.append(marker.global_position)

	for cell in tile_map.get_used_cells():
		var data := tile_map.get_cell_tile_data(cell)

		if data == null:
			continue

		if data.get_collision_polygons_count(0) > 0:
			continue

		if data.z_index > 0:
			continue

		var world := tile_map.to_global(
			tile_map.map_to_local(cell)
		)

		if Geometry2D.is_point_in_polygon(
			world,
			polygon
		):
			floor_positions.append(world)


func _prepare_fine_dust() -> void:
	_collect_floor_positions()

	fine_dust.clear()
	dust_contacts.clear()

	if not is_instance_valid(director.dust_layer):
		var layer := Node2D.new()

		layer.name = "DustLayer"
		layer.z_index = -2

		room.add_child(layer)

		layer.transform = tile_map.transform

		director.dust_layer = layer

		tile_map.z_index = -3

	var dust_layer: Node2D = director.dust_layer

	for child in dust_layer.get_children():
		if not child is Sprite2D:
			continue

		if child.is_queued_for_deletion():
			continue

		if int(child.get_meta("dust_size", 20)) <= 4:
			child.set_meta("vacuum_passes", 0)

			fine_dust.append(child)

	# Auch beim Dev-Skip muss Staub vorhanden sein.
	var candidates := floor_positions.duplicate()
	candidates.shuffle()

	for world in candidates:
		if fine_dust.size() >= INITIAL_FINE_DUST_GOAL:
			break

		_spawn_fine_dust(world, 2)

	initial_dust_goal = maxi(
		1,
		mini(
			INITIAL_FINE_DUST_GOAL,
			fine_dust.size()
		)
	)


func _spawn_fine_dust(
	world_position: Vector2,
	size_px: int
) -> Sprite2D:
	var dust_layer: Node2D = director.dust_layer

	var dust := Sprite2D.new()

	dust.texture = DUST_TEXTURE

	dust.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	dust.scale = Vector2.ONE * (
		float(size_px)
		/ float(DUST_TEXTURE.get_width())
	)

	dust.modulate.a = 0.6

	dust.set_meta("dust_size", size_px)
	dust.set_meta("vacuum_passes", 0)

	dust_layer.add_child(dust)

	dust.global_position = world_position.round()

	fine_dust.append(dust)

	return dust


func _nearest_floor_position(
	world: Vector2
) -> Vector2:
	var nearest := world
	var best := INF

	for point in floor_positions:
		var distance := world.distance_to(point)

		if distance < best:
			best = distance
			nearest = point

	return nearest


func _walk_to_dust(dust: Sprite2D) -> void:
	var point := _nearest_floor_position(
		dust.global_position
	)

	var target := point + Vector2(0, 8)

	await _walk(
		father,
		target,
		FATHER_RUN_SPEED
	)


func _vacuum_second_intro() -> void:
	var main := get_tree().current_scene

	main.call(
		"advance_subscene_to",
		"electronics_story",
		"vacuum_second"
	)

	await _dad(
		["Ari, ich habe eine Frage an dich."],
		["Ja?", "Ist mir egal"]
	)

	await _dad([
		"UNTERBRICH MICH GEFÄLLIGST NICHT!!!",
		"ICH WOLLTE FRAGEN, OB DU BLIND BIST, ABER WEN FRAG ICH ÜBERHAUPT?!"
	])

	var examples := fine_dust.duplicate()

	examples.shuffle()

	var used_positions: Array[Vector2] = []
	var demonstrated := 0

	for dust in examples:
		if demonstrated >= 3:
			break

		if not is_instance_valid(dust):
			continue

		if dust.global_position.x > 50.0:
			continue

		var target := _nearest_floor_position(
			dust.global_position
		)

		if target.x > 50.0:
			continue


		var too_close := false

		for point in used_positions:
			if point.distance_to(
				dust.global_position
			) < 30.0:
				too_close = true
				break

		if too_close:
			continue

		used_positions.append(dust.global_position)

		await _walk_to_dust(dust)

		match demonstrated:
			0:
				await _dad(["DA! STAUB!"])

			1:
				await _dad(["DA! SCHMUTZ!"])

			2:
				await _dad([
					"DA! SIEHST DU ES, ARI?!",
					"IST DAS STAUB? SCHON, ODER?!",
					"MACH ES JETZT GEFÄLLIGST RICHTIG, HARDVERDAMMT!"
				])

		demonstrated += 1

	_leave_father_party()

	await _walk_father_route(
		[4],
		FATHER_SPEED
	)

	await _dad([
		"...",
		"Du...",
		"DU BIST DER GRUND FÜR ALLES!"
	])

	await _walk_father_route(
		[3],
		FATHER_SPEED
	)

	father.queue_free()
	father = null

	# Sauberkeitsanzeige wieder laden.
	director.cleanliness = 90.0

	director._create_hud()

	_update_vacuum_hud()

	await _iv([
		"Schon wieder...",
		"Sorry, Ari, ich hätte dich nicht motivieren sollen, so früh mit dem Staubsaugen aufzuhören.",
		"Über den feineren Staub muss man mehrmals drübergehen, bis der weg ist.",
		"Generell...",
		"Generell ist es nicht wirklich möglich, ALLEN Staub loszuwerden, Ari..."
	])

	# Automatische Unterbrechung.
	await story.talk(
		["Tu dein Best-"],
		[],
		true,
		true
	)

	await _iv([
		"MOMENT! ARI!",
		"DER TASCHENRECHNER!"
	])

	stage = Stage.VACUUM_SECOND
	director.set_vacuum_visual(true)

	_create_timer_hud()
	_start_countdown()

	ari.release_movement_lock(LOCK)

	await _iv([
		"WIR HABEN WENIG ZEIT!"
	])


func _physics_process(_delta: float) -> void:
	if stage != Stage.VACUUM_SECOND:
		return

	if not timer_running:
		return

	if warning_given:
		return

	if extra_dust_pending:
		_try_spawn_extra_dust()

	if box.active:
		return

	var locks: Dictionary = ari.get("movement_locks")

	if not locks.is_empty():
		return

	_clean_fine_dust()


func _clean_fine_dust() -> void:
	var facing: Vector2i = ari.get(
		"facing_direction"
	)

	var area_size: Vector2 = director.vacuum_area_size

	var center := (
		ari.global_position
		+ Vector2(facing)
		* float(director.vacuum_offset)
	)

	var area := Rect2(
		center - area_size * 0.5,
		area_size
	)

	var new_contacts: Dictionary = {}

	for dust in fine_dust.duplicate():
		if not is_instance_valid(dust):
			fine_dust.erase(dust)
			continue

		if not area.has_point(dust.global_position):
			continue

		var id: int = dust.get_instance_id()

		new_contacts[id] = true

		if dust_contacts.has(id):
			continue

		var passes: int = int(
			dust.get_meta("vacuum_passes", 0)
		) + 1

		dust.set_meta("vacuum_passes", passes)

		if passes < FINE_DUST_PASSES:
			continue

		var was_extra: bool = dust == extra_dust

		fine_dust.erase(dust)

		dust.queue_free()

		if cleanliness < 99.0:
			cleaned_fine_dust += 1

			cleanliness = lerpf(
				90.0,
				99.0,
				clampf(
					float(cleaned_fine_dust)
					/ float(initial_dust_goal),
					0.0,
					1.0
				)
			)

			if cleanliness >= 99.0:
				extra_dust_pending = true

		elif was_extra:
			extra_dust = null

			var levels: Array[float] = [
				99.5,
				99.75,
				99.9,
				99.99,
				99.999,
				99.9999,
				99.99999
			]


			cleanliness = levels[
				mini(
					extra_dust_level,
					levels.size() - 1
				)
			]

			extra_dust_level += 1
			extra_dust_pending = true

		_update_vacuum_hud()

	dust_contacts = new_contacts


func _try_spawn_extra_dust() -> void:
	var candidates := floor_positions.duplicate()
	candidates.shuffle()

	var screen_rect := (
		get_viewport().get_visible_rect().grow(12.0)
	)

	var canvas_transform := (
		get_viewport().get_canvas_transform()
	)

	for world in candidates:
		var screen_point: Vector2 = (
			canvas_transform * world
		)

		if screen_rect.has_point(screen_point):
			continue

		# Nicht direkt auf bestehenden Staub setzen.
		var occupied := false

		for dust in fine_dust:
			if not is_instance_valid(dust):
				continue

			if dust.global_position.distance_to(
				world
			) < 4.0:
				occupied = true
				break

		if occupied:
			continue

		extra_dust = _spawn_fine_dust(world, 2)

		extra_dust_pending = false

		return

	# Falls gerade kein geeigneter Offscreen-Punkt
	# existiert, versuchen wir es im nächsten Frame.



func _update_vacuum_hud() -> void:
	director.cleanliness = cleanliness

	if is_instance_valid(director.cleanliness_bar):
		director.cleanliness_bar.size.x = floorf(
			76.0 * cleanliness / 100.0
		)

	if not is_instance_valid(director.percentage_label):
		return

	var label: Label = director.percentage_label

	var value := "%.5f" % cleanliness

	while value.ends_with("0"):
		value = value.trim_suffix("0")

	value = value.trim_suffix(".")

	label.text = value.replace(".", ",") + "%"

	label.position.x = 214.0
	label.size.x = 100.0

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# ==========================================
# COUNTDOWN / TIMEOUT
# ==========================================


func _create_timer_hud() -> void:
	var hud: CanvasLayer = director.hud_layer

	# ---------- TITLE ----------

	var label: Label = director._create_label(
		"Zeit",
		Vector2(44, 25),
		Vector2(88, 20)
	)

	hud.add_child(label)

	# ---------- BAR BORDER ----------

	var border := ColorRect.new()

	border.position = Vector2(132, 31)
	border.size = Vector2(78, 9)
	border.color = Color.WHITE

	border.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	hud.add_child(border)

	# ---------- BAR BACKGROUND ----------

	var background := ColorRect.new()

	background.position = Vector2(1, 1)
	background.size = Vector2(76, 7)
	background.color = Color("#292929")

	background.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	border.add_child(background)

	# ---------- TIMER BAR ----------

	timer_bar = ColorRect.new()

	timer_bar.position = Vector2(1, 1)
	timer_bar.size = Vector2(76, 7)
	timer_bar.color = Color("#E39135")

	timer_bar.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	border.add_child(timer_bar)

	# ---------- TIME DISPLAY ----------

	timer_label = director._create_label(
		"",
		Vector2(214, 25),
		Vector2(100, 20)
	)

	timer_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT
	)

	hud.add_child(timer_label)


func _start_countdown() -> void:
	timer_duration = MUSIC_END
	timer_elapsed = 0.0
	timer_pause_phase = 0.0

	warning_given = false
	exit_warning_running = false
	timer_running = true

	director.doors.begin_vacuum_second()

	director.barrier_shape.set_deferred(
		"disabled",
		false
	)

	_update_timer_hud(timer_duration)

	music.play(0.0)

	Log_scene3_father_story.info([
		"[VACUUM II] Countdown duration: ",
		timer_duration
	])


func _process(delta: float) -> void:
	if not timer_running:
		return

	if stage != Stage.VACUUM_SECOND:
		return

	# Musik unabhängig vom Timer weiterlaufen lassen.

	if music.playing:
		if music.get_playback_position() >= MUSIC_END:
			music.seek(MUSIC_LOOP_START)

	# Während Dialogen und Zurückstossen pausieren.

	if box.active or exit_warning_running:
		timer_pause_phase += delta

		var alpha := (
			0.65
			+ 0.35 * (
				0.5 + 0.5 * cos(
					timer_pause_phase * TAU / 1.4
				)
			)
		)

		_set_timer_opacity(alpha)
		return

	timer_pause_phase = 0.0
	_set_timer_opacity(1.0)

	timer_elapsed += delta

	var remaining := maxf(
		0.0,
		timer_duration - timer_elapsed
	)

	# Bei exakt zehn Sekunden wird der Ausgang frei.

	if remaining <= 10.0 and not warning_given:
		timer_elapsed = timer_duration - 10.0
		warning_given = true

		_update_timer_hud(10.0)

		director.barrier_shape.set_deferred(
			"disabled",
			true
		)

		director.doors.arm_return_close()

		call_deferred("_ten_second_warning")
		return

	_update_timer_hud(remaining)

	if remaining <= 0.0:
		_request_rescue(false)


func _update_timer_hud(remaining: float) -> void:
	if is_instance_valid(timer_bar):
		timer_bar.size.x = roundf(
			76.0 * clampf(
				remaining / maxf(timer_duration, 0.001),
				0.0,
				1.0
			)
		)

	if is_instance_valid(timer_label):
		timer_label.text = "%d s" % ceili(remaining)


func _set_timer_opacity(alpha: float) -> void:
	if is_instance_valid(timer_bar):
		timer_bar.modulate.a = alpha

	if is_instance_valid(timer_label):
		timer_label.modulate.a = alpha


func _ten_second_warning() -> void:
	while box.active:
		await PauseClock.next_frame(get_tree())

		if stage != Stage.VACUUM_SECOND:
			return

	if stage != Stage.VACUUM_SECOND:
		return

	director.set_vacuum_visual(false)

	await _iv([
		"\\T5VERGISS DAS STAUBSAUGEN!\\T0",
		"\\T5RETTE DEN TASCHENRECHNER!\\T0"
	])


func _interrupt_timer_dialogue() -> void:
	if box.active:
		if box.current_dialogue_id == "local_story_dialogue":
			box.writer._finish()

			await PauseClock.next_frame(get_tree())



func _on_music_finished() -> void:
	if timer_running:
		music.play(MUSIC_LOOP_START)


# ==========================================
# VACUUM II EXIT RESTRICTION
# ==========================================

func request_vacuum_exit_warning() -> void:
	if stage != Stage.VACUUM_SECOND:
		return

	if not timer_running or warning_given:
		return

	if exit_warning_running or box.active:
		return

	exit_warning_running = true

	call_deferred("_run_vacuum_exit_warning")


func _run_vacuum_exit_warning() -> void:
	ari.request_movement_lock(VACUUM_EXIT_LOCK)

	var target := (
		ari.global_position
		+ Vector2(0, 24)
	)

	await _walk(
		ari,
		target,
		ARI_RUN_SPEED
	)

	await director._play_iv_dialogue(
		"scene3_vacuum_second_refuse"
	)

	ari.release_movement_lock(VACUUM_EXIT_LOCK)

	exit_warning_running = false

# ==========================================
# RESCUE / INPUT
# ==========================================

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return

	if event.is_echo():
		return

	if resisting:
		resistance_presses += 1

		get_viewport().set_input_as_handled()
		return

	if (
		stage != Stage.VACUUM_SECOND
		and stage != Stage.WAIT_FOR_CALCBOARD
	):
		return

	if box.active:
		return

	var calcboard: Area2D = director.calcboard

	if not calcboard.get_overlapping_bodies().has(ari):
		return

	get_viewport().set_input_as_handled()

	if stage == Stage.VACUUM_SECOND:
		_request_rescue(true)

	elif stage == Stage.WAIT_FOR_CALCBOARD:
		stage = Stage.FINAL_CONFRONTATION

		call_deferred("_run_final_confrontation")


func _request_rescue(early: bool) -> void:
	if stage != Stage.VACUUM_SECOND:
		return

	stage = Stage.RESCUE
	director.set_vacuum_visual(false)

	timer_running = false
	director.barrier_shape.set_deferred(
		"disabled",
		true
	)

	director.doors.set_corridor_enabled(true)
	director.doors.arm_return_close()


	ari.request_movement_lock(LOCK)

	music.stop()

	if not early:
		_update_timer_hud(0.0)

	call_deferred(
		"_run_rescue",
		early
	)


func _nearest_waypoint() -> int:
	var nearest := 2
	var best_distance := INF

	for index in range(1, 5):
		var distance := ari.global_position.distance_to(
			_wp(index)
		)

		if distance < best_distance:
			best_distance = distance
			nearest = index

	return nearest


func _run_rescue(early: bool) -> void:
	await _interrupt_timer_dialogue()

	if is_instance_valid(director.hud_layer):
		director.hud_layer.queue_free()

	if not early:
		var nearest := _nearest_waypoint()

		var route: Array = []

		match nearest:
			4:
				route = [4, 3, 1, 2]

			3:
				route = [3, 1, 2]

			1:
				route = [1, 2]

			2:
				route = [2]


		Log_scene3_father_story.info([
			"[VACUUM II] Ari return route: ",
			route
		])

		for index in route:
			await _walk(
				ari,
				_wp(int(index)),
				ARI_RUN_SPEED
			)

	director.doors.close_after_return()

	await _iv([
		"E-Ein Glück! Es ist noch nicht zu spät!",
		"\\T5SCHNELL!!!\\T0"
	])

	if early:
		# Ari hat bereits mit dem Calculator
		# interagiert. Keine zweite Eingabe nötig.
		stage = Stage.FINAL_CONFRONTATION

		await _run_final_confrontation()

	else:
		stage = Stage.WAIT_FOR_CALCBOARD

		ari.release_movement_lock(LOCK)




# ==========================================
# OBJECT / SCREEN EFFECTS
# ==========================================

func _kick_ari_door() -> void:
	var doors: Scene3Doors = director.doors

	if doors.door_destroyed:
		return

	doors.close_after_return()

	var door_object := _copy_visual(
		doors.ari_door
	)

	doors.destroy_ari_door()

	await _throw_object(
		door_object,
		_wp(2) + Vector2(95, 35)
	)

func _copy_visual(source: Sprite2D) -> Sprite2D:
	var visual := Sprite2D.new()

	visual.texture = source.texture
	visual.centered = source.centered
	visual.offset = source.offset
	visual.flip_h = source.flip_h
	visual.flip_v = source.flip_v

	visual.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	visual.z_index = 8

	room.add_child(visual)

	visual.global_position = source.global_position
	visual.global_rotation = source.global_rotation
	visual.global_scale = source.global_scale

	source.hide()

	return visual


func _push_ari_clear_of_father_path(target: Vector2) -> void:
	var start_position := father.global_position
	if start_position.distance_to(target) > 0.5:
		var closest := Geometry2D.get_closest_point_to_segment(ari.global_position, start_position, target)
		if ari.global_position.distance_to(closest) < 30.0:
			# Prefer a free spot out of the walk corridor, using Ari's
			# real collision shape rather than teleporting through furniture.
			for offset in [Vector2(-45, 0), Vector2(0, 45), Vector2(0, -45), Vector2(45, 0)]:
				var candidate := ari.global_position + Vector2(offset)
				var path_point := Geometry2D.get_closest_point_to_segment(candidate, start_position, target)
				if candidate.distance_to(path_point) < 30.0:
					continue
				if ari.test_move(ari.global_transform, Vector2(offset)):
					continue
				await _walk(ari, candidate, 420.0)
				break


func _walk_father_clear_of_ari(target: Vector2) -> void:
	await _push_ari_clear_of_father_path(target)
	await _walk(father, target, FATHER_RUN_SPEED)


func _carry_to_throw_center(object: Sprite2D) -> void:
	_set_father_arms_up(false)
	var hand_offset := Vector2(0, -25)
	var pickup := create_tween()
	pickup.tween_property(object, "global_position", father.global_position + hand_offset, 0.18)
	await pickup.finished

	var center := _wp(2) + Vector2(65, 0)
	await _push_ari_clear_of_father_path(center)
	var distance := father.global_position.distance_to(center)
	if distance > 0.5:
		var movement := create_tween()
		movement.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		var duration := distance / FATHER_SPEED
		movement.tween_property(father, "global_position", center, duration)
		movement.parallel().tween_property(object, "global_position", center + hand_offset, duration)
		await movement.finished


func _lift_object(object: Sprite2D) -> void:
	_set_father_arms_up(true)
	var target := father.global_position + Vector2(0, -50)

	var tween := create_tween()

	tween.tween_property(
		object,
		"global_position",
		target,
		0.3
	)

	await tween.finished
	await PauseClock.timer(get_tree(), 0.12).timeout


func _throw_object(
	object: Sprite2D,
	target: Vector2
) -> void:
	_set_father_arms_up(false)
	var tween := create_tween()

	tween.tween_property(
		object,
		"global_position",
		target,
		0.18
	)

	tween.parallel().tween_property(
		object,
		"rotation",
		object.rotation + TAU,
		0.18
	)

	await tween.finished

	object.queue_free()

	_explosion(target)

	await _camera_shake(0.18, 3.0)


func _explosion(world: Vector2) -> void:
	var burst := Node2D.new()

	burst.z_index = 15

	room.add_child(burst)

	burst.global_position = world

	for i in range(20):
		var pixel := Polygon2D.new()

		pixel.polygon = PackedVector2Array([
			Vector2(-2, -2),
			Vector2(2, -2),
			Vector2(2, 2),
			Vector2(-2, 2)
		])

		pixel.color = (
			Color.WHITE
			if i % 3 == 0
			else Color("#E9AB60")
		)

		burst.add_child(pixel)

		var angle := randf_range(0.0, TAU)

		var target := (
			Vector2.from_angle(angle)
			* randf_range(10.0, 35.0)
		)

		var tween := pixel.create_tween()

		tween.tween_property(
			pixel,
			"position",
			target,
			0.22
		)

		tween.parallel().tween_property(
			pixel,
			"modulate:a",
			0.0,
			0.22
		)

	await PauseClock.timer(get_tree(), 0.24).timeout

	burst.queue_free()


func _camera_shake(
	duration: float,
	strength: float
) -> void:
	var camera := ari.get_node_or_null(
		"Camera2D"
	) as Camera2D

	if camera == null:
		return

	var home := camera.offset

	var elapsed := 0.0

	while elapsed < duration:
		camera.offset = home + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		).round()

		await PauseClock.timer(get_tree(), 0.035).timeout

		elapsed += 0.035

	camera.offset = home


func _flash(
	color: Color,
	duration: float
) -> void:
	var layer := CanvasLayer.new()

	layer.layer = 120

	add_child(layer)

	var rect := ColorRect.new()

	rect.color = color
	rect.size = Vector2(320, 240)

	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	layer.add_child(rect)

	await PauseClock.timer(get_tree(), duration).timeout

	layer.queue_free()


func _glitch() -> void:
	await _flash(Color.BLACK, 0.065)
	await _camera_shake(0.12, 4.0)


func _iv_cat_glitch() -> void:
	var layer := CanvasLayer.new()

	layer.layer = 120

	add_child(layer)

	var background := ColorRect.new()

	background.color = Color.BLACK
	background.size = Vector2(320, 240)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	layer.add_child(background)

	var cat_eyes := Sprite2D.new()

	cat_eyes.texture = IV_CAT_EYES
	cat_eyes.position = Vector2(160, 120)
	cat_eyes.scale = Vector2(2, 2)

	cat_eyes.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	layer.add_child(cat_eyes)

	await PauseClock.timer(get_tree(), 0.28).timeout

	layer.queue_free()


func _create_crack(
	parent: Node,
	points: Array
) -> void:
	var crack := Line2D.new()

	crack.width = 1.5
	crack.default_color = Color.WHITE
	crack.antialiased = false

	crack.points = PackedVector2Array(points)

	parent.add_child(crack)




# ==========================================
# FINAL CONFRONTATION / SCENE 3.5
# ==========================================

func _resist_father(
	object: Sprite2D
) -> void:
	var layer := CanvasLayer.new()

	layer.layer = 105

	add_child(layer)

	var label: Label = director._create_label(
		"INTERACT SPAMMEN!",
		Vector2(10, 192),
		Vector2(300, 25)
	)

	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	layer.add_child(label)

	var border := ColorRect.new()

	border.position = Vector2(70, 220)
	border.size = Vector2(180, 10)
	border.color = Color.WHITE

	layer.add_child(border)

	var bar := ColorRect.new()

	bar.position = Vector2(1, 1)
	bar.size = Vector2(178, 8)
	bar.color = Color("#D52A2A")

	border.add_child(bar)

	resisting = true
	resistance_presses = 0

	var elapsed := 0.0
	var duration := 2.8
	var original_grip := object.global_position

	while elapsed < duration:
		var progress := elapsed / duration

		var struggle := minf(
			float(resistance_presses) * 0.015,
			0.16
		)

		var weight := clampf(
			progress - struggle,
			0.0,
			1.0
		)

		var ari_hand := (
			ari.global_position
			+ Vector2(10, -25)
		)

		var father_hand := (
			father.global_position
			+ Vector2(0, -25)
		)
		if ari_hand.distance_to(original_grip) > 50.0:
			ari_hand = original_grip

		object.global_position = (
			ari_hand.lerp(
				father_hand,
				weight
			)
			+ Vector2(
				randf_range(-2, 2),
				randf_range(-2, 2)
			)
		).round()

		bar.size.x = 178.0 * (1.0 - weight)

		await PauseClock.next_frame(get_tree())

		elapsed += get_process_delta_time()

	resisting = false

	layer.queue_free()

	object.global_position = (
		father.global_position
		+ Vector2(0, -25)
	)


func _run_final_confrontation() -> void:
	stage = Stage.FINAL_CONFRONTATION

	ari.request_movement_lock(LOCK)

	var main := get_tree().current_scene

	main.call(
		"advance_subscene_to",
		"vacuum_second",
		"father_final"
	)

	_spawn_father(1)

	await _walk(
		father,
		director.doors.ari_door.global_position
			+ Vector2(0, -32),
		FATHER_RUN_SPEED
	)

	await _kick_ari_door()

	await _walk_father_route(
		[2],
		FATHER_RUN_SPEED
	)


	var desk := room.get_node("Desk") as StaticBody2D

	var elec_visual := desk.get_node(
		"Elecboard/Sprite2D"
	) as Sprite2D

	var calc_visual := desk.get_node(
		"Calcboard/Sprite2D"
	) as Sprite2D

	var desk_visual := desk.get_node(
		"Sprite2D"
	) as Sprite2D

	# Position an der linken Seite des Tischs.
	var desk_approach := (
		desk.global_position + Vector2(-60, 0)
	)

	# Vorläufiger Einschlagpunkt an der rechten Wand.
	var wall_impact := (
		desk.global_position + Vector2(25, -70)
	)

	await _walk(
		father,
		desk_approach,
		FATHER_RUN_SPEED
	)

	# --------------------------------------
	# 1. ELECBOARD
	# --------------------------------------

	var elec_object := _copy_visual(elec_visual)

	await _carry_to_throw_center(elec_object)
	await _lift_object(elec_object)

	await _dad_shout("ES REICHT!")

	await _throw_object(
		elec_object,
		wall_impact
	)

	await _glitch()

	await _walk(father, desk_approach + Vector2(0, 30), FATHER_SPEED)

	await _dad([
		"IMMER BIST DU ABGELENKT!"
	])

	await _glitch()

	await _iv([
		"Du hast ein eigenes Leben?!"
	])

	# --------------------------------------
	# 2. CALCBOARD
	# --------------------------------------

	# The board's interaction circle lies on the left side of the desk.
	# Approach it from that side, never through the desk's solid rectangle.
	var calc_zone := desk.get_node("Calcboard/CollisionShape2D") as CollisionShape2D
	var calc_approach := calc_zone.global_position + Vector2(-18, 0)
	var calc_lane := Vector2(desk_approach.x, calc_approach.y)
	await _walk_father_clear_of_ari(calc_lane)
	await _walk_father_clear_of_ari(calc_approach)
	var calc_object := _copy_visual(calc_visual)

	await _camera_shake(0.12, 3.0)

	await _resist_father(calc_object)

	# Vater entreisst Ari das Board.
	await _flash(Color.WHITE, 0.045)
	await _camera_shake(0.18, 5.0)
	await _carry_to_throw_center(calc_object)
	await _lift_object(calc_object)

	await _dad([
		"DU STELLST DICH GEGEN DEINE ELTERN?!",
		"FÜR DIESEN SCHEISS?!"
	])

	await _glitch()

	await _iv([
		"Och Mann, Ari, wieso tust du das bloss?!"
	])

	# Preserve the scripted shove, but never move Ari through a collider.
	var knockback := Vector2(-30, 0)
	if not ari.test_move(ari.global_transform, knockback):
		await _walk(ari, ari.global_position + knockback, 420.0)

	await _throw_object(
		calc_object,
		ari.global_position + Vector2(0, -18)
	)

	# --------------------------------------
	# 3. DER TISCH
	# --------------------------------------

	await _walk(
		father,
		desk_approach,
		FATHER_SPEED
	)

	var table_object := _copy_visual(desk_visual)

	# Originalen Tisch vollständig entfernen.
	desk.hide()

	for child in desk.get_children():
		if child is CollisionShape2D:
			child.set_deferred(
				"disabled",
				true
			)

	table_object.rotation_degrees += 90.0
	await _carry_to_throw_center(table_object)
	await _lift_object(table_object)

	# Zeitbegrenzter Versuch, Vater aufzuhalten.
	await story.talk(
		[],
		["PAPA, TU ES NICHT!"],
		false,
		false,
		false,
		false,
		TABLE_CHOICE_TIME
	)

	await _iv_cat_glitch()

	await _dad(
		[
			"Ich tue es nicht, weil ich es will, sondern weil ich MUSS."
		],
		[],
		true
	)

	await PauseClock.timer(get_tree(), 0.4).timeout

	# Ari wird mitten im Satz unterbrochen.
	await story.talk(
		["Papa, ich wollte doch nur-"],
		[],
		false,
		true,
		false,
		false
	)

	await _dad([
		"Ruhe! Du törichtes VIECH!",
		"Ich...",
		"Du hättest mit den Konsequenzen rechnen müssen."
	])

	await _dad(
		["Nächstes Mal..."],
		[],
		true
	)

	await _dad_shout(
		"NÄCHSTES MAL VERHÄLST DU DICH BESSER!!!!"
	)

	await _throw_table_into_camera(table_object)


func _throw_table_into_camera(
	table_object: Sprite2D
) -> void:
	var camera := ari.get_node(
		"Camera2D"
	) as Camera2D

	var target := camera.get_screen_center_position()

	_set_father_arms_up(false)
	table_object.z_index = 30

	var tween := create_tween()

	tween.tween_property(
		table_object,
		"global_position",
		target,
		0.22
	)

	tween.parallel().tween_property(
		table_object,
		"scale",
		table_object.scale * 8.0,
		0.22
	)

	tween.parallel().tween_property(
		table_object,
		"rotation",
		0.35,
		0.22
	)

	await tween.finished

	await _flash(Color.WHITE, 0.045)

	var crack_layer := CanvasLayer.new()

	crack_layer.layer = 120

	add_child(crack_layer)

	_create_crack(
		crack_layer,
		[
			Vector2(160, 120),
			Vector2(138, 87),
			Vector2(104, 73),
			Vector2(82, 0)
		]
	)

	_create_crack(
		crack_layer,
		[
			Vector2(160, 120),
			Vector2(195, 96),
			Vector2(218, 50),
			Vector2(320, 17)
		]
	)

	_create_crack(
		crack_layer,
		[
			Vector2(160, 120),
			Vector2(90, 139),
			Vector2(54, 120),
			Vector2(0, 143)
		]
	)

	_create_crack(
		crack_layer,
		[
			Vector2(160, 120),
			Vector2(174, 165),
			Vector2(148, 198),
			Vector2(127, 240)
		]
	)

	_create_crack(
		crack_layer,
		[
			Vector2(160, 120),
			Vector2(223, 153),
			Vector2(258, 148),
			Vector2(320, 201)
		]
	)

	_create_crack(
		crack_layer,
		[
			Vector2(195, 96),
			Vector2(231, 108),
			Vector2(248, 91)
		]
	)

	await _camera_shake(0.18, 5.0)

	# Abrupter Blackscreen.
	var black := ColorRect.new()

	black.color = Color.BLACK
	black.size = Vector2(320, 240)

	black.mouse_filter = Control.MOUSE_FILTER_IGNORE

	crack_layer.add_child(black)
	black.z_index = -1

	table_object.queue_free()

	if is_instance_valid(father):
		father.queue_free()

	stage = Stage.DONE

	Log_scene3_father_story.info(["[SCENE 3] Father sequence completed."])

	await _run_scene3_5(crack_layer)


func _run_scene3_5(
	crack_layer: CanvasLayer
) -> void:
	var main := get_tree().current_scene

	main.set("subscene_transitioning", true)

	music.stop()
	director.iv_voice.stop()

	Log_scene3_father_story.info(["[SCENE 3.5] Started."])

	# Drei Sekunden absolute Stille.
	await PauseClock.timer(get_tree(), 3.0).timeout

	# IV ohne Dialogbox.
	var greeting: Array[String] = [
		"\\ac\\T3\\c#FF3030Siehst du, Ari?/%"
	]

	await _play_centered_iv(
		crack_layer,
		greeting,
		Color.WHITE,
		10.8,
		false
	)

	# Bestehende IV-Dialogbox liegt auf Layer 101.
	crack_layer.layer = 100

	await _iv([
		"Deine Mutter",
		"Dein Vater",
		"\\T5Sie wollten dich \\c#FF3030zerstören.\\c0\\T0",
		"...",
		"Ich habe es nicht zugelassen.",
		"Wenn es nicht ich gewesen wäre, Ari...",
		"...ich weiss nicht, ob du es durchgehalten hättest.",
		"Aber ich habe dich geführt."
	])

	director.iv_voice.stop()

	# Weisse Überblendung.
	var white_layer := CanvasLayer.new()

	white_layer.name = "Scene35Whiteout"
	white_layer.layer = 130

	add_child(white_layer)

	var white := ColorRect.new()

	white.size = Vector2(320, 240)
	white.color = Color(1, 1, 1, 0)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE

	white_layer.add_child(white)

	var fade := create_tween()

	fade.tween_property(
		white,
		"color:a",
		1.0,
		1.8
	)

	await fade.finished

	# Risse erst nach vollständiger Überblendung
	# entfernen.
	crack_layer.queue_free()

	var decision: Array[String] = [
		"\\acIrgendwann war es genug, Ari./",

		"\\acIrgendwann...&gab es keine andere Möglichkeit./",

		"\\acDu hast die \\T3\\c#FF3030ENTSCHEIDUNG\\c0\\T0 gefällt./%"
	]

	await _play_centered_iv(
		white_layer,
		decision,
		Color.BLACK
	)

	# Blende muss den Roomwechsel überleben.
	white_layer.reparent(main)

	sequence_finished.emit()

	main.call_deferred(
		"finish_scene3_transition",
		white_layer,
		white
	)




# ==========================================
# DEV ENTRY POINTS
# ==========================================

func start_vacuum_dev() -> void:
	if stage != Stage.IDLE:
		return

	if waypoints.size() != 4:
		return

	stage = Stage.FIRST_CONFRONTATION

	ari.request_movement_lock(LOCK)

	_prepare_fine_dust()

	_spawn_father(4)

	ari.global_position = (
		_wp(4) + Vector2(0, 26)
	)

	_join_father_party()

	await _vacuum_second_intro()


func start_final_dev() -> void:
	if stage != Stage.IDLE:
		return

	if waypoints.size() != 4:
		return

	var calc_visual := room.get_node(
		"Desk/Calcboard/Sprite2D"
	) as Sprite2D

	ari.global_position = (
		calc_visual.global_position
		+ Vector2(-40, 0)
	)

	await _run_final_confrontation()
