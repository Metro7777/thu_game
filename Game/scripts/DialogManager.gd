extends Node

const DIALOG_DATA_PATH := "res://data/dialogs.json"
const DIALOG_ONSCREEN_SCENE: PackedScene = preload("res://ui/DialogOnscreen.tscn")

var dialogs: Dictionary = {}
var active_onscreen: Control = null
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
		advance_active_dialog()
		get_viewport().set_input_as_handled()

func _load_dialogs() -> void:
	if not FileAccess.file_exists(DIALOG_DATA_PATH):
		push_error("DialogManager: dialogs.json fehlt unter %s" % DIALOG_DATA_PATH)
		return

	var file := FileAccess.open(DIALOG_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("DialogManager: dialogs.json konnte nicht geöffnet werden.")
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DialogManager: dialogs.json ist ungültig oder kein JSON-Object.")
		return

	dialogs = parsed
	print("📗 DialogManager: ", dialogs.size(), " Dialoge geladen")

func get_dialog(dialog_id: String) -> Dictionary:
	if not dialogs.has(dialog_id):
		push_warning("DialogManager: Dialog '%s' nicht gefunden." % dialog_id)
		return {}

	var value: Variant = dialogs[dialog_id]
	if typeof(value) != TYPE_DICTIONARY:
		push_warning("DialogManager: Dialog '%s' hat ein ungültiges Format." % dialog_id)
		return {}

	var dialog: Dictionary = value.duplicate(true)
	dialog["id"] = dialog_id
	return dialog

func show_dialog(dialog_id: String) -> void:
	if dialog_locked:
		return

	# Bewährtes Verhalten: Wenn schon ein Dialog offen ist, gilt der Input als Weiterklick.
	if dialog_open:
		advance_active_dialog()
		return

	var dialog := get_dialog(dialog_id)
	if dialog.is_empty():
		return

	var instance := DIALOG_ONSCREEN_SCENE.instantiate()
	if not instance is Control:
		push_error("DialogManager: DialogOnscreen.tscn hat keinen Control-Root.")
		if instance:
			instance.queue_free()
		return

	active_onscreen = instance as Control

	var main := get_tree().root.get_node_or_null("Main")
	if main == null:
		main = get_tree().current_scene
	if main == null:
		push_error("DialogManager: Main-Szene wurde nicht gefunden.")
		active_onscreen.queue_free()
		active_onscreen = null
		return

	var ui_layer := main.get_node_or_null("UI")
	if ui_layer == null:
		ui_layer = main
	ui_layer.add_child(active_onscreen)

	dialog_open = true
	_disable_player_movement()
	_display_dialog(dialog_id, dialog)

func _display_dialog(dialog_id: String, dialog: Dictionary) -> void:
	current_dialog_id = dialog_id
	current_dialog = dialog

	if active_onscreen == null or not is_instance_valid(active_onscreen):
		push_error("DialogManager: DialogOnscreen fehlt während eines offenen Dialogs.")
		close_dialog()
		return

	if not active_onscreen.has_method("show_dialog_data"):
		push_error("DialogManager: DialogOnscreen besitzt show_dialog_data() nicht.")
		close_dialog()
		return

	active_onscreen.call("show_dialog_data", dialog)
	print("💬 Dialog geöffnet: ", dialog_id)

func advance_active_dialog() -> void:
	if not dialog_open or active_onscreen == null or not is_instance_valid(active_onscreen):
		return

	# consume_advance() gibt false zurück, wenn nur der Typewriter übersprungen wurde.
	var should_advance := true
	if active_onscreen.has_method("consume_advance"):
		should_advance = bool(active_onscreen.call("consume_advance"))
	if not should_advance:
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
		push_warning("DialogManager: Folgedialog '%s' fehlt. Dialog wird beendet." % next_id)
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

	dialog_locked = true
	await get_tree().create_timer(0.2).timeout
	dialog_locked = false

func _disable_player_movement() -> void:
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.call("set_can_move", false)

func _enable_player_movement() -> void:
	if player_ref and player_ref.has_method("set_can_move"):
		player_ref.call("set_can_move", true)
