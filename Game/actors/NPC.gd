extends CharacterBody2D

@export var speed := 100.0
@export var wait_time := 1.0
@export var dialog_id := "A0010"  # Erste Slide-ID des NPC-Dialogs

var path_points: Array[Vector2] = []
var current_target := 0
var waiting := false
var player_in_range := false
var paused_for_dialog := false

func _ready():
	print("🤖 NPC ready, loading path...")
	
	# Pfadpunkte sortieren
	var path_node = $Path2D
	var children = path_node.get_children()
	children.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for child in children:
		if child is Node2D:
			path_points.append(child.global_position)
	
	if path_points.size() > 0:
		position = path_points[0]
		print("🗺️ Path points loaded:", path_points)
	else:
		push_warning("⚠️ Keine Pfadpunkte gefunden!")
	
	# --- Signals ---
	$InteractionZone.connect("body_entered", _on_InteractionZone_body_entered)
	$InteractionZone.connect("body_exited", _on_InteractionZone_body_exited)

func _process(delta):
	if paused_for_dialog or waiting or path_points.is_empty():
		return
	
	var target = path_points[current_target]
	var dir = (target - position).normalized()
	position += dir * speed * delta
	if abs(dir.x) > 0.1:
		$Sprite2D.flip_h = dir.x < 0
	if position.distance_to(target) < 5:
		_next_point()

func _next_point():
	waiting = true
	await get_tree().create_timer(wait_time).timeout
	current_target = (current_target + 1) % path_points.size()
	waiting = false

# --- Interaktion ---
func _on_InteractionZone_body_entered(body):
	if body.name == "Ari":
		player_in_range = true
		print("👋 Player entered NPC range")

func _on_InteractionZone_body_exited(body):
	if body.name == "Ari":
		player_in_range = false
		print("🚶 Player left NPC range")

func _physics_process(_delta):
	if not player_in_range:
		return
	
	if Input.is_action_just_pressed("interact"):
		# Wenn Dialog aktiv ist → leite Interaktion an Dialog weiter
		if DialogManager.dialog_open:
			print("🪴 Interact pressed — forwarding to active dialog")
			if DialogManager.active_box and DialogManager.active_box.has_method("on_player_interact"):
				DialogManager.active_box.on_player_interact()
			return
		
		# Wenn kein Dialog aktiv → neuen starten
		if not paused_for_dialog and not DialogManager.dialog_locked:
			print("💬 Player interacting with NPC")
			paused_for_dialog = true
			waiting = true
			speed = 0
			
			if DialogManager and DialogManager.has_method("show_dialog"):
				DialogManager.show_dialog(dialog_id)
			
			await _wait_for_dialog_end()
			
			print("🏃 NPC resumes path")
			paused_for_dialog = false
			waiting = false
			speed = 100.0

func _wait_for_dialog_end():
	while DialogManager.dialog_open:
		await get_tree().process_frame
