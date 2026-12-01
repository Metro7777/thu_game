extends Control

@warning_ignore("unused_signal")
signal finished

const CABLE_BORDER := Color("#922b2b")
const CABLE_INSIDE := Color("#ac3232")

@export_group("Cursor")
@export var cursor_speed := 150.0
@export var cursor_start_speed := 40.0
@export var cursor_acceleration_time := 0.3
@export var interaction_distance := 10.0
@export var snap_distance := 14.0

@export_group("Selection")
@export var selection_scale := 1.10
@export var selection_pulse_speed := 2.0

@onready var components: Node2D = $Components
@onready var inventory: Control = $Inventory

var cursor: Node2D
var story_handler: Callable
var story_busy := false
var pulse_time := 0.0


# ==========================================
# STORY
# ==========================================

func _story_event(event: String) -> bool:
	if not story_handler.is_valid():
		return false

	story_busy = true

	var result: Variant = await story_handler.call(
		event,
		self
	)

	story_busy = false

	return bool(result)


# ==========================================
# PORTS / GEOMETRY
# ==========================================

func _point(node: Node2D) -> Vector2:
	return components.to_local(
		node.global_position
	).round()

func _is_positive(port: Marker2D) -> bool:
	return String(port.name).begins_with(
		"PortPositive_"
	)

func _is_negative(port: Marker2D) -> bool:
	return String(port.name).begins_with(
		"PortNegative_"
	)

func _axis_direction(
	from: Vector2,
	to: Vector2
) -> Vector2:
	var difference := to - from

	if difference == Vector2.ZERO:
		return Vector2.ZERO

	if difference.x == 0.0:
		return Vector2(
			0,
			signf(difference.y)
		)

	if difference.y == 0.0:
		return Vector2(
			signf(difference.x),
			0
		)

	# Diagonale Verbindung nicht erlaubt.
	return Vector2.ZERO


# ==========================================
# INVENTORY / SELECTION
# ==========================================

func _create_inventory() -> void:
	inventory.position = Vector2(-144, 40)
	inventory.size = Vector2(289, 76)
	inventory.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel := Panel.new()

	panel.size = Vector2(289, 76)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()

	style.bg_color = Color.BLACK
	style.border_color = Color.WHITE
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	style.anti_aliasing = false

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	inventory.add_child(panel)

func _get_selection_scale() -> float:
	var wave := (
		1.0 - cos(
			pulse_time * TAU * selection_pulse_speed
		)
	) * 0.5

	return lerpf(1.0, selection_scale, wave)

func _sprite_hit(sprite: Sprite2D) -> bool:
	var local_cursor := sprite.to_local(
		cursor.global_position
	)

	return sprite.get_rect().grow(3.0).has_point(
		local_cursor
	)

func _draw_board_cursor(cable_selected: bool) -> void:
	if cable_selected:
		var pulse := _get_selection_scale()

		var outer := 5.0 * pulse
		var inner := 3.0 * pulse

		cursor.draw_rect(
			Rect2(
				Vector2(-outer, -outer) * 0.5,
				Vector2(outer, outer)
			),
			CABLE_BORDER
		)

		cursor.draw_rect(
			Rect2(
				Vector2(-inner, -inner) * 0.5,
				Vector2(inner, inner)
			),
			CABLE_INSIDE
		)

		return

	# Normaler Cursor: schwarzer Rand
	cursor.draw_rect(
		Rect2(-4, -1, 9, 3),
		Color.BLACK
	)

	cursor.draw_rect(
		Rect2(-1, -4, 3, 9),
		Color.BLACK
	)

	# Weisses Fadenkreuz
	cursor.draw_rect(
		Rect2(-3, 0, 7, 1),
		Color.WHITE
	)

	cursor.draw_rect(
		Rect2(0, -3, 1, 7),
		Color.WHITE
	)
