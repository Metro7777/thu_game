extends Node


# ==========================================
# GLOBAL INPUT
# ==========================================

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()


# ==========================================
# DISPLAY
# ==========================================

func toggle_fullscreen() -> void:
	PauseMenu.settings.toggle_fullscreen()
