class_name StageController
extends Node

signal stage_changed(
	previous_stage: int,
	new_stage: int
)

@export_range(1, 32, 1) var stage_count: int = 4

# 0 = inaktiv
# 1 bis stage_count = aktive Stufen
var current_stage: int = 0


func start_stage_flow() -> void:
	if current_stage != 0:
		push_warning(
			"[STAGE] Cannot start: already active."
		)
		return

	_change_stage(1)


func advance_stage(expected_stage: int) -> void:
	if current_stage != expected_stage:
		push_warning(
			"[STAGE] Cannot advance. Expected %d, current %d."
			% [expected_stage, current_stage]
		)
		return

	if current_stage >= stage_count:
		push_warning(
			"[STAGE] Already at final stage."
		)
		return

	_change_stage(current_stage + 1)


func reset_stages() -> void:
	_change_stage(0)


func is_stage_active(stage: int) -> bool:
	return current_stage == stage


func _change_stage(new_stage: int) -> void:
	if new_stage < 0 or new_stage > stage_count:
		push_error(
			"[STAGE] Invalid stage: %d"
			% new_stage
		)
		return

	if current_stage == new_stage:
		return

	var previous_stage := current_stage

	current_stage = new_stage

	print(
		"[STAGE] %s: %d -> %d"
		% [get_parent().name, previous_stage, new_stage]
	)

	stage_changed.emit(
		previous_stage,
		new_stage
	)
	

func dev_jump_to_stage(target_stage: int) -> void:
	if not GameConfig.dev_mode:
		return

	if current_stage != 0:
		push_warning(
			"[STAGE DEV] Stage flow already active."
		)
		return

	_change_stage(target_stage)
