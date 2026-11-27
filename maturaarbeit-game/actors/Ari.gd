extends CharacterBody2D

@export var speed: float = 180.0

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
	if not movement_locks.is_empty():
		return

	if event.is_action_pressed("move_left"):
		facing_direction = Vector2i.LEFT

	elif event.is_action_pressed("move_right"):
		facing_direction = Vector2i.RIGHT

	elif event.is_action_pressed("move_up"):
		facing_direction = Vector2i.UP

	elif event.is_action_pressed("move_down"):
		facing_direction = Vector2i.DOWN
		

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
	if not dir.is_zero_approx():
		var x := int(signf(dir.x))
		var y := int(signf(dir.y))

		if x == 0:
			facing_direction = Vector2i(0, y)

		elif y == 0:
			facing_direction = Vector2i(x, 0)

		elif (
			facing_direction != Vector2i(x, 0)
			and facing_direction != Vector2i(0, y)
		):
			facing_direction = Vector2i(x, 0)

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
