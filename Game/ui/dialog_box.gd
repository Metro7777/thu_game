extends Control

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel/VBoxContainer/Dialog_Title
@onready var text_label: RichTextLabel = $Panel/VBoxContainer/Dialog_Content

var current_slide: Dictionary
var typing := false
var finished_typing := false
var target_text := ""

func _ready():
	panel.visible = true

	# Design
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

	update_position()
	print("✅ DialogBox ready")

func _process(_delta):
	update_position()

func update_position():
	var screen_size = get_viewport_rect().size
	var box_size = size
	position = Vector2((screen_size.x - box_size.x) / 2, screen_size.y - box_size.y - 50)

# 🔹 Zeigt eine Slide an und startet Typewriter
func show_slide(slide: Dictionary):
	current_slide = slide
	title_label.text = slide.get("title", "")
	target_text = slide.get("content", "")
	text_label.text = target_text
	text_label.visible_characters = 0
	typing = true
	finished_typing = false
	print("💬 Typing:", slide.get("id", "???"))
	await _type_text(slide.get("type_speed", 0.03))

# Typewriter-Effekt
func _type_text(speed: float) -> void:
	while text_label.visible_characters < text_label.text.length():
		if not typing:
			text_label.visible_characters = text_label.text.length()
			break
		text_label.visible_characters += 1
		await get_tree().create_timer(speed).timeout
	typing = false
	finished_typing = true
	print("✅ Finished typing:", current_slide.get("id", "???"))

# Reaktion auf Spieler-Imput
func on_player_interact():
	if typing:
		print("⚡ Typing skipped!")
		typing = false
		text_label.visible_characters = text_label.text.length()
		finished_typing = true
		return

	if not finished_typing:
		return

	var next_id = current_slide.get("next_slide_id", "none")
	if next_id.to_lower() == "none":
		print("❌ Dialog ended after:", current_slide.get("id", "???"))
		DialogManager.close_dialog("none")
	else:
		print("➡️ Loading next slide:", next_id)
		var next_slide = DialogDatabase.get_slide(next_id)
		await show_slide(next_slide)
