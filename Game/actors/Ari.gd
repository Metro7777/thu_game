extends CharacterBody2D
@export var speed: float = 180.0
var can_move := true

func _physics_process(_delta):
	if not can_move:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * speed
	move_and_slide()
	global_position = global_position.round()  # <<< das hier killt Rest-Jitter
