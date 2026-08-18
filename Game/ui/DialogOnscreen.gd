extends Control

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel/VBoxContainer/Dialog_Title
@onready var text_label: RichTextLabel = $Panel/VBoxContainer/Dialog_Content

var typing := false
var finished_typing := false
var _typing_generation := 0

func _ready() -> void:
	panel.visible = true
	title_label.text = "???"
	title_label.add_theme_color_override("font_color", Color("#3a3a3a"))
	title_label.add_theme_font_size_override("font_size", 36)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	text_label.text = ""
	text_label.bbcode_enabled = true
	text_label.add_theme_color_override("default_color", Color.BLACK)
	text_label.add_theme_font_size_override("font_size", 22)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	text_label.visible_characters = 0

	_update_position()
	print("✅ DialogOnscreen ready")

func _process(_delta: float) -> void:
	_update_position()

func _update_position() -> void:
	var screen_size := get_viewport_rect().size
	var box_size := size
	position = Vector2((screen_size.x - box_size.x) / 2.0, screen_size.y - box_size.y - 50.0)

func show_dialog_data(dialog: Dictionary) -> void:
	_typing_generation += 1
	var generation := _typing_generation

	title_label.text = str(dialog.get("speaker", ""))
	text_label.text = str(dialog.get("text", ""))
	text_label.visible_characters = 0
	typing = true
	finished_typing = false

	var type_speed := float(dialog.get("type_speed", 0.03))
	_type_text(type_speed, generation)

func _type_text(speed: float, generation: int) -> void:
	if speed <= 0.0:
		text_label.visible_characters = -1
		typing = false
		finished_typing = true
		return

	while generation == _typing_generation and text_label.visible_characters < text_label.get_total_character_count():
		if not typing:
			text_label.visible_characters = -1
			break
		text_label.visible_characters += 1
		await get_tree().create_timer(speed).timeout

	if generation != _typing_generation:
		return

	typing = false
	finished_typing = true

# false = der Input hat nur den Typewriter übersprungen.
# true = der Dialog darf wirklich zur nächsten Zeile wechseln.
func consume_advance() -> bool:
	if typing:
		typing = false
		text_label.visible_characters = -1
		finished_typing = true
		return false

	return finished_typing
