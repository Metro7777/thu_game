
extends Node2D


# ==========================================
# TEXTURES
# ==========================================

const CAR_INTERIOR := preload(
	"res://textures/backgrounds/car_interior.png"
)

const BUILDING_TEXTURES: Array[Texture2D] = [
	preload("res://textures/credits/skyline_house_1.png"),
	preload("res://textures/credits/skyline_house_2.png")
]


# ==========================================
# PERSPECTIVE
# ==========================================

@export_group("Perspective")

@export var horizon := 140.0
@export var focal_length := 105.0
@export var camera_height := 1.2
@export var camera_offset := 1.75
@export var travel_speed := 12.0

const NEAR_Z := 1.1
const FAR_Z := 125.0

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

@export var buildings_per_side := 24
@export var building_spacing := 6.0

@export var minimum_height := 5.5
@export var maximum_height := 11.0

@export var minimum_width := 4.0
@export var maximum_width := 8.0

@export var minimum_depth := 5.8
@export var maximum_depth := 5.95

@export var building_hue := 0.60
@export var building_saturation := 0.48
@export var side_brightness := 0.68

var building_textures: Array[Texture2D] = []
var buildings: Array[Dictionary] = []


# ==========================================
# TRAFFIC
# ==========================================

@export_group("Traffic")

@export var traffic_count := 6
@export var traffic_speed := 10.0
@export var traffic_spacing := 28.0

const CAR_COLORS: Array[Color] = [
	Color("#8C4248"),
	Color("#B3ADA0"),
	Color("#445D85"),
	Color("#526D60"),
	Color("#474953"),
	Color("#AAA078")
]

var cars: Array[Dictionary] = []


# ==========================================
# SKY & JUNGLE
# ==========================================

@export_group("Landscape")

@export var sky_top := Color("#526C9F")
@export var sky_bottom := Color("#B2CFDF")

@export var far_hill_color := Color("#658B87")
@export var middle_hill_color := Color("#416B62")
@export var near_hill_color := Color("#304F48")

var hills: Array[PackedVector2Array] = []

@export var skyline_building_count := 38
@export var skyline_min_height := 18.0
@export var skyline_max_height := 48.0
@export var skyline_fog := 0.42

var skyline: Array[Dictionary] = []
var skyline_textures: Array[Texture2D] = []


# ==========================================
# STATE
# ==========================================

var distance := 0.0
var traffic_distance := 0.0

var rng := RandomNumberGenerator.new()


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	rng.randomize()

	_create_blue_textures()
	_create_buildings()
	_create_hills()
	_create_distant_skyline()
	_create_traffic()

	_update_positions()
	queue_redraw()


# ==========================================
# BUILDING TEXTURES
# ==========================================

func _create_blue_textures() -> void:
	building_textures.clear()

	for texture in BUILDING_TEXTURES:
		var source := texture.get_image()

		if source.is_compressed():
			source.decompress()

		source.convert(Image.FORMAT_RGBA8)

		# Nur den massiven Gebäudekörper nutzen.
		# Transparente Ränder und Antennen entfernen.

		var body_rect := _find_solid_body(source)

		for variant in range(4):
			var image := source.get_region(body_rect)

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

					image.set_pixel(
						x,
						y,
						Color.from_hsv(
							hue,
							saturation,
							pixel.v * brightness,
							1.0
						)
					)

			building_textures.append(
				ImageTexture.create_from_image(image)
			)


func _find_solid_body(image: Image) -> Rect2i:
	var best := image.get_used_rect()
	var best_area := 0

	# Größtes vollständig deckendes Rechteck.
	# Die Texturen sind nur 20 × 20 Pixel groß.

	for top in range(image.get_height()):
		var valid: Array[bool] = []

		for x in range(image.get_width()):
			valid.append(true)

		for bottom in range(top, image.get_height()):
			var run_start := 0
			var run_width := 0

			for x in range(image.get_width()):
				valid[x] = (
					valid[x]
					and image.get_pixel(x, bottom).a > 0.9
				)

				if valid[x]:
					if run_width == 0:
						run_start = x

					run_width += 1

					var height := bottom - top + 1
					var area := run_width * height

					if area > best_area:
						best_area = area

						best = Rect2i(
							run_start,
							top,
							run_width,
							height
						)

				else:
					run_width = 0

	return best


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
					+ rng.randf_range(0.0, 0.05),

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

				"setback": 0.3,

				"texture": building_textures[
					rng.randi_range(
						0,
						building_textures.size() - 1
					)
				],

				"z": 0.0
			})


# ==========================================
# LANDSCAPE GENERATION
# ==========================================

func _create_hills() -> void:
	hills.clear()

	hills.append(_create_hill(40.0, 0.4, 0.0))
	hills.append(_create_hill(27.0, 2.8, 1.0))
	hills.append(_create_hill(14.0, 5.1, 2.0))


func _create_hill(
	height: float,
	phase: float,
	detail: float
) -> PackedVector2Array:

	var points := PackedVector2Array()

	points.append(Vector2(0, SCREEN_HEIGHT))

	for x in range(0, 321, 2):
		var px := float(x)

		# Große Dschungelhügel.

		var shape := (
			sin(px * 0.022 + phase) * 0.24
			+ sin(px * 0.046 + phase) * 0.16
			+ sin(px * 0.011 + phase) * 0.32
			+ 0.85
		)

		# Kleine unregelmäßige Baumkronen.

		var canopy := (
			sin(px * 0.55 + phase) * 1.1
			+ sin(px * 0.93) * 0.6
		) * detail

		var y := horizon - height * shape - canopy

		points.append(
			Vector2(px, roundf(y))
		)

	points.append(
		Vector2(SCREEN_WIDTH, SCREEN_HEIGHT)
	)

	return points
	

func _create_distant_skyline() -> void:
	skyline.clear()
	skyline_textures.clear()

	# Originaltexturen verwenden, damit Antennen
	# und charakteristische Silhouetten bleiben.

	for texture in BUILDING_TEXTURES:
		var image := texture.get_image()

		if image.is_compressed():
			image.decompress()

		image.convert(Image.FORMAT_RGBA8)

		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var pixel := image.get_pixel(x, y)

				if pixel.a <= 0.0:
					continue

				var blue := Color.from_hsv(
					building_hue,
					building_saturation,
					pixel.v,
					pixel.a
				)

				var fogged := blue.lerp(
					sky_bottom,
					skyline_fog
				)

				fogged.a = pixel.a

				image.set_pixel(x, y, fogged)

		skyline_textures.append(
			ImageTexture.create_from_image(image)
		)

	_generate_skyline_buildings()


func _generate_skyline_buildings() -> void:
	var skyline_rng := RandomNumberGenerator.new()
	skyline_rng.seed = 2401

	for layer in range(2):
		for i in range(skyline_building_count):
			var width := skyline_rng.randf_range(
				8.0,
				15.0
			)

			var height := skyline_rng.randf_range(
				skyline_min_height,
				skyline_max_height
			)

			if layer == 1:
				height *= 0.55

			var x := (
				float(i)
				/ float(maxi(skyline_building_count - 1, 1))
				* SCREEN_WIDTH
			)

			x += skyline_rng.randf_range(
				-4.0,
				4.0
			)

			skyline.append({
				"x": x - width * 0.5,
				"width": width,
				"height": height,
				"layer": layer,
				"texture": skyline_textures[
					skyline_rng.randi_range(
						0,
						skyline_textures.size() - 1
					)
				]
			})



# ==========================================
# TRAFFIC GENERATION
# ==========================================

func _create_traffic() -> void:
	cars.clear()

	for i in range(traffic_count):
		cars.append({
			"offset":
				float(i) * traffic_spacing
				+ rng.randf_range(2.0, 7.0),

			"color": CAR_COLORS[
				i % CAR_COLORS.size()
			],

			"width": rng.randf_range(1.6, 1.9),
			"height": rng.randf_range(1.35, 1.65),
			"z": 0.0
		})


# ==========================================
# ANIMATION
# ==========================================

func _process(delta: float) -> void:
	distance += delta * travel_speed

	# Gegenverkehr bewegt sich relativ zu uns
	# mit der Summe beider Geschwindigkeiten.

	traffic_distance += delta * (
		travel_speed + traffic_speed
	)

	_update_positions()
	queue_redraw()


func _update_positions() -> void:
	var loop_length := (
		float(buildings_per_side)
		* building_spacing
	)

	for building in buildings:
		building["z"] = fposmod(
			float(building["offset"])
			- distance,
			loop_length
		) - maximum_depth

	buildings.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["z"]) > float(b["z"])
	)

	var traffic_loop := (
		float(traffic_count)
		* traffic_spacing
	)

	for car in cars:
		car["z"] = NEAR_Z + fposmod(
			float(car["offset"])
			- traffic_distance,
			traffic_loop
		)

	cars.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["z"]) > float(b["z"])
	)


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


func _project_point(point: Vector3) -> Vector2:
	return _project(
		point.x,
		point.y,
		point.z
	)


# ==========================================
# RENDERING
# ==========================================

func _draw() -> void:
	_draw_sky()
	_draw_jungle()
	_draw_distant_skyline()
	_draw_road()
	_draw_buildings()
	_draw_traffic()

	draw_texture_rect(
		CAR_INTERIOR,
		Rect2(0, 0, 320, 240),
		false
	)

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
				0,
				float(i) * band_height,
				SCREEN_WIDTH,
				band_height
			),
			color
		)


func _draw_jungle() -> void:
	if hills.size() != 3:
		return

	draw_colored_polygon(
		hills[0],
		far_hill_color
	)

	draw_colored_polygon(
		hills[1],
		middle_hill_color
	)

	draw_colored_polygon(
		hills[2],
		near_hill_color
	)


func _draw_distant_skyline() -> void:
	for building in skyline:
		var texture: Texture2D = building["texture"]

		var x: float = building["x"]
		var width: float = building["width"]
		var height: float = building["height"]
		var layer: int = building["layer"]

		var tint := Color.WHITE

		if layer == 1:
			tint = Color("#C1D0DF")

		draw_texture_rect(
			texture,
			Rect2(
				roundf(x),
				roundf(horizon - height),
				roundf(width),
				roundf(height)
			),
			false,
			tint
		)


# ==========================================
# ROAD RENDERING
# ==========================================

func _draw_road() -> void:
	draw_rect(
		Rect2(
			0,
			horizon,
			SCREEN_WIDTH,
			SCREEN_HEIGHT - horizon
		),
		ground_color
	)

	_draw_ground_strip(
		-road_half_width - sidewalk_width,
		road_half_width + sidewalk_width,
		NEAR_Z,
		FAR_Z,
		sidewalk_color
	)

	_draw_ground_strip(
		-road_half_width,
		road_half_width,
		NEAR_Z,
		FAR_Z,
		road_color
	)

	_draw_ground_strip(
		-road_half_width + 0.08,
		-road_half_width + 0.14,
		NEAR_Z,
		FAR_Z,
		marking_color
	)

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

	_draw_face([
		Vector3(left, 0, far_depth),
		Vector3(right, 0, far_depth),
		Vector3(right, 0, near_depth),
		Vector3(left, 0, near_depth)
	], color)


func _draw_lane_markings() -> void:
	const SPACING := 5.5
	const DASH_LENGTH := 2.5

	var phase := fposmod(distance, SPACING)

	for i in range(26):
		var start := float(i) * SPACING - phase
		var finish := start + DASH_LENGTH

		if finish <= NEAR_Z or start >= FAR_Z:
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
		_draw_building(building)


func _draw_building(building: Dictionary) -> void:
	var side: float = building["side"]
	var z: float = building["z"]

	var depth: float = building["depth"]
	var height: float = building["height"]
	var width: float = building["width"]

	var setback: float = building["setback"]
	var texture: Texture2D = building["texture"]

	var far_z := z + depth

	if far_z <= NEAR_Z or z >= FAR_Z:
		return

	var visible_z := maxf(z, NEAR_Z)

	var inner_x := side * (
		road_half_width
		+ sidewalk_width
		+ setback
	)

	var outer_x := inner_x + side * width

	var left_x := minf(inner_x, outer_x)
	var right_x := maxf(inner_x, outer_x)

	var fog := clampf(
		visible_z / FAR_Z,
		0.0,
		1.0
	)

	var front_color := Color.WHITE.lerp(
		Color("#A6B8CA"),
		fog * 0.65
	)

	var side_color := Color(
		side_brightness,
		side_brightness,
		side_brightness
	).lerp(
		Color("#8199B2"),
		fog * 0.65
	)

	# Gebäudeschatten am Boden.

	_draw_ground_strip(
		left_x - 0.25,
		right_x + 0.25,
		visible_z,
		far_z + 0.3,
		Color("#475564")
	)

	# Massive Seitenfassade.
	# Unterteilung verhindert stark verzogene
	# Fenster auf einer einzelnen großen Fläche.

	var segments := 5

	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)

		var z0 := lerpf(visible_z, far_z, t0)
		var z1 := lerpf(visible_z, far_z, t1)

		_draw_textured_face([
			Vector3(inner_x, height, z1),
			Vector3(inner_x, height, z0),
			Vector3(inner_x, 0, z0),
			Vector3(inner_x, 0, z1)
		], texture, side_color, 1.0 - t1, 1.0 - t0)

	# Vorderseite des Gebäudes.
	# Bei nahen Gebäuden sauber ausblenden.

	if z >= NEAR_Z:
		_draw_textured_face([
			Vector3(left_x, height, z),
			Vector3(right_x, height, z),
			Vector3(right_x, 0, z),
			Vector3(left_x, 0, z)
		], texture, front_color)

		# Sichtbare vertikale Gebäudekante.

		var edge_top := _project(
			inner_x,
			height,
			z
		)

		var edge_bottom := _project(
			inner_x,
			0,
			z
		)

		draw_line(
			edge_top,
			edge_bottom,
			Color("#34485D"),
			1.0
		)

		# Oberer Gebäudeabschluss.

		_draw_face([
			Vector3(left_x, height, z),
			Vector3(right_x, height, z),
			Vector3(right_x, height - 0.15, z),
			Vector3(left_x, height - 0.15, z)
		], Color("#718CA9"))

	# Das Dach ist nur sichtbar, wenn die
	# Kamera oberhalb der Dachhöhe liegt.

	if height < camera_height:
		_draw_face([
			Vector3(left_x, height, visible_z),
			Vector3(right_x, height, visible_z),
			Vector3(right_x, height, far_z),
			Vector3(left_x, height, far_z)
		], Color("#7892AE"))


# ==========================================
# TRAFFIC RENDERING
# ==========================================

func _draw_traffic() -> void:
	for car in cars:
		var z: float = car["z"]

		if z >= FAR_Z:
			continue

		_draw_car(car)


func _draw_car(car: Dictionary) -> void:
	var z: float = car["z"]
	var width: float = car["width"]
	var height: float = car["height"]

	var color: Color = car["color"]

	# Gegenverkehr fährt auf der linken Spur.

	var lane := -road_half_width * 0.5

	var left := lane - width * 0.5
	var right := lane + width * 0.5

	var back := z + 3.8
	var hood := z + 1.0

	var roof_front := z + 1.75
	var roof_back := z + 2.75

	var body_height := 0.82

	var roof_left := left + 0.22
	var roof_right := right - 0.22

	# Schatten.

	_draw_ground_strip(
		left - 0.12,
		right + 0.12,
		z,
		back,
		Color("#252A34")
	)

	# Reifen.

	_draw_wheel(right, z + 0.65)
	_draw_wheel(right, back - 0.65)
	_draw_wheel(left, z + 0.65)

	# Seitlicher Fahrzeugkörper.

	_draw_face([
		Vector3(right, body_height, z),
		Vector3(right, body_height, back),
		Vector3(right, 0.2, back),
		Vector3(right, 0.2, z)
	], color.darkened(0.32))

	# Seitliche Fahrgastkabine.

	_draw_face([
		Vector3(right, body_height, hood),
		Vector3(roof_right, height, roof_front),
		Vector3(roof_right, height, roof_back),
		Vector3(right, body_height, back - 0.35)
	], color.darkened(0.23))

	# Seitenfenster.

	_draw_face([
		Vector3(right - 0.01, 0.94, hood + 0.25),
		Vector3(roof_right, height - 0.13, roof_front + 0.1),
		Vector3(roof_right, height - 0.13, roof_back - 0.1),
		Vector3(right - 0.01, 0.94, back - 0.65)
	], Color("#293C50"))

	# Fahrzeugdach.

	_draw_face([
		Vector3(roof_left, height, roof_front),
		Vector3(roof_right, height, roof_front),
		Vector3(roof_right, height, roof_back),
		Vector3(roof_left, height, roof_back)
	], color.lightened(0.14))

	# Windschutzscheibe.

	_draw_face([
		Vector3(roof_left, height, roof_front),
		Vector3(roof_right, height, roof_front),
		Vector3(right - 0.1, body_height, hood),
		Vector3(left + 0.1, body_height, hood)
	], Color("#40566C"))

	# Motorhaube.

	_draw_face([
		Vector3(left, body_height, hood),
		Vector3(right, body_height, hood),
		Vector3(right, 0.7, z),
		Vector3(left, 0.7, z)
	], color.lightened(0.08))

	# Front.

	_draw_face([
		Vector3(left, 0.7, z),
		Vector3(right, 0.7, z),
		Vector3(right, 0.2, z),
		Vector3(left, 0.2, z)
	], color)

	# Scheinwerfer.

	_draw_car_front_detail(
		left + 0.08,
		left + width * 0.28,
		0.48,
		0.64,
		z,
		Color("#F2E5C5")
	)

	_draw_car_front_detail(
		right - width * 0.28,
		right - 0.08,
		0.48,
		0.64,
		z,
		Color("#F2E5C5")
	)

	# Kühlergrill.

	_draw_car_front_detail(
		left + width * 0.32,
		right - width * 0.32,
		0.43,
		0.59,
		z,
		Color("#242A32")
	)

	# Nummernschild.

	_draw_car_front_detail(
		lane - 0.23,
		lane + 0.23,
		0.27,
		0.38,
		z,
		Color("#BDC3CE")
	)


func _draw_wheel(
	x: float,
	z: float
) -> void:

	var wheel_position := _project(x, 0.30, z)

	var radius := maxf(
		1.0,
		focal_length / z * 0.29
	)

	draw_circle(
		wheel_position,
		radius,
		Color("#20232B")
	)

	if radius >= 3.0:
		draw_circle(
			wheel_position,
			radius * 0.42,
			Color("#737A86")
		)


func _draw_car_front_detail(
	left: float,
	right: float,
	bottom: float,
	top: float,
	z: float,
	color: Color
) -> void:

	_draw_face([
		Vector3(left, top, z),
		Vector3(right, top, z),
		Vector3(right, bottom, z),
		Vector3(left, bottom, z)
	], color)


# ==========================================
# POLYGON UTILITIES
# ==========================================

func _draw_face(
	world_points: Array,
	color: Color
) -> void:

	var points := PackedVector2Array()

	for point in world_points:
		var p: Vector3 = point
		points.append(_project_point(p))

	if Geometry2D.triangulate_polygon(
		points
	).is_empty():
		return

	draw_colored_polygon(points, color)


func _draw_textured_face(
	world_points: Array,
	texture: Texture2D,
	color: Color,
	u0: float = 0.0,
	u1: float = 1.0
) -> void:

	var points := PackedVector2Array()

	for point in world_points:
		var p: Vector3 = point
		points.append(_project_point(p))

	if Geometry2D.triangulate_polygon(
		points
	).is_empty():
		return

	var uv := PackedVector2Array([
		Vector2(u0, 0),
		Vector2(u1, 0),
		Vector2(u1, 1),
		Vector2(u0, 1)
	])

	draw_colored_polygon(
		points,
		color,
		uv,
		texture
	)
