extends CharacterBody2D

@export var speed: float = 180.0

var movement_locks: Dictionary = {}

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
