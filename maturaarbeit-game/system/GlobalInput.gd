extends Node


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()


func toggle_fullscreen() -> void:
	var window := get_window()

	if window.mode == Window.MODE_FULLSCREEN:
		window.mode = Window.MODE_WINDOWED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		print("[system/GlobalInput] toggle_fullscreen = WINDOWED")
	else:
		window.mode = Window.MODE_FULLSCREEN
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		print("[system/GlobalInput] toggle_fullscreen = FULLSCREEN")
