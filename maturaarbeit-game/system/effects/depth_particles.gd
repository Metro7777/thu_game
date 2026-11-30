class_name DepthParticles
extends Node2D


# ==========================================
# CONFIGURATION
# ==========================================

const SCREEN_SIZE := Vector2(320, 240)
const PARTICLE_COUNT := 84

const PALETTE: Array[Color] = [
	Color("#222222"),
	Color("#292735"),
	Color("#191827"),
	Color("#302C43"),
	Color("#25252B"),
	Color("#17171D")
]


# ==========================================
# STATE
# ==========================================

# -1 = upwards, 1 = downwards.
var direction := -1.0
var edge_y := 0.0
var particle_strength := 1.0
var draw_background := true

var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var elapsed := 0.0


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	for i in range(PARTICLE_COUNT):
		particles.append({
			"position": Vector2(
				rng.randf_range(0.0, SCREEN_SIZE.x),
				rng.randf_range(0.0, SCREEN_SIZE.y)
			),
			"size": rng.randi_range(1, 4),
			"speed": rng.randf_range(8.0, 36.0),
			"phase": rng.randf_range(0.0, TAU),
			"color": PALETTE[rng.randi_range(0, PALETTE.size() - 1)],
			"opacity": rng.randf_range(0.4, 0.85)
		})

	queue_redraw()


# ==========================================
# PARTICLE MOVEMENT
# ==========================================

func _process(delta: float) -> void:
	elapsed += delta

	for particle in particles:
		var point: Vector2 = particle["position"]

		point.y += direction * float(particle["speed"]) * delta
		point.x += sin(elapsed + float(particle["phase"])) * 4.0 * delta

		point.x = fposmod(point.x, SCREEN_SIZE.x)
		point.y = fposmod(point.y, SCREEN_SIZE.y)
		particle["position"] = point

	queue_redraw()


# ==========================================
# DRAWING
# ==========================================

func _draw() -> void:
	var edge := clampf(edge_y, 0.0, SCREEN_SIZE.y)

	if edge >= SCREEN_SIZE.y:
		return

	if draw_background:
		draw_rect(
			Rect2(0.0, edge, SCREEN_SIZE.x, SCREEN_SIZE.y - edge),
			Color.BLACK
		)

	if particle_strength <= 0.0:
		return

	for particle in particles:
		var point: Vector2 = particle["position"]

		if point.y < edge + 2.0:
			continue

		var edge_fade := smoothstep(0.0, 18.0, point.y - edge)
		var color: Color = particle["color"]

		color.a *= particle_strength * float(particle["opacity"]) * edge_fade

		var pixel_size := float(particle["size"])
		point = point.round()

		if pixel_size >= 3.0:
			# Pixel-rounded silhouette without overlapping translucent fills.
			draw_rect(
				Rect2(point + Vector2(1, 0), Vector2(pixel_size - 2.0, 1.0)),
				color
			)
			draw_rect(
				Rect2(point + Vector2(0, 1), Vector2(pixel_size, pixel_size - 2.0)),
				color
			)
			draw_rect(
				Rect2(
					point + Vector2(1, pixel_size - 1.0),
					Vector2(pixel_size - 2.0, 1.0)
				),
				color
			)
		else:
			draw_rect(Rect2(point, Vector2.ONE * pixel_size), color)
