extends Node2D

const DEV_ADDRESS := "dev"

@onready var ari: CharacterBody2D = $Ari
@onready var dialogue_box: DialogueBox = $DialogueBox
@onready var cutscene_controller: CutsceneController = $CutsceneController
@onready var manager: ChoiceManager = $ChoiceManager
@onready var level_loader: Node = $LevelLoader


func _ready() -> void:
	manager.register_receiver(DEV_ADDRESS, self)

	dialogue_box.movement_lock_requested.connect(
		Callable(ari, "request_movement_lock")
	)

	dialogue_box.movement_lock_released.connect(
		Callable(ari, "release_movement_lock")
	)

	cutscene_controller.movement_lock_requested.connect(
		Callable(ari, "request_movement_lock")
	)

	cutscene_controller.movement_lock_released.connect(
		Callable(ari, "release_movement_lock")
	)


func _input(event: InputEvent) -> void:
	if not GameConfig.dev_mode:
		return

	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if (
		key.pressed
		and not key.echo
		and key.shift_pressed
		and key.physical_keycode == KEY_0
	):
		if dialogue_box.active:
			return

		dialogue_box.start_dialogue("dev_shortcut")
		get_viewport().set_input_as_handled()


func receive_choice_packet(packet: Dictionary) -> void:
	if not GameConfig.dev_mode:
		return

	var action := String(
		packet.get("action", "")
	)

	match action:
		"load_room":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var room_number := int(
				payload.get("room_number", -1)
			)

			call_deferred(
				"_dev_load_room",
				room_number
			)

		_:
			push_warning(
				"[DEV] Unknown action: %s"
				% action
			)


func _dev_load_room(room_number: int) -> void:
	if room_number < 0 or room_number > 4:
		_show_missing_room()
		return

	var room_path := (
		"res://Levels/room_%d_0.tscn"
		% room_number
	)

	if not ResourceLoader.exists(room_path):
		_show_missing_room()
		return

	var room_scene := load(room_path) as PackedScene

	if room_scene == null:
		_show_missing_room()
		return

	print("[DEV] Loading room: ", room_path)

	level_loader.load_room(
		room_scene,
		&"default"
	)


func _show_missing_room() -> void:
	print("[DEV] Room does not exist.")

	dialogue_box.start_dialogue(
		"dev_room_missing"
	)


func _exit_tree() -> void:
	if manager != null and is_instance_valid(manager):
		manager.unregister_receiver(
			DEV_ADDRESS,
			self
		)
