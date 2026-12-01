class_name CameraWall
extends Area2D

const Log_camera_wall = preload("res://system/game_log.gd")

@onready var wall_shape: CollisionShape2D = $WallShape


func _ready() -> void:
	add_to_group("camera_wall")


func get_wall_rect() -> Rect2:
	var rectangle := wall_shape.shape as RectangleShape2D

	if rectangle == null:
		Log_camera_wall.error(["[CameraWall] WallShape must use RectangleShape2D."])
		return Rect2()

	var size := rectangle.size

	return Rect2(
		wall_shape.global_position - size / 2.0,
		size
	)
