extends CanvasLayer

const GameLog = preload("res://system/game_log.gd")

const COVER_SIZE := Vector2i(280, 396)
const FINALE_RENDERER := preload("res://system/scene4/scene4_finale_director.gd")

var cover_viewport: SubViewport
var previous_size: Vector2i
var previous_pause_state := false


func _ready() -> void:
	layer = 600
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("finale_cover_preview")
	previous_size = get_tree().root.content_scale_size
	previous_pause_state = get_tree().paused
	if not previous_pause_state:
		PauseClock.begin_pause()
	get_tree().paused = true
	get_tree().root.content_scale_size = COVER_SIZE

	cover_viewport = SubViewport.new()
	cover_viewport.size = COVER_SIZE
	cover_viewport.world_2d = World2D.new()
	cover_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cover_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	cover_viewport.gui_disable_input = true
	add_child(cover_viewport)

	var renderer := FINALE_RENDERER.new()
	renderer.cover_preview = true
	cover_viewport.add_child(renderer)

	var display := TextureRect.new()
	display.texture = cover_viewport.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.size = Vector2(COVER_SIZE)
	add_child(display)


func _input(event: InputEvent) -> void:
	if event is not InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	match key.physical_keycode:
		KEY_ESCAPE:
			queue_free()
		KEY_S:
			_save_cover()


func _save_cover() -> void:
	var picture := cover_viewport.get_texture().get_image()
	if picture == null or picture.is_empty():
		return
	picture.resize(COVER_SIZE.x * 8, COVER_SIZE.y * 8, Image.INTERPOLATE_NEAREST)
	var path := "user://finale_cover.png"
	var result := picture.save_png(path)
	if result == OK:
		GameLog.info(["[FINALE COVER] Saved: ", ProjectSettings.globalize_path(path)])
	else:
		GameLog.warning(["[FINALE COVER] PNG save failed: %s" % result])


func _exit_tree() -> void:
	get_tree().root.content_scale_size = previous_size
	if not previous_pause_state:
		PauseClock.end_pause()
	get_tree().paused = previous_pause_state
