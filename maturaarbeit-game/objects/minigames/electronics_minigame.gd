
extends Control

signal finished

const MODULES := "res://textures/electromodules/"

const BATTERY_TEXTURE := preload(MODULES + "battery.png")
const BULB_OFF := preload(MODULES + "bulb_off.png")
const BULB_ON := preload(MODULES + "bulb_on.png")
const SWITCH_ON := preload(MODULES + "switch_on.png")

const CABLE_BORDER := Color("#922b2b")
const CABLE_INSIDE := Color("#ac3232")

const PORT_DIRECTIONS := {
	"l": Vector2.LEFT,
	"u": Vector2.UP,
	"r": Vector2.RIGHT,
	"d": Vector2.DOWN
}

enum DragType {
	NONE,
	BATTERY,
	BULB,
	CABLE
}

@export_group("Cursor")
@export var cursor_speed := 150.0
@export var cursor_start_speed := 40.0
@export var cursor_acceleration_time := 0.3
@export var interaction_distance := 10.0
@export var snap_distance := 14.0

@export_group("Selection animation")
@export var selection_scale := 1.10
@export var selection_pulse_speed := 2.0

@export_group("Inventory")
@export var battery_home := Vector2(-65, 77)
@export var bulb_home := Vector2(65, 77)

@export_group("Placement")
@export var fallback_bulb_offset := Vector2(0, -16)

@export_group("Cable")
@export var loose_cable_length := 30.0

@onready var background: Sprite2D = $Background
@onready var cables: Node2D = $Cables
@onready var components: Node2D = $Components
@onready var inventory: Control = $Inventory

@onready var battery_back: Sprite2D = $Components/BatteryHolderBack
@onready var battery_front: Sprite2D = $Components/BatteryHolderFront

@onready var bulb_back: Sprite2D = $Components/BulbHolderBack
@onready var bulb_front: Sprite2D = $Components/BulbHolderFront

@onready var switch: Sprite2D = $Components/Switch

@onready var waypoint_root: Node2D = $Components/CableWaypoints

var ports: Array[Marker2D] = []
var waypoints: Array[Vector2] = []

var battery_positive: Marker2D
var battery_negative: Marker2D

var bulb_positive: Marker2D
var bulb_negative: Marker2D

var switch_positive: Marker2D
var switch_negative: Marker2D
var parts_announced := false
var battery: Sprite2D
var bulb: Sprite2D
var cursor: Node2D
var story_handler: Callable
var story_busy := false
var cursor_position := Vector2.ZERO
var cursor_hold_time := 0.0
var previous_direction := Vector2.ZERO
var pulse_time := 0.0

var battery_placed := false
var bulb_placed := false
var cable_connected := false
var powered := false
var animating := false

var dragging: DragType = DragType.NONE
var drag_offset := Vector2.ZERO

var cable_end := Vector2.ZERO
var cable_home := Vector2.ZERO

var loose_source: Marker2D
var loose_target: Marker2D

var loose_wire: Array[Line2D] = []


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	position = Vector2(160, 120)

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	background.z_index = -3
	cables.z_index = -2

	bulb_back.z_index = 1
	bulb_front.z_index = 3

	battery_front.z_index = 3
	bulb_front.z_index = 3

	switch.z_index = 3

	_collect_ports(components)
	_collect_waypoints(waypoint_root)

	if not _resolve_circuit_ports():
		_disable_minigame()
		return

	if not _create_circuit():
		_disable_minigame()
		return

	_create_inventory()
	_create_components()
	_create_cursor()
	if story_handler.is_valid():
		story_busy = true

		inventory.hide()
		battery.hide()
		bulb.hide()
		cursor.hide()

		call_deferred(
			"_story_event",
			"lamp_intro"
		)


func _disable_minigame() -> void:
	set_process_input(false)
	set_physics_process(false)

	push_error("[ELEC] Circuit initialization failed.")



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
# MODULAR PORT SYSTEM
# ==========================================

func _collect_ports(parent: Node) -> void:
	for child in parent.get_children():
		if child is Marker2D:
			var marker := child as Marker2D
			var marker_name := String(marker.name)

			if (
				marker_name.begins_with("PortPositive_")
				or marker_name.begins_with("PortNegative_")
			):
				var suffix := marker_name.get_slice("_", 1)

				if PORT_DIRECTIONS.has(suffix):
					ports.append(marker)
				else:
					push_warning(
						"[ELEC] Invalid port direction: "
						+ marker_name
					)

		_collect_ports(child)


func _get_port(
	module: Node,
	polarity: String
) -> Marker2D:
	for port in ports:
		if port.get_parent() != module:
			continue

		if String(port.name).begins_with(
			"Port" + polarity + "_"
		):
			return port

	return null


func _resolve_circuit_ports() -> bool:
	battery_positive = _get_port(
		battery_back, "Positive"
	)

	battery_negative = _get_port(
		battery_back, "Negative"
	)

	bulb_positive = _get_port(
		bulb_back, "Positive"
	)

	bulb_negative = _get_port(
		bulb_back, "Negative"
	)

	switch_positive = _get_port(
		switch, "Positive"
	)

	switch_negative = _get_port(
		switch, "Negative"
	)

	var required := [
		battery_positive,
		battery_negative,
		bulb_positive,
		bulb_negative,
		switch_positive,
		switch_negative
	]

	for port in required:
		if port == null:
			push_error("[ELEC] Missing circuit port.")
			return false

	return true


func _port_direction(port: Marker2D) -> Vector2:
	var suffix := String(port.name).get_slice("_", 1)

	return PORT_DIRECTIONS.get(
		suffix,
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


func _point(node: Node2D) -> Vector2:
	return components.to_local(
		node.global_position
	).round()


# ==========================================
# CABLE WAYPOINT SYSTEM
# ==========================================

func _collect_waypoints(parent: Node) -> void:
	for child in parent.get_children():
		if child is Node2D:
			var node := child as Node2D
			var point := _point(node)

			if not waypoints.has(point):
				waypoints.append(point)

		_collect_waypoints(child)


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


func _find_route(
	source: Marker2D,
	target: Marker2D
) -> PackedVector2Array:

	if not _is_positive(source):
		return PackedVector2Array()

	if not _is_negative(target):
		return PackedVector2Array()

	if source.get_parent() == target.get_parent():
		return PackedVector2Array()

	var start := _point(source)
	var goal := _point(target)

	var start_direction := _port_direction(source)
	var goal_direction := _port_direction(target)

	var points: Array[Vector2] = [
		start,
		goal
	]

	for waypoint in waypoints:
		if not points.has(waypoint):
			points.append(waypoint)

	var count := points.size()

	var distances: Array[float] = []
	var previous: Array[int] = []
	var visited: Array[bool] = []

	distances.resize(count)
	previous.resize(count)
	visited.resize(count)

	distances.fill(INF)
	previous.fill(-1)
	visited.fill(false)

	distances[0] = 0.0

	# Dijkstra: kürzeste erlaubte Kabelroute.
	for iteration in range(count):
		var current := -1
		var best_distance := INF

		for index in range(count):
			if visited[index]:
				continue

			if distances[index] < best_distance:
				current = index
				best_distance = distances[index]

		if current == -1:
			break

		if current == 1:
			break

		visited[current] = true

		for next in range(count):
			if visited[next] or next == current:
				continue

			var direction := _axis_direction(
				points[current],
				points[next]
			)

			if direction == Vector2.ZERO:
				continue

			# Kabel muss den positiven Port
			# in der angegebenen Richtung verlassen.
			if current == 0:
				if direction != start_direction:
					continue

			# Kabel muss von der angegebenen
			# Seite an den negativen Port heranführen.
			if next == 1:
				if direction != -goal_direction:
					continue

			var edge_length := points[current].distance_to(
				points[next]
			)

			var new_distance := (
				distances[current] + edge_length
			)

			if new_distance < distances[next]:
				distances[next] = new_distance
				previous[next] = current

	if previous[1] == -1:
		return PackedVector2Array()

	var reversed_route: Array[Vector2] = []
	var route_index := 1

	while route_index != -1:
		reversed_route.append(points[route_index])
		route_index = previous[route_index]

	reversed_route.reverse()

	return PackedVector2Array(reversed_route)


# ==========================================
# CIRCUIT SETUP
# ==========================================

func _create_circuit() -> bool:
	# Batterie -> Schalter
	var first_route := _find_route(
		battery_positive,
		switch_negative
	)

	# Schalter -> Lampe
	var second_route := _find_route(
		switch_positive,
		bulb_negative
	)

	# Lampe -> Batterie
	var final_route := _find_route(
		bulb_positive,
		battery_negative
	)

	if first_route.is_empty():
		push_error("[ELEC] No route: Battery -> Switch")
		return false

	if second_route.is_empty():
		push_error("[ELEC] No route: Switch -> Bulb")
		return false

	if final_route.is_empty():
		push_error("[ELEC] No route: Bulb -> Battery")
		return false

	var first_wire := _create_wire()
	_set_wire_points(first_wire, first_route)

	var second_wire := _create_wire()
	_set_wire_points(second_wire, second_route)

	# Diese letzte Verbindung ist anfangs offen.
	loose_source = bulb_positive
	loose_target = battery_negative

	cable_home = (
		_point(loose_source)
		+ _port_direction(loose_source)
		* loose_cable_length
	).round()

	cable_end = cable_home
	loose_wire = _create_wire()

	_update_loose_wire()

	return true


# ==========================================
# CABLE RENDERING
# ==========================================

func _create_wire() -> Array[Line2D]:
	var border := Line2D.new()

	border.width = 4.0
	border.default_color = CABLE_BORDER

	var inside := Line2D.new()

	inside.width = 2.0
	inside.default_color = CABLE_INSIDE

	var wire: Array[Line2D] = [
		border,
		inside
	]

	for line in wire:
		line.antialiased = false
		line.joint_mode = Line2D.LINE_JOINT_SHARP
		line.begin_cap_mode = Line2D.LINE_CAP_NONE
		line.end_cap_mode = Line2D.LINE_CAP_NONE

		cables.add_child(line)

	border.z_index = 0
	inside.z_index = 1

	return wire


func _set_wire_points(
	wire: Array[Line2D],
	points: PackedVector2Array
) -> void:

	var converted := PackedVector2Array()

	for point in points:
		var local_point := cables.to_local(
			components.to_global(point)
		).round()

		if converted.is_empty():
			converted.append(local_point)

		elif converted[converted.size() - 1] != local_point:
			converted.append(local_point)

	for line in wire:
		line.points = converted


func _update_loose_wire() -> void:
	var start := _point(loose_source)
	var direction := _port_direction(loose_source)

	var points := PackedVector2Array([start])

	# Freies Kabelende während des Ziehens.
	# Der erste Abschnitt respektiert den Port.
	var exit_point := start + direction * 8.0

	var relative := cable_end - start
	var forward_distance := relative.dot(direction)

	var direct_direction := _axis_direction(
		start,
		cable_end
	)

	if (
		direct_direction == direction
		and forward_distance > 0.0
	):
		points.append(cable_end)

	else:
		points.append(exit_point)

		if direction.x != 0.0:
			points.append(
				Vector2(exit_point.x, cable_end.y)
			)
		else:
			points.append(
				Vector2(cable_end.x, exit_point.y)
			)

		points.append(cable_end)

	_set_wire_points(loose_wire, points)


func _connect_cable() -> void:
	var target := _point(loose_target)

	if cable_end.distance_to(target) > snap_distance:
		cable_end = cable_home
		_update_loose_wire()
		return

	var route := _find_route(
		loose_source,
		loose_target
	)

	if route.is_empty():
		push_warning("[ELEC] Connection not possible.")

		cable_end = cable_home
		_update_loose_wire()
		return

	cable_connected = true
	cable_end = target

	_set_wire_points(loose_wire, route)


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

	components.add_child(cursor)

	cursor.draw.connect(_draw_cursor)
	cursor.queue_redraw()



func _draw_cursor() -> void:
	if dragging == DragType.CABLE:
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



func _physics_process(delta: float) -> void:
	if story_busy:
		return
	if powered or not is_instance_valid(cursor):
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
		# Bei Richtungswechsel erneut langsam starten.
		if direction.dot(previous_direction) <= 0.0:
			cursor_hold_time = 0.0

		var acceleration := clampf(
			cursor_hold_time / maxf(
				cursor_acceleration_time, 0.001
			),
			0.0,
			1.0
		)

		var current_speed := lerpf(
			cursor_start_speed,
			cursor_speed,
			acceleration
		)

		cursor_position += (
			direction * current_speed * delta
		)

		cursor_hold_time += delta

	previous_direction = direction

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

	if dragging != DragType.NONE:
		pulse_time += delta

	_update_held_component()

	cursor.queue_redraw()



func _get_selection_scale() -> float:
	var wave := (
		1.0 - cos(
			pulse_time * TAU * selection_pulse_speed
		)
	) * 0.5

	return lerpf(1.0, selection_scale, wave)


func _update_held_component() -> void:
	var held_position := cursor.position.round()
	var pulse := _get_selection_scale()

	match dragging:
		DragType.BATTERY:
			battery.position = held_position
			battery.scale = Vector2.ONE * pulse

		DragType.BULB:
			bulb.position = held_position
			bulb.scale = Vector2.ONE * pulse

		DragType.CABLE:
			cable_end = held_position
			_update_loose_wire()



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

		if powered or animating:
			return

		_interact()



func _interact() -> void:
	if dragging != DragType.NONE:
		_release_component()
		return

	if not battery_placed and _sprite_hit(battery):
		dragging = DragType.BATTERY

	elif not bulb_placed and _sprite_hit(bulb):
		dragging = DragType.BULB

	elif (
		not cable_connected
		and cursor.position.distance_to(
			cable_end
		) <= interaction_distance
	):
		dragging = DragType.CABLE

	elif _sprite_hit(switch):
		_try_switch()
		return

	else:
		return

	pulse_time = 0.0

	# Komponente sofort auf Cursor zentrieren.
	_update_held_component()

	cursor.queue_redraw()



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

func _get_slot_position(
	module: Sprite2D,
	slot_name: String,
	fallback: Vector2
) -> Vector2:

	var slot := module.get_node_or_null(
		slot_name
	) as Marker2D

	if slot != null:
		return _point(slot)

	return components.to_local(
		module.to_global(fallback)
	).round()




func _release_component() -> void:
	var released := dragging

	dragging = DragType.NONE
	pulse_time = 0.0

	match released:
		DragType.BATTERY:
			battery.scale = Vector2.ONE
			_place_battery()

		DragType.BULB:
			bulb.scale = Vector2.ONE
			await _place_bulb()

		DragType.CABLE:
			_connect_cable()

	cursor.queue_redraw()

	if not story_handler.is_valid():
		return

	if battery_placed and bulb_placed:
		if not parts_announced:
			parts_announced = true

			await _story_event("lamp_parts")

		elif (
			released == DragType.CABLE
			and cable_connected
		):
			await _story_event("lamp_cable")



func _place_battery() -> void:
	var target := _get_slot_position(
		battery_back,
		"BatterySlot",
		Vector2.ZERO
	)

	if battery.position.distance_to(target) > snap_distance:
		battery.position = battery_home
		return

	battery_placed = true
	battery.position = target
	battery.z_index = 2



func _place_bulb() -> void:
	var target := _get_bulb_target()

	if bulb.position.distance_to(target) > snap_distance:
		bulb.position = bulb_home
		return

	bulb_placed = true
	bulb.z_index = 2
	animating = true

	var start := target + Vector2(0, -5)

	bulb.position = start

	var tween := create_tween()

	# Einschraubanimation
	for i in range(6):
		var scale_x := 0.8 if i % 2 == 0 else 1.0
		var progress := float(i + 1) / 6.0

		var step_position := start.lerp(
			target,
			progress
		)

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

	bulb.scale = Vector2.ONE
	bulb.position = target

	animating = false



# ==========================================
# POWER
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

	bulb.position = _get_bulb_target()

	cursor.hide()

	if story_handler.is_valid():
		await _story_event("lamp_lit")

		finished.emit()
		return

	# Bisheriges Verhalten im Dev-Modus.
	await get_tree().create_timer(1.0).timeout

	finished.emit()

	

func _get_texture_bottom(sprite: Sprite2D) -> float:
	var rect := sprite.get_rect()

	var image := sprite.texture.get_image()

	if image == null or image.is_empty():
		return rect.end.y

	if image.is_compressed():
		if image.decompress() != OK:
			return rect.end.y

	var used := image.get_used_rect()

	if used.size.y == 0:
		return rect.end.y

	return rect.position.y + float(used.end.y)


func _get_bulb_target() -> Vector2:
	# Unterkante der sichtbaren Front-Textur.
	var front_bottom := _get_texture_bottom(
		bulb_front
	)

	var front_bottom_global := bulb_front.to_global(
		Vector2(0, front_bottom)
	)

	var front_bottom_local := components.to_local(
		front_bottom_global
	)

	# Unterkante der Glühbirne relativ
	# zu ihrem Mittelpunkt.
	var bulb_bottom := _get_texture_bottom(bulb)

	var target := _get_slot_position(
		bulb_back,
		"BulbSlot",
		Vector2.ZERO
	)

	target.y = front_bottom_local.y - bulb_bottom

	return target
