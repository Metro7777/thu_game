class_name DialogueEffects
extends RefCounted


var effect_time := 0.0
var specfade := 1.0

var animated_effects_active := false
var special3_active := false

var special3_trails: Array[Vector2] = []


func reset() -> void:
	effect_time = 0.0
	specfade = 1.0

	animated_effects_active = false
	special3_active = false

	special3_trails.clear()

	for i in range(7):
		special3_trails.append(
			Vector2(i * 6.0, i * 6.0)
		)


func process(delta: float) -> void:
	effect_time += delta * 60.0

	if special3_active:
		_update_special3_trails(delta)


func register_character(
	shake_amount: float,
	special_id: int
) -> void:
	if shake_amount > 0.0 or special_id >= 2:
		animated_effects_active = true

	if special_id == 3:
		special3_active = true


func needs_redraw() -> bool:
	return animated_effects_active


func draw_character(
	target: CanvasItem,
	font: Font,
	font_size: int,
	entry: Dictionary
) -> void:
	var char_position: Vector2 = entry["position"]
	var character: String = entry["character"]
	var color: Color = entry["color"]

	var entry_shake := float(
		entry.get("shake", 0.0)
	)

	var entry_special := int(
		entry.get("special", 0)
	)

	match entry_special:
		0:
			_draw_normal_character(
				target,
				font,
				font_size,
				character,
				char_position,
				color,
				entry_shake
			)

		1:
			_draw_special_1(
				target,
				font,
				font_size,
				character,
				char_position,
				color,
				entry_shake
			)

		2:
			_draw_special_2(
				target,
				font,
				font_size,
				character,
				char_position + _get_shake_offset(
					entry_shake
				),
				color
			)

		3:
			_draw_special_3(
				target,
				font,
				font_size,
				character,
				char_position
			)


func _draw_normal_character(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	char_position: Vector2,
	color: Color,
	shake_amount: float
) -> void:
	target.draw_char(
		font,
		char_position + _get_shake_offset(shake_amount),
		character,
		font_size,
		color
	)


func _get_shake_offset(amount: float) -> Vector2:
	if amount <= 0.0:
		return Vector2.ZERO

	return Vector2(
		round(randf_range(0.0, amount)),
		round(randf_range(0.0, amount))
	)


func _draw_special_1(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	char_position: Vector2,
	color: Color,
	shake_amount: float
) -> void:
	var shadow_position := (
		char_position
		+ _get_shake_offset(shake_amount)
		+ Vector2.ONE
	)

	var main_position := (
		char_position
		+ _get_shake_offset(shake_amount)
	)

	var shadow_color: Color

	if color != Color.WHITE and color != Color.BLACK:
		shadow_color = Color(
			color.r,
			color.g,
			color.b,
			0.3
		)
	else:
		shadow_color = Color(
			0.15,
			0.15,
			0.3,
			1.0
		)

	target.draw_char(
		font,
		shadow_position,
		character,
		font_size,
		shadow_color
	)

	target.draw_char(
		font,
		main_position,
		character,
		font_size,
		color
	)


func _draw_special_2(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	char_position: Vector2,
	color: Color
) -> void:
	var wave: float = sin(effect_time / 14.0)

	var side_alpha: float = (
		0.3 + wave * 0.1
	) * specfade

	var diagonal_alpha: float = (
		0.08 + wave * 0.04
	) * specfade

	_draw_char_alpha(
		target,
		font,
		font_size,
		character,
		char_position,
		color,
		1.0 * specfade
	)

	var side_offsets: Array[Vector2] = [
		Vector2(1, 0),
		Vector2(-1, 0),
		Vector2(0, 1),
		Vector2(0, -1)
	]

	for offset in side_offsets:
		_draw_char_alpha(
			target,
			font,
			font_size,
			character,
			char_position + offset,
			color,
			side_alpha
		)

	var diagonal_offsets: Array[Vector2] = [
		Vector2(1, 1),
		Vector2(-1, -1),
		Vector2(-1, 1),
		Vector2(1, -1)
	]

	for offset in diagonal_offsets:
		_draw_char_alpha(
			target,
			font,
			font_size,
			character,
			char_position + offset,
			color,
			diagonal_alpha
		)


func _draw_char_alpha(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	char_position: Vector2,
	color: Color,
	alpha: float
) -> void:
	var draw_color := Color(
		color.r,
		color.g,
		color.b,
		color.a * clampf(alpha, 0.0, 1.0)
	)

	target.draw_char(
		font,
		char_position,
		character,
		font_size,
		draw_color
	)


func _draw_special_3(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	char_position: Vector2
) -> void:
	var main_offset := Vector2(
		sin(effect_time / 4.0),
		cos(effect_time / 4.0)
	).round()

	target.draw_char(
		font,
		char_position + main_offset,
		character,
		font_size,
		Color.WHITE
	)

	var ghost_color := Color(
		1.0,
		1.0,
		1.0,
		0.5
	)

	var divisors: Array[float] = [
		5.0,
		7.0,
		9.0
	]

	for divisor in divisors:
		var ghost_offset := Vector2(
			sin(effect_time / divisor),
			cos(effect_time / divisor)
		).round()

		target.draw_char(
			font,
			char_position + ghost_offset,
			character,
			font_size,
			ghost_color
		)

	for trail in special3_trails:
		var alpha: float = clampf(
			((40.0 - trail.x) / 40.0) * 0.7,
			0.0,
			1.0
		)

		target.draw_char(
			font,
			char_position + trail.round(),
			character,
			font_size,
			Color(
				1.0,
				1.0,
				1.0,
				alpha
			)
		)


func _update_special3_trails(delta: float) -> void:
	var frame_scale := delta * 60.0

	for i in range(special3_trails.size()):
		var direction_degrees := randf_range(
			315.0,
			330.0
		)

		var direction_radians := deg_to_rad(
			direction_degrees
		)

		var movement := Vector2(
			cos(direction_radians),
			-sin(direction_radians)
		) * 2.0 * frame_scale

		special3_trails[i] += movement

		if special3_trails[i].x >= 40.0:
			special3_trails[i] = Vector2.ZERO

# ==========================================
# SHARED CUSTOM-LAYOUT DRAWING
# ==========================================

# For animated story overlays that own their own layout, not a new writer.
static func draw_plain_line(
	target: CanvasItem,
	font: Font,
	font_size: int,
	spacing: float,
	value: String,
	origin: Vector2,
	count: int,
	color: Color
) -> void:
	for i in range(mini(count, value.length())):
		target.draw_char(font, (
			origin + Vector2(float(i) * spacing, 0.0)
		).round(), value.substr(i, 1), font_size, color)


static func draw_centered_line(
	target: CanvasItem,
	font: Font,
	font_size: int,
	spacing: float,
	value: String,
	y: float,
	count: int,
	color: Color,
	center_x: float = 160.0
) -> void:
	draw_plain_line(target, font, font_size, spacing, value, Vector2(
		center_x - float(value.length()) * spacing * 0.5, y
	), count, color)


# Strong, pulsing escalation glow. T3/TF remain the normal dialogue glow.
# Drawing a single layer lets the battle keep all glow behind all letters.
static func draw_radial_glow_layer(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	glyph_position: Vector2,
	color: Color,
	radius: int,
	pulse: float
) -> void:
	if character.is_empty() or character == " ":
		return
	if radius == 0:
		target.draw_char(font, glyph_position, character, font_size, color)
		return

	var glow := color
	glow.a = (0.22 / float(radius)) * pulse

	for direction in [
		Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN,
		Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)
	]:
		target.draw_char(font, glyph_position + direction * float(radius),
			character, font_size, glow)


static func draw_radial_glow(
	target: CanvasItem,
	font: Font,
	font_size: int,
	character: String,
	glyph_position: Vector2,
	color: Color
) -> void:
	var t := float(PauseClock.now_msec()) / 1000.0
	var pulse := 0.85 + sin(t * 4.0) * 0.15

	for radius in [3, 2, 1, 0]:
		draw_radial_glow_layer(target, font, font_size, character,
			glyph_position, color, radius, pulse)


static func draw_plain_page(
	target: CanvasItem,
	font: Font,
	font_size: int,
	spacing: float,
	line_height: float,
	value: String,
	visible_count: int,
	center_x: float,
	first_line_y: float,
	highlight_color: Color,
	shake_for_index: Callable,
	is_highlighted: Callable
) -> void:
	var lines := value.split("\n")
	var global_index := 0

	for line_index in range(lines.size()):
		var line: String = lines[line_index]
		var start_x := center_x - float(line.length()) * spacing * 0.5

		for i in range(line.length()):
			var index := global_index + i
			if index >= visible_count:
				break

			var glyph_position := Vector2(
				start_x + float(i) * spacing,
				first_line_y + float(line_index) * line_height
			)
			var shake_amount := float(shake_for_index.call(index))
			if shake_amount > 0.0:
				glyph_position += Vector2(
					randf_range(-shake_amount, shake_amount),
					randf_range(-shake_amount, shake_amount)
				)

			var character := line.substr(i, 1)
			glyph_position = glyph_position.round()
			if bool(is_highlighted.call(index)):
				draw_radial_glow(target, font, font_size, character,
					glyph_position, highlight_color)
			else:
				target.draw_char(font, glyph_position, character, font_size, Color.WHITE)

		global_index += line.length() + 1
