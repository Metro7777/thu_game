
class_name Scene2ItemsController
extends Node

const BUBBLE_TEXTURE: Texture2D = preload(
	"res://textures/other/blubble.png"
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
		push_error("[SHOPPING] Items or DialogueBox missing.")
		return

	# Vier fest platzierte Items aus dem Editor.
	for index in range(4):
		var item := items_root.get_node_or_null(
			"Item%d" % (index + 1)
		) as Node2D

		if item == null:
			push_error("[SHOPPING] Missing Item%d." % (index + 1))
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
			push_error("[SHOPPING] Item is incomplete: " + item.name)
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
		push_error("[SHOPPING] Mother interaction missing.")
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

	# Gedankenblase bei falschem Item.
	ari_bubble = _create_bubble(
		ari,
		"WrongItemBubble",
		Vector2(0, -85)
	)

	ari_bubble_icon = (
		ari_bubble.get_node("ItemIcon") as Sprite2D
	)

	# Bereits im Mother-Editor angelegte Blase benutzen.
	mother_bubble = (
		mother.get_node_or_null("ItemBubble") as Node2D
	)

	if mother_bubble != null:
		mother_bubble_icon = (
			mother_bubble.get_node_or_null("ItemIcon")
			as Sprite2D
		)

	if mother_bubble == null or mother_bubble_icon == null:
		if mother_bubble != null:
			mother_bubble.hide()

		mother_bubble = _create_bubble(
			mother,
			"RuntimeItemBubble",
			Vector2(0, -75)
		)

		mother_bubble_icon = (
			mother_bubble.get_node("ItemIcon") as Sprite2D
		)

	
	var item_position := (
		mother_bubble.get_node_or_null("itempos")
		as Marker2D
	)

	if item_position != null:
		# Marker und Icon sind beide Kinder von ItemBubble.
		mother_bubble_icon.position = item_position.position
	else:
		push_warning(
			"[SHOPPING] Mother ItemBubble/itempos missing."
		)

	mother_bubble.hide()

	print("[SHOPPING] Four item interactions ready.")



func _create_bubble(
	actor: Node2D,
	bubble_name: String,
	bubble_position: Vector2
) -> Node2D:
	var bubble := Node2D.new()
	bubble.name = bubble_name
	bubble.position = bubble_position
	bubble.z_index = 8
	actor.add_child(bubble)

	var background := Sprite2D.new()
	background.name = "BubbleSprite"
	background.texture = BUBBLE_TEXTURE
	bubble.add_child(background)

	var icon := Sprite2D.new()
	icon.name = "ItemIcon"
	icon.position = Vector2(0, -4)
	bubble.add_child(icon)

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

	print(
		"[SHOPPING] Ari picked up Item%d."
		% (index + 1)
	)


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

	await get_tree().create_timer(3.0).timeout

	if not is_inside_tree():
		return

	if this_request == request_sequence:
		mother_bubble.hide()




func _deliver_item() -> void:
	# current_level ist 1-basiert.
	# Als Array-Index verweist es bereits
	# auf das Item des naechsten Levels.
	var next_item_index: int = current_level

	carried_sprite.hide()
	carried_index = -1

	request_sequence += 1
	mother_bubble.hide()

	delivery_pending = true

	print(
		"[SHOPPING] Item delivered for Level %d."
		% current_level
	)

	director.call("item_delivered")

	# Sofort naechstes Item ankuendigen.
	# Nach Item 4 gibt es keinen weiteren Auftrag.
	if (
		not shopping_finished
		and next_item_index < item_textures.size()
	):
		_show_mother_request(next_item_index)



func _on_level_changed(next_level: int) -> void:
	current_level = next_level
	delivery_pending = false

	print(
		"[SHOPPING] New requested item: %d."
		% current_level
	)


func _on_shopping_finished() -> void:
	shopping_finished = true
	delivery_pending = true
	request_sequence += 1
	mother_bubble.hide()

	print("[SHOPPING] All four items delivered.")


func _exit_tree() -> void:
	# Ari lebt ausserhalb des Rooms und wird
	# beim Roomwechsel nicht automatisch geloescht.
	if is_instance_valid(carried_sprite):
		carried_sprite.queue_free()

	if is_instance_valid(ari_bubble):
		ari_bubble.queue_free()
