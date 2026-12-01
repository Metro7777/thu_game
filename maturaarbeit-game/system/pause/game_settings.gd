
class_name GameSettings
extends Node


# ==========================================
# CONFIGURATION
# ==========================================

const SAVE_PATH := "user://settings.cfg"

const AUDIO_BUSES := [
	"Master",
	"Music",
	"SFX",
	"Dialogue"
]

const ACTION_LABELS := {
	"move_up": "Hoch",
	"move_down": "Runter",
	"move_left": "Links",
	"move_right": "Rechts",
	"interact": "Interagieren",
	"dialog_advance": "Dialog weiter",
	"toggle_fullscreen": "Vollbild",
	"pause_menu": "Pausemenü"
}


# ==========================================
# STATE
# ==========================================

var volumes: Array[int] = [
	100, 100, 100, 100
]

var bindings: Dictionary = {}
var default_bindings: Dictionary = {}
var extra_events: Dictionary = {}

var fullscreen := true
var vsync := true


# ==========================================
# INITIALIZATION
# ==========================================

func initialize() -> void:
	_setup_audio_buses()
	_setup_input_actions()

	default_bindings = bindings.duplicate(true)

	load_settings()
	apply_settings()


# ==========================================
# AUDIO
# ==========================================

func _setup_audio_buses() -> void:
	for bus_name in AUDIO_BUSES:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue

		AudioServer.add_bus()

		var index := AudioServer.bus_count - 1

		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")

	get_tree().node_added.connect(_route_audio_node)


func _route_audio_node(node: Node) -> void:
	if (
		node is AudioStreamPlayer
		or node is AudioStreamPlayer2D
		or node is AudioStreamPlayer3D
	):
		if String(node.get("bus")) == "Master":
			node.set("bus", &"SFX")


func set_volume(index: int, value: int) -> void:
	volumes[index] = clampi(value, 0, 100)

	_apply_volume(index)
	save_settings()


func _apply_volume(index: int) -> void:
	var bus_index := AudioServer.get_bus_index(
		AUDIO_BUSES[index]
	)

	if bus_index < 0:
		return

	var linear := float(volumes[index]) / 100.0

	AudioServer.set_bus_mute(
		bus_index,
		linear <= 0.0
	)

	AudioServer.set_bus_volume_db(
		bus_index,
		linear_to_db(maxf(linear, 0.0001))
	)


# ==========================================
# GRAPHICS
# ==========================================

func toggle_fullscreen() -> void:
	fullscreen = (
		get_window().mode != Window.MODE_FULLSCREEN
	)

	_apply_graphics()
	save_settings()


func toggle_vsync() -> void:
	vsync = not vsync

	_apply_graphics()
	save_settings()


func _apply_graphics() -> void:
	get_window().mode = (
		Window.MODE_FULLSCREEN
		if fullscreen
		else Window.MODE_WINDOWED
	)

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED
		if vsync
		else DisplayServer.VSYNC_DISABLED
	)

	Input.mouse_mode = (
		Input.MOUSE_MODE_HIDDEN
		if fullscreen
		else Input.MOUSE_MODE_VISIBLE
	)


# ==========================================
# INPUT INITIALIZATION
# ==========================================

func _setup_input_actions() -> void:
	if not InputMap.has_action("pause_menu"):
		InputMap.add_action("pause_menu")

	var escape_event := InputEventKey.new()
	escape_event.physical_keycode = KEY_ESCAPE

	InputMap.action_add_event(
		"pause_menu",
		escape_event
	)

	for action in ACTION_LABELS:
		var keys: Array[int] = [0, 0]
		var extras: Array[InputEvent] = []
		var slot := 0

		for event in InputMap.action_get_events(action):
			if event is InputEventKey and slot < 2:
				var code: int = event.physical_keycode

				if code == 0:
					code = event.keycode

				keys[slot] = code
				slot += 1
			else:
				extras.append(event)

		bindings[action] = keys
		extra_events[action] = extras

	bindings["pause_menu"][0] = KEY_ESCAPE


# ==========================================
# INPUT REMAPPING
# ==========================================

func get_binding_name(
	action: String,
	slot: int
) -> String:
	var code: int = bindings[action][slot]

	if code == 0:
		return "-"

	return OS.get_keycode_string(
		DisplayServer.keyboard_get_keycode_from_physical(code)
	)


func set_binding(
	action: String,
	slot: int,
	code: int
) -> String:
	if action == "pause_menu" and slot == 0:
		return "ESC ist fest definiert."

	if code == KEY_ESCAPE:
		return "ESC bleibt für das Pausemenü reserviert."

	if code == 0 and slot == 0:
		return "Die primäre Taste ist erforderlich."

	if code != 0:
		if bindings[action][1 - slot] == code:
			return "Diese Taste ist bereits zugewiesen."

		for other in bindings:
			if other == action:
				continue

			# Interaktion und Dialog dürfen wie bisher
			# dieselben Tasten verwenden.

			var shared: bool = (
				action in ["interact", "dialog_advance"]
				and other in ["interact", "dialog_advance"]
			)


			if shared:
				continue

			if code in bindings[other]:
				return "Taste bereits belegt."

			for event in extra_events[other]:
				if event is InputEventKey:
					var extra_code: int = (
						event.physical_keycode
						if event.physical_keycode != 0
						else event.keycode
					)

					if code == extra_code:
						return "Taste bereits belegt."

	bindings[action][slot] = code

	_apply_binding(action)
	save_settings()

	return ""


func _apply_binding(action: String) -> void:
	InputMap.action_erase_events(action)

	for code in bindings[action]:
		if int(code) == 0:
			continue

		var event := InputEventKey.new()
		event.physical_keycode = int(code) as Key

		InputMap.action_add_event(action, event)

	# Weitere bestehende Bindings erhalten,
	# insbesondere Space beim Dialog.

	for event in extra_events[action]:
		InputMap.action_add_event(action, event)


func reset_controls() -> void:
	bindings = default_bindings.duplicate(true)

	for action in bindings:
		_apply_binding(action)

	save_settings()


# ==========================================
# PERSISTENCE
# ==========================================

func save_settings() -> void:
	var config := ConfigFile.new()

	for i in range(AUDIO_BUSES.size()):
		config.set_value(
			"audio",
			AUDIO_BUSES[i],
			volumes[i]
		)

	config.set_value("graphics", "fullscreen", fullscreen)
	config.set_value("graphics", "vsync", vsync)

	for action in bindings:
		config.set_value(
			"controls",
			action,
			bindings[action]
		)

	config.save(SAVE_PATH)


func load_settings() -> void:
	var config := ConfigFile.new()

	if config.load(SAVE_PATH) != OK:
		return

	for i in range(AUDIO_BUSES.size()):
		volumes[i] = clampi(
			int(config.get_value(
				"audio",
				AUDIO_BUSES[i],
				100
			)),
			0,
			100
		)

	fullscreen = bool(config.get_value(
		"graphics", "fullscreen", true
	))

	vsync = bool(config.get_value(
		"graphics", "vsync", true
	))

	for action in bindings:
		var saved: Variant = config.get_value(
			"controls",
			action,
			bindings[action]
		)

		if saved is Array and saved.size() == 2:
			bindings[action] = [
				int(saved[0]),
				int(saved[1])
			]

	bindings["pause_menu"][0] = KEY_ESCAPE


func apply_settings() -> void:
	for i in range(AUDIO_BUSES.size()):
		_apply_volume(i)

	for action in bindings:
		_apply_binding(action)

	_apply_graphics()
