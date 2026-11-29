
extends StaticBody2D


# ==========================================
# TEXTURES
# ==========================================

const EMPTY_TEXTURE := preload(
	"res://textures/objects/furniture/shopping_empty.png"
)


# ==========================================
# PRODUCT PALETTES
# ==========================================

const ITEM_COLORS := {
	"Item1": Color("#5553A1"),
	"Item2": Color("#D04B45"),
	"Item3": Color("#39B975"),
	"Item4": Color("#D9C048")
}

const NEUTRAL_COLORS: Array[Color] = [
	Color("#B8B5A2"),
	Color("#987B64"),
	Color("#9480AD"),
	Color("#B08098"),
	Color("#829AAB"),
	Color("#C49B60")
]

enum ProductType {
	BOTTLE,
	CAN,
	CARTON,
	BAG,
	BOX
}


# ==========================================
# CONFIGURATION
# ==========================================

@export_group("Stock")

@export_enum("Auto", "Empty", "Full")
var stock_mode: int = 0

@export_range(0, 100, 1)
var full_shelf_chance: int = 85

@export var stock_seed := 2026


@export_group("Color Distribution")

@export var color_influence := 2.5
@export var neutral_chance := 0.12
@export var color_variation := 0.15


@export_group("Occlusion")

@export_range(0.0, 1.0, 0.05)
var hidden_alpha: float = 0.4

@export var fade_duration: float = 0.2


# ==========================================
# REFERENCES
# ==========================================

@onready var sprite: Sprite2D = $Sprite2D

@onready var occlusion_area: Area2D = (
	$OcclusionArea
)


# ==========================================
# STATE
# ==========================================

var fade_tween: Tween

var rng := RandomNumberGenerator.new()

var color_sources: Array[Dictionary] = []


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	_collect_color_sources()
	_setup_stock()

	occlusion_area.body_entered.connect(
		_on_body_entered
	)

	occlusion_area.body_exited.connect(
		_on_body_exited
	)


# ==========================================
# COLOR PROXIMITY SYSTEM
# ==========================================

func _collect_color_sources() -> void:
	color_sources.clear()

	var items := get_node_or_null(
		"../../Items"
	)

	if items == null:
		return

	for child in items.get_children():
		var item := child as Node2D

		if item == null:
			continue

		var item_id := String(item.name)

		if not ITEM_COLORS.has(item_id):
			continue

		color_sources.append({
			"position": item.global_position,
			"color": ITEM_COLORS[item_id]
		})


func _get_neutral_color() -> Color:
	return NEUTRAL_COLORS[
		rng.randi_range(
			0,
			NEUTRAL_COLORS.size() - 1
		)
	]


func _get_product_color(
	world_point: Vector2
) -> Color:
	if color_sources.is_empty():
		return _get_neutral_color()

	if rng.randf() < neutral_chance:
		return _get_neutral_color()

	var weights: Array[float] = []

	var total_weight := 0.0

	# Nahe Items erhalten höhere Gewichte.

	for source in color_sources:
		var item_position: Vector2 = (
			source["position"]
		)

		var distance := (
			world_point.distance_to(
				item_position
			)
		)

		var weight := pow(
			64.0 / (64.0 + distance),
			color_influence
		)

		weights.append(weight)

		total_weight += weight

	# Gewichtete zufällige Farbauswahl.

	var selection := rng.randf() * total_weight

	for i in range(weights.size()):
		selection -= weights[i]

		if selection <= 0.0:
			var color: Color = (
				color_sources[i]["color"]
			)

			return color

	return _get_neutral_color()


func _vary_color(color: Color) -> Color:
	return Color.from_hsv(
		fposmod(
			color.h + rng.randf_range(-0.025, 0.025),
			1.0
		),

		clampf(
			color.s + rng.randf_range(
				-color_variation,
				color_variation
			),
			0.0,
			1.0
		),

		clampf(
			color.v + rng.randf_range(
				-color_variation,
				color_variation
			),
			0.0,
			1.0
		)
	)


# ==========================================
# STOCK GENERATION
# ==========================================

func _setup_stock() -> void:
	sprite.texture = EMPTY_TEXTURE

	if stock_mode == 1:
		return

	rng.seed = hash(
		str(name)
		+ str(global_position.round())
		+ str(stock_seed)
	)

	var image := EMPTY_TEXTURE.get_image()

	if image.is_compressed():
		image.decompress()

	image.convert(Image.FORMAT_RGBA8)

	for column in range(8):
		for row in range(5):

			if stock_mode != 2:
				if rng.randi_range(
					1, 100
				) > full_shelf_chance:
					continue

			_fill_compartment(
				image,
				column,
				row
			)

	sprite.texture = (
		ImageTexture.create_from_image(image)
	)


func _fill_compartment(
	image: Image,
	column: int,
	row: int
) -> void:
	var left := column * 20 + 1
	var right := column * 20 + 19

	var bottom := 78 + row * 10

	# Weltposition der jeweiligen Regalspalte.

	var world_point := to_global(
		Vector2(
			float(column * 20 + 10) - 80.0,
			0.0
		)
	)

	var color := _get_product_color(
		world_point
	)

	color = _vary_color(color)

	var kind := rng.randi_range(0, 4)

	var width := 3

	match kind:
		ProductType.CARTON:
			width = 4

		ProductType.BAG, ProductType.BOX:
			width = 5

	var height := rng.randi_range(4, 7)

	if kind == ProductType.BOTTLE:
		height = rng.randi_range(6, 7)

	var cursor := left + rng.randi_range(0, 1)

	while cursor + width <= right:

		# Einzelne Produkte fehlen.

		if rng.randf() < 0.16:
			cursor += width + 1
			continue

		var product_color := color.lightened(
			rng.randf_range(0.0, 0.08)
		)

		_draw_product(
			image,
			Vector2i(cursor, bottom),
			width,
			height,
			kind,
			product_color
		)

		cursor += width + rng.randi_range(0, 1)


# ==========================================
# PRODUCT RENDERING
# ==========================================

func _draw_product(
	image: Image,
	base: Vector2i,
	width: int,
	height: int,
	kind: int,
	color: Color
) -> void:
	var x := base.x
	var y := base.y - height

	var shadow := color.darkened(0.28)
	var highlight := color.lightened(0.24)

	var label_color := color.lerp(
		Color("#D1CBB5"),
		0.55
	)

	match kind:

		# ---------- BOTTLE ----------

		ProductType.BOTTLE:
			_paint(
				image, x, y + 2,
				width, height - 2, shadow
			)

			_paint(
				image, x, y + 2,
				width - 1, height - 2, color
			)

			_paint(
				image, x + 1, y + 1,
				1, 1, color
			)

			_paint(
				image, x + 1, y,
				1, 1, highlight
			)

			_paint(
				image, x, y + 3,
				width - 1, 2, label_color
			)


		# ---------- CAN ----------

		ProductType.CAN:
			_paint(
				image, x, y,
				width, height, shadow
			)

			_paint(
				image, x, y + 1,
				width - 1, height - 2, color
			)

			_paint(
				image, x, y,
				width, 1, Color("#B4B5B9")
			)

			_paint(
				image, x, y + 2,
				width - 1, 1, label_color
			)


		# ---------- CARTON ----------

		ProductType.CARTON:
			_paint(
				image, x, y,
				width, height, shadow
			)

			_paint(
				image, x, y + 1,
				width - 1, height - 1, color
			)

			_paint(
				image, x, y,
				width - 1, 1, highlight
			)

			_paint(
				image, x, y + 2,
				width - 1, 2, label_color
			)


		# ---------- BAG ----------

		ProductType.BAG:
			_paint(
				image, x + 1, y,
				width - 2, height, shadow
			)

			_paint(
				image, x, y + 1,
				width, height - 2, color
			)

			_paint(
				image, x + 1, y + 1,
				width - 2, 1, highlight
			)

			_paint(
				image, x + 1, y + 2,
				width - 2, 1, label_color
			)


		# ---------- BOX ----------

		ProductType.BOX:
			_paint(
				image, x, y,
				width, height, shadow
			)

			_paint(
				image, x, y,
				width - 1, height - 1, color
			)

			_paint(
				image, x, y,
				width - 1, 1, highlight
			)

			_paint(
				image, x + 1, y + 2,
				width - 2, 1, label_color
			)


# ==========================================
# PIXEL UTILITIES
# ==========================================

func _paint(
	image: Image,
	x: int,
	y: int,
	width: int,
	height: int,
	color: Color
) -> void:
	if width <= 0 or height <= 0:
		return

	image.fill_rect(
		Rect2i(x, y, width, height),
		color
	)


# ==========================================
# OCCLUSION
# ==========================================

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_fade_to(hidden_alpha)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_fade_to(1.0)


func _fade_to(target_alpha: float) -> void:
	if fade_tween != null:
		fade_tween.kill()

	fade_tween = create_tween()

	fade_tween.tween_property(
		sprite,
		"modulate:a",
		target_alpha,
		fade_duration
	)
