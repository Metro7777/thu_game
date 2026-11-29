
@tool
extends StaticBody2D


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

var wind_time := 0.0
var animation_timer := 0.0
var wind_phase := 0.0

@onready var shadow := (
	get_node_or_null("Shadow") as Polygon2D
)


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	wind_phase = (
		float(hash(global_position) % 1000)
		/ 1000.0 * TAU
	)

	_setup_shadow()

	queue_redraw()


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
# ANIMATION
# ==========================================

func _process(delta: float) -> void:
	wind_time += delta * wind_speed

	animation_timer += delta

	if animation_timer < (
		1.0 / maxf(animation_fps, 1.0)
	):
		return

	animation_timer = 0.0

	if Engine.is_editor_hint():
		_setup_shadow()

	queue_redraw()


# ==========================================
# RENDERING
# ==========================================

func _draw() -> void:
	_draw_trunk()
	_draw_crown()


# ==========================================
# TRUNK
# ==========================================

func _draw_trunk() -> void:
	var h := trunk_height

	draw_colored_polygon(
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
		BARK_DARK
	)

	draw_colored_polygon(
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
		BARK
	)

	var ring_count := maxi(
		1, int(h / 9.0)
	)

	for i in range(ring_count):
		var t := float(i) / float(ring_count)

		var y := roundf(-6.0 - t * (h - 9.0))
		var x := roundf(lerpf(-4.0, 2.0, t))

		draw_line(
			Vector2(x, y),
			Vector2(x + 8, y - 2),
			BARK_MIDDLE,
			1.0
		)


# ==========================================
# CROWN
# ==========================================

func _draw_crown() -> void:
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
				wind_time
				+ wind_phase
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

			_draw_frond(
				center,
				angle,
				float(side),
				size_factor
			)

	draw_rect(
		Rect2(
			center - Vector2(3, 2),
			Vector2(6, 5)
		),
		LEAF_DARK
	)


func _draw_frond(
	center: Vector2,
	angle: float,
	side: float,
	size_factor: float
) -> void:
	var outline := _transform_frond(
		FROND,
		center,
		angle,
		side,
		size_factor
	)

	var highlight := _transform_frond(
		FROND_LIGHT,
		center,
		angle,
		side,
		size_factor
	)

	if not Geometry2D.triangulate_polygon(
		outline
	).is_empty():
		draw_colored_polygon(
			outline,
			LEAF_DARK
		)

	if not Geometry2D.triangulate_polygon(
		highlight
	).is_empty():
		draw_colored_polygon(
			highlight,
			LEAF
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
