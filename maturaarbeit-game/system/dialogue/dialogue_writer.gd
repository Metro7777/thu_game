extends Node2D

const DIALOGUE_FONT: Font = preload("res://fonts/8bitoperator_jve.ttf")

const HSPACE := 8.0
const FONT_SIZE := 16

var test_text := "* This is a considerably longer dialogue line
  to test the spacing and eventual wrapping."


func _draw() -> void:
	var baseline_y := DIALOGUE_FONT.get_ascent(FONT_SIZE)
	var x := 0.0

	for character in test_text:
		draw_char(
			DIALOGUE_FONT,
			Vector2(x, baseline_y),
			character,
			FONT_SIZE,
			Color.WHITE
		)

		x += HSPACE
