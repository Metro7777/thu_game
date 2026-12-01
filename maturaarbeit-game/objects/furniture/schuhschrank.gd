extends StaticBody2D

const GameLog = preload("res://system/game_log.gd")

const OPEN_TEXTURE := preload(
	"res://textures/objects/furniture/schuhschrank_open.png"
)

@export var dialogue_id := "schuhschrank"
@export var choice_address := "object:schuhschrank"

@export var open_sound: AudioStream
@export var close_sound: AudioStream

@onready var sound_player: AudioStreamPlayer = $AudioStreamPlayer

@onready var interaction_area: Interactable = $InteractionArea
@onready var sprite: Sprite2D = $Sprite2D

var choice_manager: ChoiceManager
var closed_texture: Texture2D
var is_open := false


func _ready() -> void:
	closed_texture = sprite.texture
	interaction_area.interacted.connect(_on_interacted)

	GameLog.info(["[Schuhschrank] READY"])

	# ChoiceManager erst nach dem aktuellen Scene-Setup suchen.
	call_deferred("_register_choice_receiver")


func _register_choice_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group("choice_manager")
		as ChoiceManager
	)

	if choice_manager == null:
		GameLog.warning([
			"[Schuhschrank] ChoiceManager not found."
		])
		return

	choice_manager.register_receiver(
		choice_address,
		self
	)

	GameLog.info([
		"[Schuhschrank] Registered address: ",
		choice_address
	])


func _exit_tree() -> void:
	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			choice_address,
			self
		)


func _on_interacted() -> void:
	GameLog.info(["[Schuhschrank] INTERACTED"])

	var dialogue_box := (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	if dialogue_box == null:
		GameLog.warning([
			"[Schuhschrank] DialogueBox not found."
		])
		return

	if is_open:
		dialogue_box.start_dialogue(
			"schuhschrank_open"
		)
	else:
		dialogue_box.start_dialogue(
			"schuhschrank"
		)


func receive_choice_packet(
	packet: Dictionary
) -> void:
	var action := String(
		packet.get("action", "")
	)

	match action:
		"open":
			_open_schuhschrank()

		"close":
			_close_schuhschrank()

		_:
			GameLog.warning([
				"[Schuhschrank] Unknown choice action: %s"
				% action
			])
			
func _open_schuhschrank() -> void:
	if is_open:
		return

	is_open = true
	sprite.texture = OPEN_TEXTURE

	if open_sound != null:
		sound_player.stream = open_sound
		sound_player.play()

	GameLog.info(["[Schuhschrank] OPENED"])


func _close_schuhschrank() -> void:
	if not is_open:
		return

	is_open = false
	sprite.texture = closed_texture

	if close_sound != null:
		sound_player.stream = close_sound
		sound_player.play()

	GameLog.info(["[Schuhschrank] CLOSED"])
