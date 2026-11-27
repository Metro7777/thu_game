

extends Control

signal finished

const MODULES := "res://textures/electromodules/"

const BATTERY_TEXTURE := preload(MODULES + "battery.png")
const BULB_OFF := preload(MODULES + "bulb_off.png")
const BULB_ON := preload(MODULES + "bulb_on.png")
const SWITCH_ON := preload(MODULES + "switch_on.png")

const CABLE_BORDER := Color("#922b2b")
const CABLE_INSIDE := Color("#ac3232")

enum DragType {
	NONE,
	BATTERY,
	BULB,
	CABLE
}

@export_group("Cursor")
@export var cursor_speed := 180.0
@export var interaction_distance := 10.0
@export var snap_distance := 14.0

@export_group("Cable routing")
@export var upper_route_y := -84.0
@export var right_route_x := 115.0
@export var return_route_y := 12.0
@export var loose_cable_position := Vector2(-45, 5)

@export_group("Inventory")
@export var battery_home := Vector2(-65, 77)
@export var bulb_home := Vector2(65, 77)

@onready var background: Sprite2D = $Background
@onready var cables: Node2D = $Cables
@onready var components: Node2D = $Components
@onready var inventory: Control = $Inventory

@onready var battery_back: Sprite2D = $Components/BatteryHolderBack
@onready var battery_front: Sprite2D = $Components/BatteryHolderFront

@onready var bulb_back: Sprite2D = $Components/BulbHolderBack
@onready var bulb_front: Sprite2D = $Components/BulbHolderFront

@onready var switch: Sprite2D = $Components/Switch

@onready var port_positive := get_node_or_null(
	"Components/BatteryHolderBack/PortPositive"
) as Marker2D

@onready var port_negative := get_node_or_null(
	"Components/BatteryHolderBack/PortNegative"
) as Marker2D

@onready var port_bulb_left := get_node_or_null(
	"Components/BulbHolderBack/PortLeft"
) as Marker2D

@onready var port_bulb_right := get_node_or_null(
	"Components/BulbHolderBack/PortRight"
) as Marker2D

@onready var port_switch_left := get_node_or_null(
	"Components/Switch/PortLeft"
) as Marker2D

@onready var port_switch_right := get_node_or_null(
	"Components/Switch/PortRight"
) as Marker2D

@onready var battery_slot := get_node_or_null(
	"Components/BatteryHolderBack/BatterySlot"
) as Marker2D

@onready var bulb_slot := get_node_or_null(
	"Components/BulbHolderBack/BulbSlot"
) as Marker2D

var battery: Sprite2D
var bulb: Sprite2D
var cursor: Node2D

var cursor_position := Vector2.ZERO

var battery_placed := false
var bulb_placed := false
var cable_connected := false
var powered := false
var animating := false

var dragging: DragType = DragType.NONE
var drag_offset := Vector2.ZERO
var cable_end := Vector2.ZERO

var wire_border: Line2D
var wire_inside: Line2D


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	position = Vector2(160, 120)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not _validate_markers():
		set_process_input(false)
		set_physics_process(false)
		return

	background.z_index = -3
	cables.z_index = -2

	battery_back.z_index = 1
	bulb_back.z_index = 1

	battery_front.z_index = 3
	bulb_front.z_index = 3

	switch.z_index = 3

	_create_inventory()
	_create_components()
	_create_circuit()
	_create_cursor()

	cable_end = loose_cable_position
	_update_cable()


func _validate_markers() -> bool:
	var required := {
		"PortPositive": port_positive,
		"PortNegative": port_negative,
		"Bulb/PortLeft": port_bulb_left,
		"Bulb/PortRight": port_bulb_right,
		"Switch/PortLeft": port_switch_left,
		"Switch/PortRight": port_switch_right,
		"BatterySlot": battery_slot,
		"BulbSlot": bulb_slot
	}

	var valid := true

	for marker_name in required:
		if required[marker_name] == null:
			push_error(
				"[ELEC] Missing Marker2D: %s"
				% marker_name
			)
			valid = false

	return valid


# ==========================================
# INVENTORY AND COMPONENTS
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

	panel.add_theme_stylebox_override("panel", style)
	inventory.add_child(panel)


func _create_components() -> void:
	battery = Sprite2D.new()
	battery.texture = BATTERY_TEXTURE
	battery.position = battery_home
	battery.z_index = 5
	components.add_child(battery)

	bulb = Sprite2D.new()
	bulb.texture = BULB_OFF
	bulb.position = bulb_home
	bulb.z_index = 5
	components.add_child(bulb)


# ==========================================
# CURSOR
# ==========================================

func _create_cursor() -> void:
	cursor = Node2D.new()
	cursor.name = "Cursor"
	cursor.z_index = 20

	cursor_position = Vector2(0, 77)
	cursor.position = cursor_position

	add_child(cursor)

	cursor.draw.connect(_draw_cursor)
	cursor.queue_redraw()


func _draw_cursor() -> void:
	# Schwarzer Rand, 9 x 9 px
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


func _physics_process(delta: float) -> void:
	if powered or not is_instance_valid(cursor):
		return

	var direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	cursor_position += direction * cursor_speed * delta

	# Bildschirmgrenzen inklusive Cursor-Rand
	cursor_position.x = clampf(
		cursor_position.x,
		-156.0,
		155.0
	)

	cursor_position.y = clampf(
		cursor_position.y,
		-116.0,
		115.0
	)

	cursor.position = cursor_position.round()

	_update_held_component()


func _update_held_component() -> void:
	var held_position := (
		cursor.position + drag_offset
	).round()

	match dragging:
		DragType.BATTERY:
			battery.position = held_position

		DragType.BULB:
			bulb.position = held_position

		DragType.CABLE:
			cable_end = held_position
			_update_cable()


# ==========================================
# KEYBOARD INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if not is_instance_valid(cursor):
		return

	if (
		event.is_action("move_left")
		or event.is_action("move_right")
		or event.is_action("move_up")
		or event.is_action("move_down")
	):
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()

		if powered or animating:
			return

		_interact()


func _interact() -> void:
	if dragging != DragType.NONE:
		_release_component()
		return

	if not battery_placed and _sprite_hit(battery):
		dragging = DragType.BATTERY
		drag_offset = battery.position - cursor.position
		return

	if not bulb_placed and _sprite_hit(bulb):
		dragging = DragType.BULB
		drag_offset = bulb.position - cursor.position
		return

	if not cable_connected:
		if cursor.position.distance_to(cable_end) <= interaction_distance:
			dragging = DragType.CABLE
			drag_offset = cable_end - cursor.position
			return

	if _sprite_hit(switch):
		_try_switch()


func _sprite_hit(sprite: Sprite2D) -> bool:
	var local_cursor := sprite.to_local(
		cursor.global_position
	)

	return sprite.get_rect().grow(3.0).has_point(
		local_cursor
	)


# ==========================================
# COMPONENT PLACEMENT
# ==========================================

func _marker_position(marker: Marker2D) -> Vector2:
	return components.to_local(
		marker.global_position
	).round()


func _release_component() -> void:
	var released := dragging

	dragging = DragType.NONE
	drag_offset = Vector2.ZERO

	match released:
		DragType.BATTERY:
			_place_battery()

		DragType.BULB:
			_place_bulb()

		DragType.CABLE:
			_connect_cable()


func _place_battery() -> void:
	var target := _marker_position(battery_slot)

	if battery.position.distance_to(target) > snap_distance:
		battery.position = battery_home
		return

	battery_placed = true
	battery.position = target
	battery.z_index = 2


func _place_bulb() -> void:
	var target := _marker_position(bulb_slot)

	if bulb.position.distance_to(target) > snap_distance:
		bulb.position = bulb_home
		return

	bulb_placed = true
	bulb.z_index = 2
	animating = true

	var start := target + Vector2(0, -5)
	bulb.position = start

	var tween := create_tween()

	# Glühbirne einschrauben
	for i in range(6):
		var scale_x := 0.8 if i % 2 == 0 else 1.0
		var progress := float(i + 1) / 6.0

		var step_position := start.lerp(
			target,
			progress
		).round()

		tween.tween_property(
			bulb,
			"scale:x",
			scale_x,
			0.07
		)

		tween.parallel().tween_property(
			bulb,
			"position",
			step_position,
			0.07
		)

	await tween.finished

	bulb.position = target
	bulb.scale = Vector2.ONE
	animating = false


func _connect_cable() -> void:
	var target := _marker_position(port_negative)

	if cable_end.distance_to(target) <= snap_distance:
		cable_connected = true
		cable_end = target
	else:
		cable_end = loose_cable_position

	_update_cable()


# ==========================================
# CABLE RENDERING
# ==========================================

func _make_line(
	width: float,
	color: Color,
	layer: int
) -> Line2D:
	var line := Line2D.new()

	line.width = width
	line.default_color = color
	line.antialiased = false

	line.joint_mode = Line2D.LINE_JOINT_SHARP
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_NONE

	line.z_index = layer

	cables.add_child(line)

	return line


func _clean_points(
	points: PackedVector2Array
) -> PackedVector2Array:
	var result := PackedVector2Array()

	for point in points:
		if result.is_empty():
			result.append(point)
		elif result[result.size() - 1] != point:
			result.append(point)

	return result


func _add_fixed_wire(
	points: PackedVector2Array
) -> void:
	var border := _make_line(
		4.0,
		CABLE_BORDER,
		0
	)

	var inside := _make_line(
		2.0,
		CABLE_INSIDE,
		1
	)

	var cleaned := _clean_points(points)

	border.points = cleaned
	inside.points = cleaned


func _create_circuit() -> void:
	var positive := _marker_position(port_positive)
	var lamp_left := _marker_position(port_bulb_left)
	var lamp_right := _marker_position(port_bulb_right)
	var switch_right := _marker_position(port_switch_right)

	# Batterie Pluspol -> Glühbirne
	_add_fixed_wire(PackedVector2Array([
		positive,
		Vector2(positive.x, upper_route_y),
		Vector2(lamp_left.x, upper_route_y),
		lamp_left
	]))

	# Glühbirne -> Schalter
	_add_fixed_wire(PackedVector2Array([
		lamp_right,
		Vector2(right_route_x, lamp_right.y),
		Vector2(right_route_x, switch_right.y),
		switch_right
	]))

	# Schalter -> Batterie Minuspol
	# Dieses Kabel muss der Spieler verbinden.
	wire_border = _make_line(
		4.0,
		CABLE_BORDER,
		0
	)

	wire_inside = _make_line(
		2.0,
		CABLE_INSIDE,
		1
	)


func _update_cable() -> void:
	var start := _marker_position(port_switch_left)

	var points := PackedVector2Array([
		start,
		Vector2(start.x, return_route_y),
		Vector2(cable_end.x, return_route_y),
		cable_end
	])

	var cleaned := _clean_points(points)

	wire_border.points = cleaned
	wire_inside.points = cleaned


# ==========================================
# POWER AND COMPLETION
# ==========================================

func _try_switch() -> void:
	if not battery_placed:
		return

	if not bulb_placed:
		return

	if not cable_connected:
		return

	powered = true

	switch.texture = SWITCH_ON
	bulb.texture = BULB_ON

	cursor.hide()

	await get_tree().create_timer(1.0).timeout

	finished.emit()
