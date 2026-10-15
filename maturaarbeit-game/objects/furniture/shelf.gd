extends StaticBody2D

@export_range(0.0, 1.0, 0.05) var hidden_alpha: float = 0.4
@export var fade_duration: float = 0.2

@onready var sprite: Sprite2D = $Sprite2D
@onready var occlusion_area: Area2D = $OcclusionArea

var fade_tween: Tween


func _ready() -> void:
	occlusion_area.body_entered.connect(
		_on_body_entered
	)

	occlusion_area.body_exited.connect(
		_on_body_exited
	)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_fade_to(hidden_alpha)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_fade_to(1.0)


func _fade_to(target_alpha: float) -> void:
	if fade_tween != null:
		fade_tween.kill()

	fade_tween = create_tween()

	fade_tween.tween_property(
		sprite,
		"modulate:a",
		target_alpha,
		fade_duration
	)
