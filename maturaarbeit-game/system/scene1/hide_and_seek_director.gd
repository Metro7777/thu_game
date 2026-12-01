extends Node2D

const Log_hide_and_seek_director = preload("res://system/game_log.gd")

const STAGE_ADDRESS := "stage:hide_and_seek"

const REQUIRED_HIDERS := 3

const HIDER_IDS := [
	"Hider1",
	"Hider2",
	"Hider3",
	"Hider4",
	"Hider5"
]

const HIDING_SPOTS := {
	"Hider1": "mülltonne",
	"Hider2": "gebüsch",
	"Hider3": "geräteschuppen",
	"Hider4": "garten",
	"Hider5": "baum"
}

const HIDING_INTERACTION_RADIUS := 42.0

const NPC_TEXTURE := preload(
	"res://textures/sprites/npc_spritesheet.png"
)

const NPC_WALK_ANIMATOR := preload(
	"res://system/animation/walking_animator.gd"
)

const NPC_COLORS := {
	"Hider1": Color("#B997E8"),
	"Hider2": Color("#83C6E8"),
	"Hider3": Color("#F2AE8B"),
	"Hider4": Color("#87D8A8"),
	"Hider5": Color("#E8D47D"),
	"TvKid": Color("#E9A0BA")
}

const HIDEOUT_LOCK: StringName = &"hideout_inspection"


const HIDEOUT_DIALOGUES := {
	"Hider1": "scene1_hideout_bin",
	"Hider3": "scene1_hideout_shelter",
	"Hider5": "scene1_hideout_tree",
	"Hut": "scene1_hideout_hut"
}



const PLANT_PATCH := preload(
	"res://system/scene1/environment/plant_patch.gd"
)

const PLANT_HIDERS := [
	"Hider2",
	"Hider4"
]

const SHELTER_OPEN := preload(
	"res://textures/objects/kindergarten/shelter_open.png"
)

const SHELTER_CLOSED := preload(
	"res://textures/objects/kindergarten/shelter_closed.png"
)



# Spaeter auf false setzen, wenn die
# Versteck-Objekte implementiert werden.
@export var auto_unlock_hiders := true

@onready var stage_controller: StageController = (
	$HideAndSeekStageController
)

@onready var rvlin_actor: CharacterBody2D = (
	$Actors/Rvlin_seeker
)

@onready var warning_spawn_marker: Marker2D = (
	$"RvlinSearchMovements/mülltonne/3"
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


@onready var building_outside: Area2D = (
	$ActionZones/BuildingBarrierOutside
)

@onready var building_door_collision: CollisionShape2D = (
	$ActionZones/BuildingDoorBlocker/CollisionShape2D
)

@onready var warning_tv_kid: Sprite2D = (
	$Actors/TvKid
)

@onready var ari: CharacterBody2D = (
	get_tree().get_first_node_in_group("player")
	as CharacterBody2D
)

const BUILDING_WARNING_LOCK: StringName = &"building_warning"

const FAREWELL_LOCK: StringName = &"stage4_farewell"

var children_have_escaped := false
var rvlin_farewell_started := false

var building_warning_running := false
var building_warning_completed := false

var stage4_farewell_done := false
var stage4_entrance_started := false

var plant_patches: Dictionary = {}

var reunion_wait_seconds := 4.0

var tutorial_hint: TutorialHint

var tutorial_has_moved := false
var tutorial_has_interacted := false

var tutorial_idle_time := 0.0
var tutorial_interaction_time := 0.0

var tutorial_last_position := Vector2.ZERO

var main: Node = null

var hider_interactions: Dictionary = {}
var found_hiders: Dictionary = {}

var checked_hideouts: Dictionary = {}

var selected_hideout := ""
var inspection_running := false



# ==========================================
# INITIALIZATION
# ==========================================

func _ready() -> void:
	main = get_tree().current_scene


	rvlin_interaction.set_interaction_enabled(false)
	
	building_outside.body_exited.connect(
		_on_building_outside_exited
	)

	stage_3_director.reunion_dialogue_finished.connect(
		_on_reunion_dialogue_finished
	)

	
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


	_setup_npc_visuals()
	_setup_hiders()
	_setup_tutorial()


	if choice_manager != null:
		choice_manager.register_receiver(
			STAGE_ADDRESS,
			self
		)
	else:
		Log_hide_and_seek_director.error([
			"[HIDE N SEEK] ChoiceManager not found."
		])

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
		
	
	building_outside.body_entered.connect(
		_on_building_outside_entered
	)

	stage_3_director.circle_formed.connect(
		_on_stage3_circle_formed
	)

	building_door_collision.set_deferred(
		"disabled",
		true
	)
	
	stage_4_director.children_escape_finished.connect(
		_on_stage4_children_escaped
	)

	# Normaler Story-Einstieg.
	# Während eines Dev-Subscene-Resets nicht automatisch starten.
	if (
		is_instance_valid(main)
		and not bool(main.get("subscene_transitioning"))
	):
		main.set("active_subscene_id", "hide_and_seek")
		stage_controller.call_deferred("start_stage_flow")



# ==========================================
# HIDER INITIALIZATION
# ==========================================



func _setup_hiders() -> void:
	hider_interactions.clear()

	for hider_name in HIDER_IDS:
		var hider_id := String(hider_name)

		var hider := get_node_or_null(
			"Actors/%s" % hider_id
		) as CharacterBody2D

		var marker := get_node_or_null(
			"Marker/%s" % HIDING_SPOTS[hider_id]
		) as Marker2D

		if hider == null or marker == null:
			Log_hide_and_seek_director.error([
				"[HIDE N SEEK] Missing hider or spot: %s"
				% hider_id
			])
			continue

		var old_interaction := (
			hider.get_node_or_null("InteractionArea")
			as Interactable
		)

		if old_interaction != null:
			old_interaction.set_interaction_enabled(false)

		hider.global_position = marker.global_position
		hider.velocity = Vector2.ZERO

		hider.hide()

		hider.collision_layer = 0
		hider.collision_mask = 0


		if hider_id in PLANT_HIDERS:
			_register_plant_patch(hider_id, marker)
			continue

		var object_path := ""

		match hider_id:
			"Hider1":
				object_path = "Muelltonne"

			"Hider3":
				object_path = "Schuppen"

			"Hider5":
				object_path = "ThuTree"


		_register_hideout(
			hider_id,
			marker,
			object_path
		)

	# Aris Hütte ist ein leeres Versteck.

	var hut := get_node_or_null(
		"Holzhutter"
	) as Node2D

	if hut != null:
		_register_hideout(
			"Hut",
			hut,
			"Holzhutter"
		)

	Log_hide_and_seek_director.info([
		"[HIDE N SEEK] Registered %d hiding spots."
		% hider_interactions.size()
	])


func _register_hideout(
	hideout_id: String,
	parent: Node2D,
	object_path: String
) -> void:
	var center := parent.global_position

	# Bei echten Objekten den Interaktionsradius
	# an deren Kollision ausrichten.

	if not object_path.is_empty():
		var object := get_node_or_null(
			object_path
		) as Node2D

		if object != null:
			var collider := object.get_node_or_null(
				"CollisionShape2D"
			) as CollisionShape2D

			if collider != null:
				center = collider.global_position
			else:
				center = object.global_position

	var interaction := Interactable.new()

	interaction.name = "HideoutInteraction"
	interaction.collision_layer = 0
	interaction.collision_mask = 1

	var shape := CircleShape2D.new()
	shape.radius = HIDING_INTERACTION_RADIUS

	if hideout_id == "Hider3":
		shape.radius = 42.0
		center += Vector2(0, 60)


	var collision := CollisionShape2D.new()
	collision.shape = shape

	interaction.add_child(collision)
	parent.add_child(interaction)

	interaction.global_position = center

	interaction.set_interaction_enabled(false)

	interaction.interacted.connect(
		_on_hider_interacted.bind(hideout_id)
	)

	hider_interactions[hideout_id] = interaction


func _register_plant_patch(
	hider_id: String,
	marker: Marker2D
) -> void:
	var patch := PLANT_PATCH.new() as PlantPatch

	patch.name = "PlantPatch_" + hider_id

	patch.position = to_local(
		marker.global_position
	)

	if hider_id == "Hider4":
		patch.plant_type = PlantPatch.PlantType.SUNFLOWERS

		patch.patch_size = Vector2(120, 100)
		patch.spacing = 16.0
		patch.random_seed = 401

	else:
		patch.plant_type = PlantPatch.PlantType.BUSHES

		patch.patch_size = Vector2(100, 80)
		patch.spacing = 14.0
		patch.random_seed = 201

	patch.hider_reached.connect(
		_on_plant_hider_reached.bind(hider_id)
	)

	add_child(patch)

	plant_patches[hider_id] = patch


func _set_plant_detection(enabled: bool) -> void:
	for hider_id in plant_patches:
		var patch := (
			plant_patches[hider_id] as PlantPatch
		)

		if patch != null:
			patch.set_detection_enabled(
				enabled
				and not found_hiders.has(hider_id)
			)


func _set_shelter_open(opened: bool) -> void:
	var sprite := get_node_or_null(
		"Schuppen/Sprite2D"
	) as Sprite2D

	if sprite != null:
		sprite.texture = (
			SHELTER_OPEN if opened
			else SHELTER_CLOSED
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

		Log_hide_and_seek_director.info(["[STAGE 4 DEV] Starting TV Scene."])

		if not stage_3_director.snap_circle_for_dev():
			return

		stage_controller.dev_jump_to_stage(4)
		return

	if subscene_id != "hide_and_seek":
		return

	Log_hide_and_seek_director.info(["[HIDE N SEEK] Starting stage flow."])

	stage_controller.start_stage_flow()



# ==========================================
# STAGE HANDLING
# ==========================================

func _on_stage_changed(
	previous_stage: int,
	new_stage: int
) -> void:
	Log_hide_and_seek_director.info([
		"[HIDE N SEEK] Stage changed: %d -> %d"
		% [previous_stage, new_stage]
	])
	
	
	if new_stage == 0 or new_stage >= 4:
		_set_building_blocked(false)

	match new_stage:
		0:
			found_hiders.clear()

			_set_shelter_open(false)


			checked_hideouts.clear()
			selected_hideout = ""
			inspection_running = false


			rvlin_interaction.set_interaction_enabled(false)

			_set_all_hider_interactions(false)

		1:
			found_hiders.clear()

			_set_shelter_open(false)


			checked_hideouts.clear()
			selected_hideout = ""
			inspection_running = false


			rvlin_interaction.set_interaction_enabled(false)

			_set_all_hider_interactions(false)

			if dialogue_box != null:
				dialogue_box.start_dialogue(
					"scene1_rvlin_intro"
				)

		
		2:
			_reset_tutorial()
			rvlin_interaction.set_interaction_enabled(false)

			party_follow.start_tracking()


			if auto_unlock_hiders:
				for hider_name in HIDER_IDS:
					unlock_hider(String(hider_name))


			rvlin_search.start_search()

			Log_hide_and_seek_director.info(["[HIDE N SEEK] Searching unlocked!"])
			Log_hide_and_seek_director.info(["[HIDE N SEEK] Progress: 0/%d" % REQUIRED_HIDERS])

		3:
			_arm_reunion_entrance()
			rvlin_search.stop_search()

			rvlin_interaction.set_interaction_enabled(false)

			Log_hide_and_seek_director.info(["[HIDE N SEEK] Stage 3: Reunion!"])

			stage_3_director.start_reunion(
				reunion_wait_seconds
			)


		
		4:
			rvlin_interaction.set_interaction_enabled(false)
			_set_all_hider_interactions(false)

			Log_hide_and_seek_director.info(["[HIDE N SEEK] Stage 4: TV!"])

			if dialogue_box == null:
				Log_hide_and_seek_director.error([
					"[STAGE 4] DialogueBox missing."
				])
				return

			dialogue_box.start_dialogue(
				"scene1_stage4_rvlin_final"
			)


# ==========================================
# TUTORIAL
# ==========================================

func _setup_tutorial() -> void:
	tutorial_hint = TutorialHint.new()
	add_child(tutorial_hint)

	ari.connect(
		"movement_resolved",
		_on_tutorial_movement_resolved
	)

	# Registrierte Interaktionen erkennen.

	for node in find_children(
		"*", "Area2D", true, false
	):
		if node is Interactable:
			node.interacted.connect(
				_mark_tutorial_interaction
			)


func _reset_tutorial() -> void:
	tutorial_has_moved = false
	tutorial_has_interacted = false

	tutorial_idle_time = 0.0
	tutorial_interaction_time = 0.0

	tutorial_last_position = ari.global_position

	tutorial_hint.hide_hint()


func _process(delta: float) -> void:
	if not is_instance_valid(tutorial_hint):
		return

	if not stage_controller.is_stage_active(2):
		tutorial_hint.hide_hint()
		return

	var locks: Dictionary = ari.get(
		"movement_locks"
	)

	# Während Dialogen und Cutscenes
	# keine Tutorial-Zeit zählen.

	if dialogue_box.active or not locks.is_empty():
		tutorial_hint.hide_hint()
		return

	# ---------- MOVEMENT TUTORIAL ----------

	if not tutorial_has_moved:
		tutorial_idle_time += delta

		if tutorial_idle_time >= 3.0:
			tutorial_hint.show_hint(
				"Bewege dich mit W/A/S/D\n"
				+ "oder Pfeiltasten."
			)

		return

	# ---------- INTERACTION TUTORIAL ----------

	if tutorial_has_interacted:
		return

	tutorial_interaction_time += delta

	if tutorial_interaction_time >= 15.0:
		tutorial_hint.show_hint(
			"Interagiere mit Objekten,\n"
			+ "indem du \"E\" oder \"Enter\" drückst."
		)


func _on_tutorial_movement_resolved() -> void:
	var current_position := ari.global_position

	var displacement := (
		current_position - tutorial_last_position
	)

	tutorial_last_position = current_position

	if not stage_controller.is_stage_active(2):
		return

	if tutorial_has_moved:
		return

	var direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if direction.is_zero_approx():
		return

	if displacement.length_squared() < 0.01:
		return

	# Erste tatsächliche Spielerbewegung.

	tutorial_has_moved = true
	tutorial_interaction_time = 0.0

	tutorial_hint.hide_hint()

	unlock_hider("Hut")

	Log_hide_and_seek_director.info(["[TUTORIAL] First movement registered."])
	Log_hide_and_seek_director.info(["[TUTORIAL] Hut interaction unlocked."])


func _mark_tutorial_interaction() -> void:
	if not stage_controller.is_stage_active(2):
		return

	if tutorial_has_interacted:
		return

	tutorial_has_interacted = true

	tutorial_hint.hide_hint()

	Log_hide_and_seek_director.info(["[TUTORIAL] First interaction registered."])


# ==========================================
# HIDER INTERACTIONS
# ==========================================


func _on_hider_interacted(hideout_id: String) -> void:
	if dialogue_box.active or inspection_running:
		return

	var searching := stage_controller.is_stage_active(2)
	var reuniting := stage_controller.is_stage_active(3)

	if not searching and not reuniting:
		return

	# Bereits gefundene Kinder bleiben gefunden.

	if found_hiders.has(hideout_id):
		_show_hideout_progress()
		return

	selected_hideout = hideout_id

	# Nach drei Funden keine verräterischen
	# Beschreibungen der übrigen Verstecke.

	if found_hiders.size() >= REQUIRED_HIDERS:
		dialogue_box.start_dialogue(
			"scene1_hideout_generic"
		)
		return

	if checked_hideouts.has(hideout_id):
		_show_hideout_progress()
		return

	var dialogue_id := String(
		HIDEOUT_DIALOGUES.get(
			hideout_id,
			"scene1_hideout_generic"
		)
	)

	dialogue_box.start_dialogue(dialogue_id)


func _inspect_hideout(hideout_id: String) -> void:
	var searching := stage_controller.is_stage_active(2)
	var reuniting := stage_controller.is_stage_active(3)

	if not searching and not reuniting:
		return

	if inspection_running or dialogue_box.active:
		return

	if not hider_interactions.has(hideout_id):
		return

	if found_hiders.has(hideout_id):
		_show_hideout_progress()
		return

	# Keine weiteren Kinder nach dem dritten Fund.

	if found_hiders.size() >= REQUIRED_HIDERS:
		inspection_running = true

		ari.request_movement_lock(HIDEOUT_LOCK)

		await _play_hideout_dialogue(
			"scene1_hideout_empty"
		)

		if not is_inside_tree():
			return

		inspection_running = false
		selected_hideout = ""

		ari.release_movement_lock(HIDEOUT_LOCK)

		return

	if checked_hideouts.has(hideout_id):
		_show_hideout_progress()
		return


	if checked_hideouts.has(hideout_id):
		_show_hideout_progress()
		return

	# Vor dem Erfolgsdialog prüfen, ob der
	# jeweilige NPC und Reveal-Marker existieren.

	if hideout_id != "Hut":
		if not HIDING_SPOTS.has(hideout_id):
			return

		if not has_node("Actors/%s" % hideout_id):
			return

		if not has_node(
			"Marker/%s/Reveal" % HIDING_SPOTS[hideout_id]
		):
			Log_hide_and_seek_director.error([
				"[HIDE N SEEK] Missing Reveal marker: %s"
				% hideout_id
			])
			return

	_mark_tutorial_interaction()
	inspection_running = true
	ari.request_movement_lock(HIDEOUT_LOCK)

	# Ab jetzt zählt das Objekt als geprüft.

	checked_hideouts[hideout_id] = true

	match hideout_id:

		# ---------- GERÄTESCHUPPEN ----------

		"Hider3":
			_set_shelter_open(true)

			await _play_hideout_dialogue(
				"scene1_hideout_shelter_found"
			)

			_reveal_hider(hideout_id)

			await _play_hideout_dialogue(
				"scene1_hideout_shelter_hider"
			)

		# ---------- BAUM ----------

		"Hider5":
			await _play_hideout_dialogue(
				"scene1_hideout_tree_found"
			)

			_reveal_hider(hideout_id)

			await _play_hideout_dialogue(
				"scene1_hideout_tree_hider"
			)

		# ---------- MÜLLTONNE ----------

		"Hider1":
			await _play_hideout_dialogue(
				"scene1_hideout_bin_found"
			)

			_reveal_hider(hideout_id)

			await _play_hideout_dialogue(
				"scene1_hideout_bin_hider"
			)

		# ---------- HÜTTE ----------

		"Hut":
			await _play_hideout_dialogue(
				"scene1_hideout_hut_empty",
				{"found": found_hiders.size()}
			)

		# ---------- OTHER HIDERS ----------

		_:
			await _play_hideout_dialogue(
				"scene1_hideout_generic_found"
			)

			_reveal_hider(hideout_id)

	if not is_inside_tree():
		return

	inspection_running = false
	selected_hideout = ""

	ari.release_movement_lock(HIDEOUT_LOCK)

	# Erst nach dem Dialog der Party hinzufügen.

	if hideout_id != "Hut":
		register_hider_found(hideout_id)


func _on_plant_hider_reached(
	hider_id: String
) -> void:
	if not stage_controller.is_stage_active(2):
		return

	if found_hiders.size() >= REQUIRED_HIDERS:
		return

	if found_hiders.has(hider_id):
		return

	if inspection_running or dialogue_box.active:
		return

	if not has_node(
		"Marker/%s/Reveal" % HIDING_SPOTS[hider_id]
	):
		return

	inspection_running = true

	var patch := (
		plant_patches.get(hider_id) as PlantPatch
	)

	if patch != null:
		patch.set_detection_enabled(false)

	ari.request_movement_lock(HIDEOUT_LOCK)

	_reveal_hider(hider_id)

	var dialogue_id := (
		"scene1_hideout_sunflower_hider"
		if hider_id == "Hider4"
		else "scene1_hideout_bush_hider"
	)

	await _play_hideout_dialogue(dialogue_id)

	if not is_inside_tree():
		return

	inspection_running = false

	register_hider_found(hider_id)

	ari.release_movement_lock(HIDEOUT_LOCK)


func _play_hideout_dialogue(
	dialogue_id: String,
	variables: Dictionary = {}
) -> void:
	dialogue_box.start_dialogue(
		dialogue_id,
		variables
	)

	await dialogue_box.writer.finished
	await PauseClock.next_frame(get_tree())


func _reveal_hider(hider_id: String) -> void:
	var hider := get_node_or_null(
		"Actors/%s" % hider_id
	) as CharacterBody2D

	var reveal := get_node_or_null(
		"Marker/%s/Reveal" % HIDING_SPOTS[hider_id]
	) as Marker2D

	if hider == null or reveal == null:
		return

	hider.global_position = reveal.global_position
	hider.velocity = Vector2.ZERO

	hider.show()

	WalkingAnimator.face_actor(
		hider,
		ari.global_position
	)


func _show_hideout_progress() -> void:
	dialogue_box.start_dialogue(
		"scene1_hideout_progress",
		{"found": found_hiders.size()}
	)



func register_hider_found(hider_id: String) -> void:
	if not stage_controller.is_stage_active(2):
		return

	if found_hiders.size() >= REQUIRED_HIDERS:
		return

	if not HIDING_SPOTS.has(hider_id):
		return

	if found_hiders.has(hider_id):
		return

	var hider := get_node_or_null(
		"Actors/%s" % hider_id
	) as CharacterBody2D

	if hider == null:
		return

	if not hider.visible:
		_reveal_hider(hider_id)

	if not hider.visible:
		return

	found_hiders[hider_id] = true
	checked_hideouts[hider_id] = true

	party_follow.add_follower(hider)

	Log_hide_and_seek_director.info([
		"[HIDE N SEEK] FOUND: %s"
		% hider_id
	])

	Log_hide_and_seek_director.info([
		"[HIDE N SEEK] Progress: %d/%d"
		% [found_hiders.size(), REQUIRED_HIDERS]
	])

	var is_third := (
		found_hiders.size() >= REQUIRED_HIDERS
	)


	if is_third:
		_arm_reunion_entrance()
		Log_hide_and_seek_director.info([
			"[HIDE N SEEK] Required hiders found!"
		])

		# Keine weiteren Pflanzenfunde.

		_set_plant_detection(false)

		# Übrige Kinder bleiben unsichtbar.

		for remaining_id in HIDER_IDS:
			if found_hiders.has(remaining_id):
				continue

			var remaining := get_node_or_null(
				"Actors/%s" % remaining_id
			) as CharacterBody2D

			if remaining != null:
				remaining.hide()
				remaining.velocity = Vector2.ZERO
				remaining.collision_layer = 0
				remaining.collision_mask = 0

		# Objektinteraktionen bleiben verfügbar,
		# lösen aber nur noch die Abholung aus.

		_set_all_hider_interactions(true)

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

	stage_controller.advance_stage(2)



# ==========================================
# INTERACTION MANAGEMENT
# ==========================================

func _on_reunion_dialogue_finished() -> void:
	_set_all_hider_interactions(false)


func _set_all_hider_interactions(
	enabled: bool
) -> void:
	_set_plant_detection(
		enabled
		and stage_controller.is_stage_active(2)
		and found_hiders.size() < REQUIRED_HIDERS
	)

	for interaction_variant in hider_interactions.values():
		var interaction := (
			interaction_variant as Interactable
		)

		if interaction != null:
			interaction.set_interaction_enabled(enabled)


func unlock_hider(hider_id: String) -> void:
	if not stage_controller.is_stage_active(2):
		return
	if hider_id == "Hut" and not tutorial_has_moved:
		return


	if found_hiders.has(hider_id):
		return
		
	if found_hiders.size() >= REQUIRED_HIDERS:
		return

	if plant_patches.has(hider_id):
		var patch := (
			plant_patches[hider_id] as PlantPatch
		)

		patch.set_detection_enabled(true)
		return

	var interaction := (
		hider_interactions.get(hider_id) as Interactable
	)

	if interaction == null:
		Log_hide_and_seek_director.warning([
			"[HIDE N SEEK] Cannot unlock unknown hider: %s"
			% hider_id
		])
		return

	interaction.set_interaction_enabled(true)

	Log_hide_and_seek_director.info([
		"[HIDE N SEEK] Unlocked: %s"
		% hider_id
	])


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

		"inspect_hideout":

			if not (
				stage_controller.is_stage_active(2)
				or stage_controller.is_stage_active(3)
			):
				return


			if selected_hideout.is_empty():
				return

			call_deferred(
				"_inspect_hideout",
				selected_hideout
			)


		"intro_finished":
			if not stage_controller.is_stage_active(1):
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_rvlin_intro"
			):
				return

			Log_hide_and_seek_director.info([
				"[HIDE N SEEK] Intro completed."
			])

			stage_controller.advance_stage(1)
			
		
		"stage4_farewell_choice":
			if not rvlin_farewell_started:
				return

			call_deferred(
				"_show_stage4_farewell_lines"
			)

		"stage4_farewell_finished":
			if not rvlin_farewell_started:
				return

			if String(packet.get("from", "")) != (
				"dialogue:scene1_stage4_farewell"
			):
				return

			call_deferred("_stage4_rvlin_exit")


		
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
			Log_hide_and_seek_director.info([
				"[STAGE 4] TV alarm dialogue completed!"
			])
			
		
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
	if stage_controller.is_stage_active(4):
		_start_stage4_farewell()
		return

	if stage_controller.is_stage_active(2):
		rvlin_search.on_rvlin_interacted()




# ==========================================
# CLEANUP
# ==========================================

func _exit_tree() -> void:

	if is_instance_valid(ari):
		ari.release_movement_lock(HIDEOUT_LOCK)

	if is_instance_valid(ari):
		ari.release_movement_lock(FAREWELL_LOCK)
		ari.release_movement_lock(BUILDING_WARNING_LOCK)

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

	Log_hide_and_seek_director.info(["[HIDE N SEEK] Reunion completed!"])

	if is_instance_valid(main):
		if main.has_method("advance_subscene_to"):
			main.call(
				"advance_subscene_to",
				"hide_and_seek",
				"tv_scene"
			)

	stage_controller.advance_stage(3)
	
	

func _set_building_blocked(enabled: bool) -> void:
	building_door_collision.set_deferred(
		"disabled",
		not enabled
	)

	Log_hide_and_seek_director.info([
		"[BUILDING] Entrance blocked: %s"
		% enabled
	])


func _arm_reunion_entrance() -> void:
	building_warning_completed = true
	_keep_ari_outside_reunion_entrance()
	_set_building_blocked(true)


func _keep_ari_outside_reunion_entrance() -> void:
	var shape_node := building_door_collision
	var rectangle := shape_node.shape as RectangleShape2D
	if rectangle == null:
		return
	var local_point := shape_node.to_local(ari.global_position)
	var half := rectangle.size * 0.5
	# If Ari is already on or beyond the entrance strip, move him just
	# outside it before the deferred collider becomes active.
	if absf(local_point.x) <= half.x + 12.0 and local_point.y < half.y + 12.0:
		ari.global_position = shape_node.to_global(Vector2(
			clampf(local_point.x, -half.x, half.x),
			half.y + 12.0
		)).round()


func _on_building_outside_entered(
	body: Node2D
) -> void:
	if body != ari:
		return
	
	if stage_controller.is_stage_active(4):
		_start_stage4_farewell()
		return

	if stage_controller.current_stage < 1:
		return

	if stage_controller.current_stage >= 3:
		return

	if building_warning_running:
		return

	if building_warning_completed:
		return

	if dialogue_box.active:
		return

	building_warning_running = true
	_run_building_warning()


func _run_building_warning() -> void:
	ari.request_movement_lock(
		BUILDING_WARNING_LOCK
	)

	var start_position: Vector2 = (
		warning_spawn_marker.global_position
	)


	var beside_ari := (
		ari.global_position + Vector2(-32.0, 0.0)
	)

	warning_tv_kid.global_position = start_position
	warning_tv_kid.show()

	Log_hide_and_seek_director.info(["[BUILDING] Warning NPC approaching!"])

	var approach_distance := (
		start_position.distance_to(beside_ari)
	)

	var approach_tween := create_tween()

	approach_tween.tween_property(
		warning_tv_kid,
		"global_position",
		beside_ari,
		approach_distance / 1400.0
	).set_trans(Tween.TRANS_LINEAR)

	await approach_tween.finished

	if not is_inside_tree():
		return

	# A delayed warning must never take over the reunion dialogue.
	if building_warning_completed or stage_controller.current_stage >= 3 or dialogue_box.active:
		warning_tv_kid.hide()
		ari.release_movement_lock(BUILDING_WARNING_LOCK)
		building_warning_running = false
		return

	dialogue_box.start_dialogue(
		"scene1_building_warning"
	)

	await dialogue_box.writer.finished
	await PauseClock.next_frame(get_tree())

	if not is_inside_tree():
		return

	# Ari vor dem Aktivieren des Blockers
	# sicher auf die Aussenseite verschieben.
	var zone_collision := (
		building_outside.get_node("CollisionShape2D")
		as CollisionShape2D
	)

	var zone_rectangle := (
		zone_collision.shape as RectangleShape2D
	)

	if zone_rectangle != null:
		var safe_y := (
			zone_collision.global_position.y
			+ zone_rectangle.size.y * 0.5
			+ 12.0
		)

		if ari.global_position.y < safe_y:
			var safe_target := Vector2(
				ari.global_position.x,
				safe_y
			)

			var reposition_tween := create_tween()

			reposition_tween.tween_property(
				ari,
				"global_position",
				safe_target,
				0.18
			)

			await reposition_tween.finished

	if not is_inside_tree():
		return

	building_warning_completed = true

	if stage_controller.current_stage >= 1 \
	and stage_controller.current_stage <= 3:
		_set_building_blocked(true)

	# Der Stellvertreter verlaesst die Szene.
	var departure_distance := (
		warning_tv_kid.global_position.distance_to(
			start_position
		)
	)

	var departure_tween := create_tween()

	departure_tween.tween_property(
		warning_tv_kid,
		"global_position",
		start_position,
		departure_distance / 550.0
	).set_trans(Tween.TRANS_LINEAR)

	await departure_tween.finished

	if not is_inside_tree():
		return

	warning_tv_kid.hide()

	ari.release_movement_lock(
		BUILDING_WARNING_LOCK
	)

	building_warning_running = false

	Log_hide_and_seek_director.info(["[BUILDING] Warning completed."])



func _on_stage3_circle_formed() -> void:
	if not stage_controller.is_stage_active(3):
		return

	# Ab jetzt darf keine Eingangswarnung
	# mehr ausgelöst werden.
	building_warning_completed = true

	# Falls gerade eine Warnung läuft,
	# aktiviert diese anschliessend die Blockade.
	if building_warning_running:
		return

	_set_building_blocked(true)
	

func _on_stage4_children_escaped() -> void:
	if not stage_controller.is_stage_active(4):
		return

	children_have_escaped = true
	
	rvlin_interaction.set_interaction_enabled(
		not rvlin_farewell_started
	)


	Log_hide_and_seek_director.info(["[STAGE 4] Rvlin farewell unlocked."])


func _start_stage4_farewell() -> void:
	if not stage_controller.is_stage_active(4):
		return

	if rvlin_farewell_started:
		return

	if dialogue_box.active:
		return

	if not is_instance_valid(rvlin_actor):
		return

	rvlin_farewell_started = true
	rvlin_interaction.set_interaction_enabled(false)

	ari.request_movement_lock(FAREWELL_LOCK)

	_run_stage4_farewell()


func _run_stage4_farewell() -> void:
	Log_hide_and_seek_director.info(["[STAGE 4] Rvlin approaching Ari."])

	var target := (
		ari.global_position + Vector2(-32.0, 0.0)
	)

	var distance := rvlin_actor.global_position.distance_to(
		target
	)

	var tween := create_tween()

	tween.tween_property(
		rvlin_actor,
		"global_position",
		target,
		maxf(distance / 550.0, 0.01)
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	if not is_inside_tree():
		return

	Log_hide_and_seek_director.info(["[STAGE 4] Rvlin arrived."])

	var packets: Array[Dictionary] = [
		{
			"from": "dialogue:stage4_farewell_choice",
			"to": STAGE_ADDRESS,
			"action": "stage4_farewell_choice"
		},
		{
			"from": "dialogue:stage4_farewell_choice",
			"to": STAGE_ADDRESS,
			"action": "stage4_farewell_choice"
		}
	]

	dialogue_box.start_runtime_choices(
		"",
		["???", "Hm?"],
		packets
	)


func _show_stage4_farewell_lines() -> void:
	if not is_inside_tree():
		return

	dialogue_box.start_dialogue(
		"scene1_stage4_farewell"
	)




func _stage4_rvlin_exit() -> void:
	if stage4_farewell_done:
		return

	if not is_instance_valid(rvlin_actor):
		return

	stage4_farewell_done = true

	# Ari darf jetzt SELBST zum Eingang laufen.
	ari.release_movement_lock(FAREWELL_LOCK)

	# Nur Rvlin rennt automatisch weg.
	_run_rvlin_departure()


func _run_rvlin_departure() -> void:
	var exit_marker := (
		$SpawnPoints/tvkidspawn as Marker2D
	)

	if exit_marker == null:
		return

	rvlin_actor.collision_layer = 0
	rvlin_actor.collision_mask = 0

	var distance: float = (
		rvlin_actor.global_position.distance_to(
			exit_marker.global_position
		)
	)

	var tween := create_tween()

	tween.tween_property(
		rvlin_actor,
		"global_position",
		exit_marker.global_position,
		maxf(
			distance / maxf(
				stage_4_director.rvlin_exit_speed,
				1.0
			),
			0.01
		)
	).set_trans(Tween.TRANS_LINEAR)

	await tween.finished

	if not is_inside_tree():
		return

	rvlin_actor.hide()

	Log_hide_and_seek_director.info(["[STAGE 4] Rvlin departed. Ari remains free."])

func _on_building_outside_exited(
	body: Node2D
) -> void:
	if body != ari:
		return

	if not stage_controller.is_stage_active(4):
		return

	if not stage4_farewell_done:
		return

	var zone_shape := (
		building_outside.get_node_or_null("CollisionShape2D")
		as CollisionShape2D
	)

	if zone_shape == null:
		return

	# Nur wenn Ari die Box nach OBEN verlaesst.
	if ari.global_position.y >= zone_shape.global_position.y:
		return

	_start_stage4_entrance()


func _start_stage4_entrance() -> void:
	if stage4_entrance_started:
		return

	stage4_entrance_started = true

	Log_hide_and_seek_director.info(["[STAGE 4] Ari crossed the entrance!"])

	stage_4_director.run_building_transition()
	

# ==========================================
# NPC VISUALS
# ==========================================

func _setup_npc_visuals() -> void:
	for npc_id in NPC_COLORS:
		var npc := get_node_or_null(
			"Actors/%s" % npc_id
		) as Node2D

		if npc == null:
			continue

		var sprite := npc as Sprite2D

		if sprite == null:
			sprite = npc.get_node_or_null(
				"Sprite2D"
			) as Sprite2D

		if sprite == null:
			continue

		var image := NPC_TEXTURE.get_image()

		if image.is_compressed():
			image.decompress()

		image.convert(Image.FORMAT_RGBA8)

		var tint: Color = NPC_COLORS[npc_id]

		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var pixel := image.get_pixel(x, y)

				if pixel.a <= 0.0:
					continue

				var brightness := clampf(
					pow(pixel.v, 0.7) * 1.45,
					0.0,
					1.0
				)

				var color := Color(
					tint.r * brightness,
					tint.g * brightness,
					tint.b * brightness,
					pixel.a
				)

				image.set_pixel(x, y, color)

		sprite.texture = ImageTexture.create_from_image(
			image
		)

		sprite.modulate = Color.WHITE
		sprite.self_modulate = Color.WHITE
		sprite.material = null

		sprite.hframes = 3
		sprite.vframes = 4
		sprite.frame = 1

		if not sprite is WalkingAnimator:
			sprite.set_script(NPC_WALK_ANIMATOR)

			# set_script() auf einem bereits geladenen
			# Node ruft _ready() nicht erneut auf.
			sprite.set("actor", npc)
			sprite.call("_ready")
			sprite.set_physics_process(true)
