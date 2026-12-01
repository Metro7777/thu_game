extends CanvasLayer

const Log_name_intro_director = preload("res://system/game_log.gd")

signal completed

const DepthParticlesEffect = preload(
	"res://system/effects/depth_particles.gd"
)

const FORCED_NAME := "ARI"
const INTRO_MUSIC := preload("res://audio/music/there_was_nothing.mp3")

enum Phase { INPUT, ZOOM, CHOICE, RESPONSE, TRANSITION }

var phase := Phase.INPUT
var entered_letters := 0
var typed_name := ""
var selected_choice := -1

var background: ColorRect
var depth_particles: Node2D
var content: Node2D
var heading: DialogueCaption
var hint: DialogueCaption
var name_label: DialogueCaption
var dialogue_box: DialogueBox
var music: AudioStreamPlayer

var blur_rect: ColorRect
var blur_material: ShaderMaterial
var screen_copy: BackBufferCopy

var tutorial_hint: TutorialHint
var choice_idle_time := 0.0



# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	layer = 130
	dialogue_box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	_create_interface()
	_create_blur()
	tutorial_hint = TutorialHint.new()
	add_child(tutorial_hint)
	_start_music()
	_log("Name definition started.")


func _start_music() -> void:
	music = AudioStreamPlayer.new()
	var stream := INTRO_MUSIC.duplicate() as AudioStreamMP3
	stream.loop = true
	music.stream = stream
	music.bus = &"Music"
	music.volume_db = -60.0
	add_child(music)
	music.play()

	var fade := create_tween()
	fade.tween_property(music, "volume_db", -10.0, 1.2)


# ==========================================
# STATIC TEXT / INTERFACE
# ==========================================

func _create_interface() -> void:
	background = ColorRect.new()
	background.size = Vector2(320, 240)
	background.color = Color.BLACK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	depth_particles = DepthParticlesEffect.new()
	depth_particles.name = "IntroDepth"
	depth_particles.set("direction", 1.0)
	depth_particles.set("edge_y", 0.0)
	depth_particles.set("particle_strength", 0.0)
	add_child(depth_particles)

	var particle_fade := create_tween()
	particle_fade.tween_property(
		depth_particles,
		"particle_strength",
		1.0,
		2.5
	)

	content = Node2D.new()
	content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(content)

	heading = DialogueCaption.new()
	heading.position = Vector2(160, 60)
	content.add_child(heading)
	heading.set_text("Definiere deinen Namen:", "3")

	name_label = DialogueCaption.new()
	name_label.position = Vector2(160, 117)
	content.add_child(name_label)
	name_label.set_text("_", "3", DialogueWriter.CHOICE_SELECTED_COLOR)

	hint = DialogueCaption.new()
	hint.position = Vector2(160, 185)
	content.add_child(hint)
	hint.set_text("(Nutze die Tastatur)", "0", Color("#AAAAAA"))


# ==========================================
# FORCED NAME INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if phase == Phase.CHOICE:
		if (
			event.is_action_pressed("move_up")
			or event.is_action_pressed("move_down")
			or event.is_action_pressed("move_left")
			or event.is_action_pressed("move_right")
			or event.is_action_pressed("interact")
			or event.is_action_pressed("dialog_advance")
		):
			choice_idle_time = 0.0
			tutorial_hint.hide_hint()

		return
	if phase != Phase.INPUT:
		return
	if event is not InputEventKey:
		return

	var key := event as InputEventKey
	get_viewport().set_input_as_handled()

	if not key.pressed or key.echo:
		return

	if key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
		_handle_deletion()
		return

	if key.ctrl_pressed or key.meta_pressed:
		return
	if key.unicode < 32 or key.unicode == 127:
		return

	typed_name += String.chr(key.unicode)

	entered_letters += 1
	var value := FORCED_NAME.substr(0, entered_letters)
	if entered_letters < FORCED_NAME.length():
		value += "_"

	name_label.set_text(value, "3", DialogueWriter.CHOICE_SELECTED_COLOR)
	hint.set_text("(Nutze die Tastatur)", "0", Color("#AAAAAA"))

	if entered_letters == FORCED_NAME.length():
		phase = Phase.ZOOM
		call_deferred("_zoom_name")


func _handle_deletion() -> void:
	match entered_letters:
		1:
			hint.set_text("(Dein Name beginnt jetzt mit A.)", "0", Color("#AAAAAA"))
			_log("Deletion of A refused.")
		2:
			hint.set_text(
				"(Manche Entscheidungen sind\nunumkehrbar. Wie zum Beispiel\ndiese hier.)",
				"0", Color("#AAAAAA")
			)
			_log("Deletion of R refused.")


# ==========================================
# NAME REVEAL / DIALOGUE
# ==========================================


func _zoom_name() -> void:
	heading.hide()
	hint.hide()

	name_label.set_text(
		FORCED_NAME,
		"F",
		DialogueWriter.CHOICE_SELECTED_COLOR
	)

	await PauseClock.timer(get_tree(), 0.4).timeout

	var zoom := create_tween().set_parallel(true)

	zoom.tween_property(
		name_label,
		"scale",
		Vector2(3.0, 3.0),
		2.2
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)

	zoom.tween_property(
		name_label,
		"position",
		Vector2(160, 73),
		2.2
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(Tween.EASE_IN_OUT)

	await zoom.finished
	await PauseClock.timer(get_tree(), 0.5).timeout

	_log("Name defined: ARI")
	await _ask_confirmation()



func _ask_confirmation() -> void:
	phase = Phase.CHOICE

	if typed_name.to_upper() == FORCED_NAME:
		await _ask_ari_confirmation()
		await _fade_into_reality()
		return


	var messages: Array[String] = [
		"\\ac\\T3Ist der Name definiert?\\T0\\C2"
	]
	var choices: Array = [{
		"id": "name_confirmation",
		"options": [
			"Das habe ich nicht eingegeben.",
			"Ja, toller Name, los geht's!"
		]
	}]

	# Reuse Main/DialogueBox/DialogueWriter, including markup and sound.
	selected_choice = await dialogue_box.play_presented(messages, choices, {
		"layer": layer + 1,
		"position": Vector2(13, 128),
		"vertical_choices": true,
		"choice_row_offset": 2,
		"skippable": false
	})

	_log("Name confirmation choice: %d" % (selected_choice + 1))

	if selected_choice == 0:
		phase = Phase.RESPONSE
		var response: Array[String] = [
			"\\acManche Dinge im Leben werden&eben bereits über dich&hinweg entschieden.../",
			"\\ac\\T3\\c#484390A R I/%"
		]
		await dialogue_box.play_presented(response, [], {
			"layer": layer + 1,
			"position": Vector2(0, 145),
			"rate": 2.0,
			"skippable": false
		})

	await _fade_into_reality()


func _ask_ari_confirmation() -> void:
	selected_choice = await dialogue_box.play_presented(
		DialogueDatabase.get_dialogue(
			"intro_ari_confirmation"
		),
		DialogueDatabase.get_choices(
			"intro_ari_confirmation"
		),
		{
			"layer": layer + 1,
			"position": Vector2(13, 128),
			"vertical_choices": true,
			"choice_row_offset": 2,
			"skippable": false
		}
	)

	_log(
		"ARI Easter Egg choice: %d"
		% (selected_choice + 1)
	)

	# Ja, los geht's!

	if selected_choice != 1:
		return

	phase = Phase.RESPONSE

	# Lieber ändern.

	await dialogue_box.play_presented(
		DialogueDatabase.get_dialogue(
			"intro_ari_response"
		),
		[],
		{
			"layer": layer + 1,
			"position": Vector2(0, 145),
			"skippable": false
		}
	)

	# ---------- CRASHOUT ----------

	await dialogue_box.play_presented(
		DialogueDatabase.get_dialogue(
			"intro_ari_shout"
		),
		[],
		{
			"layer": layer + 1,
			"panel": true,
			"shout": true,
			"skippable": false
		}
	)

	# ---------- AFTERMATH ----------

	await dialogue_box.play_presented(
		DialogueDatabase.get_dialogue(
			"intro_ari_response_end"
		),
		[],
		{
			"layer": layer + 1,
			"position": Vector2(0, 145),
			"skippable": false
		}
	)


# ==========================================
# TUTORIAL
# ==========================================

func _process(delta: float) -> void:
	if not is_instance_valid(tutorial_hint):
		return

	if phase != Phase.CHOICE:
		choice_idle_time = 0.0
		tutorial_hint.hide_hint()
		return

	if not dialogue_box.active:
		choice_idle_time = 0.0
		tutorial_hint.hide_hint()
		return

	var writer := dialogue_box.writer

	# Erst zählen, wenn die Choices
	# vollständig geschrieben wurden.

	if (
		not writer.dialogue_choice.active
		or writer.choice_typing
	):
		choice_idle_time = 0.0
		tutorial_hint.hide_hint()
		return

	choice_idle_time += delta

	if choice_idle_time >= 5.0:
		tutorial_hint.show_hint(
			"Wechsle zwischen Entscheidungen\n"
			+ "mit W/A/S/D oder Pfeiltasten.\n"
			+ "Bestätige Entscheidung mit \"E\" oder \"Enter\".",
			25.0,
			11
		)

# ==========================================
# BLUR / TRANSITION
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
	tutorial_hint.hide_hint()

	# Copy the name without particles; draw particles afterward.
	if is_instance_valid(depth_particles):
		depth_particles.set("draw_background", false)
		move_child(depth_particles, get_child_count() - 1)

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

	if is_instance_valid(music):
		fade.tween_property(music, "volume_db", -60.0, 2.0)

	if is_instance_valid(depth_particles):
		fade.tween_property(depth_particles, "particle_strength", 0.0, 2.0)

	await fade.finished

	if is_instance_valid(depth_particles):
		depth_particles.hide()
		depth_particles.set_process(false)

	if is_instance_valid(music):
		music.stop()

	content.hide()
	screen_copy.hide()
	blur_rect.hide()

	set_process_input(false)
	set_process(false)

	await PauseClock.timer(get_tree(), 0.8).timeout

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
	# Direct cut to the kindergarten, without excavation.
	if is_instance_valid(depth_particles):
		depth_particles.hide()

	background.hide()
	await PauseClock.next_frame(get_tree())


func _log(message: String) -> void:
	Log_name_intro_director.info([
		"[%s] [NAME INTRO] %s"
		% [
			Time.get_time_string_from_system(),
			message
		]
	])
