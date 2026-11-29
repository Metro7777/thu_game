
class_name PlantPatch
extends Node2D


# ==========================================
# SIGNALS
# ==========================================

signal hider_reached


# ==========================================
# CONFIGURATION
# ==========================================

enum PlantType {
	SUNFLOWERS,
	BUSHES
}

@export var plant_type := PlantType.SUNFLOWERS

@export var patch_size := Vector2(100, 80)
@export var spacing := 15.0

@export var push_radius := 22.0
@export var push_strength := 9.0

@export var encounter_radius := 20.0

@export var random_seed := 42


# ==========================================
# STATE
# ==========================================

var detection_enabled := false

var plants: Array[Node2D] = []
var rng := RandomNumberGenerator.new()

@onready var ari := (
	get_tree().get_first_node_in_group("player")
	as Node2D
)


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	y_sort_enabled = true

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	rng.seed = random_seed

	_generate_plants()


func _generate_plants() -> void:
	var columns := maxi(
		1, int(patch_size.x / spacing)
	)

	var rows := maxi(
		1, int(patch_size.y / spacing)
	)

	for y in range(rows):
		for x in range(columns):
			var plant := PlantVisual.new()

			plant.sunflower = (
				plant_type == PlantType.SUNFLOWERS
			)

			plant.plant_height = (
				rng.randf_range(25.0, 39.0)
				if plant.sunflower
				else rng.randf_range(24.0, 34.0)
			)

			plant.position = Vector2(
				float(x) * spacing
					- float(columns - 1) * spacing * 0.5,
				float(y) * spacing
					- float(rows - 1) * spacing * 0.5
			) + Vector2(
				rng.randf_range(-3.0, 3.0),
				rng.randf_range(-3.0, 3.0)
			)

			plant.position = plant.position.round()

			plant.phase = rng.randf_range(
				0.0, TAU
			)

			add_child(plant)
			plants.append(plant)


# ==========================================
# DETECTION
# ==========================================

func set_detection_enabled(enabled: bool) -> void:
	detection_enabled = enabled


func _physics_process(_delta: float) -> void:
	if not detection_enabled:
		return

	if not is_instance_valid(ari):
		return

	if ari.global_position.distance_to(
		global_position
	) <= encounter_radius:
		hider_reached.emit()


# ==========================================
# PLANT MOVEMENT
# ==========================================

func _process(delta: float) -> void:
	if not is_instance_valid(ari):
		return

	for node in plants:
		var plant := node as PlantVisual

		var offset := (
			plant.global_position
			- ari.global_position
		)

		var distance := offset.length()

		var target := 0.0

		if distance < push_radius:
			var direction := signf(offset.x)

			if direction == 0.0:
				direction = 1.0

			target = direction * push_strength * (
				1.0 - distance / push_radius
			)

		plant.bend = lerpf(
			plant.bend,
			target,
			1.0 - exp(-delta * 8.0)
		)

		plant.wind_time += delta

		plant.queue_redraw()


# ==========================================
# INDIVIDUAL PLANT RENDERER
# ==========================================

class PlantVisual extends Node2D:
	var sunflower := true

	var plant_height := 32.0

	var bend := 0.0
	var phase := 0.0
	var wind_time := 0.0

	func _draw() -> void:
		var wind := sin(
			wind_time * 1.2 + phase
		) * 1.4

		var tip := roundf(bend + wind)

		if sunflower:
			_draw_sunflower(tip)
		else:
			_draw_bush(tip)


	# --------------------------------------
	# SUNFLOWER
	# --------------------------------------

	func _draw_sunflower(tip: float) -> void:
		var h := roundf(plant_height)

		draw_line(
			Vector2.ZERO,
			Vector2(tip * 0.4, -h * 0.5),
			Color("#0A440E"),
			2.0
		)

		draw_line(
			Vector2(tip * 0.4, -h * 0.5),
			Vector2(tip, -h),
			Color("#0C5211"),
			2.0
		)

		# Unteres Blatt.

		draw_colored_polygon(
			PackedVector2Array([
				Vector2(tip * 0.3, -h * 0.3),
				Vector2(tip * 0.3 - 8, -h * 0.4),
				Vector2(tip * 0.3 - 9, -h * 0.55),
				Vector2(tip * 0.3 - 3, -h * 0.48)
			]),
			Color("#0C5211")
		)

		# Oberes Blatt.

		draw_colored_polygon(
			PackedVector2Array([
				Vector2(tip * 0.6, -h * 0.6),
				Vector2(tip * 0.6 + 8, -h * 0.8),
				Vector2(tip * 0.6 + 9, -h * 0.65),
				Vector2(tip * 0.6 + 3, -h * 0.55)
			]),
			Color("#0C5211")
		)

		var center := Vector2(tip, -h)

		# Dunkle Blütenränder.

		draw_rect(
			Rect2(center - Vector2(7, 4), Vector2(14, 8)),
			Color("#AB8735")
		)

		draw_rect(
			Rect2(center - Vector2(4, 7), Vector2(8, 14)),
			Color("#AB8735")
		)

		# Gelbe Blütenblätter.

		draw_rect(
			Rect2(center - Vector2(6, 3), Vector2(12, 6)),
			Color("#E0BE51")
		)

		draw_rect(
			Rect2(center - Vector2(3, 6), Vector2(6, 12)),
			Color("#E0BE51")
		)

		# Blütenmitte.

		draw_rect(
			Rect2(center - Vector2(3, 3), Vector2(6, 6)),
			Color("#795641")
		)

		draw_rect(
			Rect2(center - Vector2(2, 2), Vector2(3, 3)),
			Color("#663931")
		)


	# --------------------------------------
	# TALL BUSH
	# --------------------------------------

	func _draw_bush(tip: float) -> void:
		var h := roundf(plant_height)

		var outline := PackedVector2Array([
			Vector2(-12, 0),
			Vector2(-15 + tip * 0.3, -9),
			Vector2(-13 + tip * 0.5, -18),
			Vector2(-9 + tip * 0.7, -h + 5),
			Vector2(-4 + tip, -h),
			Vector2(5 + tip, -h),
			Vector2(11 + tip * 0.7, -h + 7),
			Vector2(15 + tip * 0.5, -15),
			Vector2(14 + tip * 0.3, -5),
			Vector2(10, 0)
		])

		draw_colored_polygon(
			outline,
			Color("#0A440E")
		)

		# Überlappende Blattgruppen.

		for i in range(4):
			var t := float(i) / 3.0

			var center := Vector2(
				tip * t,
				-h * t * 0.8 - 4
			).round()

			draw_rect(
				Rect2(
					center + Vector2(-9, -5),
					Vector2(18, 10)
				),
				Color("#0C5211")
			)

			draw_rect(
				Rect2(
					center + Vector2(-5, -8),
					Vector2(10, 5)
				),
				Color("#0C5211")
			)

			draw_rect(
				Rect2(
					center + Vector2(-6, -4),
					Vector2(8, 3)
				),
				Color("#226421")
			)
