
extends Node2D

const LOCK := &"finale"

const TRAIN := preload(
	"res://textures/credits/train_above_behind.png"
)

const WRITER_SCENE := preload(
	"res://system/dialogue/DialogueWriter.tscn"
)

@export var finale_title := "THU GAME"

@export var finale_music: AudioStream = preload(
	"res://audio/music/there_was_nothing.mp3"
)

@export var finale_music_volume := -16.0

var finale_music_player: AudioStreamPlayer
var ending_started := false

const TREES: Array[Texture2D] = [
	preload("res://textures/credits/best_i_can_do_is_tree.png"),
	preload("res://textures/credits/goner_palm.png"),
	preload("res://textures/credits/kinda_obese_palm.png"),
	preload("res://textures/credits/minecraft_aah_palm.png"),
	preload("res://textures/credits/most_beautiful_palm_i_have_ever_drawn.png"),
	preload("res://textures/credits/not_most_beautiful_palm_i_have_ever_drawn.png")
]

const BUILDINGS: Array[Texture2D] = [
	preload("res://textures/credits/skyline_house_1.png"),
	preload("res://textures/credits/skyline_house_2.png")
]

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

@export_group("Perspective")

@export var horizon := 100.0
@export var travel_speed := 0.42
@export var tree_count := 800

@export var tree_perspective_exponent := 3.0
@export var tree_outward_factor := 4.5
@export var maximum_tree_scale := 3.5

@export_group("Finale")

@export var dawn_start := 5.0
@export var dawn_duration := 20.0
@export var skyline_start := 9.0
@export var skyline_duration := 16.0
@export var skyline_building_count := 38
@export var skyline_rise_speed := 0.055


@export var minimum_tree_lifetime := 0.67

var tree_ages: Array[float] = []
var tree_despawn_checked: Array[bool] = []

@export_range(0.0, 1.0, 0.05)
var early_despawn_chance := 0.55

var tree_despawn_depths: Array[float] = []

var ari: CharacterBody2D
var running := false

var trees: Array[Sprite2D] = []
var tree_depths: Array[float] = []
var tree_lanes: Array[float] = []
var final_dialogue_running := false
var tree_variants: Array[Texture2D] = []

var buildings: Array[Dictionary] = []

var track_phase := 0.0
var elapsed := 0.0

var dawn := 0.0
var skyline_progress := 0.0

var rng := RandomNumberGenerator.new()

var dialogue_box: DialogueBox
var iv
var iv_voice: AudioStreamPlayer

var dialogue_completed := false


func _ready() -> void:
	rng.randomize()

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	ari = get_tree().get_first_node_in_group(
		"player"
	) as CharacterBody2D

	ari.hide()
	ari.call("request_movement_lock", LOCK)

	var camera := get_parent().get_node(
		"Camera2D"
	) as Camera2D

	camera.make_current()

	_setup_iv()
	_create_tree_variants()
	_create_train()
	_create_forest()
	_create_skyline()

	get_tree().current_scene.connect(
		"subscene_start_requested",
		_on_subscene_started
	)

	queue_redraw()


func _on_subscene_started(
	subscene_id: String
) -> void:
	if subscene_id != "finale":
		return

	if running:
		return

	running = true

	_start_finale_music()

	call_deferred("_run_final_dialogue")

	_log_finale("The final ride started.")

func _start_finale_music() -> void:
	if finale_music == null:
		return

	finale_music_player = AudioStreamPlayer.new()

	var stream := finale_music.duplicate() as AudioStream

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	finale_music_player.stream = stream
	finale_music_player.volume_db = -60.0

	add_child(finale_music_player)

	finale_music_player.play()

	var fade := create_tween()

	fade.tween_property(
		finale_music_player,
		"volume_db",
		finale_music_volume,
		2.5
	)

	_log_finale("Music started.")

# ==========================================
# TRAIN
# ==========================================

func _create_train() -> void:
	var train := Sprite2D.new()

	train.name = "FinaleTrain"
	train.texture = TRAIN
	train.centered = false
	train.position = Vector2.ZERO
	train.z_index = 10

	add_child(train)


# ==========================================
# TREE COLOR VARIATIONS
# ==========================================

func _create_tree_variants() -> void:
	tree_variants.clear()

	for texture in TREES:
		tree_variants.append(texture)

		var original := texture.get_image()

		if original == null:
			continue

		if original.is_compressed():
			if original.decompress() != OK:
				continue

		original.convert(Image.FORMAT_RGBA8)

		for variant in range(8):
			var modified := original.duplicate() as Image

			var hue_shift := rng.randf_range(
				-0.012,
				0.012
			)

			var saturation_shift := rng.randf_range(
				-0.04,
				0.04
			)

			var brightness_factor := rng.randf_range(
				0.94,
				1.06
			)

			for y in range(modified.get_height()):
				for x in range(modified.get_width()):
					var pixel := modified.get_pixel(x, y)

					if pixel.a <= 0.0:
						continue

					var changed := Color.from_hsv(
						fposmod(pixel.h + hue_shift, 1.0),
						clampf(pixel.s + saturation_shift, 0.0, 1.0),
						clampf(pixel.v * brightness_factor, 0.0, 1.0),
						pixel.a
					)

					modified.set_pixel(x, y, changed)

			tree_variants.append(
				ImageTexture.create_from_image(modified)
			)


# ==========================================
# FOREST
# ==========================================

func _create_forest() -> void:
	for i in range(tree_count):
		var tree := Sprite2D.new()

		tree.centered = false
		tree.offset = Vector2(-10, -20)

		add_child(tree)

		trees.append(tree)
		tree_depths.append(rng.randf())
		tree_lanes.append(0.0)
		tree_despawn_depths.append(1.0)
		tree_ages.append(0.0)
		tree_despawn_checked.append(false)

		_randomize_tree(i)
		_update_tree(i)


func _randomize_tree(index: int) -> void:
	var side := -1.0 if index % 2 == 0 else 1.0

	tree_lanes[index] = (
		side * rng.randf_range(0.0, 1.0)
	)

	trees[index].texture = tree_variants[
		rng.randi_range(0, tree_variants.size() - 1)
	]

	trees[index].flip_h = rng.randf() > 0.5

	tree_despawn_depths[index] = 1.0
	tree_ages[index] = 0.0
	tree_despawn_checked[index] = false


func _update_tree(index: int) -> void:
	var tree := trees[index]

	var depth := tree_depths[index]

	var perspective := pow(
		depth,
		tree_perspective_exponent
	)

	var lane := absf(tree_lanes[index])
	var side := -1.0 if index % 2 == 0 else 1.0

	var size := lerpf(
		0.15,
		maximum_tree_scale,
		perspective
	)

	# Spawnposition entlang des gesamten Horizonts.
	var spawn_distance := lerpf(
		8.0,
		160.0,
		lane
	)

	# Je näher der Baum kommt, desto stärker
	# bewegt er sich nach links oder rechts.
	var end_distance := (
		spawn_distance * tree_outward_factor
		+ 40.0
	)

	var distance := lerpf(
		spawn_distance,
		end_distance,
		perspective
	)

	# Gleise und Zug freihalten.
	var clearance := lerpf(
		6.0,
		25.0,
		perspective
	) + size * 10.0

	distance = maxf(distance, clearance)

	var x := 160.0 + side * distance

	# Ursprünglichen Spawnpunkt am Horizont berechnen.
	var horizon_distance := spawn_distance / 160.0

	var spawn_y := horizon - sin(
		horizon_distance * PI * 0.5
	) * 6.0

	var y := lerpf(
		spawn_y,
		340.0,
		perspective
	)

	tree.position = Vector2(
		roundf(x),
		roundf(y)
	)

	tree.scale = Vector2.ONE * size
	tree.z_index = int(perspective * 8.0) + 1

	var shade := lerpf(0.88, 1.0, dawn)

	tree.modulate = Color(
		shade,
		shade,
		shade
	)

	tree.visible = (
		x + size * 10.0 >= 0.0
		and x - size * 10.0 <= 320.0
		and y - size * 20.0 <= 240.0
	)

	var cutoff := tree_despawn_depths[index]

	if cutoff < 1.0:
		var fade_depth := maxf(
			travel_speed * 0.2,
			0.001
		)

		tree.modulate.a = 1.0 - smoothstep(
			cutoff - fade_depth,
			cutoff,
			depth
		)
	else:
		tree.modulate.a = 1.0

func _check_tree_despawn(index: int) -> void:
	if tree_despawn_checked[index]:
		return

	if tree_ages[index] < minimum_tree_lifetime:
		return

	tree_despawn_checked[index] = true

	if rng.randf() >= early_despawn_chance:
		return

	var spawn_distance := lerpf(
		8.0,
		160.0,
		absf(tree_lanes[index])
	)

	var end_distance := (
		spawn_distance * tree_outward_factor
		+ 40.0
	)

	var side_exit := (
		(160.0 - spawn_distance)
		/ maxf(end_distance - spawn_distance, 0.01)
	)

	var spawn_y := horizon - sin(
		spawn_distance / 160.0 * PI * 0.5
	) * 6.0

	var bottom_exit := (
		(240.0 - spawn_y)
		/ (340.0 - spawn_y)
	)

	var exit_progress := clampf(
		minf(side_exit, bottom_exit),
		0.0,
		1.0
	)

	var despawn_progress := (
		exit_progress
		* rng.randf_range(0.3, 0.85)
	)

	var target_depth := pow(
		maxf(despawn_progress, 0.0001),
		1.0 / tree_perspective_exponent
	)

	# Mindestens 0.2 Sekunden für den Fade lassen.
	var minimum_depth := (
		tree_depths[index]
		+ travel_speed * 0.2
	)

	tree_despawn_depths[index] = minf(
		maxf(target_depth, minimum_depth),
		1.0
	)


# ==========================================
# SKYLINE
# ==========================================

func _create_skyline() -> void:
	buildings.clear()

	for layer in range(3):
		var count := skyline_building_count

		# Deutlich dichtere Vordergrundbebauung.
		if layer == 2:
			count = 70

		for i in range(count):
			var width := rng.randf_range(
				6.0,
				15.0
			)

			var height := rng.randf_range(
				15.0,
				48.0
			)

			# Entfernte Skyline.
			if layer == 0:
				height *= 0.65
				width *= 0.8

			# Kleine Gebäude vor den Hochhäusern.
			elif layer == 2:
				height = rng.randf_range(
					7.0,
					17.0
				)

				width = rng.randf_range(
					5.0,
					11.0
				)

			var x := (
				float(i)
				/ float(maxi(count - 1, 1))
				* 320.0
			)

			x += rng.randf_range(-3.0, 3.0)

			buildings.append({
				"texture": BUILDINGS.pick_random(),
				"x": roundf(x),
				"width": roundf(width),
				"height": roundf(height),
				"layer": layer
			})


func _draw_skyline() -> void:
	if skyline_progress <= 0.0:
		return

	var rise := skyline_progress

	for building in buildings:
		var texture: Texture2D = building["texture"]

		var height: float = building["height"]
		var width: float = building["width"]
		var x: float = building["x"]
		var layer: int = building["layer"]

		var base_y := (
			horizon
			+ 55.0 * (1.0 - rise)
		)

		var tint := Color("#8A8398").lerp(
			Color("#FFDB9B"),
			dawn
		)

		if layer == 0:
			base_y -= 4.0

			tint = tint.lerp(
				Color("#AAA0B3"),
				0.3
			)

		elif layer == 2:
			# Kleine Gebäude folgen der Wölbung
			# des sichtbaren Horizonts.
			var distance := clampf(
				absf(x + width * 0.5 - 160.0)
				/ 160.0,
				0.0,
				1.0
			)

			base_y -= sin(
				distance * PI * 0.5
			) * 6.0

			tint = tint.lerp(
				Color("#B39B73"),
				0.25
			)

		draw_texture_rect(
			texture,
			Rect2(
				roundf(x),
				roundf(base_y - height),
				width,
				height
			),
			false,
			tint
		)


# ==========================================
# MAIN ANIMATION
# ==========================================

func _process(delta: float) -> void:
	if not running:
		return

	elapsed += delta

	_update_finale_progress(delta)

	track_phase = fposmod(
		track_phase + delta * travel_speed,
		1.0
	)

	for i in range(trees.size()):
		tree_ages[i] += delta
		tree_depths[i] += delta * travel_speed

		_check_tree_despawn(i)

		if tree_depths[i] >= tree_despawn_depths[i]:
			tree_depths[i] = 0.0

			_randomize_tree(i)

		_update_tree(i)

	queue_redraw()

func _update_finale_progress(delta: float) -> void:
	var progress := 0.0

	if dialogue_completed:
		progress = 1.0

	elif final_dialogue_running:
		var writer: DialogueWriter = dialogue_box.writer

		if writer.messages.is_empty():
			return

		var total_length := 0
		var completed_length := 0

		for i in range(writer.messages.size()):
			var formatted := writer.markup.format_message(
				writer.messages[i],
				writer.charline
			)

			var length := formatted.length()

			total_length += length

			if i < writer.msg_no:
				completed_length += length

			elif i == writer.msg_no:
				completed_length += mini(
					writer.pos,
					length
				)

		progress = clampf(
			float(completed_length)
			/ float(maxi(total_length, 1)),
			0.0,
			1.0
		)

	else:
		return

	dawn = smoothstep(
		0.0,
		1.0,
		progress
	)

	skyline_progress = move_toward(
		skyline_progress,
		progress,
		delta * skyline_rise_speed
	)

# ==========================================
# WORLD RENDERING
# ==========================================

func _draw() -> void:
	_draw_sky()
	_draw_sun()
	_draw_mountains()
	_draw_skyline()
	_draw_ground()
	_draw_tracks()


func _draw_sky() -> void:
	var top := Color("#25113F").lerp(
		Color("#695078"),
		dawn
	)

	var upper := Color("#321B4C").lerp(
		Color("#C68064"),
		dawn
	)

	var lower := Color("#402650").lerp(
		Color("#FFB34D"),
		dawn
	)

	var bottom := Color("#49305C").lerp(
		Color("#FFE39A"),
		dawn
	)

	for y in range(int(horizon) + 30):
		var factor := clampf(
			float(y) / horizon,
			0.0,
			1.0
		)

		var color: Color

		if factor < 0.35:
			color = top.lerp(
				upper,
				factor / 0.35
			)

		elif factor < 0.7:
			color = upper.lerp(
				lower,
				(factor - 0.35) / 0.35
			)

		else:
			color = lower.lerp(
				bottom,
				(factor - 0.7) / 0.3
			)

		draw_rect(
			Rect2(0, y, 320, 1),
			color
		)


func _draw_sun() -> void:
	if dawn <= 0.05:
		return

	var sun_y := lerpf(
		horizon + 24.0,
		horizon - 34.0,
		dawn
	)

	var sun_color := Color("#FFF0B5")

	sun_color.a = clampf(
		dawn * 2.0,
		0.0,
		1.0
	)

	# Sonne pixelweise statt weichgezeichnet.
	var radius := 24.0

	for y in range(-24, 25):
		var width := sqrt(
			maxf(
				0.0,
				radius * radius - float(y * y)
			)
		)

		draw_rect(
			Rect2(
				roundf(160.0 - width),
				roundf(sun_y + y),
				maxf(1.0, roundf(width * 2.0)),
				1.0
			),
			sun_color
		)


func _draw_mountains() -> void:
	var far_color := Color("#292438").lerp(
		Color("#837B7D"),
		dawn
	)

	var near_color := Color("#172B29").lerp(
		Color("#536D51"),
		dawn
	)

	var far := PackedVector2Array([
		Vector2(0, horizon - 20),
		Vector2(26, horizon - 35),
		Vector2(52, horizon - 24),
		Vector2(79, horizon - 39),
		Vector2(110, horizon - 18),
		Vector2(145, horizon - 11),
		Vector2(160, horizon - 9),
		Vector2(190, horizon - 14),
		Vector2(220, horizon - 31),
		Vector2(248, horizon - 22),
		Vector2(281, horizon - 42),
		Vector2(320, horizon - 18),
		Vector2(320, 240),
		Vector2(0, 240)
	])

	draw_colored_polygon(
		far,
		far_color
	)

	var near := PackedVector2Array([
		Vector2(0, horizon - 8),
		Vector2(28, horizon - 19),
		Vector2(58, horizon - 24),
		Vector2(88, horizon - 12),
		Vector2(126, horizon - 5),
		Vector2(160, horizon),
		Vector2(196, horizon - 6),
		Vector2(236, horizon - 18),
		Vector2(265, horizon - 12),
		Vector2(293, horizon - 26),
		Vector2(320, horizon - 13),
		Vector2(320, 240),
		Vector2(0, 240)
	])

	draw_colored_polygon(
		near,
		near_color
	)


func _draw_ground() -> void:
	var ground := Color("#101E14").lerp(
		Color("#2D4830"),
		dawn
	)

	var points := PackedVector2Array()

	# Gewölbter Horizont.
	# Die Mitte bleibt exakt auf Gleishöhe.
	for x in range(0, 321, 8):
		var distance := absf(
			float(x) - 160.0
		) / 160.0

		var curve := sin(
			distance * PI * 0.5
		) * 6.0

		var irregularity := (
			sin(float(x) * 0.06)
			* 2.0
			* distance
		)

		points.append(
			Vector2(
				x,
				roundf(horizon - curve + irregularity)
			)
		)

	points.append(Vector2(320, 240))
	points.append(Vector2(0, 240))

	draw_colored_polygon(
		points,
		ground
	)


# ==========================================
# RAILWAY
# ==========================================

func _draw_tracks() -> void:
	var ballast := PackedVector2Array([
		Vector2(156, horizon),
		Vector2(164, horizon),
		Vector2(183, 240),
		Vector2(137, 240)
	])

	draw_colored_polygon(
		ballast,
		Color("#34323C")
	)

	# Perspektivisch vorbeiziehende Schwellen.
	for i in range(40):
		var depth := fposmod(
			float(i) / 40.0 + track_phase,
			1.0
		)

		var perspective := depth * depth

		var y := lerpf(
			horizon,
			240.0,
			perspective
		)

		var width := lerpf(
			6.0,
			44.0,
			perspective
		)

		var height := lerpf(
			1.0,
			3.0,
			perspective
		)

		draw_rect(
			Rect2(
				roundf(160.0 - width / 2.0),
				roundf(y),
				roundf(width),
				roundf(height)
			),
			Color("#62565A")
		)

	# Schienen als ausgefüllte Flächen.
	# Dadurch bleiben sie trotz Pixel Snap sichtbar.
	var rail_color := Color("#97939F").lerp(
		Color("#C7C2BC"),
		dawn
	)

	var left_rail := PackedVector2Array([
		Vector2(159, horizon),
		Vector2(161, horizon),
		Vector2(151, 240),
		Vector2(148, 240)
	])

	var right_rail := PackedVector2Array([
		Vector2(159, horizon),
		Vector2(161, horizon),
		Vector2(172, 240),
		Vector2(169, 240)
	])

	draw_colored_polygon(
		left_rail,
		rail_color
	)

	draw_colored_polygon(
		right_rail,
		rail_color
	)


# ==========================================
# INNER VOICE
# ==========================================

func _setup_iv() -> void:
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


func _run_final_dialogue() -> void:
	await get_tree().create_timer(3.0).timeout

	while dialogue_box.active:
		await get_tree().process_frame

	var writer: DialogueWriter = dialogue_box.writer

	# Ursprüngliche Einstellungen sichern.
	var old_position := writer.position
	var old_charline := writer.charline
	var old_center := writer.center_each_line
	var old_blip := writer.custom_blip
	var old_color := writer.default_color
	var old_panel_visible := dialogue_box.panel.visible
	var old_skippable := writer.skippable
	var old_rate_multiplier := writer.custom_rate_multiplier

	# Dialog ohne Hintergrund und Porträt.
	dialogue_box.panel.hide()

	writer.position = Vector2.ZERO
	writer.charline = 33
	writer.center_each_line = true
	writer.default_color = Color.WHITE
	writer.custom_rate_multiplier = 2.5
	writer.skippable = false

	writer.custom_blip = Callable(
		self,
		"_play_iv_blip"
	)

	writer.message_started.connect(
		_center_finale_text
	)

	var messages: Array[String] = [
		"\\ac\\T2Du hast das Richtige getan, Ari./",
		"\\ac\\T2Das macht mich glücklich./",
		"\\ac\\T2Dein Leben wird viel ruhiger sein,&wenn du bei deinen Grosseltern wohnst./",
		"\\ac\\T2Ich werde immer für dich da sein./",
		"\\ac\\T2Du kannst auf mich zählen.../",
		"\\ac\\T2Denn letzten Endes.../",
		"\\ac\\T2Bin ich du./%"
	]

	final_dialogue_running = true

	dialogue_box.start_local_dialogue(messages)

	await writer.finished

	final_dialogue_running = false
	dawn = 1.0

	writer.message_started.disconnect(
		_center_finale_text
	)

	# Normale Dialogbox wiederherstellen.
	writer.position = old_position
	writer.charline = old_charline
	writer.center_each_line = old_center
	writer.custom_blip = old_blip
	writer.default_color = old_color
	writer.custom_rate_multiplier = old_rate_multiplier
	writer.skippable = old_skippable

	dialogue_box.panel.visible = old_panel_visible

	dialogue_completed = true

	_log_finale("IV dialogue completed.")

	await _run_finale_ending()
	

func _run_finale_ending() -> void:
	if ending_started:
		return

	ending_started = true

	var main := get_tree().current_scene

	main.set("subscene_transitioning", true)

	# Auf vollständigen Sonnenaufgang warten.
	while skyline_progress < 0.999:
		await get_tree().process_frame

	_log_finale("Tigergard fully revealed.")

	await get_tree().create_timer(2.0).timeout

	# ======================================
	# ZUG VERSCHWINDET RICHTUNG TIGERGARD
	# ======================================

	var train := get_node(
		"FinaleTrain"
	) as Sprite2D

	var vanishing_point := Vector2(
		160.0,
		horizon
	)

	var final_scale := 0.03

	var departure := create_tween()
	departure.set_parallel(true)

	departure.tween_property(
		train,
		"scale",
		Vector2.ONE * final_scale,
		5.0
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	departure.tween_property(
		train,
		"position",
		vanishing_point * (1.0 - final_scale),
		5.0
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)

	departure.tween_property(
		train,
		"modulate:a",
		0.0,
		1.0
	).set_delay(4.0)

	await departure.finished

	train.hide()

	_log_finale("Train reached the horizon.")

	# ======================================
	# TITEL
	# ======================================

	var layer := CanvasLayer.new()
	layer.name = "FinaleEnding"
	layer.layer = 130

	add_child(layer)

	var title := Label.new()

	title.text = finale_title
	title.position = Vector2(0, 20)
	title.size = Vector2(320, 60)

	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	title.add_theme_font_override(
		"font",
		DialogueWriter.DIALOGUE_FONT
	)

	title.add_theme_font_size_override(
		"font_size",
		28
	)

	title.add_theme_color_override(
		"font_color",
		Color("#FFF7E5")
	)

	title.add_theme_color_override(
		"font_shadow_color",
		Color("#302238")
	)

	title.add_theme_constant_override(
		"shadow_offset_x",
		2
	)

	title.add_theme_constant_override(
		"shadow_offset_y",
		2
	)

	title.modulate.a = 0.0

	layer.add_child(title)

	var title_fade := create_tween()

	title_fade.tween_property(
		title,
		"modulate:a",
		1.0,
		2.5
	)

	await title_fade.finished

	_log_finale("Title revealed.")

	await get_tree().create_timer(4.0).timeout

	# ======================================
	# SCHWARZBLENDE
	# ======================================

	var black := ColorRect.new()

	black.size = Vector2(320, 240)
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE

	layer.add_child(black)

	var fade := create_tween()
	fade.set_parallel(true)

	fade.tween_property(
		black,
		"color:a",
		1.0,
		3.0
	)

	if is_instance_valid(finale_music_player):
		fade.tween_property(
			finale_music_player,
			"volume_db",
			-60.0,
			3.0
		)

	await fade.finished

	if is_instance_valid(finale_music_player):
		finale_music_player.stop()

	running = false

	_log_finale("Final blackout.")

	await get_tree().create_timer(2.0).timeout

	# ======================================
	# ZURÜCK ZUR REALITÄT
	# ======================================

	var writer := (
		WRITER_SCENE.instantiate()
		as DialogueWriter
	)

	layer.add_child(writer)

	writer.z_index = 10

	writer.position = Vector2(
		0,
		roundf(
			120.0
			+ (
				DialogueWriter.DIALOGUE_FONT.get_ascent(
					DialogueWriter.FONT_SIZE
				)
				- DialogueWriter.DIALOGUE_FONT.get_descent(
					DialogueWriter.FONT_SIZE
				)
			) * 0.5
		)
	)

	writer.charline = 33
	writer.center_each_line = true
	writer.skippable = false
	writer.custom_rate_multiplier = 5.0
	writer.default_color = Color.WHITE

	writer.custom_blip = Callable(
		self,
		"_play_iv_blip"
	)

	var messages: Array[String] = [
		"\\acZurück zur Realität./%"
	]

	_log_finale("Final message started.")

	writer.start(messages)

	await writer.finished

	writer.hide()

	await get_tree().create_timer(1.0).timeout

	main.call("finish_subscene", "finale")

	_log_finale("Demo completed. Exiting game.")

	get_tree().quit()

func _log_finale(message: String) -> void:
	print(
		"[%s] [FINALE] %s"
		% [
			Time.get_time_string_from_system(),
			message
		]
	)

func _center_finale_text(
	_message_index: int
) -> void:
	var writer: DialogueWriter = dialogue_box.writer

	var font := DialogueWriter.DIALOGUE_FONT
	var font_size := DialogueWriter.FONT_SIZE

	var line_count := writer.text.split("&").size()

	writer.position.y = roundf(
		120.0
		+ (
			font.get_ascent(font_size)
			- font.get_descent(font_size)
		) * 0.5
		- float(line_count - 1)
		* writer.vspace * 0.5
	)

# ==========================================
# CLEANUP
# ==========================================

func _exit_tree() -> void:
	if is_instance_valid(ari):
		ari.show()

		ari.call(
			"release_movement_lock",
			LOCK
		)

		var camera := ari.get_node_or_null(
			"Camera2D"
		) as Camera2D

		if is_instance_valid(camera):
			camera.make_current()
