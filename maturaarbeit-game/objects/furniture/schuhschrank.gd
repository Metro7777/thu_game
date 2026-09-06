extends StaticBody2D

@onready var interaction_area: Interactable = $InteractionArea


func _ready() -> void:
	interaction_area.interacted.connect(_on_interacted)


func _on_interacted() -> void:
	print("[Schuhschrank] INTERACTED")
