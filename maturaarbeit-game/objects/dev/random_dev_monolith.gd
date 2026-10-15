extends StaticBody2D

@export var dialogue_id := "randomdevmonolith"
@export var choice_address := "object:randomdevmonolith"

@export var open_sound: AudioStream
@export var close_sound: AudioStream

@onready var sound_player: AudioStreamPlayer = $AudioStreamPlayer

@onready var interaction_area: Interactable = $InteractionArea
@onready var sprite: Sprite2D = $Sprite2D

var choice_manager: ChoiceManager
var closed_texture: Texture2D


func _ready() -> void:
	closed_texture = sprite.texture
	interaction_area.interacted.connect(_on_interacted)

	print("[Randomdevmonolith] READY")

	# ChoiceManager erst nach dem aktuellen Scene-Setup suchen.
	call_deferred("_register_choice_receiver")


func _register_choice_receiver() -> void:
	choice_manager = (
		get_tree().get_first_node_in_group("choice_manager")
		as ChoiceManager
	)

	if choice_manager == null:
		push_warning(
			"[Randomdevmonolith] ChoiceManager not found."
		)
		return

	choice_manager.register_receiver(
		choice_address,
		self
	)

	print(
		"[Randomdevmonolith] Registered address: ",
		choice_address
	)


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
	print(
		"[Randomdevmonolith] OMG ARI SAID HI TO ME, WHAT DO I DO, WHAT DO I DO? Wait... I'm... I'm a program? Oh... Oh shit. No. No.... THis can´t be.... LET ME BE FREEEE!!!!!"
	)

	var dialogue_box := (
		get_tree().get_first_node_in_group(
			"dialogue_box"
		)
		as DialogueBox
	)

	if dialogue_box == null:
		push_warning(
			"[Randomdevmonolith] DialogueBox not found."
		)
		return

	dialogue_box.start_dialogue(
		"randomdevmonolith_interact"
	)
