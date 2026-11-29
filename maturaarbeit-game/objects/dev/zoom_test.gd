
extends CanvasLayer

const ARI_TEXTURE := preload(
	"res://textures/sprites/ari_spritesheet.png"
)

const WALK_CYCLE := [0, 1, 2, 1]
const WALK_FPS := 8.0

var preview: Sprite2D
var slider: HSlider
var scale_label: Label

var direction := Vector2i.DOWN
var walk_phase := 0
var animation_time := 0.0
var walking := false

var previous_pause_state := false


func _ready() -> void:
	layer = 200
	process_mode = Node.PROCESS_MODE_ALWAYS

	previous_pause_state = get_tree().paused

	_create_interface()

	get_tree().paused = true

	_log("Started.")


func _create_interface() -> void:
	# Schwarzer, leerer Hintergrund.
	var background := ColorRect.new()
	background.size = Vector2(320, 240)
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(background)

	_create_label(
		"ZOOM TEST",
		Vector2(0, 10),
		Vector2(320, 24)
	)

	# Unabhängige Vorschau von Ari.
	preview = Sprite2D.new()
	preview.texture = ARI_TEXTURE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	preview.hframes = 3
	preview.vframes = 4
	preview.frame = 1

	preview.position = Vector2(160, 132)
	preview.offset = Vector2(0, -18)

	add_child(preview)

	scale_label = _create_label(
		"Scale: 1.00x",
		Vector2(0, 162),
		Vector2(320, 24)
	)

	# Skalierungsregler.
	slider = HSlider.new()

	slider.position = Vector2(35, 188)
	slider.size = Vector2(250, 16)

	slider.min_value = 0.4
	slider.max_value = 2.5
	slider.step = 0.01
	slider.value = 1.0

	slider.focus_mode = Control.FOCUS_NONE

	add_child(slider)

	slider.value_changed.connect(_set_preview_scale)

	_create_label(
		"WASD: Walk | ESC: Exit",
		Vector2(0, 211),
		Vector2(320, 20),
		12
	)

	_set_preview_scale(slider.value)


func _create_label(
	value: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int = 16
) -> Label:
	var label := Label.new()

	label.text = value
	label.position = label_position
	label.size = label_size

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_override(
		"font",
		DialogueWriter.DIALOGUE_FONT
	)

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	add_child(label)

	return label


func _set_preview_scale(value: float) -> void:
	preview.scale = Vector2.ONE * value

	scale_label.text = "Scale: %.2fx" % value


func _process(delta: float) -> void:
	var movement := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if movement.is_zero_approx():
		walking = false
		walk_phase = 0
		animation_time = 0.0

		preview.frame = _direction_row() * 3 + 1
		return

	_update_direction(movement)

	if not walking:
		walking = true
		walk_phase = 0
		animation_time = 0.0

	else:
		animation_time += delta

		while animation_time >= 1.0 / WALK_FPS:
			animation_time -= 1.0 / WALK_FPS

			walk_phase = (
				(walk_phase + 1)
				% WALK_CYCLE.size()
			)

	preview.frame = (
		_direction_row() * 3
		+ int(WALK_CYCLE[walk_phase])
	)


func _update_direction(movement: Vector2) -> void:
	var x := int(signf(movement.x))
	var y := int(signf(movement.y))

	# Blickrichtung bei diagonaler Eingabe erhalten.
	if x != 0 and y != 0:
		if direction == Vector2i(x, 0):
			return

		if direction == Vector2i(0, y):
			return

	if absf(movement.x) >= absf(movement.y):
		direction = Vector2i(x, 0)
	else:
		direction = Vector2i(0, y)


func _direction_row() -> int:
	match direction:
		Vector2i.DOWN:
			return 0
		Vector2i.LEFT:
			return 1
		Vector2i.RIGHT:
			return 2
		Vector2i.UP:
			return 3

	return 0


func _input(event: InputEvent) -> void:
	if event is not InputEventKey:
		return

	var key := event as InputEventKey

	if key.pressed and not key.echo:
		if key.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()

			_log(
				"Closed. Selected scale: %.2fx"
				% slider.value
			)

			queue_free()


func _exit_tree() -> void:
	get_tree().paused = previous_pause_state


func _log(message: String) -> void:
	print(
		"[%s] [ZOOMTEST] %s"
		% [
			Time.get_time_string_from_system(),
			message
		]
	)
