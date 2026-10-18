extends Node2D

var hide_and_seek_active := false


func _ready() -> void:
	var main := get_tree().current_scene

	if main == null:
		return

	if main.has_signal("subscene_start_requested"):
		main.connect(
			"subscene_start_requested",
			Callable(self, "_on_subscene_start_requested")
		)


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	match subscene_id:
		"hide_and_seek":
			_start_hide_and_seek()


func _start_hide_and_seek() -> void:
	if hide_and_seek_active:
		return

	hide_and_seek_active = true

	print("[SCENE 1] Hide n Seek started!")
