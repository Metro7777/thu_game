
extends CanvasLayer


# ==========================================
# CONFIGURATION
# ==========================================

const MENU_FONT := preload(
	"res://fonts/8bitoperator_jve.ttf"
)

const SELECTED_COLOR := Color("#A19AE9")
const NORMAL_COLOR := Color.WHITE

const AUDIO_LABELS := [
	"Gesamtlautstärke",
	"Musiklautstärke",
	"Soundlautstärke",
	"Dialoglautstärke"
]


# ==========================================
# STATE
# ==========================================

var settings := GameSettings.new()
var recovery := PlayerRecovery.new()

var opened := false
var ui_sound_player: AudioStreamPlayer
var page := "pause"
var selected := 0
var selected_slot := 0

var capture_action := ""
var status_text := ""

var why_index := 0

var menu: VBoxContainer
var rows: Array[Label] = []
var entries: Array[String] = []


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 500

	add_child(settings)
	settings.initialize()
	_setup_ui_audio()


	recovery.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(recovery)

	recovery.finished.connect(
		_on_recovery_finished
	)

	_build_ui()
	hide()


func _build_ui() -> void:
	var overlay := ColorRect.new()

	overlay.color = Color(0.015, 0.015, 0.04, 0.82)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	add_child(overlay)

	overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	menu = VBoxContainer.new()

	menu.position = Vector2(16, 12)
	menu.size = Vector2(288, 216)

	menu.add_theme_constant_override(
		"separation", 3
	)

	add_child(menu)


# ==========================================
# UI AUDIO
# ==========================================

func _setup_ui_audio() -> void:
	ui_sound_player = AudioStreamPlayer.new()

	ui_sound_player.name = "UISoundPlayer"
	ui_sound_player.bus = &"SFX"
	ui_sound_player.volume_db = -16.0

	ui_sound_player.stream = BlipSound.create(
		1250.0,
		0.045
	)

	add_child(ui_sound_player)


func play_ui_blip() -> void:
	if not is_instance_valid(ui_sound_player):
		return

	ui_sound_player.play()

# ==========================================
# PAUSE MANAGEMENT
# ==========================================

func open_menu() -> void:
	if opened:
		return

	opened = true

	PauseClock.begin_pause()
	get_tree().paused = true

	_open_page("pause")

	show()


func close_menu() -> void:
	if not opened:
		return

	opened = false
	capture_action = ""

	hide()

	PauseClock.end_pause()
	get_tree().paused = false


func _open_page(new_page: String) -> void:
	play_ui_blip()
	page = new_page

	selected = 0
	selected_slot = 0
	status_text = ""
	capture_action = ""

	_render()


# ==========================================
# INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if get_tree().get_first_node_in_group("finale_cover_preview") != null:
		return

	if not event is InputEventKey:
		return

	var key := event as InputEventKey

	if not key.pressed or key.echo:
		return

	var code: int = key.physical_keycode

	if code == 0:
		code = key.keycode

	# ESC kann niemals umbelegt werden.

	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()

		if not capture_action.is_empty():
			capture_action = ""
			status_text = ""
			_render()
			return

		_handle_back()
		return

	if not opened:
		if event.is_action_pressed("pause_menu"):
			get_viewport().set_input_as_handled()
			open_menu()

		return

	get_viewport().set_input_as_handled()

	# ---------- KEY CAPTURE ----------

	if not capture_action.is_empty():
		if code == KEY_BACKSPACE and selected_slot == 1:
			code = 0

		status_text = settings.set_binding(
			capture_action,
			selected_slot,
			code
		)

		capture_action = ""
		_render()
		return

	# Sekundäre Pause-Taste.

	if event.is_action_pressed("pause_menu"):
		_handle_back()
		return

	# ---------- MENU NAVIGATION ----------

	if (
		code == KEY_UP
		or event.is_action_pressed("move_up")
	):
		_move_selection(-1)

	elif (
		code == KEY_DOWN
		or event.is_action_pressed("move_down")
	):
		_move_selection(1)

	elif (
		code == KEY_LEFT
		or event.is_action_pressed("move_left")
	):
		_adjust(-1)

	elif (
		code == KEY_RIGHT
		or event.is_action_pressed("move_right")
	):
		_adjust(1)

	elif (
		code == KEY_ENTER
		or event.is_action_pressed("interact")
		or event.is_action_pressed("dialog_advance")
	):
		_confirm()


func _handle_back() -> void:
	if not opened:
		open_menu()

	elif page == "pause":
		close_menu()

	else:
		_open_page("pause")


func _move_selection(direction: int) -> void:
	if entries.is_empty():
		return

	var previous := selected

	selected = posmod(
		selected + direction,
		entries.size()
	)

	# Preserve help/status when the selection cannot move.
	if selected == previous:
		return

	play_ui_blip()
	status_text = ""
	_render()


# ==========================================
# MENU ACTIONS
# ==========================================

func _confirm() -> void:
	match page:

		"pause":
			match selected:
				0:
					close_menu()

				1:
					_open_page("settings")

				2:
					close_menu()
					recovery.request_check()

				3:
					_open_page("quit")

		"settings":
			match selected:
				0:
					_open_page("graphics")

				1:
					_open_page("audio")

				2:
					_open_page("controls")

				3:
					_open_page("pause")

		"graphics":
			match selected:
				0:
					settings.toggle_fullscreen()

				1:
					settings.toggle_vsync()

				2:
					_open_page("settings")
					return

			_render()

		"audio":
			if selected == 4:
				_open_page("settings")
			else:
				_adjust(1)

		"controls":
			var actions := (
				GameSettings.ACTION_LABELS.keys()
			)

			if selected < actions.size():
				capture_action = String(actions[selected])

				if (
					capture_action == "pause_menu"
					and selected_slot == 0
				):
					capture_action = ""
					status_text = "ESC ist fest definiert."

				else:
					status_text = "Neue Taste drücken..."

				_render()

			elif selected == actions.size():
				settings.reset_controls()
				status_text = "Standardsteuerung geladen."
				_render()

			else:
				_open_page("settings")

		"quit":
			match selected:
				0:
					get_tree().quit()

				1:
					why_index = 0
					_open_page("why")

				2:
					_open_page("pause")

		"why":
			why_index += 1

			if why_index >= (
				DialogueDatabase.PAUSE_QUIT_WHY.size()
			):
				_open_page("pause")
			else:
				_render()

		"help":
			_open_page("pause")


func _adjust(direction: int) -> void:
	match page:
		"audio":
			if selected < 4:
				settings.set_volume(
					selected,
					settings.volumes[selected] + direction * 5
				)

		"controls":
			if selected >= GameSettings.ACTION_LABELS.size():
				return

			selected_slot = clampi(
				selected_slot + direction,
				0,
				1
			)

		"graphics":
			if selected == 0:
				settings.toggle_fullscreen()

			elif selected == 1:
				settings.toggle_vsync()

	if _get_entries() != entries:
		play_ui_blip()

	_render()


# ==========================================
# MENU CONTENT
# ==========================================

func _get_entries() -> Array[String]:
	var result: Array[String] = []

	match page:
		"pause":
			result = [
				"FORTSETZEN",
				"EINSTELLUNGEN",
				"WAS SOLL ICH MACHEN?",
				"SPIEL VERLASSEN"
			]

		"settings":
			result = [
				"GRAFIK",
				"AUDIO",
				"STEUERUNG",
				"ZURÜCK"
			]

		"graphics":
			result = [
				"Vollbild: " + (
					"AN" if settings.fullscreen else "AUS"
				),
				"VSync: " + (
					"AN" if settings.vsync else "AUS"
				),
				"ZURÜCK"
			]

		"audio":
			for i in range(4):
				result.append(
					"%s: %d%%" % [
						AUDIO_LABELS[i],
						settings.volumes[i]
					]
				)

			result.append("ZURÜCK")

		"controls":
			var index := 0

			for action in GameSettings.ACTION_LABELS:
				var primary := settings.get_binding_name(
					action, 0
				)

				var secondary := settings.get_binding_name(
					action, 1
				)

				if index == selected:
					if selected_slot == 0:
						primary = "[" + primary + "]"
					else:
						secondary = "[" + secondary + "]"

				result.append(
					"%s: %s / %s" % [
						GameSettings.ACTION_LABELS[action],
						primary,
						secondary
					]
				)

				index += 1

			result.append("STANDARD WIEDERHERSTELLEN")
			result.append("ZURÜCK")

		"quit":
			result = [
				"Spiel verlassen",
				"Warum?",
				"Abbrechen"
			]

		"why":
			result = ["Weiter"]

		"help":
			result = ["ZURÜCK"]

	return result


# ==========================================
# RENDERING
# ==========================================

func _render() -> void:
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()

	rows.clear()
	entries = _get_entries()

	var heading := page.to_upper()

	match page:
		"pause":
			heading = "PAUSE"

		"settings":
			heading = "EINSTELLUNGEN"

		"graphics":
			heading = "GRAFIK"

		"controls":
			heading = "STEUERUNG"

		"quit":
			heading = "SPIEL VERLASSEN"

		"why":
			heading = "WARUM?"

		"help":
			heading = "HILFE"

	menu.add_theme_constant_override(
		"separation", 0 if page == "controls" else 3
	)
	menu.size = Vector2(288, 216)

	var title := _make_label(heading, 18 if page == "controls" else 20)
	menu.add_child(title)

	if page == "controls":
		_render_controls_table()
		return

	if page == "pause":
		var spacing := Control.new()

		spacing.custom_minimum_size = Vector2(
			0, 45
		)

		menu.add_child(spacing)


	if page == "quit":
		menu.add_child(_make_label(
			DialogueDatabase.PAUSE_QUIT_WARNING,
			12
		))

	elif page == "why":
		menu.add_child(_make_label(
			DialogueDatabase.PAUSE_QUIT_WHY[why_index],
			12
		))

	elif page == "help":
		_add_menu_spacer()

		menu.add_child(
			_make_label(
				status_text,
				DialogueWriter.FONT_SIZE
			)
		)

		_add_menu_spacer()

		var separator := HSeparator.new()

		separator.add_theme_constant_override(
			"separation", 8
		)

		menu.add_child(separator)



	var font_size := DialogueWriter.FONT_SIZE

	for i in range(entries.size()):
		_add_selection_label(i, font_size)


func _add_selection_label(index: int, font_size: int) -> void:
	var prefix := "> " if index == selected else "  "
	var label := _make_label(prefix + entries[index], font_size)

	label.add_theme_color_override(
		"font_color",
		SELECTED_COLOR if index == selected else NORMAL_COLOR
	)

	menu.add_child(label)
	rows.append(label)


func _render_controls_table() -> void:
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 4)
	table.add_theme_constant_override("v_separation", 0)
	menu.add_child(table)

	_add_control_cell(table, "Aktion", 128, true, false, true)
	_add_control_cell(table, "Primär", 76, false, false, true)
	_add_control_cell(table, "Sekundär", 76, false, false, true)

	var index := 0

	for action in GameSettings.ACTION_LABELS:
		var active := index == selected
		var action_text: String = GameSettings.ACTION_LABELS[action]
		var prefix := "> " if active else "  "

		_add_control_cell(
			table, prefix + action_text, 128, true, active
		)

		for slot in range(2):
			var key_name := settings.get_binding_name(action, slot)
			var active_cell := active and selected_slot == slot

			if active_cell:
				key_name = "[" + key_name + "]"

			_add_control_cell(
				table, key_name, 76, false, active_cell
			)

		index += 1

	var separator := HSeparator.new()
	separator.add_theme_constant_override("separation", 5)
	menu.add_child(separator)

	_add_selection_label(index, 14)
	_add_selection_label(index + 1, 14)

	var help := status_text
	if help.is_empty():
		help = "Beide Tasten gelten. Links/Rechts: Spalte wählen\nE/Enter: Ändern | Backspace: Sekundär löschen"

	var hint := _make_label(help, 10)
	menu.add_child(hint)


func _add_control_cell(
	table: GridContainer,
	value: String,
	cell_width: int,
	left_aligned: bool,
	active: bool,
	header: bool = false
) -> void:
	var label := _make_label(value, 14)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size.x = cell_width
	label.tooltip_text = value

	if left_aligned:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	label.add_theme_color_override(
		"font_color",
		SELECTED_COLOR if active else (
			Color("#BDBDBD") if header else NORMAL_COLOR
		)
	)

	table.add_child(label)


func _make_label(
	content: String,
	font_size: int
) -> Label:
	var label := Label.new()
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	label.add_theme_font_override(
		"font",
		MENU_FONT
	)

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	return label


func _add_menu_spacer() -> void:
	var spacing := Control.new()

	spacing.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL
	)

	menu.add_child(spacing)


# ==========================================
# RECOVERY CALLBACK
# ==========================================

func _on_recovery_finished(message: String) -> void:
	call_deferred("_show_recovery_result", message)


func _show_recovery_result(message: String) -> void:
	open_menu()

	page = "help"
	selected = 0
	status_text = message

	_render()
