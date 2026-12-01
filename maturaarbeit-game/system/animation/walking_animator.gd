class_name WalkingAnimator
extends Sprite2D

const WALK_CYCLE := [0, 1, 2, 1]

@export_group("Animation")
@export var track_self := false

@export_range(1.0, 24.0, 0.5)
var walk_fps := 8.0

@export var use_actor_facing := false
@export var idle_grace := 0.05
@export var teleport_distance := 48.0

@onready var actor: Node2D = (
	self if track_self
	else get_parent() as Node2D
)

var last_position := Vector2.ZERO

var visual_direction := Vector2i.DOWN
var last_actor_facing := Vector2i.DOWN

var walk_phase := 0
var animation_time := 0.0
var idle_time := 0.0

var walking := false


func _ready() -> void:
	if actor == null:
		set_physics_process(false)
		return

	# Nach Ari und dem PartyController aktualisieren.
	process_physics_priority = 100

	hframes = 3
	vframes = 4

	last_position = actor.global_position

	if use_actor_facing:
		last_actor_facing = _read_actor_facing()
		visual_direction = last_actor_facing

	_show_idle()


func _physics_process(delta: float) -> void:
	var current_position := actor.global_position

	var motion := current_position - last_position

	last_position = current_position

	var facing_changed := false

	if use_actor_facing:
		var actor_facing := _read_actor_facing()

		if actor_facing != last_actor_facing:
			visual_direction = actor_facing
			facing_changed = true

		last_actor_facing = actor_facing

	var follow_input_facing := false

	if use_actor_facing:
		if actor.is_in_group("player"):
			var locks: Dictionary = actor.get(
				"movement_locks"
			)

			follow_input_facing = locks.is_empty()

	if follow_input_facing:
		visual_direction = last_actor_facing
	# Teleportationen nicht als Schritte animieren.
	if motion.length() >= teleport_distance:
		_reset_walk()
		_show_idle()
		return

	if motion.length_squared() > 0.01:
		idle_time = 0.0

		if not facing_changed and not follow_input_facing:
			visual_direction = _direction_from_motion(
				motion
			)

		if not walking:
			walking = true
			walk_phase = 0
			animation_time = 0.0

		else:
			animation_time += delta

			var frame_duration := 1.0 / walk_fps

			while animation_time >= frame_duration:
				animation_time -= frame_duration

				walk_phase = (
					(walk_phase + 1)
					% WALK_CYCLE.size()
				)

		_show_walk()

	else:
		idle_time += delta

		if idle_time >= idle_grace:
			_reset_walk()
			_show_idle()


func _read_actor_facing() -> Vector2i:
	var direction: Variant = actor.get(
		"facing_direction"
	)

	if direction is Vector2i:
		if direction != Vector2i.ZERO:
			return direction

	return visual_direction


func _direction_from_motion(
	motion: Vector2
) -> Vector2i:
	var horizontal := absf(motion.x)
	var vertical := absf(motion.y)

	var x := int(signf(motion.x))
	var y := int(signf(motion.y))

	# Bei diagonaler Bewegung die bisherige
	# Blickrichtung möglichst beibehalten.
	if horizontal > 0.1 and vertical > 0.1:
		if visual_direction == Vector2i(x, 0):
			return visual_direction

		if visual_direction == Vector2i(0, y):
			return visual_direction

	if horizontal >= vertical:
		return Vector2i(x, 0)

	return Vector2i(0, y)

# ==========================================
# MANUAL FACING
# ==========================================

func face_world_point(target: Vector2) -> void:
	if not is_instance_valid(actor):
		return

	var direction := target - actor.global_position

	if direction.length_squared() < 0.01:
		return

	if absf(direction.x) > absf(direction.y):
		visual_direction = Vector2i(
			int(signf(direction.x)), 0
		)
	else:
		visual_direction = Vector2i(
			0, int(signf(direction.y))
		)

	if use_actor_facing:
		actor.set("facing_direction", visual_direction)
		last_actor_facing = visual_direction

	last_position = actor.global_position

	_reset_walk()
	_show_idle()


static func face_actor(
	npc: Node2D,
	target: Vector2
) -> void:
	if not is_instance_valid(npc):
		return

	var animator := npc as WalkingAnimator

	if animator == null:
		animator = (
			npc.get_node_or_null("Sprite2D")
			as WalkingAnimator
		)

	if animator != null:
		animator.face_world_point(target)

func _get_direction_row() -> int:
	match visual_direction:
		Vector2i.DOWN:
			return 0

		Vector2i.LEFT:
			return 1

		Vector2i.RIGHT:
			return 2

		Vector2i.UP:
			return 3

	return 0


func _show_idle() -> void:
	if hframes != 3 or vframes != 4:
		return
	frame = _get_direction_row() * 3 + 1


func _show_walk() -> void:
	if hframes != 3 or vframes != 4:
		return
	frame = (
		_get_direction_row() * 3
		+ int(WALK_CYCLE[walk_phase])
	)


func _reset_walk() -> void:
	walking = false
	walk_phase = 0
	animation_time = 0.0
