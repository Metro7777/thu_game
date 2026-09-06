extends Camera2D

const FREE_LIMIT := 10_000_000


func _physics_process(_delta: float) -> void:
	var player := get_parent() as Node2D

	if player == null:
		return

	var player_position := player.global_position

	var new_left := -FREE_LIMIT
	var new_right := FREE_LIMIT
	var new_top := -FREE_LIMIT
	var new_bottom := FREE_LIMIT

	for node in get_tree().get_nodes_in_group("camera_wall"):
		var wall := node as CameraWall

		if wall == null:
			continue

		var rect := wall.get_wall_rect()

		if rect.size == Vector2.ZERO:
			continue

		var center := rect.position + rect.size / 2.0

		# Vertikale Wall
		if rect.size.y > rect.size.x:
			if player_position.y >= rect.position.y \
			and player_position.y <= rect.position.y + rect.size.y:

				if center.x < player_position.x:
					new_left = max(new_left, roundi(center.x))
				else:
					new_right = min(new_right, roundi(center.x))

		# Horizontale Wall
		elif rect.size.x > rect.size.y:
			if player_position.x >= rect.position.x \
			and player_position.x <= rect.position.x + rect.size.x:

				if center.y < player_position.y:
					new_top = max(new_top, roundi(center.y))
				else:
					new_bottom = min(new_bottom, roundi(center.y))

	limit_left = new_left
	limit_right = new_right
	limit_top = new_top
	limit_bottom = new_bottom
