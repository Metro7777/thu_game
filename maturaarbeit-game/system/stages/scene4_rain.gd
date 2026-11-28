extends Node2D

@export var drop_count: int = 140

@export var min_speed := 220.0
@export var max_speed := 380.0

@export var wind := -65.0

@export var min_length: int = 5
@export var max_length: int = 12

@export var rain_color := Color(
	0.68, 0.77, 0.91, 0.35
)

var drops: PackedVector2Array
var speeds: PackedFloat32Array
var lengths: PackedInt32Array
var brightness: PackedFloat32Array


func _ready() -> void:
	z_index = 40

	drops.resize(drop_count)
	speeds.resize(drop_count)
	lengths.resize(drop_count)
	brightness.resize(drop_count)

	var viewport_size := get_viewport_rect().size

	for i in range(drop_count):
		drops[i] = Vector2(
			randf_range(0.0, viewport_size.x),
			randf_range(0.0, viewport_size.y)
		)

		speeds[i] = randf_range(
			min_speed,
			max_speed
		)

		lengths[i] = randi_range(
			min_length,
			max_length
		)

		brightness[i] = randf_range(0.4, 1.0)

	queue_redraw()


func _process(delta: float) -> void:
	var viewport_size := get_viewport_rect().size

	for i in range(drop_count):
		var point := drops[i]

		point.x += wind * delta
		point.y += speeds[i] * delta

		if point.y > viewport_size.y + 15.0:
			point.y = randf_range(-30.0, -10.0)
			point.x = randf_range(
				0.0,
				viewport_size.x + 20.0
			)

		point.x = wrapf(
			point.x,
			-20.0,
			viewport_size.x + 20.0
		)

		drops[i] = point

	queue_redraw()


func _draw() -> void:
	# Regen in Bildschirmkoordinaten zeichnen,
	# unabhängig von der Kameraposition.
	draw_set_transform_matrix(
		get_global_transform_with_canvas().affine_inverse()
	)

	for i in range(drops.size()):
		var point := drops[i].floor()

		var color := rain_color
		color.a *= brightness[i]

		for pixel in range(lengths[i]):
			var offset := Vector2(
				roundf(
					float(pixel) * wind / speeds[i]
				),
				float(pixel)
			)

			draw_rect(
				Rect2(
					point + offset,
					Vector2.ONE
				),
				color
			)
