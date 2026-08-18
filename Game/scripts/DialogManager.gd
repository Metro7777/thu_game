extends Node

var dialog_box_scene: PackedScene = preload("res://ui/DialogBox.tscn")
var active_box: Control = null
var dialog_open := false
var dialog_locked := false
var player_ref: Node = null

func show_dialog(slide_id: String):
	# Wenn Dialog bereits offen => leite Eingabe an aktuelle Box weiter
	if dialog_open and active_box and is_instance_valid(active_box):
		print("🪴 Interact pressed — forwarding to active dialog")
		active_box.on_player_interact()
		return

	# Cooldown-Check
	if dialog_locked:
		print("🚫 Dialog locked (cooldown active)")
		return

	var slide = DialogDatabase.get_slide(slide_id)
	if slide.is_empty():
		print("⚠️ Slide not found:", slide_id)
		return

	# Nur EINE DialogBox erstellen
	print("🧩 Spawning DialogBox for:", slide.title)
	active_box = dialog_box_scene.instantiate()
	var main = get_tree().root.get_node("Main")
	var ui_layer = main.get_node("UI") if main.has_node("UI") else main
	ui_layer.add_child(active_box)

	active_box.show_slide(slide)

	dialog_open = true
	_disable_player_movement()  # ⬅️ WICHTIG: Bewegung stoppen
	print("✅ DialogBox shown (speed:", str(slide.type_speed), ")")


func close_dialog(next_slide_id: String):
	if not active_box:
		return
	if is_instance_valid(active_box):
		active_box.queue_free()
	active_box = null

	if next_slide_id.to_lower() == "none":
		print("❌ Dialog fully ended.")
		dialog_open = false
		dialog_locked = true
		await get_tree().create_timer(0.2).timeout  # 0.2 Sekunden Cooldown
		dialog_locked = false
	else:
		print("✅ Dialog step closed, continuing.")
		dialog_open = false

	_enable_player_movement()  # ⬅️ Bewegung wieder erlauben


# 🚷 Bewegung deaktivieren
func _disable_player_movement():
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.set_can_move(false)
		print("🚷 Player movement disabled")


# 🏃 Bewegung aktivieren
func _enable_player_movement():
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.set_can_move(true)
		print("🏃 Player movement re-enabled")
