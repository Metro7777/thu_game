extends Node2D

@export var zone_size := Vector2(640, 480)

@export var drop_count: int = 560

@export var min_speed := 220.0
@export var max_speed := 380.0

@export var wind := -65.0

@export var min_length: int = 5
@export var max_length: int = 12

@export var rain_color := Color(
	0.68, 0.72, 0.91, 0.35
)

@export_group("Dynamic Weather")

@export var min_intensity := 0.25
@export var max_intensity := 1.0
@export var dynamic_weather_enabled := true
@export var min_weather_interval := 4.0
@export var max_weather_interval := 7.0

@export var weather_transition_time := 2.5

var rain_intensity := 0.65
var weather_timer := 0.0
var weather_tween: Tween

var ari: CharacterBody2D

var drops: PackedVector2Array
var speeds: PackedFloat32Array
var lengths: PackedInt32Array
var brightness: PackedFloat32Array

var initialized := false


func _ready() -> void:
	z_index = 40

	ari = get_tree().get_first_node_in_group(
		"player"
	) as CharacterBody2D

	drops.resize(drop_count)
	speeds.resize(drop_count)
	lengths.resize(drop_count)
	brightness.resize(drop_count)
	weather_timer = randf_range(
		min_weather_interval,
		max_weather_interval
	)


func _initialize_drops() -> void:
	var center := ari.global_position
	global_position = center.round()
	var half := zone_size / 2.0

	for i in range(drop_count):
		drops[i] = center + Vector2(
			randf_range(-half.x, half.x),
			randf_range(-half.y, half.y)
		)

		speeds[i] = randf_range(
			min_speed,
			max_speed
		)

		lengths[i] = randi_range(
			min_length,
			max_length
		)

		brightness[i] = randf_range(0.4, 1.0)

	initialized = true


func _process(delta: float) -> void:
	_update_weather(delta)
	if not is_instance_valid(ari):
		return

	if not initialized:
		_initialize_drops()

	# Spawnzone folgt Ari.
	var center := ari.global_position
	var half := zone_size / 2.0

	var left := center.x - half.x
	var right := center.x + half.x

	var top := center.y - half.y
	var bottom := center.y + half.y

	for i in range(drops.size()):
		var point := drops[i]

		# Regentropfen bewegen sich unabhängig
		# von Ari in Weltkoordinaten.
		point.x += wind * delta
		point.y += speeds[i] * delta

		# Ausserhalb der Regenzone wiederverwenden.
		point.x = wrapf(point.x, left, right)
		point.y = wrapf(point.y, top, bottom)

		drops[i] = point

	queue_redraw()

func fade_rain_to(
	target: float,
	duration: float
) -> void:
	dynamic_weather_enabled = false

	if weather_tween != null:
		weather_tween.kill()

	target = clampf(target, 0.0, 1.0)

	if duration <= 0.0:
		rain_intensity = target
		queue_redraw()
		return

	weather_tween = create_tween()

	weather_tween.tween_property(
		self,
		"rain_intensity",
		target,
		duration
	).set_trans(
		Tween.TRANS_LINEAR
	)


func _update_weather(delta: float) -> void:
	if not dynamic_weather_enabled:
		return
	weather_timer -= delta

	if weather_timer > 0.0:
		return

	weather_timer = randf_range(
		min_weather_interval,
		max_weather_interval
	)

	var target := randf_range(
		min_intensity,
		max_intensity
	)

	if weather_tween != null:
		weather_tween.kill()

	weather_tween = create_tween()

	weather_tween.tween_property(
		self,
		"rain_intensity",
		target,
		weather_transition_time
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_IN_OUT
	)

func _draw() -> void:
	if not initialized:
		return

	for i in range(drops.size()):
		var point := to_local(drops[i]).round()

		var color := rain_color
		color.a *= brightness[i]
		var particle_rank := float(i) / float(drops.size())

		var visibility := clampf(
			(rain_intensity * 1.15 - particle_rank) / 0.15,
			0.0,
			1.0
		)

		if visibility <= 0.0:
			continue

		color.a *= visibility

		for pixel in range(lengths[i]):
			var offset := Vector2(
				roundf(
					float(pixel) * wind / speeds[i]
				),
				float(pixel)
			)

			draw_rect(
				Rect2(
					point + offset,
					Vector2.ONE
				),
				color
			)
