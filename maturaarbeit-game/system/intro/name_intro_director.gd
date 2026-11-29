
extends CanvasLayer

signal completed

const FONT := preload(
	"res://fonts/8bitoperator_jve.ttf"
)

const WRITER_SCENE := preload(
	"res://system/dialogue/DialogueWriter.tscn"
)

const FORCED_NAME := "ARI"

enum Phase {
	INPUT,
	ZOOM,
	CHOICE,
	RESPONSE,
	TRANSITION
}

var phase := Phase.INPUT

var entered_letters := 0
var selected_choice := -1

var background: ColorRect
var content: Node2D

var heading: Label
var hint: Label
var name_label: Label
var question: Label

var writer: DialogueWriter

var name_anchor := Vector2(0, 93)
var shaking := false

var blur_rect: ColorRect
var blur_material: ShaderMaterial
var screen_copy: BackBufferCopy


func _ready() -> void:
	layer = 130

	_create_interface()
	_create_blur()

	_log("Name definition started.")


# ==========================================
# INTERFACE
# ==========================================


func _create_interface() -> void:
	background = ColorRect.new()

	background.size = Vector2(320, 240)
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(background)

	content = Node2D.new()
	content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	add_child(content)

	heading = _create_label(
		"Definiere deinen Namen:",
		Vector2(0, 48),
		Vector2(320, 24),
		DialogueWriter.FONT_SIZE
	)

	_apply_glow(heading, Color.WHITE)

	name_label = _create_label(
		"_",
		name_anchor,
		Vector2(320, 48),
		DialogueWriter.FONT_SIZE
	)

	name_label.pivot_offset = Vector2(160, 24)

	_apply_glow(
		name_label,
		DialogueWriter.CHOICE_SELECTED_COLOR
	)

	hint = _create_label(
		"(Nutze die Tastatur)",
		Vector2(0, 159),
		Vector2(320, 60),
		DialogueWriter.FONT_SIZE
	)

	hint.modulate = Color("#AAAAAA")


func _apply_glow(
	label: Label,
	color: Color
) -> void:
	label.add_theme_color_override(
		"font_color",
		color
	)

	var glow := color
	glow.a = 0.22

	label.add_theme_color_override(
		"font_shadow_color",
		glow
	)

	label.add_theme_constant_override(
		"shadow_outline_size",
		4
	)

	label.add_theme_constant_override(
		"shadow_offset_x",
		0
	)

	label.add_theme_constant_override(
		"shadow_offset_y",
		0
	)


func _create_label(
	value: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int
) -> Label:
	var label := Label.new()

	label.text = value
	label.position = label_position
	label.size = label_size

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	label.add_theme_font_override("font", FONT)

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	content.add_child(label)

	return label


# ==========================================
# FORCED NAME INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if event is not InputEventKey:
		return

	var key := event as InputEventKey

	# Kein Weiterklicken durch gehaltene Tasten.
	if key.echo:
		get_viewport().set_input_as_handled()
		return

	if phase != Phase.INPUT:
		return

	get_viewport().set_input_as_handled()

	if not key.pressed:
		return

	if (
		key.keycode == KEY_BACKSPACE
		or key.keycode == KEY_DELETE
	):
		_handle_deletion()
		return

	if key.ctrl_pressed or key.meta_pressed:
		return

	# Nur tatsächliche Texteingaben.
	# Shift, Pfeiltasten usw. zählen nicht.
	if key.unicode < 32 or key.unicode == 127:
		return

	entered_letters += 1

	name_label.text = FORCED_NAME.substr(
		0,
		entered_letters
	)

	hint.text = "(Nutze die Tastatur)"

	if entered_letters < 3:
		name_label.text += "_"
	else:
		phase = Phase.ZOOM

		call_deferred("_zoom_name")


func _handle_deletion() -> void:
	match entered_letters:
		1:
			hint.text = (
				"(Dein Name beginnt jetzt mit A.)"
			)

			_log("Deletion of A refused.")

		2:
			hint.text = (
				"(Manche Entscheidungen sind\n"
				+ "unumkehrbar. Wie zum Beispiel\n"
				+ "diese hier.)"
			)

			_log("Deletion of R refused.")


# ==========================================
# NAME REVEAL
# ==========================================


func _zoom_name() -> void:
	heading.hide()
	hint.hide()

	name_label.text = FORCED_NAME

	shaking = true

	var zoom := create_tween()
	zoom.set_parallel(true)

	zoom.tween_property(
		name_label,
		"scale",
		Vector2(3.0, 3.0),
		0.85
	).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)

	zoom.tween_property(
		self,
		"name_anchor",
		Vector2(0, 49),
		0.85
	).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)

	await zoom.finished

	await get_tree().create_timer(0.5).timeout

	_log("Name defined: ARI")

	await _ask_confirmation()



func _process(_delta: float) -> void:
	if shaking:
		name_label.position = (
			name_anchor
			+ Vector2(
				randf_range(-0.75, 0.75),
				randf_range(-0.75, 0.75)
			)
		).round()
	else:
		name_label.position = name_anchor.round()


# ==========================================
# CONFIRMATION
# ==========================================

func _ask_confirmation() -> void:
	phase = Phase.CHOICE

	question = _create_label(
		"Ist der Name definiert?",
		Vector2(0, 128),
		Vector2(320, 24),
		16
	)

	# Frage erscheint mit Typewriter-Effekt.
	question.visible_characters = 0

	for i in range(question.text.length()):
		question.visible_characters = i + 1

		await get_tree().create_timer(
			0.035
		).timeout

	writer = WRITER_SCENE.instantiate() as DialogueWriter

	content.add_child(writer)

	writer.position = Vector2(13, 165)
	writer.charline = 36
	writer.vspace = 15.0

	writer.story_vertical_choices = true
	writer.skippable = false

	writer.choice_selected.connect(
		_on_choice_selected
	)

	var messages: Array[String] = [
		"\\C2"
	]

	var choices: Array = [
		{
			"id": "name_confirmation",
			"options": [
				"Das habe ich nicht eingegeben.",
				"Ja, toller Name, los gehts!"
			]
		}
	]

	writer.start(messages, choices)

	await writer.finished

	question.hide()
	writer.hide()

	_log(
		"Name confirmation choice: %d"
		% (selected_choice + 1)
	)

	if selected_choice == 0:
		await _play_resistance_response()

	await _fade_into_reality()


func _on_choice_selected(
	_choice_set: int,
	option_index: int,
	_option: String
) -> void:
	selected_choice = option_index


# ==========================================
# RESISTANCE RESPONSE
# ==========================================

func _play_resistance_response() -> void:
	phase = Phase.RESPONSE

	# Separate Writer-Instanz für normalen Text.
	var response := (
		WRITER_SCENE.instantiate()
		as DialogueWriter
	)

	content.add_child(response)

	response.position = Vector2(0, 145)
	response.charline = 36
	response.center_each_line = true
	response.custom_rate_multiplier = 2.0
	response.skippable = false

	var messages: Array[String] = [
		"\\acManche Dinge im Leben werden&eben bereits über dich&hinweg entschieden.../",
		"\\acA R I/%"
	]

	response.start(messages)

	await response.finished

	response.queue_free()


# ==========================================
# BLUR AND TRANSITION
# ==========================================

func _create_blur() -> void:
	screen_copy = BackBufferCopy.new()

	screen_copy.copy_mode = (
		BackBufferCopy.COPY_MODE_VIEWPORT
	)

	add_child(screen_copy)
	screen_copy.hide()

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

uniform sampler2D screen_tex :
	hint_screen_texture,
	repeat_disable,
	filter_linear;

uniform float blur_amount = 0.0;
uniform float darkness = 0.0;

void fragment() {
	vec2 offset = SCREEN_PIXEL_SIZE * blur_amount;
	vec3 result = vec3(0.0);

	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 displacement = vec2(
				float(x),
				float(y)
			) * offset;

			result += texture(
				screen_tex,
				SCREEN_UV + displacement
			).rgb;
		}
	}

	result /= 25.0;

	COLOR = vec4(
		result * (1.0 - darkness),
		1.0
	);
}
"""

	blur_material = ShaderMaterial.new()
	blur_material.shader = shader

	blur_rect = ColorRect.new()
	blur_rect.size = Vector2(320, 240)
	blur_rect.material = blur_material

	blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(blur_rect)
	blur_rect.hide()


func _fade_into_reality() -> void:
	phase = Phase.TRANSITION

	screen_copy.show()
	blur_rect.show()

	var fade := create_tween()
	fade.set_parallel(true)

	fade.tween_method(
		_set_blur,
		0.0,
		4.0,
		2.0
	)

	fade.tween_method(
		_set_darkness,
		0.0,
		1.0,
		2.0
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN
	)

	await fade.finished

	shaking = false

	content.hide()
	screen_copy.hide()
	blur_rect.hide()

	set_process_input(false)
	set_process(false)

	await get_tree().create_timer(0.8).timeout

	_log("Name intro completed.")

	completed.emit()


func _set_blur(value: float) -> void:
	blur_material.set_shader_parameter(
		"blur_amount",
		value
	)


func _set_darkness(value: float) -> void:
	blur_material.set_shader_parameter(
		"darkness",
		value
	)


func reveal_world() -> void:
	var fade := create_tween()

	fade.tween_property(
		background,
		"color:a",
		0.0,
		1.2
	)

	await fade.finished


func _log(message: String) -> void:
	print(
		"[%s] [NAME INTRO] %s"
		% [
			Time.get_time_string_from_system(),
			message
		]
	)
