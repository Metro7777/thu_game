@tool
extends Path2D

const GameLog = preload("res://system/game_log.gd")
func _enter_tree() -> void:
	GameLog.info(["ROAD SCRIPT IS ALIVE"])

# ==========================================
# ROAD CONFIGURATION
# ==========================================

# Breite der Strasse in Tiles
@export_range(1, 30, 1) var road_width_tiles: int = 5

# Welches Tile verwendet werden soll
@export var road_source_id: int = 1
@export var road_atlas_coords: Vector2i = Vector2i(0, 1)
@export var road_alternative_id: int = 0

# ==========================================
# INTERNAL
# ==========================================

var _last_signature: int = -1


func _ready() -> void:
	_last_signature = -1
	_rebuild_road()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return

	if curve == null:
		return

	var signature: int = hash([
		curve.get_baked_points(),
		road_width_tiles,
		road_source_id,
		road_atlas_coords,
		road_alternative_id
	])

	if signature == _last_signature:
		return

	_last_signature = signature
	_rebuild_road()


func _rebuild_road() -> void:
	GameLog.info(["ROAD: Generierung gestartet"])
	var road_layer := get_node_or_null("RoadTiles") as TileMapLayer

	if road_layer == null:
		return

	# Das TileSet des normalen TileMapLayers übernehmen
	if road_layer.tile_set == null:
		var main_layer := get_parent().get_node_or_null(
			"TileMapLayer"
		) as TileMapLayer

		if main_layer != null:
			road_layer.tile_set = main_layer.tile_set

	if road_layer.tile_set == null:
		return

	if not road_layer.tile_set.has_source(road_source_id):
		return

	# Alte Strasse entfernen
	road_layer.clear()

	if curve == null or curve.point_count < 2:
		return

	var tile_size: Vector2i = road_layer.tile_set.tile_size
	var unit: float = float(mini(tile_size.x, tile_size.y))

	var radius: float = road_width_tiles * unit / 2.0
	var search_radius: int = ceili(radius / unit) + 1

	var step: float = unit / 2.0
	var path_length: float = curve.get_baked_length()
	var sample_count: int = maxi(1, ceili(path_length / step))

	var road_cells: Dictionary = {}

	# Die Kurve in kurzen Abständen abtasten
	for i in range(sample_count + 1):
		var distance: float = minf(i * step, path_length)

		var path_point: Vector2 = curve.sample_baked(distance)

		# Path2D-Koordinaten zu TileMapLayer-Koordinaten
		var local_point: Vector2 = road_layer.to_local(
			to_global(path_point)
		)

		var center_cell: Vector2i = road_layer.local_to_map(
			local_point
		)

		# Mittleres Tile immer setzen
		road_cells[center_cell] = true

		# Umliegende Tiles entsprechend der Strassenbreite
		for x in range(-search_radius, search_radius + 1):
			for y in range(-search_radius, search_radius + 1):
				var cell := center_cell + Vector2i(x, y)

				var cell_center: Vector2 = road_layer.map_to_local(
					cell
				)

				if cell_center.distance_to(local_point) <= radius:
					road_cells[cell] = true

	# Echte Tiles platzieren
	for cell in road_cells:
		road_layer.set_cell(
			cell,
			road_source_id,
			road_atlas_coords,
			road_alternative_id
		)

	road_layer.update_internals()
	GameLog.info(["ROAD: ", road_cells.size(), " Tiles generiert"])
