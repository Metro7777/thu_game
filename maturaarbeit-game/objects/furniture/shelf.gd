
extends StaticBody2D


# ==========================================
# TEXTURES
# ==========================================

const EMPTY_TEXTURE := preload(
	"res://textures/objects/furniture/shopping_empty.png"
)

const FULL_TEXTURE := preload(
	"res://textures/objects/furniture/shopping_coral.png"
)


# ==========================================
# CONFIGURATION
# ==========================================

@export_group("Stock")

@export_enum("Auto", "Empty", "Full")
var stock_mode: int = 0

@export_range(0, 100, 1)
var full_shelf_chance: int = 65


@export_group("Occlusion")

@export_range(0.0, 1.0, 0.05)
var hidden_alpha: float = 0.4

@export var fade_duration: float = 0.2


# ==========================================
# REFERENCES
# ==========================================

@onready var sprite: Sprite2D = $Sprite2D

@onready var occlusion_area: Area2D = (
	$OcclusionArea
)


# ==========================================
# STATE
# ==========================================

var fade_tween: Tween


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	_setup_stock()

	occlusion_area.body_entered.connect(
		_on_body_entered
	)

	occlusion_area.body_exited.connect(
		_on_body_exited
	)


# ==========================================
# STOCK GENERATION
# ==========================================

func _setup_stock() -> void:
	match stock_mode:
		1:
			sprite.texture = EMPTY_TEXTURE

		2:
			sprite.texture = FULL_TEXTURE

		_:
			var stock_value := posmod(
				hash(String(name)),
				100
			)

			sprite.texture = (
				FULL_TEXTURE
				if stock_value < full_shelf_chance
				else EMPTY_TEXTURE
			)


# ==========================================
# OCCLUSION
# ==========================================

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
