
# Hey! Pick up the call - It's YOUR MOMMA

extends RefCounted

const HEAD = preload("res://textures/battle_sprites/Mother/momma_head.png")
const ARMS = preload("res://textures/battle_sprites/Mother/momma_arms.png")
const UPBODY = preload("res://textures/battle_sprites/Mother/momma_upbody.png")
const LOWBODY = preload("res://textures/battle_sprites/Mother/momma_lowbody.png")

const BREATH_DURATION: float = 3.0
const BREATH_HEIGHT: float = 2.0
const FOLLOW_DELAY: float = 0.5
const SPRITE_SCALE: float = 1.0


static func _breath(time: float) -> float:
	var progress := maxf(0.0, time)
	var angle := progress / BREATH_DURATION * TAU

	return roundf(
		(1.0 - cos(angle)) * 0.5 * BREATH_HEIGHT
	)




static func draw(
	canvas: CanvasItem,
	center: Vector2,
	time: float,
	shake: Vector2 = Vector2.ZERO
) -> void:

	var sprite_size := UPBODY.get_size() * SPRITE_SCALE
	var origin := (center - sprite_size / 2.0 + shake).round()

	var body_offset := Vector2(0.0, _breath(time))
	var delayed_offset := Vector2(0.0, _breath(time - FOLLOW_DELAY))

	# 1. Arme (hinten)
	canvas.draw_texture_rect(
		ARMS,
		Rect2(origin + delayed_offset, sprite_size),
		false
	)

	# 2. Kopf
	canvas.draw_texture_rect(
		HEAD,
		Rect2(origin + delayed_offset, sprite_size),
		false
	)

	# 3. Oberkörper
	canvas.draw_texture_rect(
		UPBODY,
		Rect2(origin + body_offset, sprite_size),
		false
	)

	# 4. Unterkörper (vorne)
	canvas.draw_texture_rect(
		LOWBODY,
		Rect2(origin, sprite_size),
		false
	)
