extends StaticBody2D

@export var start_slide_id := "A0001"
var player_in_range := false

func _ready():
	var interact_zone = $InteractZone
	interact_zone.connect("body_entered", _on_body_entered)
	interact_zone.connect("body_exited", _on_body_exited)
	print("🌿 PlantPot ready")

func _on_body_entered(body):
	if body.name == "Ari":
		player_in_range = true
		print("👣 Player entered range")

func _on_body_exited(body):
	if body.name == "Ari":
		player_in_range = false
		print("🚶 Player left range")

func _process(_delta):
	if player_in_range and Input.is_action_just_pressed("interact"):
		await get_tree().create_timer(0.1).timeout
		
		# 🚫 Nur blockieren, wenn Cooldown aktiv
		if DialogManager.dialog_locked:
			print("🚫 Interact ignored — dialog locked (cooldown)")
			return
		
		# Wenn Dialog offen, leite Input weiter (z.B. für Skip oder Next Slide)
		if DialogManager.dialog_open:
			print("🪴 Interact pressed — forwarding to active dialog")
			DialogManager.show_dialog("") # Leitet an skip_or_next_slide weiter
			return
		
		# Wenn kein Dialog offen, starte neuen Dialog
		print("🪴 Interact pressed — no dialog open, showing", start_slide_id)
		DialogManager.show_dialog(start_slide_id)
