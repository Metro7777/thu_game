
class_name Scene2ItemsController
extends Node

const Log_scene2_items_controller = preload("res://system/game_log.gd")

const BUBBLE_SCENE: PackedScene = preload(
	"res://system/bubbles/Bubble.tscn"
)


var room: Node2D
var mother: CharacterBody2D
var ari: CharacterBody2D
var director: Node
var dialogue_box: DialogueBox

var items: Array[Node2D] = []
var item_textures: Array[Texture2D] = []

var current_level: int = 1
var carried_index: int = -1
var delivery_pending := false
var shopping_finished := false
var wrong_feedback_active := false
var request_sequence := 0

var carried_sprite: Sprite2D
var ari_bubble: Node2D
var ari_bubble_icon: Sprite2D
var mother_bubble: Node2D
var mother_bubble_icon: Sprite2D


func setup(
	new_room: Node2D,
	new_mother: CharacterBody2D,
	new_ari: CharacterBody2D,
	new_director: Node
) -> void:
	room = new_room
	mother = new_mother
	ari = new_ari
	director = new_director

	dialogue_box = (
		get_tree().get_first_node_in_group("dialogue_box")
		as DialogueBox
	)

	var items_root := room.get_node_or_null("Items")

	if items_root == null or dialogue_box == null:
		Log_scene2_items_controller.error(["[SHOPPING] Items or DialogueBox missing."])
		return

	# Vier fest platzierte Items aus dem Editor.
	for index in range(4):
		var item := items_root.get_node_or_null(
			"Item%d" % (index + 1)
		) as Node2D

		if item == null:
			Log_scene2_items_controller.error(["[SHOPPING] Missing Item%d." % (index + 1)])
			return

		var sprite := item.get_node_or_null(
			"Sprite2D"
		) as Sprite2D

		var interaction := item.get_node_or_null(
			"InteractionArea"
		) as Interactable

		if (
			sprite == null
			or sprite.texture == null
			or interaction == null
		):
			Log_scene2_items_controller.error(["[SHOPPING] Item is incomplete: " + item.name])
			return

		items.append(item)
		item_textures.append(sprite.texture)

		interaction.interacted.connect(
			_on_item_interacted.bind(index)
		)

	var mother_interaction := mother.get_node_or_null(
		"InteractionArea"
	) as Interactable

	if mother_interaction == null:
		Log_scene2_items_controller.error(["[SHOPPING] Mother interaction missing."])
		return

	mother_interaction.interacted.connect(
		_on_mother_interacted
	)

	director.connect(
		"shopping_level_changed",
		Callable(self, "_on_level_changed")
	)

	director.connect(
		"level_four_finished",
		Callable(self, "_on_shopping_finished")
	)

	dialogue_box.writer.finished.connect(
		_on_dialogue_finished
	)

	# Getragenes Item wird direkt Kind von Ari.
	carried_sprite = Sprite2D.new()
	carried_sprite.name = "CarriedShoppingItem"
	carried_sprite.position = Vector2(0, -42)
	carried_sprite.z_index = 5
	carried_sprite.hide()
	ari.add_child(carried_sprite)

	
	# Universelle Bubble fuer Ari.
	ari_bubble = _create_bubble(
		ari,
		"WrongItemBubble"
	)

	# Dieselbe Bubble-Szene fuer Mutter.
	mother_bubble = _create_bubble(
		mother,
		"MotherItemBubble"
	)

	if ari_bubble == null or mother_bubble == null:
		Log_scene2_items_controller.error(["[SHOPPING] Bubble setup failed."])
		return

	ari_bubble_icon = (
		ari_bubble.get_node("ItemIcon") as Sprite2D
	)

	mother_bubble_icon = (
		mother_bubble.get_node("ItemIcon") as Sprite2D
	)


	Log_scene2_items_controller.info(["[SHOPPING] Four item interactions ready."])




func _create_bubble(
	actor: CharacterBody2D,
	bubble_name: String
) -> Node2D:
	var anchor := (
		actor.get_node_or_null("BubbleAnchor")
		as Marker2D
	)

	if anchor == null:
		Log_scene2_items_controller.error([
			"[BUBBLE] Missing BubbleAnchor on %s."
			% actor.name
		])
		return null

	var bubble := (
		BUBBLE_SCENE.instantiate()
		as Node2D
	)

	if bubble == null:
		Log_scene2_items_controller.error(["[BUBBLE] Could not instantiate Bubble.tscn."])
		return null

	bubble.name = bubble_name
	anchor.add_child(bubble)

	# Bubble sitzt exakt auf dem Marker.
	bubble.position = Vector2.ZERO
	bubble.z_index = 8

	var icon := (
		bubble.get_node_or_null("ItemIcon")
		as Sprite2D
	)

	var item_position := (
		bubble.get_node_or_null("itempos")
		as Marker2D
	)

	if icon == null or item_position == null:
		Log_scene2_items_controller.error(["[BUBBLE] ItemIcon or itempos missing."])
		bubble.queue_free()
		return null

	# Icon-Position aus Bubble.tscn uebernehmen.
	icon.position = item_position.position

	bubble.hide()

	return bubble



func _set_icon(
	sprite: Sprite2D,
	texture: Texture2D
) -> void:
	sprite.texture = texture



func _on_item_interacted(index: int) -> void:
	if shopping_finished or delivery_pending:
		return

	if dialogue_box.active:
		return

	# Bereits ein Item auf dem Kopf.
	if carried_index >= 0:
		if index != carried_index:
			_show_wrong_item()
		return

	# Nur der Boi des aktuellen Levels ist richtig.
	if index != current_level - 1:
		_show_wrong_item()
		return

	_pick_up_item(index)


func _pick_up_item(index: int) -> void:
	carried_index = index

	var item := items[index]
	var interaction := item.get_node(
		"InteractionArea"
	) as Interactable

	interaction.set_interaction_enabled(false)
	item.hide()

	_set_icon(
		carried_sprite,
		item_textures[index]
	)

	carried_sprite.show()

	request_sequence += 1
	mother_bubble.hide()

	Log_scene2_items_controller.info([
		"[SHOPPING] Ari picked up Item%d."
		% (index + 1)
	])


func _show_wrong_item() -> void:
	if dialogue_box.active:
		return

	_set_icon(
		ari_bubble_icon,
		item_textures[current_level - 1]
	)

	ari_bubble.show()
	wrong_feedback_active = true

	dialogue_box.start_dialogue(
		"scene2_wrong_item"
	)


func _on_dialogue_finished() -> void:
	if not wrong_feedback_active:
		return

	wrong_feedback_active = false
	ari_bubble.hide()


func _on_mother_interacted() -> void:
	if shopping_finished or delivery_pending:
		return

	if dialogue_box.active:
		return

	# Ari bringt das richtige Item zurueck.
	if carried_index == current_level - 1:
		_deliver_item()
		return

	# Sonst zeigt Mutter nur den gesuchten Gegenstand.
	_show_mother_request()



func _show_mother_request(item_index: int = -1) -> void:
	if item_index == -1:
		item_index = current_level - 1

	if item_index < 0 or item_index >= item_textures.size():
		return

	_set_icon(
		mother_bubble_icon,
		item_textures[item_index]
	)

	mother_bubble.show()
	request_sequence += 1

	var this_request: int = request_sequence

	await PauseClock.timer(get_tree(), 3.0).timeout

	if not is_inside_tree():
		return

	if this_request == request_sequence:
		mother_bubble.hide()



func _deliver_item() -> void:
	carried_sprite.hide()
	carried_index = -1

	request_sequence += 1
	mother_bubble.hide()

	delivery_pending = true

	Log_scene2_items_controller.info([
		"[SHOPPING] Item delivered for Level %d."
		% current_level
	])

	director.call("item_delivered")



func _on_level_changed(next_level: int) -> void:
	current_level = next_level
	delivery_pending = false

	Log_scene2_items_controller.info([
		"[SHOPPING] New requested item: %d."
		% current_level
	])

func show_story_request(item_index: int) -> void:
	if item_index < 0 or item_index >= item_textures.size():
		return

	request_sequence += 1

	_set_icon(
		mother_bubble_icon,
		item_textures[item_index]
	)

	mother_bubble.show()

func finish_story_request(item_index: int) -> void:
	_show_mother_request(item_index)

func _on_shopping_finished() -> void:
	shopping_finished = true
	delivery_pending = true
	request_sequence += 1
	mother_bubble.hide()

	Log_scene2_items_controller.info(["[SHOPPING] All four items delivered."])


# ==========================================
# STORY HINTS
# ==========================================

func get_shopping_hint() -> String:
	if shopping_finished:
		return "Folge deiner Mutter zur Kasse."

	if delivery_pending:
		return "Folge deiner Mutter in den nächsten Bereich."

	var shelf_color := ""
	var mother_area := ""

	match current_level:
		1:
			shelf_color = "blauen und violetten"
			mother_area = "im linken Bereich beim Eingang"

		2:
			shelf_color = "roten"
			mother_area = "im mittleren Bereich"

		3:
			shelf_color = "grünen"
			mother_area = "weiter rechts am Hauptgang"

		4:
			shelf_color = "gelben"
			mother_area = "oben rechts in Richtung Kasse"

		_:
			return "Suche das verlangte Produkt."

	var progress := (
		"\n\nEinkauf: %d/4"
		% (current_level - 1)
	)

	if carried_index == current_level - 1:
		return (
			"Du hast das richtige Produkt gefunden!\n\n"
			+ "Bringe es deiner Mutter.\n"
			+ "Sie befindet sich "
			+ mother_area + "."
			+ progress
		)

	return (
		"Suche das verlangte Produkt bei den "
		+ shelf_color + " Regalen.\n\n"
		+ "Deine Mutter befindet sich "
		+ mother_area + "."
		+ progress
	)

func _exit_tree() -> void:
	# Ari lebt ausserhalb des Rooms und wird
	# beim Roomwechsel nicht automatisch geloescht.
	if is_instance_valid(carried_sprite):
		carried_sprite.queue_free()

	if is_instance_valid(ari_bubble):
		ari_bubble.queue_free()
