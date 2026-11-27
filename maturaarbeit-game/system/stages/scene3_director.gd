extends Node

signal first_vacuum_finished

const SUBSCENE_ID := "vacuum_first"

const DUST_TEXTURE: Texture2D = preload(
	"res://textures/tilemaps/dust.png"
)

const IV_BLIPS: Array[AudioStream] = [
	preload("res://audio/voices/iv/iv_blip_01.wav"),
	preload("res://audio/voices/iv/iv_blip_02.wav"),
	preload("res://audio/voices/iv/iv_blip_03.wav"),
	preload("res://audio/voices/iv/iv_blip_04.wav"),
	preload("res://audio/voices/iv/iv_blip_05.wav"),
	preload("res://audio/voices/iv/iv_blip_06.wav")
]

# ==========================================
# SETTINGS
# ==========================================

@export_group("Vacuum")

@export var starting_cleanliness := 13.0
@export var first_pass_target := 90.0
@export var vacuum_area_size := Vector2(20, 20)
@export var vacuum_offset := 10.0
@export var hold_interact_to_vacuum := false

@export_group("Dust")

@export var minimum_dust_size := 2
@export var maximum_dust_size := 20
@export var fine_dust_required_passes := 3
@export var minimum_large_dust_per_tile := 2
@export var maximum_large_dust_per_tile := 4

@export var minimum_medium_dust_per_tile := 1
@export var maximum_medium_dust_per_tile := 2

@export var minimum_small_dust_per_tile := 1
@export var maximum_small_dust_per_tile := 3

@export var dust_position_variation := 9.0

@export var large_dust_chance := 0.85

@export var minimum_dust_opacity := 0.21
@export var maximum_dust_opacity := 0.67

@export_group("IV Voice")

@export var voice_pitch := 0.567
@export var pitch_variation := 0.067
@export var voice_volume := -3.0

# ==========================================
# REFERENCES
# ==========================================

@onready var room := get_parent() as Node2D

@onready var tile_map := (
	room.get_node("TileMapLayer") as TileMapLayer
)

@onready var dust_markers := (
	room.get_node("Markers/staubsaugen") as Node2D
)

@onready var refuse_area := (
	room.get_node("livingroomentry/refuse") as Interactable
)

@onready var barrier_shape := (
	room.get_node(
		"livingroomentry/collision/CollisionShape2D"
	) as CollisionShape2D
)

@onready var ari := (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

@onready var dialogue_box := (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

# ==========================================
# STATE
# ==========================================

var active := false
var finishing := false

var refuse_seen := false
var refuse_pending := false

var dialogue_busy := false
var voice_override_active := false

var cleanliness := 13.0
var dust_tiles: Dictionary = {}
var fine_dust_contacts: Dictionary = {}
var remaining_coarse_tiles := 0
var initial_dust_count := 0
var initial_dust_weight := 0.0
var remaining_dust_weight := 0.0
var dust_layer: Node2D
var hud_layer: CanvasLayer
var cleanliness_bar: ColorRect
var percentage_label: Label

var iv_voice: AudioStreamPlayer
var previous_blip: Callable

# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	iv_voice = AudioStreamPlayer.new()
	iv_voice.volume_db = voice_volume

	add_child(iv_voice)

	# Refuse wird durch Betreten ausgelöst,
	# nicht durch manuelle Interaktion.
	refuse_area.set_interaction_enabled(false)

	refuse_area.body_entered.connect(
		_on_refuse_entered
	)

	barrier_shape.set_deferred(
		"disabled",
		true
	)

	var main := get_tree().current_scene

	if main == null:
		return

	main.connect(
		"subscene_start_requested",
		_on_subscene_start_requested
	)

	# Normaler Story-Einstieg.
	if not bool(main.get("subscene_transitioning")):
		main.set("active_subscene_id", SUBSCENE_ID)

		call_deferred("_start_first_vacuum")


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return

	if subscene_id == SUBSCENE_ID:
		_start_first_vacuum()


func _start_first_vacuum() -> void:
	if active:
		return

	active = true
	finishing = false

	refuse_seen = false
	refuse_pending = false

	cleanliness = starting_cleanliness

	_spawn_dust()

	if initial_dust_weight <= 0.0:
		push_error("[SCENE 3] No valid dust tiles found.")
		active = false

		get_tree().current_scene.call(
			"finish_subscene",
			SUBSCENE_ID
		)
		return

	_create_hud()

	barrier_shape.set_deferred(
		"disabled",
		false
	)

	print(
		"[SCENE 3] First vacuum subscene started."
	)

# ==========================================
# DUST GENERATION
# ==========================================

func _spawn_dust() -> void:
	fine_dust_contacts.clear()
	dust_tiles.clear()
	remaining_coarse_tiles = 0
	initial_dust_weight = 0.0
	remaining_dust_weight = 0.0

	if is_instance_valid(dust_layer):
		dust_layer.free()

	dust_layer = Node2D.new()
	dust_layer.name = "DustLayer"

	dust_layer.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	dust_layer.y_sort_enabled = false

	# Drei getrennte Zeichenebenen.
	tile_map.z_index = -3
	dust_layer.z_index = -2

	room.add_child(dust_layer)

	# Identisches Koordinatensystem wie TileMap.
	dust_layer.transform = tile_map.transform

	var polygon := PackedVector2Array()

	for child in dust_markers.get_children():
		if child is Marker2D:
			polygon.append(child.global_position)

	if polygon.size() < 3:
		push_error("[DUST] Invalid marker polygon.")
		return

	for cell in tile_map.get_used_cells():
		var local_center := tile_map.map_to_local(
			cell
		)

		var world_center := tile_map.to_global(
			local_center
		)

		if not Geometry2D.is_point_in_polygon(
			world_center,
			polygon
		):
			continue

		var tile_data := tile_map.get_cell_tile_data(
			cell
		)

		if tile_data == null:
			continue

		# Keine Staubkörner auf Wänden
		# oder kollidierenden Möbeln.
		if tile_data.get_collision_polygons_count(0) > 0:
			continue

		# Keine höher gezeichneten Wand-Tiles.
		if tile_data.z_index > 0:
			continue

		_create_dust_tile(cell, local_center)

	initial_dust_count = dust_tiles.size()
	remaining_dust_weight = initial_dust_weight

	print(
		"[DUST] Generated tiles: ",
		initial_dust_count
	)


func _create_dust_tile(
	cell: Vector2i,
	center: Vector2
) -> void:
	var particles: Array[Sprite2D] = []
	var total_weight := 0.0

	var sizes: Array[int] = []

	# Einige Tiles enthalten ausschliesslich
	# winzigen, irrelevanten Staub.
	if randf() < large_dust_chance:
		for i in range(randi_range(
			minimum_large_dust_per_tile,
			maximum_large_dust_per_tile
		)):
			sizes.append(randi_range(12, 20))

		for i in range(randi_range(
			minimum_medium_dust_per_tile,
			maximum_medium_dust_per_tile
		)):
			sizes.append(randi_range(6, 11))

	for i in range(randi_range(
		minimum_small_dust_per_tile,
		maximum_small_dust_per_tile
	)):
		sizes.append(2 if randf() < 0.5 else 4)

	for i in range(sizes.size()):
		var size_px := sizes[i]

		var dust := Sprite2D.new()
		dust.texture = DUST_TEXTURE

		var offset := Vector2(
			randf_range(-9.0, 9.0),
			randf_range(-9.0, 9.0)
		)

		# Grosse Körner auch gezielt an den
		# vertikalen Tile-Rändern verteilen.
		if size_px >= 12:
			if i == 0:
				offset.y = randf_range(-9.0, -5.0)

			elif i == 1:
				offset.y = randf_range(5.0, 9.0)

		dust.position = (center + offset).round()

		var texture_size := float(
			maxi(
				DUST_TEXTURE.get_width(),
				DUST_TEXTURE.get_height()
			)
		)

		dust.scale = Vector2.ONE * (
			float(size_px) / texture_size
		)

		dust.modulate.a = randf_range(
			minimum_dust_opacity,
			maximum_dust_opacity
		)

		dust.flip_h = randf() < 0.5
		dust.flip_v = randf() < 0.5

		dust.set_meta("dust_size", size_px)

		dust_layer.add_child(dust)
		particles.append(dust)

		total_weight += _get_dust_weight(size_px)

	dust_tiles[cell] = {
		"particles": particles,
		"weight": total_weight
	}

	if total_weight > 0.0:
		remaining_coarse_tiles += 1

	initial_dust_weight += total_weight

func _get_dust_weight(size_px: int) -> float:
	if size_px <= 4:
		return 0.0

	if size_px < 12:
		return 0.02

	return pow(float(size_px) / 12.0, 2.0)

# ==========================================
# VACUUM
# ==========================================

func _physics_process(_delta: float) -> void:
	if not active or finishing:
		return

	if dialogue_busy or dialogue_box.active:
		return

	if refuse_pending:
		refuse_pending = false
		_play_iv_dialogue("scene3_vacuum_refuse")
		return

	var locks: Dictionary = ari.get(
		"movement_locks"
	)

	if not locks.is_empty():
		return

	if hold_interact_to_vacuum:
		if not Input.is_action_pressed("interact"):
			return

	_clean_front_tile()


func _clean_front_tile() -> void:
	var facing: Vector2i = ari.get(
		"facing_direction"
	)

	# Mittelpunkt der Saugfläche:
	# Aris Fussposition + Richtungs-Offset.
	var vacuum_center := (
		ari.global_position
		+ Vector2(facing) * vacuum_offset
	)

	var vacuum_area := Rect2(
		vacuum_center - vacuum_area_size * 0.5,
		vacuum_area_size
	)

	var current_contacts: Dictionary = {}
	var dust_removed := false

	# Nur Tiles untersuchen, die sich im
	# Bereich der Saugfläche befinden.
	var min_cell := tile_map.local_to_map(
		tile_map.to_local(vacuum_area.position)
	)

	var max_cell := tile_map.local_to_map(
		tile_map.to_local(vacuum_area.end)
	)

	for y in range(min_cell.y, max_cell.y + 1):
		for x in range(min_cell.x, max_cell.x + 1):
			var cell := Vector2i(x, y)

			if not dust_tiles.has(cell):
				continue

			var entry: Dictionary = dust_tiles[cell]
			var old_weight := float(entry["weight"])
			var new_weight := 0.0

			var remaining_particles: Array[Sprite2D] = []

			for particle in entry["particles"]:
				var dust := particle as Sprite2D

				if not is_instance_valid(dust):
					continue

				var size_px := int(
					dust.get_meta("dust_size", 20)
				)

				var weight := _get_dust_weight(size_px)

				# Staub ausserhalb der Saugfläche
				# bleibt unverändert.
				if not vacuum_area.has_point(
					dust.global_position
				):
					remaining_particles.append(dust)
					new_weight += weight
					continue

				# Feinstaub benötigt drei
				# separate Kontakte.
				if size_px <= 4:
					var dust_id := dust.get_instance_id()

					var passes := int(
						dust.get_meta("vacuum_passes", 0)
					)

					if not fine_dust_contacts.has(dust_id):
						passes += 1

						dust.set_meta(
							"vacuum_passes",
							passes
						)

					if passes < fine_dust_required_passes:
						current_contacts[dust_id] = true
						remaining_particles.append(dust)
						continue

				# Korn vollständig einsaugen.
				dust.queue_free()
				dust_removed = true

			remaining_dust_weight = maxf(
				0.0,
				remaining_dust_weight
				- (old_weight - new_weight)
			)

			if old_weight > 0.0 and new_weight <= 0.0:
				remaining_coarse_tiles = maxi(
					0,
					remaining_coarse_tiles - 1
				)

			if remaining_particles.is_empty():
				dust_tiles.erase(cell)

			else:
				dust_tiles[cell] = {
					"particles": remaining_particles,
					"weight": new_weight
				}

	fine_dust_contacts = current_contacts

	if dust_removed:
		_update_cleanliness()

	if remaining_coarse_tiles == 0:
		_finish_first_vacuum()


func _update_cleanliness() -> void:
	if initial_dust_weight <= 0.0:
		return

	var cleaned_fraction := clampf(
		1.0 - remaining_dust_weight
		/ initial_dust_weight,
		0.0,
		1.0
	)

	cleanliness = lerpf(
		starting_cleanliness,
		first_pass_target,
		cleaned_fraction
	)

	# Solange sichtbarer Staub existiert,
	# darf das Ziel nicht erreicht werden.
	if remaining_coarse_tiles > 0:
		cleanliness = minf(
			cleanliness,
			first_pass_target - 0.01
		)
	else:
		cleanliness = first_pass_target

	_update_hud()

# ==========================================
# HUD
# ==========================================

func _create_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "VacuumHUD"
	hud_layer.layer = 2

	add_child(hud_layer)

	var title_label := _create_label(
		"Sauberkeit",
		Vector2(104, 5),
		Vector2(88, 20)
	)

	hud_layer.add_child(title_label)

	var bar_border := ColorRect.new()
	bar_border.position = Vector2(192, 11)
	bar_border.size = Vector2(78, 9)
	bar_border.color = Color.WHITE
	bar_border.mouse_filter = Control.MOUSE_FILTER_IGNORE

	hud_layer.add_child(bar_border)

	var background := ColorRect.new()
	background.position = Vector2(1, 1)
	background.size = Vector2(76, 7)
	background.color = Color(0.16, 0.16, 0.16)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	bar_border.add_child(background)

	cleanliness_bar = ColorRect.new()
	cleanliness_bar.position = Vector2(1, 1)
	cleanliness_bar.size = Vector2(0, 7)
	cleanliness_bar.color = Color("#484390")
	cleanliness_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	bar_border.add_child(cleanliness_bar)

	# Prozentanzeige rechts vom Balken.
	percentage_label = _create_label(
		"13%",
		Vector2(274, 5),
		Vector2(40, 20)
	)

	percentage_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT
	)

	hud_layer.add_child(percentage_label)

	_update_hud()


func _create_label(
	value: String,
	label_position: Vector2,
	label_size: Vector2
) -> Label:
	var label := Label.new()

	label.text = value
	label.position = label_position
	label.size = label_size

	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_override(
		"font",
		DialogueWriter.DIALOGUE_FONT
	)

	label.add_theme_font_size_override(
		"font_size",
		DialogueWriter.FONT_SIZE
	)

	label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	label.add_theme_color_override(
		"font_outline_color",
		Color.BLACK
	)

	label.add_theme_constant_override(
		"outline_size",
		2
	)

	return label


func _update_hud() -> void:
	if is_instance_valid(cleanliness_bar):
		cleanliness_bar.size.x = roundf(
			76.0 * clampf(
				cleanliness / 100.0,
				0.0,
				1.0
			)
		)

	if is_instance_valid(percentage_label):
		percentage_label.text = (
			"%d%%" % floori(cleanliness)
		)

# ==========================================
# REFUSE
# ==========================================

func _on_refuse_entered(body: Node2D) -> void:
	if body != ari:
		return

	if not active or finishing:
		return

	if refuse_seen:
		return

	refuse_seen = true
	refuse_pending = true

# ==========================================
# IV DIALOGUE
# ==========================================

func _play_iv_dialogue(dialogue_id: String) -> void:
	if dialogue_box.active or dialogue_busy:
		return

	dialogue_busy = true

	previous_blip = dialogue_box.writer.custom_blip

	dialogue_box.writer.custom_blip = _play_iv_blip
	voice_override_active = true

	dialogue_box.start_dialogue(dialogue_id)

	if dialogue_box.active:
		await dialogue_box.writer.finished

	_restore_voice()

	dialogue_busy = false


func _play_iv_blip() -> void:
	iv_voice.stream = IV_BLIPS.pick_random()

	iv_voice.pitch_scale = maxf(
		0.1,
		voice_pitch + randf_range(
			-pitch_variation,
			pitch_variation
		)
	)

	iv_voice.play()


func _restore_voice() -> void:
	if not voice_override_active:
		return

	if is_instance_valid(dialogue_box):
		dialogue_box.writer.custom_blip = previous_blip

	voice_override_active = false

	if is_instance_valid(iv_voice):
		iv_voice.stop()

# ==========================================
# COMPLETION
# ==========================================

func _finish_first_vacuum() -> void:
	if finishing:
		return

	finishing = true

	var dialogue_id := (
		"scene3_vacuum_finished_refused"
		if refuse_seen
		else "scene3_vacuum_finished"
	)

	await _play_iv_dialogue(dialogue_id)

	active = false

	barrier_shape.set_deferred(
		"disabled",
		true
	)

	if is_instance_valid(hud_layer):
		hud_layer.queue_free()

	var main := get_tree().current_scene

	if main != null:
		main.call(
			"finish_subscene",
			SUBSCENE_ID
		)

	print("[SCENE 3] First vacuum completed.")

	first_vacuum_finished.emit()


func _exit_tree() -> void:
	_restore_voice()
