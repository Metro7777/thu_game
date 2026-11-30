
class_name TutorialHint
extends CanvasLayer


# ==========================================
# STATE
# ==========================================

var caption: Label


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	layer = 140
	process_mode = Node.PROCESS_MODE_PAUSABLE

	caption = Label.new()

	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	caption.add_theme_font_override(
		"font",
		DialogueWriter.DIALOGUE_FONT
	)

	caption.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	caption.add_theme_color_override(
		"font_shadow_color",
		Color(0.0, 0.0, 0.0, 0.9)
	)

	caption.add_theme_constant_override(
		"shadow_offset_x", 1
	)

	caption.add_theme_constant_override(
		"shadow_offset_y", 1
	)

	caption.add_theme_constant_override(
		"line_spacing", 2
	)

	add_child(caption)

	hide()


# ==========================================
# PUBLIC API
# ==========================================

func show_hint(
	message: String,
	center_y: float = 50.0,
	font_size: int = 16
) -> void:
	caption.text = message

	caption.add_theme_font_size_override(
		"font_size",
		font_size
	)

	caption.size = Vector2(304, 48)

	caption.position = Vector2(
		8,
		center_y - 24.0
	)

	show()


func hide_hint() -> void:
	hide()
