extends CharacterBody2D

@export var speed := 100.0
@export var wait_time := 1.0
@export var dialog_id := "A0010"

var path_points: Array[Vector2] = []
var current_target := 0
var waiting := false
var player_in_range := false
var paused_for_dialog := false

func _ready() -> void:
	var path_node = $Path2D
	var children = path_node.get_children()
	children.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for child in children:
		if child is Node2D:
			path_points.append(child.global_position)

	if path_points.size() > 0:
		position = path_points[0]
	else:
		push_warning("NPC: Keine Pfadpunkte gefunden.")

	$InteractionZone.body_entered.connect(_on_interaction_zone_body_entered)
	$InteractionZone.body_exited.connect(_on_interaction_zone_body_exited)

func _process(delta: float) -> void:
	if paused_for_dialog or waiting or path_points.is_empty():
		return

	var target := path_points[current_target]
	var dir := (target - position).normalized()
	position += dir * speed * delta

	if abs(dir.x) > 0.1:
		$Sprite2D.flip_h = dir.x < 0

	if position.distance_to(target) < 5.0:
		_next_point()

func _next_point() -> void:
	waiting = true
	await get_tree().create_timer(wait_time).timeout
	current_target = (current_target + 1) % path_points.size()
	waiting = false

func _on_interaction_zone_body_entered(body: Node) -> void:
	if body.name == "Ari":
		player_in_range = true

func _on_interaction_zone_body_exited(body: Node) -> void:
	if body.name == "Ari":
		player_in_range = false

func _physics_process(_delta: float) -> void:
	if not player_in_range:
		return
	if DialogManager.dialog_open or DialogManager.dialog_locked:
		return
	if not (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("dialog_advance")):
		return

	paused_for_dialog = true
	DialogManager.show_dialog(dialog_id)
	await _wait_for_dialog_end()
	paused_for_dialog = false

func _wait_for_dialog_end() -> void:
	while DialogManager.dialog_open:
		await get_tree().process_frame
