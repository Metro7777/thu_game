extends CharacterBody2D
signal movement_resolved
@export var speed: float = 180.0

const MOVE_DIRECTIONS := {
	&"move_left": Vector2i.LEFT,
	&"move_right": Vector2i.RIGHT,
	&"move_up": Vector2i.UP,
	&"move_down": Vector2i.DOWN
}

var held_move_actions: Array[StringName] = []

var movement_locks: Dictionary = {}
var facing_direction := Vector2i.DOWN
var screen_bounds_enabled := false
var screen_bounds := Rect2()


func set_screen_bounds(area: Rect2) -> void:
	screen_bounds = area
	screen_bounds_enabled = true


func clear_screen_bounds() -> void:
	screen_bounds_enabled = false



func _ready() -> void:
	add_to_group("player")


func request_movement_lock(source: StringName) -> void:
	movement_locks[source] = true
	velocity = Vector2.ZERO


func release_movement_lock(source: StringName) -> void:
	movement_locks.erase(source)


func _input(event: InputEvent) -> void:
	for action in MOVE_DIRECTIONS:
		if event.is_action_pressed(action):
			if not held_move_actions.has(action):
				held_move_actions.append(action)

		elif event.is_action_released(action):
			if not Input.is_action_pressed(action):
				held_move_actions.erase(action)



func _physics_process(_delta: float) -> void:
	if not movement_locks.is_empty():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	# Eingabestatus synchronisieren.
	for action in MOVE_DIRECTIONS:
		if Input.is_action_pressed(action):
			if not held_move_actions.has(action):
				held_move_actions.append(action)
		else:
			held_move_actions.erase(action)

	# Älteste aktive Bewegungsrichtung bevorzugen.
	if not dir.is_zero_approx():
		for action in held_move_actions:
			var direction: Vector2i = MOVE_DIRECTIONS[action]

			if dir.dot(Vector2(direction)) > 0.0:
				facing_direction = direction
				break

	velocity = dir * speed

	move_and_slide()

	global_position = global_position.round()

	if screen_bounds_enabled:
		global_position = Vector2(
			clampf(
				global_position.x,
				screen_bounds.position.x,
				screen_bounds.end.x
			),
			clampf(
				global_position.y,
				screen_bounds.position.y,
				screen_bounds.end.y
			)
		).round()
	movement_resolved.emit()
