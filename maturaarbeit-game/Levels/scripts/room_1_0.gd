extends Node2D

const STAGE_ADDRESS := "stage:hide_and_seek"

const REQUIRED_HIDERS := 3

const HIDER_IDS := [
	"Hider1",
	"Hider2",
	"Hider3",
	"Hider4",
	"Hider5"
]

# Spaeter auf false setzen, wenn die
# Versteck-Objekte implementiert werden.
@export var auto_unlock_hiders := true

@onready var stage_controller: StageController = (
	$HideAndSeekStageController
)

@onready var rvlin_interaction: Interactable = (
	$Actors/Rvlin_seeker/InteractionArea
)

@onready var dialogue_box: DialogueBox = (
	get_tree().get_first_node_in_group("dialogue_box")
	as DialogueBox
)

@onready var choice_manager: ChoiceManager = (
	get_tree().get_first_node_in_group("choice_manager")
	as ChoiceManager
)

@onready var party_follow: PartyFollowController = (
	$PartyFollowController
)

@onready var stage_3_director: Stage3Director = (
	$Stage3Director
)


@onready var rvlin_search: RvlinSearchController = (
	$RvlinSearchController
)


@onready var stage_4_director: Stage4Director = (
	$Stage4Director
)


var reunion_wait_seconds := 4.0


var main: Node = null

var hider_interactions: Dictionary = {}
var found_hiders: Dictionary = {}


# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	main = get_tree().current_scene

	rvlin_interaction.set_interaction_enabled(false)
	
	
	rvlin_search.reunion_ready.connect(
		_on_rvlin_reunion_ready
	)


	stage_controller.stage_changed.connect(
		_on_stage_changed
	)
	
	stage_3_director.ari_reached_circle.connect(
		_on_ari_reached_circle
	)

	rvlin_interaction.interacted.connect(
		_on_rvlin_interacted
	)

	_setup_hiders()

	if choice_manager != null:
		choice_manager.register_receiver(
			STAGE_ADDRESS,
			self
		)
	else:
		push_error(
			"[HIDE N SEEK] ChoiceManager not found."
		)

	if main == null:
		return

	if not main.has_signal("subscene_start_requested"):
		return

	var callback := Callable(
		self,
		"_on_subscene_start_requested"
	)

	if not main.is_connected(
		"subscene_start_requested",
		callback
	):
		main.connect(
			"subscene_start_requested",
			callback
		)


# ==========================================
# HIDER INITIALIZATION
# ==========================================

func _setup_hiders() -> void:
	for hider_name in HIDER_IDS:
		var hider_id := String(hider_name)

		var interaction := get_node_or_null(
			"Actors/%s/InteractionArea" % hider_id
		) as Interactable

		if interaction == null:
			push_error(
				"[HIDE N SEEK] Missing InteractionArea: %s"
				% hider_id
			)
			continue

		hider_interactions[hider_id] = interaction

		interaction.set_interaction_enabled(false)

		interaction.interacted.connect(
			_on_hider_interacted.bind(hider_id)
		)

	print(
		"[HIDE N SEEK] Registered %d hiders."
		% hider_interactions.size()
	)


# ==========================================
# SUBSCENE START
# ==========================================


func _on_subscene_start_requested(
	subscene_id: String
) -> void:
	if not is_inside_tree():
		return

	if subscene_id == "tv_scene":
		if not GameConfig.dev_mode:
			return

		print("[STAGE 4 DEV] Starting TV Scene.")

		if not stage_3_director.snap_circle_for_dev():
			return

		stage_controller.dev_jump_to_stage(4)
		return

	if subscene_id != "hide_and_seek":
		return

	print("[HIDE N SEEK] Starting stage flow.")

	stage_controller.start_stage_flow()



# ==========================================
# STAGE HANDLING
# ==========================================

func _on_stage_changed(
	previous_stage: int,
	new_stage: int
) -> void:
	print(
		"[HIDE N SEEK] Stage changed: %d -> %d"
		% [previous_stage, new_stage]
	)

	match new_stage:
		0:
			found_hiders.clear()

			rvlin_interaction.set_interaction_enabled(false)

			_set_all_hider_interactions(false)

		1:
			found_hiders.clear()

			rvlin_interaction.set_interaction_enabled(false)

			_set_all_hider_interactions(false)

			if dialogue_box != null:
				dialogue_box.start_dialogue(
					"scene1_rvlin_intro"
				)

		
		2:
			rvlin_interaction.set_interaction_enabled(false)

			party_follow.start_tracking()

			if auto_unlock_hiders:
				for hider_name in HIDER_IDS:
					unlock_hider(String(hider_name))

			rvlin_search.start_search()

			print("[HIDE N SEEK] Searching unlocked!")
			print("[HIDE N SEEK] Progress: 0/%d" % REQUIRED_HIDERS)

		3:
			rvlin_search.stop_search()

			rvlin_interaction.set_interaction_enabled(false)
			_set_all_hider_interactions(false)

			print("[HIDE N SEEK] Stage 3: Reunion!")

			stage_3_director.start_reunion(
				reunion_wait_seconds
			)


		
		4:
			rvlin_interaction.set_interaction_enabled(false)
			_set_all_hider_interactions(false)

			print("[HIDE N SEEK] Stage 4: TV!")

			if dialogue_box == null:
				push_error(
					"[STAGE 4] DialogueBox missing."
				)
				return

			dialogue_box.start_dialogue(
				"scene1_stage4_rvlin_final"
			)



# ==========================================
# HIDER INTERACTIONS
# ==========================================

func _on_hider_interacted(hider_id: String) -> void:
	register_hider_found(hider_id)


func register_hider_found(hider_id: String) -> void:
	# Nur waehrend Stage 2.
	if not stage_controller.is_stage_active(2):
		return

	# Nur registrierte Hider akzeptieren.
	if not hider_interactions.has(hider_id):
		push_warning(
			"[HIDE N SEEK] Unknown hider: %s"
			% hider_id
		)
		return

	# Bereits gefundene Kinder nicht erneut zaehlen.
	if found_hiders.has(hider_id):
		return

	# Kind als gefunden markieren.
	found_hiders[hider_id] = true

	# Interaktion dieses Kindes deaktivieren.
	var interaction := (
		hider_interactions[hider_id] as Interactable
	)

	interaction.set_interaction_enabled(false)
	
	# Das gefundene Kind reiht sich hinter Ari ein.
	var hider := get_node_or_null(
		"Actors/%s" % hider_id
	) as CharacterBody2D

	if hider != null:
		party_follow.add_follower(hider)

	print(
		"[HIDE N SEEK] FOUND: %s"
		% hider_id
	)

	print(
		"[HIDE N SEEK] Progress: %d/%d"
		% [found_hiders.size(), REQUIRED_HIDERS]
	)

	# Drei Kinder gefunden?
	
	var is_third := (
		found_hiders.size() >= REQUIRED_HIDERS
	)

	if is_third:
		print("[HIDE N SEEK] Required hiders found!")
		_set_all_hider_interactions(false)

	# Der SearchController entscheidet jetzt,
	# ob Rvlin den Fund mitbekommen hat.
	rvlin_search.notify_hider_found(
		hider_id,
		is_third
	)


func _on_rvlin_reunion_ready(third_was_seen: bool) -> void:
	if not stage_controller.is_stage_active(2):
		return

	reunion_wait_seconds = (
		10.0 if third_was_seen else 4.0
	)

	print(
		"[HIDE N SEEK] Reunion cooldown: %.1f seconds"
		% reunion_wait_seconds
	)

	stage_controller.advance_stage(2)



# ==========================================
# INTERACTION MANAGEMENT
# ==========================================

func _set_all_hider_interactions(
	enabled: bool
) -> void:
	for interaction_variant in hider_interactions.values():
		var interaction := (
			interaction_variant as Interactable
		)

		if interaction != null:
			interaction.set_interaction_enabled(enabled)


func unlock_hider(hider_id: String) -> void:
	if not stage_controller.is_stage_active(2):
		return

	if found_hiders.has(hider_id):
		return

	var interaction := (
		hider_interactions.get(hider_id) as Interactable
	)

	if interaction == null:
		push_warning(
			"[HIDE N SEEK] Cannot unlock unknown hider: %s"
			% hider_id
		)
		return

	interaction.set_interaction_enabled(true)

	print(
		"[HIDE N SEEK] Unlocked: %s"
		% hider_id
	)


# ==========================================
# CHOICE PACKETS
# ==========================================

func receive_choice_packet(
	packet: Dictionary
) -> void:

	var action := String(
		packet.get("action", "")
	)

	match action:
		"intro_finished":
			if not stage_controller.is_stage_active(1):
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_rvlin_intro"
			):
				return

			print(
				"[HIDE N SEEK] Intro completed."
			)

			stage_controller.advance_stage(1)
			
		
		"stage4_tv_shout_finished":
			if not stage_controller.is_stage_active(4):
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_stage4_tv_shout"
			):
				return

			stage_4_director.start_entrance()


		"stage4_tv_alarm_finished":
			if not stage_controller.is_stage_active(4):
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_stage4_tv_alarm"
			):
				return
			
			stage_4_director.finish_alarm()
			print(
				"[STAGE 4] TV alarm dialogue completed!"
			)
			
		
		"stage4_rvlin_finished":
			if not stage_controller.is_stage_active(4):
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_stage4_rvlin_final"
			):
				return

			stage_4_director.begin_alarm()




# ==========================================
# RVLIN INTERACTION
# ==========================================


func _on_rvlin_interacted() -> void:
	if not stage_controller.is_stage_active(2):
		return

	rvlin_search.on_rvlin_interacted()



# ==========================================
# CLEANUP
# ==========================================

func _exit_tree() -> void:
	if (
		choice_manager != null
		and is_instance_valid(choice_manager)
	):
		choice_manager.unregister_receiver(
			STAGE_ADDRESS,
			self
		)

	if not is_instance_valid(main):
		return

	var callback := Callable(
		self,
		"_on_subscene_start_requested"
	)

	if main.is_connected(
		"subscene_start_requested",
		callback
	):
		main.disconnect(
			"subscene_start_requested",
			callback
		)


func _on_ari_reached_circle() -> void:
	if not stage_controller.is_stage_active(3):
		return

	print("[HIDE N SEEK] Reunion completed!")

	if is_instance_valid(main):
		if main.has_method("advance_subscene_to"):
			main.call(
				"advance_subscene_to",
				"hide_and_seek",
				"tv_scene"
			)

	stage_controller.advance_stage(3)
