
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

@export_group("Placement")
@export var battery_offset := Vector2.ZERO
@export var bulb_offset := Vector2(0, -16)
@export var snap_distance := 20.0

@export_group("Battery contacts")
@export var battery_positive_offset := Vector2(0, -20)
@export var battery_negative_offset := Vector2(0, 20)

@export_group("Bulb contacts")
@export var bulb_left_offset := Vector2(-15, 0)
@export var bulb_right_offset := Vector2(15, 0)

@export_group("Switch contacts")
@export var switch_left_offset := Vector2(-18, 0)
@export var switch_right_offset := Vector2(18, 0)

@export_group("Cable")
@export var loose_cable_position := Vector2(-45, 5)

@onready var background: Sprite2D = $Background
@onready var cables: Node2D = $Cables
@onready var components: Node2D = $Components
@onready var inventory: Control = $Inventory

@onready var battery_back: Sprite2D = $Components/BatteryHolderBack
@onready var battery_front: Sprite2D = $Components/BatteryHolderFront

@onready var bulb_back: Sprite2D = $Components/BulbHolderBack
@onready var bulb_front: Sprite2D = $Components/BulbHolderFront

@onready var switch: Sprite2D = $Components/Switch

var battery: Sprite2D
var bulb: Sprite2D

var battery_placed := false
var bulb_placed := false
var cable_connected := false
var powered := false
var animating := false

var dragging: DragType = DragType.NONE
var drag_offset := Vector2.ZERO
var cable_end := Vector2.ZERO

var battery_home := Vector2(-65, 77)
var bulb_home := Vector2(65, 77)

var wire_border: Line2D
var wire_inside: Line2D


func _ready() -> void:
	position = Vector2(160, 120)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	background.z_index = -2
	cables.z_index = -1

	battery_back.z_index = 1
	bulb_back.z_index = 1

	battery_front.z_index = 3
	bulb_front.z_index = 3

	switch.z_index = 3

	_create_inventory()
	_create_components()
	_create_circuit()

	cable_end = loose_cable_position
	_update_cable()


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


func _make_line(
	width: float,
	color: Color
) -> Line2D:
	var line := Line2D.new()

	line.width = width
	line.default_color = color
	line.antialiased = false
	line.joint_mode = Line2D.LINE_JOINT_SHARP
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_NONE

	cables.add_child(line)
	return line


func _add_fixed_wire(points: PackedVector2Array) -> void:
	var border := _make_line(4.0, CABLE_BORDER)
	var inside := _make_line(2.0, CABLE_INSIDE)

	border.points = points
	inside.points = points


func _create_circuit() -> void:
	var positive := battery_back.position + battery_positive_offset
	var bulb_left := bulb_back.position + bulb_left_offset
	var bulb_right := bulb_back.position + bulb_right_offset
	var switch_right := switch.position + switch_right_offset

	# Batterie zu Glühbirne
	_add_fixed_wire(PackedVector2Array([
		positive,
		Vector2(positive.x, -84),
		Vector2(bulb_left.x, -84),
		bulb_left
	]))

	# Glühbirne zu Schalter
	_add_fixed_wire(PackedVector2Array([
		bulb_right,
		Vector2(115, bulb_right.y),
		Vector2(115, switch_right.y),
		switch_right
	]))

	# Bewegliches Kabel
	wire_border = _make_line(4.0, CABLE_BORDER)
	wire_inside = _make_line(2.0, CABLE_INSIDE)


func _update_cable() -> void:
	var start := switch.position + switch_left_offset

	var points := PackedVector2Array([
		start,
		Vector2(start.x - 8, start.y),
		Vector2(start.x - 8, cable_end.y),
		cable_end
	])

	wire_border.points = points
	wire_inside.points = points


func _sprite_hit(sprite: Sprite2D) -> bool:
	return sprite.get_rect().has_point(
		sprite.get_local_mouse_position()
	)


func _input(event: InputEvent) -> void:
	if powered or animating or not is_visible_in_tree():
		return

	var mouse := get_local_mouse_position()

	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return

		if event.pressed:
			_begin_drag(mouse)
		else:
			_end_drag(mouse)

		get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion:
		if dragging == DragType.NONE:
			return

		match dragging:
			DragType.BATTERY:
				battery.position = (mouse + drag_offset).round()

			DragType.BULB:
				bulb.position = (mouse + drag_offset).round()

			DragType.CABLE:
				cable_end = mouse.round()
				_update_cable()

		get_viewport().set_input_as_handled()


func _begin_drag(mouse: Vector2) -> void:
	if not battery_placed and _sprite_hit(battery):
		dragging = DragType.BATTERY
		drag_offset = battery.position - mouse
		return

	if not bulb_placed and _sprite_hit(bulb):
		dragging = DragType.BULB
		drag_offset = bulb.position - mouse
		return

	if not cable_connected:
		if mouse.distance_to(cable_end) <= 10.0:
			dragging = DragType.CABLE
			return

	if _sprite_hit(switch):
		_try_switch()


func _end_drag(mouse: Vector2) -> void:
	match dragging:
		DragType.BATTERY:
			_place_battery()

		DragType.BULB:
			_place_bulb()

		DragType.CABLE:
			var target := (
				battery_back.position
				+ battery_negative_offset
			)

			if mouse.distance_to(target) <= snap_distance:
				cable_connected = true
				cable_end = target
			else:
				cable_end = loose_cable_position

			_update_cable()

	dragging = DragType.NONE


func _place_battery() -> void:
	var target := battery_back.position + battery_offset

	if battery.position.distance_to(target) <= snap_distance:
		battery_placed = true
		battery.position = target
		battery.z_index = 2
	else:
		battery.position = battery_home


func _place_bulb() -> void:
	var target := bulb_back.position + bulb_offset

	if bulb.position.distance_to(target) > snap_distance:
		bulb.position = bulb_home
		return

	bulb_placed = true
	bulb.z_index = 2
	animating = true

	bulb.position = target + Vector2(0, -5)

	var tween := create_tween()

	# Simulierte Einschraubbewegung
	for i in range(3):
		tween.tween_property(
			bulb, "scale:x", 0.8, 0.07
		)
		tween.tween_property(
			bulb, "scale:x", 1.0, 0.07
		)

	tween.parallel().tween_property(
		bulb, "position", target, 0.07
	)

	await tween.finished
	animating = false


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

	await get_tree().create_timer(1.0).timeout

	finished.emit()
