extends Node

const DIALOG_DATA_PATH := "res://data/dialogs.json"
const DIALOG_ONSCREEN_SCENE: PackedScene = preload("res://ui/DialogOnscreen.tscn")

var dialogs: Dictionary = {}
var active_onscreen = null
var dialog_open := false
var dialog_locked := false
var player_ref: Node = null

var current_dialog_id := ""
var current_dialog: Dictionary = {}

func _ready() -> void:
	_load_dialogs()

func _unhandled_input(event: InputEvent) -> void:
	if not dialog_open:
		return
	if event.is_action_pressed("dialog_advance"):
		if active_onscreen and is_instance_valid(active_onscreen):
			active_onscreen.handle_advance()
			get_viewport().set_input_as_handled()

func _load_dialogs() -> void:
	var file := FileAccess.open(DIALOG_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("DialogManager: dialogs.json konnte nicht geöffnet werden. Fehler: %s" % FileAccess.get_open_error())
		return

	var json_text := file.get_as_text()
	var parser := JSON.new()
	var error := parser.parse(json_text)
	if error != OK:
		push_error("DialogManager: JSON-Fehler in Zeile %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return

	if typeof(parser.data) != TYPE_DICTIONARY:
		push_error("DialogManager: Oberste Ebene von dialogs.json muss ein Dictionary/Object sein.")
		return

	dialogs = parser.data
	print("📗 DialogManager loaded ", dialogs.size(), " dialogs")

func get_dialog(dialog_id: String) -> Dictionary:
	if not dialogs.has(dialog_id):
		push_warning("DialogManager: Dialog '%s' nicht gefunden." % dialog_id)
		return {}

	if typeof(dialogs[dialog_id]) != TYPE_DICTIONARY:
		push_warning("DialogManager: Dialog '%s' hat kein gültiges Dictionary-Format." % dialog_id)
		return {}

	var dialog: Dictionary = dialogs[dialog_id]
	dialog = dialog.duplicate(true)
	dialog["id"] = dialog_id
	return dialog

func show_dialog(dialog_id: String) -> void:
	if dialog_open or dialog_locked:
		return

	var dialog := get_dialog(dialog_id)
	if dialog.is_empty():
		return

	active_onscreen = DIALOG_ONSCREEN_SCENE.instantiate()
	if active_onscreen == null:
		push_error("DialogManager: DialogOnscreen konnte nicht instanziert werden.")
		return

	var main := get_tree().current_scene
	if main == null:
		push_error("DialogManager: Keine aktive Main-Szene gefunden.")
		active_onscreen.queue_free()
		active_onscreen = null
		return

	var ui_layer := main.get_node_or_null("UI")
	if ui_layer == null:
		ui_layer = main
	ui_layer.add_child(active_onscreen)

	active_onscreen.connect("advance_requested", _on_advance_requested)
	dialog_open = true
	_disable_player_movement()
	_display_dialog(dialog_id, dialog)

func _display_dialog(dialog_id: String, dialog: Dictionary) -> void:
	current_dialog_id = dialog_id
	current_dialog = dialog
	active_onscreen.display_dialog(dialog)
	print("💬 Showing dialog: ", dialog_id)

func _on_advance_requested() -> void:
	if not dialog_open:
		return

	var next_value: Variant = current_dialog.get("next", null)
	if next_value == null:
		close_dialog()
		return

	var next_id := str(next_value)
	if next_id.is_empty() or next_id.to_lower() == "none":
		close_dialog()
		return

	var next_dialog := get_dialog(next_id)
	if next_dialog.is_empty():
		push_warning("DialogManager: Dialog wird beendet, weil '%s' fehlt." % next_id)
		close_dialog()
		return

	_display_dialog(next_id, next_dialog)

func close_dialog() -> void:
	if active_onscreen and is_instance_valid(active_onscreen):
		active_onscreen.queue_free()
	active_onscreen = null

	dialog_open = false
	current_dialog_id = ""
	current_dialog.clear()
	_enable_player_movement()

	# Verhindert, dass derselbe Tastendruck den Dialog sofort erneut startet.
	dialog_locked = true
	await get_tree().create_timer(0.2).timeout
	dialog_locked = false

func _disable_player_movement() -> void:
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.set_can_move(false)

func _enable_player_movement() -> void:
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.set_can_move(true)
