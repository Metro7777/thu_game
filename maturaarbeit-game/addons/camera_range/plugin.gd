@tool
extends EditorPlugin

const CAMERA_SIZE := Vector2(320.0, 240.0)
const CAMERA_OFFSET := Vector2(0.0, -20.0)

const TILES_X := 16
const TILES_Y := 12

const FILL_COLOR := Color(0.0, 0.8, 1.0, 0.12)
const GRID_COLOR := Color(0.0, 0.8, 1.0, 0.3)
const BORDER_COLOR := Color(0.0, 0.9, 1.0, 0.95)

var preview_visible := false


func _handles(object: Object) -> bool:
	return object is Node2D


func _process(_delta: float) -> void:
	var shift_pressed := Input.is_key_pressed(KEY_SHIFT)

	if preview_visible != shift_pressed:
		preview_visible = shift_pressed
		update_overlays()


func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		update_overlays()

	return false


func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	if not preview_visible:
		return

	var editor_viewport := EditorInterface.get_editor_viewport_2d()
	var transform := editor_viewport.global_canvas_transform

	var mouse_world := (
		transform.affine_inverse()
		* overlay.get_local_mouse_position()
	)

	var camera_center := mouse_world + CAMERA_OFFSET

	var top_left := transform * (
		camera_center - CAMERA_SIZE / 2.0
	)

	var bottom_right := transform * (
		camera_center + CAMERA_SIZE / 2.0
	)

	var display_size := bottom_right - top_left
	var preview_rect := Rect2(top_left, display_size)

	# Halbtransparente Fläche
	overlay.draw_rect(preview_rect, FILL_COLOR, true)

	# Vertikale Tile-Linien
	for x in range(1, TILES_X):
		var line_x := top_left.x + display_size.x * x / TILES_X

		overlay.draw_line(
			Vector2(line_x, top_left.y),
			Vector2(line_x, bottom_right.y),
			GRID_COLOR,
			1.0
		)

	# Horizontale Tile-Linien
	for y in range(1, TILES_Y):
		var line_y := top_left.y + display_size.y * y / TILES_Y

		overlay.draw_line(
			Vector2(top_left.x, line_y),
			Vector2(bottom_right.x, line_y),
			GRID_COLOR,
			1.0
		)

	# Äusserer Kamerarahmen
	overlay.draw_rect(
		preview_rect,
		BORDER_COLOR,
		false,
		2.0
	)
