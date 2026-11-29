extends Sprite2D

@export_range(0.0, 1.0, 0.05)
var scroll_factor := 0.3

@export var reference_x := -320.0

var base_position: Vector2


func _ready() -> void:
	base_position = global_position


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()

	if camera == null:
		return

	var camera_x := camera.get_screen_center_position().x

	var parallax_offset := (
		(camera_x - reference_x)
		* (1.0 - scroll_factor)
	)

	global_position = Vector2(
		roundf(base_position.x + parallax_offset),
		base_position.y
	)
