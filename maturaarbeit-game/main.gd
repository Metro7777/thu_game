extends Node2D

const DEV_ADDRESS := "dev"

@onready var ari: CharacterBody2D = $Ari
@onready var dialogue_box: DialogueBox = $DialogueBox
@onready var cutscene_controller: CutsceneController = $CutsceneController
@onready var manager: ChoiceManager = $ChoiceManager
@onready var level_loader: Node = $LevelLoader


signal subscene_start_requested(subscene_id: String)

const DEV_SUBSCENES := {
	"room_1_0": ["hide_and_seek"]
}

const DEV_SUBSCENE_DIALOGUES := {
	"room_1_0": "dev_subscenes_room_1_0"
}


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

	if not key.pressed or key.echo or not key.shift_pressed:
		return

	if dialogue_box.active:
		return

	match key.physical_keycode:
		KEY_0:
			dialogue_box.start_dialogue("dev_shortcut")

		KEY_9:
			_dev_show_subscenes()

		_:
			return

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
			
		"start_subscene":
			var payload: Dictionary = packet.get(
				"payload",
				{}
			)

			var subscene_id := String(
				payload.get("subscene_id", "")
			)

			call_deferred(
				"_dev_start_subscene",
				subscene_id
			)
	
	
func _dev_start_subscene(subscene_id: String) -> void:
	var room: Node2D = level_loader.current_room

	if not is_instance_valid(room):
		return

	var available: Array = DEV_SUBSCENES.get(
		room.name,
		[]
	)

	if not available.has(subscene_id):
		push_warning(
			"[DEV] Subscene not available: %s"
			% subscene_id
		)
		return

	print("[DEV] Starting subscene: ", subscene_id)

	subscene_start_requested.emit(subscene_id)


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
	
func _dev_show_subscenes() -> void:
	var room: Node2D = level_loader.current_room

	if not is_instance_valid(room):
		dialogue_box.start_dialogue("dev_subscene_missing")
		return

	var available: Array = DEV_SUBSCENES.get(
		room.name,
		[]
	)

	if available.is_empty():
		dialogue_box.start_dialogue("dev_subscene_missing")
		return

	var dialogue_id := String(
		DEV_SUBSCENE_DIALOGUES.get(room.name, "")
	)

	if dialogue_id.is_empty():
		dialogue_box.start_dialogue("dev_subscene_missing")
		return

	dialogue_box.start_dialogue(dialogue_id)


func _exit_tree() -> void:
	if manager != null and is_instance_valid(manager):
		manager.unregister_receiver(
			DEV_ADDRESS,
			self
		)
