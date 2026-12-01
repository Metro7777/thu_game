extends TileMapLayer

const Log_scene4_ground_collision = preload("res://system/game_log.gd")


func _ready() -> void:
	_generate_boundary_collisions()


func _generate_boundary_collisions() -> void:
	if tile_set == null:
		return

	var wall_cells: Dictionary = {}

	# Alle platzierten Tiles durchsuchen.
	for cell in get_used_cells():

		# Alle acht Nachbarzellen überprüfen.
		for x in range(-1, 2):
			for y in range(-1, 2):
				if x == 0 and y == 0:
					continue

				var neighbor := cell + Vector2i(x, y)

				# Leere Zellen werden zu Wänden.
				if get_cell_source_id(neighbor) == -1:
					wall_cells[neighbor] = true

	# Gemeinsamer statischer Kollisionskörper.
	var body := StaticBody2D.new()
	body.name = "GroundBoundary"
	body.collision_layer = 1
	body.collision_mask = 0

	# Kollisionsfläche entspricht der Tilegrösse.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tile_set.tile_size)

	for cell in wall_cells:
		var collision := CollisionShape2D.new()

		collision.shape = shape
		collision.position = map_to_local(cell)

		body.add_child(collision)

	add_child(body)

	Log_scene4_ground_collision.info([
		"[SCENE 4] Generated ",
		wall_cells.size(),
		" boundary collisions."
	])
