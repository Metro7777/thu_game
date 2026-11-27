
extends Control

signal finished
signal card_insertion_interrupted
signal power_connected

const GAME_CARD := preload(
	"res://textures/electromodules/gamecard.png"
)

const SWITCH_ON := preload(
	"res://textures/electromodules/switch_on.png"
)

const SOCKET_TEXTURE := preload(
	"res://textures/sprites/steckdose.png"
)

const SOCKET_BACKGROUND := preload(
	"res://textures/backgrounds/elecboard.png"
)

const PLUG_TEXTURE := preload(
	"res://textures/sprites/stecker.png"
)

const CABLE_BORDER := Color("#922b2b")
const CABLE_INSIDE := Color("#ac3232")
const POWER_CABLE_BORDER := Color("#423d84")
const POWER_CABLE_INSIDE := Color("#484390")

const PORT_DIRECTIONS := {
	"l": Vector2.LEFT,
	"r": Vector2.RIGHT,
	"u": Vector2.UP,
	"d": Vector2.DOWN
}



@export_group("Cursor")
@export var cursor_speed := 150.0
@export var cursor_start_speed := 40.0
@export var cursor_acceleration_time := 0.3
@export var interaction_distance := 10.0
@export var snap_distance := 14.0

@export_group("Cables")
@export var loose_cable_gap := 18.0
@export var cable_snap_distance := 10.0

@export_group("Selection")
@export var selection_scale := 1.10
@export var selection_pulse_speed := 2.0

@export_group("Shadows")
@export var shadow_offset := Vector2(2, 3)
@export var shadow_opacity := 0.35

@export_group("Game Card")
@export var card_home := Vector2(0, 77)

@onready var background: Sprite2D = $Background
@onready var shadows: Node2D = $Shadows
@onready var cables: Node2D = $Cables
@onready var components: Node2D = $Components
@onready var inventory: Control = $Inventory

@onready var calculator: Sprite2D = $Components/Calculator
@onready var circuit: Sprite2D = $Components/CiruitBoard
@onready var reader: Sprite2D = $Components/CardReader
@onready var power_module: Sprite2D = $Components/PowerModule
@onready var switch: Sprite2D = $Components/Switch

@onready var card_slot: Marker2D = $Components/Slots/GameCardSlot

@export_group("Socket Minigame")
@export var socket_position := Vector2(72, -20)
@export var plug_home := Vector2(-80, -20)
@export var plug_target_offset := Vector2(-28, 0)
@export var plug_snap_distance := 20.0
@export var socket_rotation := 0.0
@export var plug_rotation := 0.0
@export var socket_scale := 2.0
@export var plug_scale := 2.0

@export var socket_cable_offset := Vector2(0, 0.5)
@export var plug_cable_offset := Vector2(0, 0.5)


var cursor: Node2D
var game_card: Sprite2D
var display_label: Label

var cursor_position := Vector2(0, 77)
var cursor_hold_time := 0.0
var previous_direction := Vector2.ZERO
var pulse_time := 0.0

var wires: Array[Dictionary] = []
var story_repaired_wires := 0
var story_footer: Label
var selected_wire := -1
var holding_card := false
var powered := false
var ending := false

var socket_active := false
var plug_held := false
var story_handler: Callable
var story_busy := false
var socket_stage: Node2D
var socket_sprite: Sprite2D
var plug_sprite: Sprite2D

var plug_base_scale := Vector2.ONE

var plug_wire_border: Line2D
var plug_wire_inside: Line2D


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	position = Vector2(160, 120)

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	background.z_index = -3
	shadows.z_index = -2
	cables.z_index = -1

	_create_shadows()
	_create_inventory()
	_create_circuit()
	_create_power_cable()
	_create_game_card()
	_create_display()
	_create_cursor()
	if story_handler.is_valid():
		story_busy = true

		inventory.hide()
		cursor.hide()

		call_deferred(
			"_story_event",
			"calc_intro"
		)


func _set_story_footer(value: String) -> void:
	if not is_instance_valid(story_footer):
		story_footer = Label.new()

		story_footer.position = Vector2(13, 10)
		story_footer.size = Vector2(264, 54)

		story_footer.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE
		)

		story_footer.add_theme_font_override(
			"font",
			DialogueWriter.DIALOGUE_FONT
		)

		story_footer.add_theme_font_size_override(
			"font_size",
			16
		)

		story_footer.add_theme_color_override(
			"font_color",
			Color.WHITE
		)

		inventory.add_child(story_footer)

	story_footer.text = value

	inventory.show()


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


func _create_power_cable() -> void:
	var port: Marker2D = power_module.get_node(
		"PowerPort_r"
	)

	var start := cables.to_local(
		port.global_position
	).round()

	var endpoint := Vector2(170, start.y)

	var points := PackedVector2Array([
		start,
		Vector2(endpoint.x, start.y)
	])

	var border := _make_line(
		8.0, POWER_CABLE_BORDER
	)

	var inside := _make_line(
		6.0, POWER_CABLE_INSIDE
	)

	border.points = points
	inside.points = points

# ==========================================
# SHADOWS
# ==========================================

func _create_shadows() -> void:
	var modules: Array[Sprite2D] = [
		calculator,
		circuit,
		reader,
		power_module,
		switch
	]

	for module in modules:
		module.z_index = 1

		var shadow := Sprite2D.new()

		shadow.texture = module.texture
		shadow.centered = module.centered
		shadow.offset = module.offset
		shadow.scale = module.scale
		shadow.rotation = module.rotation

		shadow.modulate = Color(
			0, 0, 0, shadow_opacity
		)

		shadows.add_child(shadow)

		shadow.position = shadows.to_local(
			module.global_position
		) + shadow_offset


# ==========================================
# PORT SYSTEM
# ==========================================

func _point(node: Node2D) -> Vector2:
	return components.to_local(
		node.global_position
	).round()


func _port_direction(port: Marker2D) -> Vector2:
	var suffix := String(port.name).get_slice("_", 1)

	if suffix.is_empty():
		return Vector2.ZERO

	# r2, r3 usw. werden als r erkannt.
	var direction := suffix.substr(0, 1).to_lower()

	return PORT_DIRECTIONS.get(
		direction,
		Vector2.ZERO
	)


func _is_positive(port: Marker2D) -> bool:
	return String(port.name).begins_with(
		"PortPositive_"
	)


func _is_negative(port: Marker2D) -> bool:
	return String(port.name).begins_with(
		"PortNegative_"
	)


# ==========================================
# CIRCUIT CONFIGURATION
# ==========================================

func _create_circuit() -> void:
	# Calculator -> Circuit
	_add_wire(
		calculator,
		"PortPositive_r",
		circuit,
		"PortNegative_l",
		true
	)

	_add_wire(
		calculator,
		"PortPositive_r2",
		circuit,
		"PortNegative_l2",
		false,
		[Vector2(-60, -70), Vector2(-60, -82)]
	)

	# Circuit -> Calculator
	_add_wire(
		circuit,
		"PortPositive_l",
		calculator,
		"PortNegative_r",
		true,
		[Vector2(-52, -75), Vector2(-52, -40)]
	)

	# Circuit -> Switch
	_add_wire(
		circuit,
		"PortPositive_l2",
		switch,
		"PortNegative_l",
		true,
		[Vector2(-44, -58), Vector2(-44, 10)]
	)

	# Switch -> PowerModule
	_add_wire(
		switch,
		"PortPositive_r",
		power_module,
		"PortNegative_u",
		true,
		[
			Vector2(55, 10),
			Vector2(55, -35),
			Vector2(67, -35)
		]
	)

	# Circuit -> CardReader
	_add_wire(
		circuit,
		"PortPositive_r",
		reader,
		"PortNegative_l",
		true
	)

	# CardReader -> Circuit
	_add_wire(
		reader,
		"PortPositive_l",
		circuit,
		"PortNegative_r",
		false
	)

	# PowerModule -> Circuit

	_add_wire(
		power_module,
		"PortPositive_u",
		circuit,
		"PortNegative_r4",
		false,
		_get_waypoint_route("Power1")
	)

	_add_wire(
		power_module,
		"PortPositive_u2",
		circuit,
		"PortNegative_r3",
		true,
		_get_waypoint_route("Power2")
	)

	_add_wire(
		power_module,
		"PortPositive_u3",
		circuit,
		"PortNegative_r2",
		true,
		_get_waypoint_route("Power3")
	)



func _add_wire(
	source_module: Node2D,
	source_name: String,
	target_module: Node2D,
	target_name: String,
	connected: bool,
	corners: Array = []
) -> void:
	var source := source_module.get_node_or_null(
		source_name
	) as Marker2D

	var target := target_module.get_node_or_null(
		target_name
	) as Marker2D

	if source == null or target == null:
		push_error("[CALC] Missing port.")
		return

	if not _is_positive(source):
		push_error("[CALC] Source must be positive.")
		return

	if not _is_negative(target):
		push_error("[CALC] Target must be negative.")
		return

	var wire := {
		"source": source,
		"target": target,
		"connected": connected,
		"corners": corners,
		"border": _make_line(4.0, CABLE_BORDER),
		"inside": _make_line(2.0, CABLE_INSIDE)
	}

	var full_route := _connected_route(wire)

	var rest_route := _shorten_route(
		full_route,
		loose_cable_gap
	)

	var home := rest_route[rest_route.size() - 1]

	wire["rest_route"] = rest_route
	wire["home"] = home
	wire["end"] = home

	wires.append(wire)

	_update_wire(wires.size() - 1)


func _shorten_route(
	route: PackedVector2Array,
	gap: float
) -> PackedVector2Array:

	var result := route.duplicate()
	var remaining := gap

	while result.size() > 1:
		var last := result.size() - 1

		var a := result[last - 1]
		var b := result[last]

		var length := a.distance_to(b)

		if length <= remaining:
			remaining -= length
			result.remove_at(last)

		else:
			result[last] = b.move_toward(
				a,
				remaining
			).round()

			break

	if result.size() == 1 and route.size() > 1:
		result.append(
			route[0].move_toward(
				route[1], 4.0
			).round()
		)

	return result


# ==========================================
# CABLE ROUTING
# ==========================================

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


func _axis_direction(a: Vector2, b: Vector2) -> Vector2:
	var difference := b - a

	if difference.x == 0.0:
		return Vector2(0, signf(difference.y))

	if difference.y == 0.0:
		return Vector2(signf(difference.x), 0)

	return Vector2.ZERO


func _automatic_route(
	source: Marker2D,
	target: Marker2D
) -> PackedVector2Array:
	var start := _point(source)
	var goal := _point(target)

	var start_dir := _port_direction(source)
	var goal_dir := _port_direction(target)

	# Direkte gerade Verbindung
	if (
		_axis_direction(start, goal) == start_dir
		and start_dir == -goal_dir
	):
		return PackedVector2Array([start, goal])

	# Ein rechtwinkliger Richtungswechsel
	var candidates := [
		Vector2(start.x, goal.y),
		Vector2(goal.x, start.y)
	]

	for candidate in candidates:
		var corner: Vector2 = candidate

		if (
			_axis_direction(start, corner) == start_dir
			and _axis_direction(corner, goal) == -goal_dir
		):
			return PackedVector2Array([
				start,
				corner,
				goal
			])

	# Zwei horizontale Ports
	if start_dir.x != 0.0 and goal_dir.x != 0.0:
		var middle_x := roundf(
			(start.x + goal.x) * 0.5
		)

		return PackedVector2Array([
			start,
			Vector2(middle_x, start.y),
			Vector2(middle_x, goal.y),
			goal
		])

	# Zusätzliche kurze Portabschnitte
	var exit_point := start + start_dir * 8.0
	var entry_point := goal + goal_dir * 8.0

	return PackedVector2Array([
		start,
		exit_point,
		Vector2(exit_point.x, entry_point.y),
		entry_point,
		goal
	])


func _connected_route(
	wire: Dictionary
) -> PackedVector2Array:
	var source: Marker2D = wire["source"]
	var target: Marker2D = wire["target"]

	var corners: Array = wire["corners"]

	if corners.is_empty():
		return _automatic_route(source, target)

	var points := PackedVector2Array([
		_point(source)
	])

	for corner in corners:
		points.append(corner)

	points.append(_point(target))

	return points



func _loose_route(
	wire: Dictionary
) -> PackedVector2Array:

	var rest: PackedVector2Array = wire["rest_route"]
	var endpoint: Vector2 = wire["end"]
	var home: Vector2 = wire["home"]

	# Unberührtes Kabel:
	# vorbereitete Route exakt beibehalten.
	if endpoint == home:
		return rest

	var points := rest.duplicate()

	# Richtung des letzten Kabelabschnitts.
	var last := points.size() - 1

	var direction := _axis_direction(
		points[last - 1],
		points[last]
	)

	# Freies Ende entfernen.
	points.remove_at(last)

	var anchor := points[points.size() - 1]

	# Bei geraden Kabeln den ersten
	# Portabschnitt unbedingt erhalten.
	if points.size() == 1:
		var source: Marker2D = wire["source"]

		var port_direction := _port_direction(source)

		var exit_point := (
			anchor + port_direction * 6.0
		)

		points.append(exit_point)
		anchor = exit_point

	# Letztes Kabelstück folgt dem Cursor.
	var corner: Vector2

	if direction.x != 0.0:
		corner = Vector2(
			endpoint.x,
			anchor.y
		)
	else:
		corner = Vector2(
			anchor.x,
			endpoint.y
		)

	if corner != anchor:
		points.append(corner)

	if points[points.size() - 1] != endpoint:
		points.append(endpoint)

	return points



func _update_wire(index: int) -> void:
	var wire := wires[index]

	var points := PackedVector2Array()

	if wire["connected"]:
		points = _connected_route(wire)
	else:
		points = _loose_route(wire)

	var converted := PackedVector2Array()

	for point in points:
		var local_point := cables.to_local(
			components.to_global(point)
		).round()

		if converted.is_empty():
			converted.append(local_point)

		elif converted[converted.size() - 1] != local_point:
			converted.append(local_point)

	var border: Line2D = wire["border"]
	var inside: Line2D = wire["inside"]

	border.points = converted
	inside.points = converted




func _release_wire() -> void:
	var index := selected_wire
	var wire := wires[index]

	var target: Marker2D = wire["target"]
	var endpoint: Vector2 = wire["end"]

	var connected_now := false

	if endpoint.distance_to(
		_point(target)
	) <= cable_snap_distance:

		wire["connected"] = true
		wire["end"] = _point(target)

		connected_now = true

	else:
		wire["end"] = wire["home"]

	selected_wire = -1
	pulse_time = 0.0

	_update_wire(index)
	cursor.queue_redraw()

	if not story_handler.is_valid():
		return

	if connected_now:
		story_repaired_wires += 1

		await _story_event(
			"calc_wire_%d" % story_repaired_wires
		)



func _all_wires_connected() -> bool:
	if wires.size() != 10:
		return false

	for wire in wires:
		if not wire["connected"]:
			return false

	return true


# ==========================================
# INVENTORY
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


func _create_game_card() -> void:
	game_card = Sprite2D.new()

	game_card.texture = GAME_CARD
	game_card.position = card_home
	game_card.z_index = 5

	components.add_child(game_card)

	game_card.hide()


# ==========================================
# CALCULATOR DISPLAY
# ==========================================

func _create_display() -> void:
	display_label = Label.new()

	display_label.position = (
		calculator.position + Vector2(-27, -30)
	)

	display_label.size = Vector2(54, 18)

	display_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	display_label.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	display_label.add_theme_font_override(
		"font",
		preload("res://fonts/8bitoperator_jve.ttf")
	)

	display_label.add_theme_font_size_override(
		"font_size", 8
	)

	display_label.add_theme_color_override(
		"font_color", Color("#34472d")
	)

	display_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display_label.z_index = 3

	add_child(display_label)

	display_label.hide()


# ==========================================
# CURSOR
# ==========================================

func _create_cursor() -> void:
	cursor = Node2D.new()

	cursor.name = "Cursor"
	cursor.position = cursor_position
	cursor.z_index = 20

	components.add_child(cursor)

	cursor.draw.connect(_draw_cursor)
	cursor.queue_redraw()


func _get_selection_scale() -> float:
	var wave := (
		1.0 - cos(
			pulse_time * TAU * selection_pulse_speed
		)
	) * 0.5

	return lerpf(
		1.0, selection_scale, wave
	)


func _draw_cursor() -> void:
	if selected_wire >= 0:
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

	cursor.draw_rect(
		Rect2(-4, -1, 9, 3),
		Color.BLACK
	)

	cursor.draw_rect(
		Rect2(-1, -4, 3, 9),
		Color.BLACK
	)

	cursor.draw_rect(
		Rect2(-3, 0, 7, 1),
		Color.WHITE
	)

	cursor.draw_rect(
		Rect2(0, -3, 1, 7),
		Color.WHITE
	)


func _physics_process(delta: float) -> void:
	if story_busy:
		return
	if ending or not is_instance_valid(cursor):
		return

	var direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if direction.is_zero_approx():
		cursor_hold_time = 0.0

	else:
		if direction.dot(previous_direction) <= 0.0:
			cursor_hold_time = 0.0

		var acceleration := clampf(
			cursor_hold_time / maxf(
				cursor_acceleration_time, 0.001
			),
			0.0,
			1.0
		)

		var speed := lerpf(
			cursor_start_speed,
			cursor_speed,
			acceleration
		)

		cursor_position += direction * speed * delta

		cursor_hold_time += delta

	previous_direction = direction

	cursor_position.x = clampf(
		cursor_position.x, -156.0, 155.0
	)

	cursor_position.y = clampf(
		cursor_position.y, -116.0, 115.0
	)

	cursor.position = cursor_position.round()

	if selected_wire >= 0 or holding_card or plug_held:
		pulse_time += delta

	_update_selection()

	cursor.queue_redraw()


func _update_selection() -> void:
	if socket_active:
		if plug_held:
			plug_sprite.position = cursor.position

			plug_sprite.scale = (
				plug_base_scale
				* _get_selection_scale()
			)

			_update_plug_wire()

		return
	if selected_wire >= 0:
		wires[selected_wire]["end"] = cursor.position

		_update_wire(selected_wire)

	if holding_card:
		game_card.position = cursor.position

		game_card.scale = (
			Vector2.ONE * _get_selection_scale()
		)


# ==========================================
# INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if story_busy:
		return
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

		if not ending:
			_interact()


func _sprite_hit(sprite: Sprite2D) -> bool:
	var local_cursor := sprite.to_local(
		cursor.global_position
	)

	return sprite.get_rect().grow(3.0).has_point(
		local_cursor
	)


func _interact() -> void:
	if socket_active:
		_socket_interact()
		return
	if selected_wire >= 0:
		_release_wire()
		return

	if holding_card:
		_release_game_card()
		return

	if powered:
		if _sprite_hit(game_card):
			holding_card = true
			pulse_time = 0.0
			_update_selection()

		return

	var nearest := -1
	var nearest_distance := interaction_distance

	for index in range(wires.size()):
		var wire := wires[index]

		if wire["connected"]:
			continue

		var endpoint: Vector2 = wire["end"]

		var distance := cursor.position.distance_to(
			endpoint
		)

		if distance <= nearest_distance:
			nearest = index
			nearest_distance = distance

	if nearest >= 0:
		selected_wire = nearest
		pulse_time = 0.0

		_update_selection()
		return

	if _sprite_hit(switch):
		_try_power_on()


# ==========================================
# POWER ON
# ==========================================



func _try_power_on() -> void:
	if powered:
		return

	if not _all_wires_connected():
		return

	powered = true

	switch.texture = SWITCH_ON

	# Schalter an, aber kein Strom.
	display_label.hide()

	if story_handler.is_valid():
		await _story_event("calc_switch")
		return

	# Bisheriger Dev-Modus.
	game_card.show()



func _get_waypoint_route(route_name: String) -> Array:
	var group := components.get_node_or_null(
		"CableWaypoints/" + route_name
	)

	var points: Array = []

	if group == null:
		return points

	for child in group.get_children():
		if child is Marker2D:
			points.append(_point(child))

	return points

# ==========================================
# GAME CARD INSERTION
# ==========================================



func _release_game_card() -> void:
	holding_card = false
	game_card.scale = Vector2.ONE

	var target := _point(card_slot)

	if game_card.position.distance_to(
		target
	) > snap_distance:

		game_card.position = card_home
		return

	ending = true
	cursor.hide()

	game_card.position = target
	game_card.z_index = reader.z_index + 1

	if story_handler.is_valid():
		var check_power := await _story_event(
			"calc_card"
		)

		if check_power:
			_start_socket_minigame()

		else:
			finished.emit()

		return

	await get_tree().create_timer(0.5).timeout

	_start_socket_minigame()


# ==========================================
# SOCKET MINIGAME
# ==========================================


func _start_socket_minigame() -> void:
	socket_active = true
	plug_held = false

	socket_stage = Node2D.new()
	socket_stage.name = "SocketStage"
	socket_stage.z_index = 10

	add_child(socket_stage)

	# Normales Elecboard als Hintergrund
	var board := Sprite2D.new()
	board.texture = SOCKET_BACKGROUND
	board.position = Vector2.ZERO
	board.z_index = 0

	socket_stage.add_child(board)

	# Inventarrahmen übernehmen
	var socket_inventory := inventory.duplicate() as Control
	socket_inventory.z_index = 4

	socket_stage.add_child(socket_inventory)

	# Steckdose
	socket_sprite = Sprite2D.new()
	socket_sprite.texture = SOCKET_TEXTURE
	socket_sprite.position = socket_position
	socket_sprite.rotation_degrees = socket_rotation
	socket_sprite.scale = Vector2.ONE * socket_scale

	# Steckdose liegt ÜBER dem Stecker.
	socket_sprite.z_index = 3

	socket_stage.add_child(socket_sprite)

	# Stecker
	plug_sprite = Sprite2D.new()
	plug_sprite.texture = PLUG_TEXTURE
	plug_sprite.position = plug_home
	plug_sprite.rotation_degrees = plug_rotation
	plug_sprite.scale = Vector2.ONE * plug_scale
	plug_sprite.z_index = 2

	socket_stage.add_child(plug_sprite)

	plug_base_scale = plug_sprite.scale

	# Bewegliches Kabel des Steckers
	plug_wire_border = _create_socket_line(
		18.0, POWER_CABLE_BORDER
	)

	plug_wire_inside = _create_socket_line(
		14.0, POWER_CABLE_INSIDE
	)

	_update_plug_wire()

	# Festes Kabel der Steckdose
	_create_socket_wire()

	# Cursor zurücksetzen
	cursor_position = Vector2(0, 77)
	cursor.position = cursor_position

	cursor_hold_time = 0.0
	previous_direction = Vector2.ZERO
	pulse_time = 0.0

	ending = false

	cursor.show()
	cursor.queue_redraw()
	if story_handler.is_valid():
		socket_inventory.hide()

		await _story_event("socket_intro")

		socket_inventory.show()



func _create_socket_wire() -> void:
	var rect := socket_sprite.get_rect()

	var local_attachment := Vector2(
		rect.end.x,
		rect.get_center().y
	) + socket_cable_offset

	var attachment := socket_stage.to_local(
		socket_sprite.to_global(local_attachment)
	).round()

	var points := PackedVector2Array([
		attachment,
		Vector2(170, attachment.y)
	])

	var border := _create_socket_line(
		18.0, POWER_CABLE_INSIDE
	)

	var inside := _create_socket_line(
		14.0, POWER_CABLE_BORDER
	)

	border.points = points
	inside.points = points



func _fit_socket_sprite(
	sprite: Sprite2D,
	maximum_size: Vector2
) -> void:
	var dimensions := sprite.texture.get_size()

	var factor := minf(
		maximum_size.x / dimensions.x,
		maximum_size.y / dimensions.y
	)

	# Kleine Pixel-Art-Texturen nicht hochskalieren.
	factor = minf(factor, 1.0)

	sprite.scale = Vector2.ONE * factor


func _create_socket_line(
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

	line.z_index = 1

	socket_stage.add_child(line)

	return line



func _update_plug_wire() -> void:
	var rect := plug_sprite.get_rect()

	var local_attachment := Vector2(
		rect.position.x,
		rect.get_center().y
	) + plug_cable_offset

	var attachment := socket_stage.to_local(
		plug_sprite.to_global(local_attachment)
	).round()

	var points := PackedVector2Array([
		Vector2(-170, attachment.y),
		attachment
	])

	plug_wire_border.points = points
	plug_wire_inside.points = points
	

func _move_plug_with_wire(
	new_position: Vector2
) -> void:
	plug_sprite.position = new_position.round()
	_update_plug_wire()
	
	
func _socket_interact() -> void:
	if plug_held:
		_release_plug()
		return

	if _sprite_hit(plug_sprite):
		plug_held = true
		pulse_time = 0.0

		plug_sprite.position = cursor.position

		_update_plug_wire()



func _release_plug() -> void:
	plug_held = false
	plug_sprite.scale = plug_base_scale

	var target := (
		socket_sprite.position + plug_target_offset
	)

	# Cursorposition relativ zur Steckdose.
	var local_cursor := socket_sprite.to_local(
		cursor.global_position
	)

	# Die gesamte Steckdose ist ein Einsetzbereich.
	var socket_rect := socket_sprite.get_rect().grow(3.0)

	var over_socket := socket_rect.has_point(
		local_cursor
	)

	var near_target := (
		plug_sprite.position.distance_to(target)
		<= plug_snap_distance
	)

	if not over_socket and not near_target:
		plug_sprite.position = plug_home
		_update_plug_wire()
		return

	ending = true
	cursor.hide()

	var tween := create_tween()

	tween.tween_method(
		_move_plug_with_wire,
		plug_sprite.position,
		target,
		0.15
	)

	await tween.finished

	if story_handler.is_valid():
		await _story_event("socket_connected")

		finished.emit()
		return

	await get_tree().create_timer(0.5).timeout

	_finish_socket_minigame()



func _finish_socket_minigame() -> void:
	socket_active = false

	socket_stage.queue_free()

	# Zurück zum Calculator.
	# Jetzt fliesst tatsächlich Strom.
	display_label.text = "READY"
	display_label.show()

	await get_tree().create_timer(0.8).timeout

	power_connected.emit()

	# Vorläufiges Ende für Dev-Tests.
	finished.emit()
