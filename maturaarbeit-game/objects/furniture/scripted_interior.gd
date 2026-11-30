extends RefCounted

# ==========================================
# ROOM LAYOUTS
# ==========================================

const GROUP := &"scripted_furniture"
const WOOD := Color("#765950")
const NEUTRAL := Color("#857568")
const BLUE := Color("#506787")
const GREEN := Color("#75816a")

static func populate(room: Node2D, profile: String) -> void:
	if room.has_meta("scripted_interior_ready"):
		return
	room.set_meta("scripted_interior_ready", true)

	if profile == "kindergarten":
		# Exact requested area: x 0..320, y -1200..-1020.
		# Decorative only here: the existing building TileMap owns collision.
		_add(room, Rect2(18, -1192, 90, 28), "shelf", WOOD, false)
		_add(room, Rect2(212, -1192, 90, 28), "shelf", GREEN, false)
		_add(room, Rect2(26, -1137, 66, 30), "table", Color("#a4875d"), false)
		_add(room, Rect2(228, -1137, 66, 30), "table", Color("#a4875d"), false)
		_add(room, Rect2(36, -1095, 20, 20), "seat", Color("#a36d64"), false)
		_add(room, Rect2(64, -1095, 20, 20), "seat", GREEN, false)
		_add(room, Rect2(236, -1095, 20, 20), "seat", GREEN, false)
		_add(room, Rect2(264, -1095, 20, 20), "seat", Color("#a36d64"), false)
		_add(room, Rect2(119, -1190, 30, 20), "picture", WOOD, false)
		_add(room, Rect2(171, -1190, 30, 20), "picture", WOOD, false)
		# Keep the center corridor and the scripted exit at x=180 clear.

	elif profile == "home":
		# Living area: furniture against edges, away from the father route.
		_add(room, Rect2(-232, -113, 82, 32), "sofa", GREEN, true)
		_add(room, Rect2(-208, -45, 44, 24), "table", WOOD, true)
		_add(room, Rect2(-133, -211, 54, 26), "shelf", NEUTRAL, true)
		_add(room, Rect2(-213, -155, 36, 22), "picture", WOOD, false)
		_add(room, Rect2(-115, -250, 40, 22), "picture", WOOD, false)
		_add(room, Rect2(78, -15, 28, 24), "picture", NEUTRAL, false)

		# Ari's room: blue accents, existing desk and electronics untouched.
		_add(room, Rect2(250, -253, 56, 72), "bed", BLUE, true)
		_add(room, Rect2(502, -252, 56, 24), "shelf", BLUE, true)
		_add(room, Rect2(451, -300, 42, 23), "picture", BLUE, false)

		# Neutral corridor art; closed parent-room doors stay untouched.
		_add(room, Rect2(83, -549, 34, 22), "picture", NEUTRAL, false)
		_add(room, Rect2(272, -549, 34, 22), "picture", WOOD, false)


# ==========================================
# REUSABLE PIXEL-STYLE FURNITURE
# ==========================================

static func _add(room: Node2D, area: Rect2, kind: String, tint: Color, solid: bool) -> void:
	var item: Node2D
	if solid:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := RectangleShape2D.new()
		shape.size = area.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = Vector2(0, -area.size.y * 0.5)
		body.add_child(collider)
		item = body
	else:
		item = Node2D.new()

	item.name = "Interior_" + kind
	item.position = area.position + Vector2(area.size.x * 0.5, area.size.y)
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	room.add_child(item, true)

	if kind != "picture":
		item.add_to_group(GROUP)
		item.set_meta("dust_footprint", Rect2(room.to_global(area.position), area.size))
	else:
		item.z_index = 3

	var w := area.size.x
	var h := area.size.y
	var x := -w * 0.5
	var y := -h
	var edge := tint.darkened(0.46)
	var highlight := tint.lightened(0.22)
	var shadow := tint.darkened(0.23)

	# Hard pixel edges and flat color blocks, no high-resolution textures.
	_rect(item, Rect2(x, y, w, h), edge)
	_rect(item, Rect2(x + 2, y + 2, w - 4, h - 4), tint)

	match kind:
		"sofa":
			_rect(item, Rect2(x + 3, y + 3, w - 6, 10), shadow)
			_rect(item, Rect2(x + 9, y + 13, w - 18, h - 18), highlight)
			_rect(item, Rect2(-1, y + 13, 2, h - 18), shadow)
			_rect(item, Rect2(x + 3, y + 9, 6, h - 12), tint.lightened(0.10))
			_rect(item, Rect2(x + w - 9, y + 9, 6, h - 12), tint.lightened(0.10))
		"bed":
			_rect(item, Rect2(x + 4, y + 4, w - 8, 15), Color("#c8c9c9"))
			_rect(item, Rect2(x + 4, y + 21, w - 8, h - 25), highlight)
			_rect(item, Rect2(x + 4, y + 21, w - 8, 5), shadow)
		"shelf":
			for i in range(1, 4):
				var xx := x + roundf(w * float(i) / 4.0)
				_rect(item, Rect2(xx - 1, y + 4, 2, h - 8), edge)
			for i in range(4):
				var xx := x + 4 + roundf((w - 8) * float(i) / 4.0)
				var book_color := highlight if i % 2 == 0 else shadow
				_rect(item, Rect2(xx, y + 5, maxf(4.0, w / 4.0 - 8.0), 10), book_color)
		"table":
			_rect(item, Rect2(x + 3, y + 3, w - 6, h - 8), highlight)
			_rect(item, Rect2(x + 3, -5, 5, 3), shadow)
			_rect(item, Rect2(x + w - 8, -5, 5, 3), shadow)
		"seat":
			_rect(item, Rect2(x + 4, y + 5, w - 8, h - 10), highlight)
		"picture":
			_rect(item, Rect2(x + 3, y + 3, w - 6, h - 6), Color("#bba78a"))
			_rect(item, Rect2(x + 6, y + 6, w - 12, h - 12), tint.lightened(0.27))
			_rect(item, Rect2(x + 6, y + h * 0.56, w - 12, h * 0.44 - 6), tint.darkened(0.20))


static func _rect(parent: Node2D, area: Rect2, tint: Color) -> void:
	var shape := Polygon2D.new()
	var a := area.position.round()
	var b := area.end.round()
	shape.polygon = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	shape.color = tint
	parent.add_child(shape)


# ==========================================
# DUST EXCLUSION (BOTH VACUUM SEQUENCES)
# ==========================================

static func excludes_dust(room: Node2D, world_position: Vector2, margin: float = 0.0) -> bool:
	for furniture in room.get_tree().get_nodes_in_group(GROUP):
		if furniture.get_parent() != room:
			continue
		var footprint: Rect2 = furniture.get_meta("dust_footprint", Rect2())
		if footprint.grow(margin).has_point(world_position):
			return true
	return false
