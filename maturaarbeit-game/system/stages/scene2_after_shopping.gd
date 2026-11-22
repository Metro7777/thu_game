
class_name Scene2AfterShopping
extends Node

signal answer_selected(index: int)

const CHOICE_ADDRESS := "stage:scene2_aftershopping"
const WAIT_LOCK: StringName = &"scene2_indifference"

var room: Node2D
var mother: CharacterBody2D
var ari: CharacterBody2D
var director: Node

var dialogue_box: DialogueBox
var choice_manager: ChoiceManager

var started := false
var checking_movement := false
var movement_attempts := 0

var vignette_layer: CanvasLayer
var vignette_material: ShaderMaterial

var focus_camera: Camera2D
var original_camera: Camera2D


func setup(
	new_room: Node2D,
	new_mother: CharacterBody2D,
	new_ari: CharacterBody2D,
	new_director: Node
) -> void:
	room = new_room
	mother = new_mother
	ari = new_ari
	director = new_director

	dialogue_box = (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	choice_manager = (
		get_tree().get_first_node_in_group("choice_manager")
		as ChoiceManager
	)

	original_camera = (
		ari.get_node_or_null("Camera2D")
		as Camera2D
	)

	if dialogue_box == null or choice_manager == null:
		push_error("[SCENE 2] Dialogue or ChoiceManager missing.")
		return

	choice_manager.register_receiver(
		CHOICE_ADDRESS,
		self
	)


func start() -> void:
	if started:
		return

	started = true
	_run_story()


func _run_story() -> void:
	print("[SCENE 2] Post-shopping story started.")

	await _say("scene2_mother_finished")

	if not is_inside_tree():
		return

	var answer: int = await _ask(
		"* Ari: Fragen ob ich noch etwas kaufen möchte?",
		["Ja, unbedingt", "Ne, ist egal"]
	)

	if not is_inside_tree():
		return

	if answer == 0:
		await _say("scene2_mother_refuses")

		if is_inside_tree():
			director.call("begin_checkout_route")

	elif answer == 1:
		# Mutter laeuft weiter, Ari bleibt kurz blockiert.
		director.call("begin_checkout_route")
		await _indifference_moment()


func _say(dialogue_id: String) -> void:
	if not is_inside_tree():
		return

	if dialogue_id.begins_with("scene2_mother_"):
		dialogue_box.set_interacting_actor(mother)

	dialogue_box.start_dialogue(dialogue_id)

	await dialogue_box.writer.finished
	await get_tree().process_frame


func _ask(
	prompt: String,
	options: Array[String]
) -> int:
	var packets: Array[Dictionary] = []

	for i in range(options.size()):
		packets.append({
			"from": CHOICE_ADDRESS,
			"to": CHOICE_ADDRESS,
			"action": "answer",
			"payload": {
				"index": i
			}
		})

	dialogue_box.start_runtime_choices(
		prompt,
		options,
		packets
	)

	var answer: int = await answer_selected

	await dialogue_box.writer.finished
	await get_tree().process_frame

	return answer


func receive_choice_packet(packet: Dictionary) -> void:
	if String(packet.get("action", "")) != "answer":
		return

	var payload: Dictionary = packet.get("payload", {})

	answer_selected.emit(
		int(payload.get("index", -1))
	)


# ==========================================
# "NE, IST EGAL"
# ==========================================

func _indifference_moment() -> void:
	movement_attempts = 0
	ari.request_movement_lock(WAIT_LOCK)

	_create_vignette()
	checking_movement = true

	await get_tree().create_timer(2.8).timeout

	if not is_inside_tree():
		return

	checking_movement = false
	ari.release_movement_lock(WAIT_LOCK)
	_remove_vignette()

	if movement_attempts == 0:
		Stats.fatalism += 2.0
		Stats.apathy += 2.0

		print("[SCENE 2] Fatalism +2, Apathy +2.")

	await _say("scene2_its_fine")


func _process(_delta: float) -> void:
	if not checking_movement:
		return

	var attempted := (
		Input.is_action_just_pressed("move_up")
		or Input.is_action_just_pressed("move_down")
		or Input.is_action_just_pressed("move_left")
		or Input.is_action_just_pressed("move_right")
	)

	if not attempted:
		return

	movement_attempts += 1

	var strength: float = minf(
		float(movement_attempts) * 0.17,
		1.0
	)

	if vignette_material != null:
		vignette_material.set_shader_parameter(
			"strength",
			strength
		)


func _create_vignette() -> void:
	vignette_layer = CanvasLayer.new()
	vignette_layer.layer = 15
	room.add_child(vignette_layer)

	var effect := ColorRect.new()
	effect.color = Color.WHITE
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_layer.add_child(effect)

	effect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5);

	vec2 shake = vec2(
		sin(TIME * 46.0),
		cos(TIME * 41.0)
	) * (0.018 * strength);

	float edge = smoothstep(
		0.30,
		0.72,
		length((p + shake) * vec2(1.3, 1.0))
	);

	COLOR = vec4(
		0.38,
		0.015,
		0.025,
		edge * strength * 0.87
	);
}
"""

	vignette_material = ShaderMaterial.new()
	vignette_material.shader = shader
	effect.material = vignette_material


func _remove_vignette() -> void:
	vignette_material = null

	if is_instance_valid(vignette_layer):
		vignette_layer.queue_free()

	vignette_layer = null


# ==========================================
# ICE TEA CAMERA
# ==========================================

func begin_ice_tea_focus() -> void:
	if is_instance_valid(focus_camera):
		return

	var center := (
		room.get_node_or_null("Checkout/cameracenter")
		as Marker2D
	)

	if center == null or original_camera == null:
		push_error("[SCENE 2] Camera center or Ari camera missing.")
		return

	focus_camera = Camera2D.new()
	focus_camera.name = "Scene2IceTeaCamera"
	focus_camera.position_smoothing_enabled = false

	room.add_child(focus_camera)

	focus_camera.global_position = center.global_position
	focus_camera.zoom = original_camera.zoom
	focus_camera.make_current()

	# Sichtbarer Weltbereich bei der aktuellen Zoomstufe.
	var viewport_size: Vector2 = Vector2(
		get_viewport().get_visible_rect().size
	)

	var visible_size := Vector2(
		viewport_size.x / maxf(focus_camera.zoom.x, 0.01),
		viewport_size.y / maxf(focus_camera.zoom.y, 0.01)
	)

	var top_left := center.global_position - visible_size * 0.5
	var bottom_right := center.global_position + visible_size * 0.5

	# Platz fuer Aris Figur, nicht nur seinen Ursprung.
	var min_position := top_left + Vector2(12, 45)
	var max_position := bottom_right - Vector2(12, 12)

	if (
		max_position.x <= min_position.x
		or max_position.y <= min_position.y
	):
		push_error("[SCENE 2] Camera bounds too small.")
		end_ice_tea_focus()
		return

	var movement_area := Rect2(
		min_position,
		max_position - min_position
	)

	ari.call("set_screen_bounds", movement_area)

	print("[SCENE 2] Ice Tea camera locked.")


func end_ice_tea_focus() -> void:
	if is_instance_valid(ari):
		ari.call("clear_screen_bounds")

	if is_instance_valid(original_camera):
		original_camera.make_current()

	if is_instance_valid(focus_camera):
		focus_camera.queue_free()

	focus_camera = null

	print("[SCENE 2] Ice Tea camera released.")


func _exit_tree() -> void:
	checking_movement = false

	if is_instance_valid(ari):
		ari.release_movement_lock(WAIT_LOCK)

	_remove_vignette()
	end_ice_tea_focus()

	if is_instance_valid(choice_manager):
		choice_manager.unregister_receiver(
			CHOICE_ADDRESS,
			self
		)
