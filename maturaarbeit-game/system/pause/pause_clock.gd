class_name PauseClock
extends RefCounted


# ==========================================
# STATE
# ==========================================

static var paused_at: int = -1
static var paused_duration: int = 0


# ==========================================
# GAME CLOCK
# ==========================================

static func begin_pause() -> void:
	if paused_at < 0:
		paused_at = Time.get_ticks_msec()


static func end_pause() -> void:
	if paused_at < 0:
		return

	paused_duration += Time.get_ticks_msec() - paused_at
	paused_at = -1


static func now_msec() -> int:
	var current := (
		paused_at
		if paused_at >= 0
		else Time.get_ticks_msec()
	)
	return current - paused_duration


# ==========================================
# PAUSABLE TIMERS
# ==========================================

static func timer(
	tree: SceneTree,
	duration: float,
	_process_always: bool = false,
	process_in_physics: bool = false,
	ignore_time_scale: bool = false
) -> SceneTreeTimer:
	return tree.create_timer(
		duration,
		false,
		process_in_physics,
		ignore_time_scale
	)


# ==========================================
# PAUSABLE FRAME WAITS
# ==========================================

static func next_frame(tree: SceneTree) -> void:
	await tree.process_frame

	while tree.paused:
		await tree.process_frame


static func next_physics(tree: SceneTree) -> void:
	await tree.physics_frame

	while tree.paused:
		await tree.physics_frame
