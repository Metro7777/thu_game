
@tool
extends StaticBody2D

const Log_palm_tree = preload("res://system/game_log.gd")


# ==========================================
# CONFIGURATION
# ==========================================

@export_group("Palm")

@export var trunk_height := 65.0
@export var crown_size := 1.0

@export_group("Wind")

@export var wind_speed := 0.8
@export var wind_strength := 3.0
@export var animation_fps := 6.0

@export_group("Shadow")

@export var cast_shadow := true
@export var shadow_opacity := 0.22


# ==========================================
# THU TREE PALETTE
# ==========================================

const LEAF := Color("#0C5211")
const LEAF_DARK := Color("#0A440E")

const BARK := Color("#795641")
const BARK_MIDDLE := Color("#6F4738")
const BARK_DARK := Color("#663931")


# ==========================================
# FROND GEOMETRY
# ==========================================

const FROND := [
	Vector2(0, 0),
	Vector2(7, -6),
	Vector2(19, -9),
	Vector2(31, -7),
	Vector2(40, -1),
	Vector2(46, 8),
	Vector2(46, 13),
	Vector2(40, 7),
	Vector2(36, 1),
	Vector2(35, 7),
	Vector2(30, 0),
	Vector2(28, 5),
	Vector2(24, -1),
	Vector2(21, 4),
	Vector2(15, 0),
	Vector2(12, 4),
	Vector2(5, 2)
]

const FROND_LIGHT := [
	Vector2(2, -1),
	Vector2(9, -5),
	Vector2(20, -7),
	Vector2(31, -5),
	Vector2(39, 0),
	Vector2(44, 8),
	Vector2(35, 1),
	Vector2(29, -2),
	Vector2(19, -3),
	Vector2(9, 0)
]


# ==========================================
# STATE
# ==========================================

static var animation_cache: Dictionary = {}

var palm_sprite: AnimatedSprite2D

@onready var shadow := (
	get_node_or_null("Shadow") as Polygon2D
)



# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_setup_shadow()
	_setup_cached_animation()


# ==========================================
# SHADOW
# ==========================================

func _setup_shadow() -> void:
	if shadow == null:
		return

	shadow.visible = cast_shadow

	shadow.z_index = -1

	shadow.color = Color(
		0.04, 0.13, 0.07,
		shadow_opacity
	)

	shadow.polygon = PackedVector2Array([
		Vector2(-7, 0),
		Vector2(24, -14),
		Vector2(31, -23),
		Vector2(48, -27),
		Vector2(43, -18),
		Vector2(62, -22),
		Vector2(54, -13),
		Vector2(75, -9),
		Vector2(61, -3),
		Vector2(70, 5),
		Vector2(48, 3),
		Vector2(39, 12),
		Vector2(28, 5),
		Vector2(0, 6)
	])



# ==========================================
# CACHED ANIMATION
# ==========================================

func _setup_cached_animation() -> void:
	var frame_count := 1

	if absf(wind_speed) > 0.01 and wind_strength > 0.0:
		frame_count = clampi(
			roundi(
				TAU * maxf(animation_fps, 1.0)
				/ absf(wind_speed)
			),
			2,
			64
		)

	var cache_key := Vector4(
		trunk_height,
		crown_size,
		wind_strength,
		float(frame_count)
	)

	if not animation_cache.has(cache_key):
		animation_cache[cache_key] = (
			_bake_animation(frame_count)
		)

	var data: Dictionary = animation_cache[cache_key]

	var origin: Vector2i = data["origin"]
	var frame_size: Vector2i = data["size"]

	palm_sprite = AnimatedSprite2D.new()
	palm_sprite.name = "PalmVisual"

	palm_sprite.sprite_frames = (
		data["frames"] as SpriteFrames
	)

	palm_sprite.centered = false
	palm_sprite.offset = Vector2(origin)

	palm_sprite.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST
	)

	add_child(palm_sprite)

	palm_sprite.speed_scale = (
		float(frame_count) * wind_speed / TAU
	)

	# Individuelle Windphase pro Palme.

	var initial_frame := posmod(
		hash(global_position),
		frame_count
	)

	palm_sprite.set_frame_and_progress(
		initial_frame,
		0.0
	)

	# Im Editor statische Vorschau.
	# Keine permanente Editor-Animation.

	if Engine.is_editor_hint():
		return

	if frame_count <= 1:
		return

	# Nur sichtbare Palmen animieren.

	var notifier := VisibleOnScreenNotifier2D.new()

	notifier.name = "PalmVisibility"

	notifier.rect = Rect2(
		Vector2(origin),
		Vector2(frame_size)
	)

	notifier.screen_entered.connect(
		_on_palm_visible
	)

	notifier.screen_exited.connect(
		_on_palm_hidden
	)

	add_child(notifier)


func _on_palm_visible() -> void:
	palm_sprite.play(&"default")


func _on_palm_hidden() -> void:
	palm_sprite.pause()


# ==========================================
# ATLAS GENERATION
# ==========================================

func _bake_animation(
	frame_count: int
) -> Dictionary:
	var reach := ceili(
		56.0 * crown_size
	) + 4

	var origin := Vector2i(
		mini(-9, 5 - reach),
		floori(-trunk_height - reach)
	)

	var end := Vector2i(
		maxi(9, 5 + reach),
		maxi(2, ceili(-trunk_height + reach))
	)

	var frame_size := end - origin

	var columns := mini(8, frame_count)

	var rows := ceili(
		float(frame_count) / float(columns)
	)

	var atlas_image := Image.create_empty(
		frame_size.x * columns,
		frame_size.y * rows,
		false,
		Image.FORMAT_RGBA8
	)

	atlas_image.fill(Color.TRANSPARENT)

	# Stamm nur einmal rasterisieren.

	var trunk_image := Image.create_empty(
		frame_size.x,
		frame_size.y,
		false,
		Image.FORMAT_RGBA8
	)

	trunk_image.fill(Color.TRANSPARENT)

	_bake_trunk(trunk_image, origin)

	var frame_rect := Rect2i(
		Vector2i.ZERO,
		frame_size
	)

	# Sämtliche Windphasen vorberechnen.

	for i in range(frame_count):
		var frame_image := Image.create_empty(
			frame_size.x,
			frame_size.y,
			false,
			Image.FORMAT_RGBA8
		)

		frame_image.blit_rect(
			trunk_image,
			frame_rect,
			Vector2i.ZERO
		)

		var phase := (
			float(i)
			/ float(frame_count)
			* TAU
		)

		_bake_crown(
			frame_image,
			origin,
			phase
		)

		var cell := Vector2i(
			(i % columns) * frame_size.x,
			floori(
				float(i) / float(columns)
			) * frame_size.y
		)

		atlas_image.blit_rect(
			frame_image,
			frame_rect,
			cell
		)

	# Ein gemeinsamer Texturatlas.

	var atlas := ImageTexture.create_from_image(
		atlas_image
	)

	var frames := SpriteFrames.new()

	frames.set_animation_loop(
		&"default",
		true
	)

	frames.set_animation_speed(
		&"default",
		1.0
	)

	for i in range(frame_count):
		var frame_texture := AtlasTexture.new()

		frame_texture.atlas = atlas
		frame_texture.filter_clip = true

		frame_texture.region = Rect2(
			Vector2(
				(i % columns) * frame_size.x,
				floori(
					float(i) / float(columns)
				) * frame_size.y
			),
			Vector2(frame_size)
		)

		frames.add_frame(
			&"default",
			frame_texture
		)

	Log_palm_tree.info([
		"[PALM CACHE] Generated ",
		frame_count,
		" shared animation frames."
	])

	return {
		"frames": frames,
		"origin": origin,
		"size": frame_size
	}


# ==========================================
# TRUNK RASTERIZATION
# ==========================================

func _bake_trunk(
	image: Image,
	origin: Vector2i
) -> void:
	var h := trunk_height

	_raster_polygon(
		image,
		PackedVector2Array([
			Vector2(-7, 0),
			Vector2(-5, -h * 0.3),
			Vector2(-1, -h * 0.65),
			Vector2(1, -h),
			Vector2(9, -h),
			Vector2(8, -h * 0.65),
			Vector2(5, -h * 0.3),
			Vector2(7, 0)
		]),
		BARK_DARK,
		origin
	)

	_raster_polygon(
		image,
		PackedVector2Array([
			Vector2(-4, -1),
			Vector2(-3, -h * 0.3),
			Vector2(1, -h * 0.65),
			Vector2(3, -h),
			Vector2(7, -h),
			Vector2(5, -h * 0.65),
			Vector2(2, -h * 0.3),
			Vector2(3, -1)
		]),
		BARK,
		origin
	)

	var ring_count := maxi(
		1, int(h / 9.0)
	)

	for i in range(ring_count):
		var t := float(i) / float(ring_count)

		var y := roundi(
			-6.0 - t * (h - 9.0)
		)

		var x := roundi(
			lerpf(-4.0, 2.0, t)
		)

		for j in range(9):
			var pixel := Vector2i(
				x + j,
				y - roundi(float(j) / 4.0)
			) - origin

			if Rect2i(
				Vector2i.ZERO,
				image.get_size()
			).has_point(pixel):
				image.set_pixelv(
					pixel,
					BARK_MIDDLE
				)


# ==========================================
# CROWN RASTERIZATION
# ==========================================

func _bake_crown(
	image: Image,
	origin: Vector2i,
	phase: float
) -> void:
	var center := Vector2(
		5, -trunk_height
	)

	var angles := [
		-60.0,
		-29.0,
		2.0,
		30.0
	]

	for i in range(angles.size()):
		var base_angle: float = angles[i]

		for side in [-1.0, 1.0]:
			var wind := sin(
				phase
				+ float(i) * 0.4
				+ float(side) * 0.3
			) * wind_strength

			var angle := deg_to_rad(
				base_angle + wind
			)

			var size_factor := (
				crown_size
				* (0.83 + float(i) * 0.06)
			)

			var outline := _transform_frond(
				FROND,
				center,
				angle,
				float(side),
				size_factor
			)

			var highlight := _transform_frond(
				FROND_LIGHT,
				center,
				angle,
				float(side),
				size_factor
			)

			_raster_polygon(
				image,
				outline,
				LEAF_DARK,
				origin
			)

			_raster_polygon(
				image,
				highlight,
				LEAF,
				origin
			)

	image.fill_rect(
		Rect2i(
			Vector2i(center)
				- Vector2i(3, 2)
				- origin,
			Vector2i(6, 5)
		),
		LEAF_DARK
	)


# ==========================================
# POLYGON RASTERIZER
# ==========================================

func _raster_polygon(
	image: Image,
	points: PackedVector2Array,
	color: Color,
	origin: Vector2i
) -> void:
	if points.size() < 3:
		return

	var vertices := PackedVector2Array()

	var min_y := INF
	var max_y := -INF

	for point in points:
		var vertex := point - Vector2(origin)

		vertices.append(vertex)

		min_y = minf(min_y, vertex.y)
		max_y = maxf(max_y, vertex.y)

	var start_y := maxi(
		0,
		floori(min_y)
	)

	var end_y := mini(
		image.get_height(),
		ceili(max_y)
	)

	for y in range(start_y, end_y):
		var scan_y := float(y) + 0.5

		var intersections: Array[float] = []

		for i in range(vertices.size()):
			var a := vertices[i]

			var b := vertices[
				(i + 1) % vertices.size()
			]

			if (
				(a.y <= scan_y and b.y > scan_y)
				or
				(b.y <= scan_y and a.y > scan_y)
			):
				var t := (
					(scan_y - a.y)
					/ (b.y - a.y)
				)

				intersections.append(
					lerpf(a.x, b.x, t)
				)

		intersections.sort()

		for i in range(
			0,
			intersections.size() - 1,
			2
		):
			var left := maxi(
				0,
				ceili(intersections[i] - 0.5)
			)

			var right := mini(
				image.get_width(),
				ceili(intersections[i + 1] - 0.5)
			)

			if right <= left:
				continue

			image.fill_rect(
				Rect2i(
					left,
					y,
					right - left,
					1
				),
				color
			)


# ==========================================
# GEOMETRY UTILITIES
# ==========================================

func _transform_frond(
	source: Array,
	center: Vector2,
	angle: float,
	side: float,
	size_factor: float
) -> PackedVector2Array:
	var result := PackedVector2Array()

	for point in source:
		var vertex: Vector2 = point

		vertex *= size_factor
		vertex = vertex.rotated(angle)

		vertex.x *= side

		vertex += center

		result.append(vertex.round())

	return result
