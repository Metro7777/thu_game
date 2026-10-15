class_name CutsceneController
extends Node

signal movement_lock_requested(source: StringName)
signal movement_lock_released(source: StringName)

const MOVEMENT_LOCK_SOURCE := &"cutscene"

signal cutscene_started(cutscene_id: String)
signal cutscene_finished(cutscene_id: String)


const CUTSCENE_PATH := (
	"res://system/cutscene/cutscene_scripts/"
)
const CHOICE_ADDRESS := "cutscene"

var choice_manager: ChoiceManager

var active := false
var current_cutscene_id := ""


func _ready() -> void:
	add_to_group("cutscene_controller")

	call_deferred(
		"_register_choice_receiver"
	)


func play_cutscene(
	cutscene_id: String,
	context: Dictionary = {}
) -> void:
	if active:
		push_warning(
			"[CutsceneController] A cutscene is already active."
		)
		return

	var script_path := (
		CUTSCENE_PATH
		+ cutscene_id
		+ ".gd"
	)

	if not ResourceLoader.exists(script_path):
		push_warning(
			"[CutsceneController] Cutscene not found: %s"
			% cutscene_id
		)
		return

	var cutscene_script := load(script_path)

	if cutscene_script == null:
		push_warning(
			"[CutsceneController] Could not load: %s"
			% script_path
		)
		return

	if cutscene_script == null:
		push_warning(
			"[CutsceneController] Could not load: %s"
			% script_path
		)
		return

	var cutscene: RefCounted = (
		cutscene_script.new()
		as RefCounted
	)

	if cutscene == null:
		push_warning(
			"[CutsceneController] Could not instantiate cutscene: %s"
			% cutscene_id
		)
		return

	if not cutscene.has_method("run"):
		push_warning(
			"[CutsceneController] Cutscene '%s' has no run() method."
			% cutscene_id
		)
		return

	active = true
	current_cutscene_id = cutscene_id

	movement_lock_requested.emit(MOVEMENT_LOCK_SOURCE)

	cutscene_started.emit(
		current_cutscene_id
	)

	await cutscene.run(
		self,
		context
	)

	var finished_id := current_cutscene_id

	active = false
	current_cutscene_id = ""

	movement_lock_released.emit(MOVEMENT_LOCK_SOURCE)

	cutscene_finished.emit(
		finished_id
	)


func wait(seconds: float) -> void:
	if seconds <= 0.0:
		return

	await get_tree().create_timer(
		seconds
	).timeout
	
	
func _register_choice_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group(
			"choice_manager"
		)
		as ChoiceManager
	)

	if choice_manager == null:
		push_warning(
			"[CutsceneController] ChoiceManager not found."
		)
		return

	choice_manager.register_receiver(
		CHOICE_ADDRESS,
		self
	)
	
	
func _exit_tree() -> void:
	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			CHOICE_ADDRESS,
			self
		)
		
		
func receive_choice_packet(
	packet: Dictionary
) -> void:
	var action := String(
		packet.get("action", "")
	)

	match action:
		"play":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var cutscene_id := String(
				payload.get(
					"cutscene_id",
					""
				)
			)

			if cutscene_id.is_empty():
				push_warning(
					"[CutsceneController] Play packet has no cutscene_id."
				)
				return

			call_deferred(
				"play_cutscene",
				cutscene_id
			)

		_:
			push_warning(
				"[CutsceneController] Unknown action: %s"
				% action
			)
