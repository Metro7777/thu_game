extends Node2D

var hide_and_seek_active := false
var main: Node = null


func _ready() -> void:
	main = get_tree().current_scene

	if main == null:
		return

	if not main.has_signal("subscene_start_requested"):
		return

	var callback := Callable(
		self,
		"_on_subscene_start_requested"
	)

	if not main.is_connected(
		"subscene_start_requested",
		callback
	):
		main.connect(
			"subscene_start_requested",
			callback
		)


func _exit_tree() -> void:
	if not is_instance_valid(main):
		return

	var callback := Callable(
		self,
		"_on_subscene_start_requested"
	)

	if main.is_connected(
		"subscene_start_requested",
		callback
	):
		main.disconnect(
			"subscene_start_requested",
			callback
		)


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	if not is_inside_tree():
		return

	match subscene_id:
		"hide_and_seek":
			_start_hide_and_seek()


func _start_hide_and_seek() -> void:
	print(
		"[DEBUG] Hide n Seek callback: ",
		get_path(),
		" | Instance ID: ",
		get_instance_id()
	)

	if hide_and_seek_active:
		return

	hide_and_seek_active = true

	print("[HIDE N SEEK] Started!")
