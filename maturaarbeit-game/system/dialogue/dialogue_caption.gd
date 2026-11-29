class_name DialogueCaption
extends Node2D

# Static text using the exact same font, presets and effects as DialogueWriter.
# No typing, choices or independent dialogue state.
var effects := DialogueEffects.new()
var text_types := DialogueTextTypes.new()
var value := ""
var tint := Color.WHITE
var type_code := "0"
var font_size := DialogueWriter.FONT_SIZE
var spacing := DialogueWriter.DEFAULT_HSPACE
var line_height := DialogueWriter.DEFAULT_VSPACE
var effect_shake := 0.0
var effect_special := 0


# ==========================================
# PUBLIC API
# ==========================================

func set_text(
	new_value: String,
	new_type: String = "0",
	new_tint: Color = Color.WHITE
) -> void:
	value = new_value
	type_code = new_type
	tint = new_tint

	var preset := text_types.get_preset(
		type_code,
		DialogueWriter.DEFAULT_HSPACE,
		DialogueWriter.DEFAULT_VSPACE,
		null
	)

	spacing = float(preset.get("hspace", DialogueWriter.DEFAULT_HSPACE))
	line_height = float(preset.get("vspace", DialogueWriter.DEFAULT_VSPACE))
	effect_shake = float(preset.get("shake", 0.0))
	effect_special = int(preset.get("special", 0))
	effects.reset()
	effects.register_character(effect_shake, effect_special)

	set_process(effects.needs_redraw())
	queue_redraw()


# ==========================================
# RENDERING
# ==========================================

func _process(delta: float) -> void:
	effects.process(delta)
	if effects.needs_redraw():
		queue_redraw()


func _draw() -> void:
	var font := DialogueWriter.DIALOGUE_FONT
	var lines := value.split("\n")
	var baseline := (
		font.get_ascent(font_size) - font.get_descent(font_size)
	) * 0.5 - float(lines.size() - 1) * line_height * 0.5

	for row in range(lines.size()):
		var line: String = lines[row]
		var left := -float(line.length()) * spacing * 0.5

		for column in range(line.length()):
			effects.draw_character(self, font, font_size, {
				"character": line.substr(column, 1),
				"position": Vector2(
					left + float(column) * spacing,
					baseline + float(row) * line_height
				).round(),
				"color": tint,
				"shake": effect_shake,
				"special": effect_special
			})
