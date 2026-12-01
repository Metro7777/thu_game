
extends Node2D

const Log_scene4_finale_director = preload("res://system/game_log.gd")

const LOCK := &"finale"

const TRAIN := preload(
	"res://textures/credits/train_above_behind.png"
)


const DepthParticlesEffect = preload(
	"res://system/effects/depth_particles.gd"
)

@export var finale_title := "A VOICE INSIDE ME"
@export var finale_subtitle := "Demo"
@export var underground_duration := 4.5

@export var finale_music: AudioStream = preload(
	"res://audio/music/there_was_nothing.mp3"
)

@export var finale_music_volume := -10.0

var finale_music_player: AudioStreamPlayer
var ending_started := false
var ground_approach := 0.0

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



@export_group("Perspective")

@export var horizon := 100.0
@export var travel_speed := 0.42
@export var tree_count := 800

@export var tree_perspective_exponent := 3.0
@export var tree_outward_factor := 4.5
@export var maximum_tree_scale := 3.5

@export_group("Finale")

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

var dawn := 0.0
var skyline_progress := 0.0

var rng := RandomNumberGenerator.new()

var dialogue_box: DialogueBox
var iv_voice: AudioStreamPlayer

var dialogue_completed := false

var cover_preview := false
var view_top := 0.0
var view_bottom := 240.0
const COVER_TRAIN_RAISE := 60.0


# ==========================================
# INITIALIZATION / SUBSCENE
# ==========================================

func _ready() -> void:
	rng.randomize()

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if cover_preview:
		_setup_cover_preview()
		return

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


func _setup_cover_preview() -> void:
	view_top = -78.0
	view_bottom = 318.0
	position = Vector2(-20, 78)
	dawn = 1.0
	skyline_progress = 1.0
	_create_tree_variants()
	_create_train()
	_create_forest()
	_create_skyline()
	var train := get_node("FinaleTrain") as Sprite2D
	train.texture = TRAIN
	# Keep the original pixel artwork at native scale; move it only.
	train.scale = Vector2.ONE
	train.position = Vector2(0.0, roundf(view_bottom - 240.0 - COVER_TRAIN_RAISE))
	var title_layer := CanvasLayer.new()
	title_layer.layer = 130
	add_child(title_layer)
	_create_title_group(title_layer, 280.0, 20.0)
	running = true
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




# ==========================================
# MUSIC
# ==========================================

func _start_finale_music() -> void:
	if finale_music == null:
		return

	finale_music_player = AudioStreamPlayer.new()

	var stream := finale_music.duplicate() as AudioStream

	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true

	finale_music_player.stream = stream
	finale_music_player.bus = &"Music"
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
# TRAIN / FOREST / SKYLINE SETUP
# ==========================================

func _create_train() -> void:
	var train := Sprite2D.new()

	train.name = "FinaleTrain"
	train.texture = TRAIN
	train.centered = false
	train.position = Vector2.ZERO
	train.z_index = 10

	add_child(train)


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




# ==========================================
# ANIMATION / PROGRESSION
# ==========================================

func _process(delta: float) -> void:
	if not running:
		return


	if not cover_preview:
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
	) * lerpf(1.0, 1.55, ground_approach * perspective)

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
		lerpf(view_bottom + 100.0, horizon + 46.0, ground_approach),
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
		and y - size * 20.0 <= view_bottom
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
		(view_bottom - spawn_y)
		/ (view_bottom + 100.0 - spawn_y)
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
# DRAWING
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

	for y in range(int(view_top), int(horizon) + 30):
		var factor := clampf(
			(float(y) - view_top) / (horizon - view_top),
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
		Vector2(320, view_bottom),
		Vector2(0, view_bottom)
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
		Vector2(320, view_bottom),
		Vector2(0, view_bottom)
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

	points.append(Vector2(320, view_bottom))
	points.append(Vector2(0, view_bottom))

	draw_colored_polygon(
		points,
		ground
	)


func _draw_tracks() -> void:
	var rail_spread := 1.0 / lerpf(1.0, 0.30, ground_approach)
	# Preserve the original track gauge at the raised, unscaled train.
	var cover_gauge := 1.0
	if cover_preview:
		cover_gauge = (view_bottom - horizon) / maxf(view_bottom - COVER_TRAIN_RAISE - horizon, 1.0)
	rail_spread *= cover_gauge
	var ballast := PackedVector2Array([
		Vector2(156, horizon),
		Vector2(164, horizon),
		Vector2(160 + 23.0 * rail_spread, view_bottom),
		Vector2(160 - 23.0 * rail_spread, view_bottom)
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

		var perspective := pow(depth, 2.0)

		# Lower eye height compresses the ground's vertical projection,
		# without pitching the view or moving the city/vanishing point.
		var y := lerpf(horizon, view_bottom, perspective)
		y = horizon + (y - horizon) * lerpf(1.0, 0.30, ground_approach)

		var width := lerpf(
			6.0,
			44.0 * cover_gauge,
			perspective
		)

		var height := lerpf(
			1.0,
			3.0 * lerpf(1.0, 0.30, ground_approach),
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
		Vector2(160 - 9.0 * rail_spread, view_bottom),
		Vector2(160 - 12.0 * rail_spread, view_bottom)
	])

	var right_rail := PackedVector2Array([
		Vector2(159, horizon),
		Vector2(161, horizon),
		Vector2(160 + 12.0 * rail_spread, view_bottom),
		Vector2(160 + 9.0 * rail_spread, view_bottom)
	])

	draw_colored_polygon(
		left_rail,
		rail_color
	)

	draw_colored_polygon(
		right_rail,
		rail_color
	)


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
# INNER VOICE / ENDING
# ==========================================

func _setup_iv() -> void:
	dialogue_box = get_tree().get_first_node_in_group(
		"dialogue_box"
	) as DialogueBox

	iv_voice = AudioStreamPlayer.new()
	iv_voice.volume_db = -3.0

	add_child(iv_voice)


func _play_iv_blip() -> void:
	IVVoice.play(iv_voice)


func _run_final_dialogue() -> void:
	await PauseClock.timer(get_tree(), 3.0).timeout

	while dialogue_box.active:
		await PauseClock.next_frame(get_tree())

	var messages: Array[String] = [
		"\\ac\\T2Du hast das Richtige getan, Ari./",
		"\\ac\\T2Das macht mich glücklich./",
		"\\ac\\T2Dein Leben wird viel ruhiger sein,&wenn du bei deinen Grosseltern wohnst./",
		"\\ac\\T2Ich werde immer für dich da sein./",
		"\\ac\\T2Du kannst auf mich zählen.../",
		"\\ac\\T2Denn letzten Endes.../",
		"\\ac\\T2bin ich du./%"
	]

	final_dialogue_running = true
	await dialogue_box.play_presented(messages, [], {
		"center_vertical": true,
		"charline": 33,
		"rate": 2.5,
		"skippable": false,
		"blip": Callable(self, "_play_iv_blip")
	})

	final_dialogue_running = false
	dawn = 1.0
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
		await PauseClock.next_frame(get_tree())

	_log_finale("Tigergard fully revealed.")

	await PauseClock.timer(get_tree(), 2.0).timeout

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

	var title_group := _create_title_group(layer)

	title_group.modulate.a = 0.0

	var title_fade := create_tween()
	title_fade.tween_property(
		title_group,
		"modulate:a",
		1.0,
		2.5
	)

	await title_fade.finished

	_log_finale("Title revealed.")

	await PauseClock.timer(get_tree(), 4.0).timeout

	# ======================================
	# DESCENT INTO DARKNESS
	# ======================================

	# Change the projection itself rather than scrolling the landscape.
	var depth := DepthParticlesEffect.new()
	depth.name = "UndergroundDepth"
	depth.direction = -1.0
	depth.edge_y = 240.0
	layer.add_child(depth)

	var descent := create_tween()
	descent.set_parallel(true)
	descent.set_trans(Tween.TRANS_SINE)
	descent.set_ease(Tween.EASE_IN_OUT)

	# Keep the distant skyline and vanishing point fixed throughout the descent.
	var update_descent := func(progress: float) -> void:
		ground_approach = smoothstep(0.0, 0.72, progress)
		depth.edge_y = 240.0 * (1.0 - smoothstep(0.52, 1.0, progress))
		title_group.position.y = roundf(-82.0 * ground_approach)
		title_group.modulate.a = 1.0 - smoothstep(0.0, 0.45, progress)
		queue_redraw()

	descent.tween_method(update_descent, 0.0, 1.0, underground_duration)

	if is_instance_valid(finale_music_player):
		descent.tween_property(
			finale_music_player,
			"volume_db",
			-60.0,
			underground_duration
		)

	await descent.finished

	running = false
	title_group.queue_free()

	if is_instance_valid(finale_music_player):
		finale_music_player.stop()

	_log_finale("Camera submerged.")

	await PauseClock.timer(get_tree(), 1.2).timeout

	# Keep bubbles moving through the final IV dialogue.
	await PauseClock.timer(get_tree(), 0.8).timeout

	# ======================================
	# ZURÜCK ZUR REALITÄT
	# ======================================

	var messages: Array[String] = [
		"\\acAlso gut, Ari. Jetzt sind wir&wieder auf aktuellem Stand./",
		"\\acJetzt kannst du zurückkehren.../",
		"\\acZurück zur Realität./%"
	]

	_log_finale("Final message started.")

	await dialogue_box.play_presented(messages, [], {
		"layer": layer.layer + 1,
		"center_vertical": true,
		"charline": 33,
		"rate": 5.0,
		"skippable": false,
		"blip": Callable(self, "_play_iv_blip")
	})
	await PauseClock.timer(get_tree(), 1.0).timeout

	main.call("finish_subscene", "finale")

	_log_finale("Demo completed. Exiting game.")

	get_tree().quit()




# ==========================================
# LOGGING
# ==========================================

func _log_finale(message: String) -> void:
	Log_scene4_finale_director.info(["[FINALE] ", message])


func _create_title_group(parent: Node, width: float = 320.0, top: float = 20.0) -> Node2D:
	var title_group := Node2D.new()
	title_group.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(title_group)

	# Use a local copy: crisp pixel glyphs without changing story dialogue.
	var title_font: Font = DialogueWriter.DIALOGUE_FONT
	var pixel_font := title_font.duplicate() as FontFile
	if pixel_font != null:
		pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		pixel_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		pixel_font.oversampling = 1.0
		title_font = pixel_font

	var title_size := 24

	while (
		title_size > 12
		and title_font.get_string_size(
			finale_title,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			title_size
		).x > width - 12.0
	):
		title_size -= 1

	var title := DialogueWriter.make_label(
		finale_title,
		Vector2(0, top),
		Vector2(width, 38),
		title_size,
		Color("#FFF7E5")
	)

	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.add_theme_font_override("font", title_font)

	title_group.add_child(title)

	var subtitle := DialogueWriter.make_label(
		finale_subtitle,
		Vector2(0, top + 29.0),
		Vector2(width, 24),
		18,
		Color("#FFF7E5")
	)

	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	subtitle.add_theme_font_override("font", title_font)
	title_group.add_child(subtitle)

	return title_group
