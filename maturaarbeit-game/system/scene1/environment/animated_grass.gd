
extends Node2D


# ==========================================
# CONFIGURATION
# ==========================================

@export_group("Grass")

@export var minimum_blades := 1
@export var maximum_blades := 3

@export var animation_fps := 2.0

@export var grass_opacity := 0.40
@export var grass_shadow_strength := 0.08

@export var spawn_chance := 0.8


# ==========================================
# TILE CONFIGURATION
# ==========================================

const GRASS_TILES := {
	"kindergarten.png": {
		Vector2i(0, 0): Color("#579840"),
		Vector2i(1, 2): Color("#49734A")
	},

	"street.png": {
		Vector2i(0, 4): Color("#3A7060")
	}
}

const WIND_CYCLE := [-1, 0, 1, 0]


# ==========================================
# STATE
# ==========================================

@onready var tiles := get_parent() as TileMapLayer

var patches: Dictionary = {}

var animation_time := 0.0
var animation_frame := 0

var visible_cells := Rect2i()
var rng := RandomNumberGenerator.new()


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	if tiles == null or tiles.tile_set == null:
		set_process(false)
		return

	# Über dem Boden, aber unter den NPCs.
	z_index = 1 if tiles.z_index <= -2 else 0

	_generate_grass()

	visible_cells = _get_visible_cells()

	queue_redraw()


# ==========================================
# GRASS GENERATION
# ==========================================

func _generate_grass() -> void:
	patches.clear()

	for cell in tiles.get_used_cells():
		var source_id := tiles.get_cell_source_id(cell)

		if source_id < 0:
			continue

		var source := (
			tiles.tile_set.get_source(source_id)
			as TileSetAtlasSource
		)

		if source == null or source.texture == null:
			continue

		var filename := (
			source.texture.resource_path
			.get_file()
			.to_lower()
		)

		if not GRASS_TILES.has(filename):
			continue

		var atlas := tiles.get_cell_atlas_coords(cell)

		var allowed_tiles: Dictionary = (
			GRASS_TILES[filename]
		)

		if not allowed_tiles.has(atlas):
			continue

		rng.seed = hash(cell)

		if rng.randf() > spawn_chance:
			continue

		var base_color: Color = allowed_tiles[atlas]

		var center := tiles.map_to_local(cell)

		var blades: Array[Dictionary] = []

		var count := rng.randi_range(
			minimum_blades,
			maximum_blades
		)

		for i in range(count):
			var blade_position := center + Vector2(
				rng.randi_range(-7, 7),
				rng.randi_range(-4, 7)
			)

			var color := base_color.lightened(
				rng.randf_range(0.0, 0.08)
			)

			blades.append({
				"position": blade_position.round(),
				"height": rng.randi_range(2, 4),
				"phase": rng.randi_range(0, 3),
				"color": color
			})

		patches[cell] = blades


# ==========================================
# ANIMATION
# ==========================================

func _process(delta: float) -> void:
	animation_time += delta

	var next_frame := (
		int(animation_time * animation_fps)
		% WIND_CYCLE.size()
	)

	var next_visible := _get_visible_cells()

	if (
		next_frame != animation_frame
		or next_visible != visible_cells
	):
		animation_frame = next_frame
		visible_cells = next_visible

		queue_redraw()


# ==========================================
# CAMERA CULLING
# ==========================================

func _get_visible_cells() -> Rect2i:
	var viewport_size := (
		get_viewport().get_visible_rect().size
	)

	var inverse := (
		get_global_transform_with_canvas()
		.affine_inverse()
	)

	var corners := [
		Vector2.ZERO,
		Vector2(viewport_size.x, 0),
		viewport_size,
		Vector2(0, viewport_size.y)
	]

	var minimum := Vector2i(2147483647, 2147483647)
	var maximum := Vector2i(-2147483647, -2147483647)

	for corner in corners:
		var screen_point: Vector2 = corner

		var local_point := inverse * screen_point

		var cell := tiles.local_to_map(local_point)

		minimum.x = mini(minimum.x, cell.x)
		minimum.y = mini(minimum.y, cell.y)

		maximum.x = maxi(maximum.x, cell.x)
		maximum.y = maxi(maximum.y, cell.y)

	minimum -= Vector2i(2, 2)
	maximum += Vector2i(2, 2)

	return Rect2i(
		minimum,
		maximum - minimum + Vector2i.ONE
	)


# ==========================================
# RENDERING
# ==========================================

func _draw() -> void:
	for y in range(
		visible_cells.position.y,
		visible_cells.end.y
	):
		for x in range(
			visible_cells.position.x,
			visible_cells.end.x
		):
			var cell := Vector2i(x, y)

			if not patches.has(cell):
				continue

			var blades: Array = patches[cell]

			for blade in blades:
				_draw_blade(blade)


func _draw_blade(blade: Dictionary) -> void:
	var root: Vector2 = blade["position"]

	var height: int = blade["height"]
	var phase: int = blade["phase"]

	var color: Color = blade["color"]

	var wind: int = WIND_CYCLE[
		(animation_frame + phase)
		% WIND_CYCLE.size()
	]

	color.a = grass_opacity

	var shadow := color.darkened(grass_shadow_strength)
	shadow.a = grass_opacity * 0.7

	# Breiter, weicher Ansatz.

	draw_rect(
		Rect2(
			root + Vector2(-1, 0),
			Vector2(3, 1)
		),
		shadow
	)

	# Breiter Halm mit verjüngter Spitze.

	for i in range(1, height + 1):
		var bend := 0

		if i >= height - 1:
			bend = wind

		var width := 2

		if i == height:
			width = 1

		var point := root + Vector2(
			bend,
			-i
		)

		draw_rect(
			Rect2(point, Vector2(width, 1)),
			color
		)

	# Kleiner seitlicher Halm.

	draw_rect(
		Rect2(
			root + Vector2(-2, -1),
			Vector2(1, 1)
		),
		shadow
	)
