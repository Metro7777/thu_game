extends StaticBody2D

@export var start_dialog_id := "A0001"
var player_in_range := false

func _ready() -> void:
	var interact_zone := $InteractZone
	interact_zone.body_entered.connect(_on_body_entered)
	interact_zone.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node) -> void:
	if body.name == "Ari":
		player_in_range = true

func _on_body_exited(body: Node) -> void:
	if body.name == "Ari":
		player_in_range = false

func _process(_delta: float) -> void:
	if not player_in_range:
		return
	if DialogManager.dialog_open or DialogManager.dialog_locked:
		return

	# E ist der geplante World-Interact-Input. dialog_advance lässt Enter/Space
	# für das bestehende Prototyp-Testing zusätzlich zu.
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dialog_advance"):
		DialogManager.show_dialog(start_dialog_id)
