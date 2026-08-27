extends Node2D

@onready var ari := $CurrentScene/Ari
@onready var spawn := $AriSpawn
@onready var current_scene := $CurrentScene

var current_level_name := ""

func _ready():
	await get_tree().process_frame

	if ari and spawn:
		ari.global_position = spawn.global_position
		DialogManager.player_ref = ari

	print("🎮 Game ready — press [1] for Prototype or [2] for Kindergarten")

func _process(_delta):
	if Input.is_action_just_pressed("ui_1"):
		_load_level("res://levels/prototype.tscn", "prototype")
	elif Input.is_action_just_pressed("ui_2"):
		_load_level("res://levels/kindergarten.tscn", "kindergarten")

func _load_level(path: String, level_name: String):
	# 🔒 Wenn bereits dieses Level aktiv ist → abbrechen
	if level_name == current_level_name:
		print("⚠️ Level", level_name, "ist bereits aktiv — kein Reload.")
		return

	# 🧹 Aktuelles Level komplett leeren (aber Ari bleibt)
	for child in current_scene.get_children():
		if child != ari:
			child.queue_free()
	await get_tree().process_frame
	print("🧹 Alte Levelobjekte gelöscht")

	# 🧩 Neues Level laden
	var new_scene = load(path).instantiate()
	add_child(new_scene)
	print("🗺️ Neues Level geladen:", path)

	# 👶 Kinder in CurrentScene verschieben
	for child in new_scene.get_children():
		new_scene.remove_child(child)
		current_scene.add_child(child)

	new_scene.queue_free()
	current_level_name = level_name
	print("📦 Level-Inhalt verschoben → CurrentScene")

	# 📍 Ari neu positionieren (Spawn reset)
	if spawn:
		ari.global_position = spawn.global_position
		print("📍 Ari repositioned at spawn")
