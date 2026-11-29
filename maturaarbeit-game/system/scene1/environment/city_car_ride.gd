
extends Node2D


# ==========================================
# TEXTURES
# ==========================================

const BUILDING_TEXTURES: Array[Texture2D] = [
	preload("res://textures/credits/skyline_house_1.png"),
	preload("res://textures/credits/skyline_house_2.png")
]


# ==========================================
# PERSPECTIVE
# ==========================================

@export_group("Perspective")

@export var horizon := 95.0
@export var focal_length := 105.0
@export var camera_height := 1.65
@export var camera_offset := 1.75

@export var travel_speed := 12.0

const NEAR_Z := 1.1
const FAR_Z := 110.0

const SCREEN_WIDTH := 320.0
const SCREEN_HEIGHT := 240.0


# ==========================================
# ROAD
# ==========================================

@export_group("Road")

@export var road_half_width := 3.5
@export var sidewalk_width := 1.0

@export var road_color := Color("#363D4B")
@export var sidewalk_color := Color("#788998")
@export var ground_color := Color("#65778A")

@export var marking_color := Color("#DCE6EE")


# ==========================================
# BUILDINGS
# ==========================================

@export_group("Buildings")

@export var buildings_per_side := 22
@export var building_spacing := 5.0

@export var minimum_height := 4.2
@export var maximum_height := 9.2

@export var minimum_width := 2.5
@export var maximum_width := 5.0

@export var minimum_depth := 2.0
@export var maximum_depth := 4.0

@export var building_hue := 0.60
@export var building_saturation := 0.48

@export var side_brightness := 0.72

var building_textures: Array[Texture2D] = []
var buildings: Array[Dictionary] = []


# ==========================================
# SKY
# ==========================================

@export_group("Sky")

@export var sky_top := Color("#526C9F")
@export var sky_bottom := Color("#B2CFDF")


# ==========================================
# STATE
# ==========================================

var distance := 0.0
var rng := RandomNumberGenerator.new()


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	rng.randomize()

	_create_blue_textures()
	_create_buildings()

	queue_redraw()


# ==========================================
# TEXTURE COLORIZATION
# ==========================================

func _create_blue_textures() -> void:
	building_textures.clear()

	for texture in BUILDING_TEXTURES:
		for variant in range(4):
			var image := texture.get_image()

			if image.is_compressed():
				image.decompress()

			image.convert(Image.FORMAT_RGBA8)

			var hue := fposmod(
				building_hue
				+ rng.randf_range(-0.025, 0.025),
				1.0
			)

			var saturation := clampf(
				building_saturation
				+ rng.randf_range(-0.08, 0.08),
				0.0,
				1.0
			)

			var brightness := rng.randf_range(
				0.78,
				1.0
			)

			for y in range(image.get_height()):
				for x in range(image.get_width()):
					var pixel := image.get_pixel(x, y)

					if pixel.a <= 0.0:
						continue

					var blue := Color.from_hsv(
						hue,
						saturation,
						pixel.v * brightness,
						pixel.a
					)

					image.set_pixel(x, y, blue)

			building_textures.append(
				ImageTexture.create_from_image(image)
			)


# ==========================================
# BUILDING GENERATION
# ==========================================

func _create_buildings() -> void:
	buildings.clear()

	for side in [-1.0, 1.0]:
		for i in range(buildings_per_side):
			buildings.append({
				"side": float(side),

				"offset":
					float(i) * building_spacing
					+ rng.randf_range(0.0, 1.5),

				"height": rng.randf_range(
					minimum_height,
					maximum_height
				),

				"width": rng.randf_range(
					minimum_width,
					maximum_width
				),

				"depth": rng.randf_range(
					minimum_depth,
					maximum_depth
				),

				"setback": rng.randf_range(
					0.15,
					0.7
				),

				"texture": building_textures[
					rng.randi_range(
						0,
						building_textures.size() - 1
					)
				],

				"z": 0.0
			})


# ==========================================
# ANIMATION
# ==========================================

func _process(delta: float) -> void:
	distance += delta * travel_speed

	var loop_length := (
		float(buildings_per_side)
		* building_spacing
	)

	distance = fposmod(
		distance,
		loop_length
	)

	for building in buildings:
		building["z"] = NEAR_Z + fposmod(
			float(building["offset"]) - distance,
			loop_length
		)

	buildings.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["z"]) > float(b["z"])
	)

	queue_redraw()


# ==========================================
# PROJECTION
# ==========================================

func _project(
	world_x: float,
	world_y: float,
	depth: float
) -> Vector2:
	var z := maxf(depth, NEAR_Z)

	var perspective := focal_length / z

	return Vector2(
		SCREEN_WIDTH * 0.5
			+ (world_x - camera_offset)
			* perspective,

		horizon
			+ (camera_height - world_y)
			* perspective
	).round()


# ==========================================
# RENDERING
# ==========================================

func _draw() -> void:
	_draw_sky()
	_draw_road()
	_draw_buildings()


# ==========================================
# SKY RENDERING
# ==========================================

func _draw_sky() -> void:
	const BANDS := 12

	var band_height := ceilf(
		horizon / float(BANDS)
	)

	for i in range(BANDS):
		var color := sky_top.lerp(
			sky_bottom,
			float(i) / float(BANDS - 1)
		)

		draw_rect(
			Rect2(
				0.0,
				float(i) * band_height,
				SCREEN_WIDTH,
				band_height
			),
			color
		)


# ==========================================
# ROAD RENDERING
# ==========================================

func _draw_road() -> void:
	draw_rect(
		Rect2(
			0.0,
			horizon,
			SCREEN_WIDTH,
			SCREEN_HEIGHT - horizon
		),
		ground_color
	)

	# Gehsteige

	_draw_ground_strip(
		-road_half_width - sidewalk_width,
		road_half_width + sidewalk_width,
		NEAR_Z,
		FAR_Z,
		sidewalk_color
	)

	# Asphalt

	_draw_ground_strip(
		-road_half_width,
		road_half_width,
		NEAR_Z,
		FAR_Z,
		road_color
	)

	# Linke Randmarkierung

	_draw_ground_strip(
		-road_half_width + 0.08,
		-road_half_width + 0.14,
		NEAR_Z,
		FAR_Z,
		marking_color
	)

	# Rechte Randmarkierung

	_draw_ground_strip(
		road_half_width - 0.14,
		road_half_width - 0.08,
		NEAR_Z,
		FAR_Z,
		marking_color
	)

	_draw_lane_markings()


func _draw_ground_strip(
	left: float,
	right: float,
	near_depth: float,
	far_depth: float,
	color: Color
) -> void:
	if far_depth <= near_depth:
		return

	var points := PackedVector2Array([
		_project(left, 0.0, far_depth),
		_project(right, 0.0, far_depth),
		_project(right, 0.0, near_depth),
		_project(left, 0.0, near_depth)
	])

	draw_colored_polygon(points, color)


func _draw_lane_markings() -> void:
	const SPACING := 5.5
	const DASH_LENGTH := 2.5

	var phase := fposmod(distance, SPACING)

	for i in range(22):
		var start := (
			float(i) * SPACING - phase
		)

		var finish := start + DASH_LENGTH

		if finish <= NEAR_Z:
			continue

		if start >= FAR_Z:
			continue

		_draw_ground_strip(
			-0.075,
			0.075,
			maxf(start, NEAR_Z),
			minf(finish, FAR_Z),
			marking_color
		)


# ==========================================
# BUILDING RENDERING
# ==========================================

func _draw_buildings() -> void:
	for building in buildings:
		var z: float = building["z"]

		if z >= FAR_Z:
			continue

		_draw_building(building)


func _draw_building(
	building: Dictionary
) -> void:
	var side: float = building["side"]

	var z: float = building["z"]
	var depth: float = building["depth"]

	var height: float = building["height"]
	var width: float = building["width"]

	var setback: float = building["setback"]

	var texture: Texture2D = building["texture"]

	var inner_x := side * (
		road_half_width
		+ sidewalk_width
		+ setback
	)

	var outer_x := inner_x + side * width

	var far_z := z + depth

	var fog := clampf(
		z / FAR_Z,
		0.0,
		1.0
	)

	var front_color := Color.WHITE.lerp(
		Color("#B8CCE2"),
		fog * 0.6
	)

	var side_color := Color(
		side_brightness,
		side_brightness,
		side_brightness,
		1.0
	).lerp(
		Color("#A1B9D4"),
		fog * 0.6
	)

	# Zur Strasse gerichtete Seitenfassade.
	# Durch die verschiedenen Tiefen entsteht
	# der perspektivische Skew.

	var side_points := PackedVector2Array([
		_project(inner_x, height, far_z),
		_project(inner_x, height, z),
		_project(inner_x, 0.0, z),
		_project(inner_x, 0.0, far_z)
	])

	_draw_facade(
		side_points,
		texture,
		side_color
	)

	# Frontfassade

	var left_x := minf(inner_x, outer_x)
	var right_x := maxf(inner_x, outer_x)

	var front_points := PackedVector2Array([
		_project(left_x, height, z),
		_project(right_x, height, z),
		_project(right_x, 0.0, z),
		_project(left_x, 0.0, z)
	])

	_draw_facade(
		front_points,
		texture,
		front_color
	)


func _draw_facade(
	points: PackedVector2Array,
	texture: Texture2D,
	color: Color
) -> void:
	if Geometry2D.triangulate_polygon(
		points
	).is_empty():
		return

	var uv := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0)
	])

	draw_colored_polygon(
		points,
		color,
		uv,
		texture
	)
