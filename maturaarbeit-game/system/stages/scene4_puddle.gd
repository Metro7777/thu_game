extends Sprite2D

@export var puddle_size := Vector2i(64, 28)

@export var puddle_color := Color(
	0.18, 0.21, 0.30, 1.0
)

@export var edge_color := Color(
	0.31, 0.35, 0.43, 1.0
)

@export_range(0.0, 1.0)
var reflection_opacity := 0.42

@export var ripple_count: int = 3

var ari: CharacterBody2D
var ari_sprite: Sprite2D
var reflection: Sprite2D

var ripples: Array[Line2D] = []
var ripple_positions: Array[Vector2] = []
var ripple_times: Array[float] = []


func _ready() -> void:
	z_index = -1

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if texture == null:
		_create_puddle_texture()

	centered = true

	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW

	ari = get_tree().get_first_node_in_group(
		"player"
	) as CharacterBody2D

	if is_instance_valid(ari):
		ari_sprite = ari.get_node_or_null(
			"Sprite2D"
		) as Sprite2D

	reflection = Sprite2D.new()
	reflection.name = "Reflection"

	reflection.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	reflection.modulate = Color(
		0.72, 0.82, 1.0, reflection_opacity
	)

	add_child(reflection)

	_create_ripples()


func _create_puddle_texture() -> void:
	var width := maxi(8, puddle_size.x)
	var height := maxi(8, puddle_size.y)

	var image := Image.create_empty(
		width,
		height,
		false,
		Image.FORMAT_RGBA8
	)

	image.fill(Color.TRANSPARENT)

	for x in range(width):
		for y in range(height):
			# Zweier-Pixelblöcke für harte Kanten.
			var px := floorf(float(x) / 2.0) * 2.0
			var py := floorf(float(y) / 2.0) * 2.0

			var nx := px / float(width) * 2.0 - 1.0
			var ny := py / float(height) * 2.0 - 1.0

			var distance := sqrt(nx * nx + ny * ny)

			var irregularity := (
				sin(nx * 12.0) * 0.05
				+ cos(ny * 9.0) * 0.04
			)

			if distance < 0.86 + irregularity:
				image.set_pixel(x, y, puddle_color)

			elif distance < 0.98 + irregularity:
				image.set_pixel(x, y, edge_color)

	texture = ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	_update_reflection()
	_update_ripples(delta)


func _update_reflection() -> void:
	if not is_instance_valid(ari_sprite):
		reflection.hide()
		return

	reflection.visible = ari_sprite.is_visible_in_tree()

	reflection.texture = ari_sprite.texture
	reflection.hframes = ari_sprite.hframes
	reflection.vframes = ari_sprite.vframes
	reflection.frame = ari_sprite.frame

	reflection.flip_h = ari_sprite.flip_h
	reflection.flip_v = not ari_sprite.flip_v

	reflection.global_scale = ari_sprite.global_scale

	# Spiegelachse liegt an Aris Füssen.
	var feet := ari.global_position
	var source := ari_sprite.global_position

	reflection.global_position = Vector2(
		source.x,
		feet.y * 2.0 - source.y
	).round()


func _create_ripples() -> void:
	for i in range(ripple_count):
		var ripple := Line2D.new()

		ripple.width = 1.0
		ripple.closed = true
		ripple.antialiased = false

		add_child(ripple)

		ripples.append(ripple)
		ripple_positions.append(Vector2.ZERO)
		ripple_times.append(0.0)

		_reset_ripple(i)

		ripple_times[i] = randf()


func _reset_ripple(index: int) -> void:
	var size := texture.get_size()

	ripple_positions[index] = Vector2(
		randf_range(-size.x * 0.4, size.x * 0.4),
		randf_range(-size.y * 0.4, size.y * 0.4)
	).round()

	ripple_times[index] = 0.0


func _update_ripples(delta: float) -> void:
	for i in range(ripples.size()):
		ripple_times[i] += delta * 2.0

		if ripple_times[i] >= 1.0:
			_reset_ripple(i)

		var progress := ripple_times[i]

		var radius_x := roundf(
			lerpf(1.0, 8.0, progress)
		)

		var radius_y := roundf(radius_x * 0.4)

		var center := ripple_positions[i]

		ripples[i].points = PackedVector2Array([
			center + Vector2(-radius_x, 0),
			center + Vector2(0, -radius_y),
			center + Vector2(radius_x, 0),
			center + Vector2(0, radius_y)
		])

		ripples[i].default_color = Color(
			0.66,
			0.75,
			0.90,
			(1.0 - progress) * 0.35
		)
