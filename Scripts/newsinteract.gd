extends Area3D
## Newspaper interaction (MainRoomEnding).
## Click the newspaper -> blur + news1. After `advance_delay` seconds a click shows news2.
## Mouse wheel zooms (towards the cursor), left-click drag pans. Clicking news2 closes it
## and marks doorending.gd's `newspaper_read` as true (which reveals the "Go Out" button).
## Right-click closes early (without counting as "read" unless news2 was reached).

@export var news_layer: CanvasLayer
@export var background_blur: Control
@export var news1: TextureRect
@export var news2: TextureRect
@export var door_ending: Area3D   # the Area3D with doorending.gd
@export var advance_delay: float = 3.0   # seconds before news1 -> news2 click is allowed
@export var close_delay: float = 3.0     # seconds before news2 can be closed by click
@export var zoom_step: float = 1.12
@export var min_zoom_factor: float = 0.6  # relative to the "fit to screen" scale
@export var max_zoom_factor: float = 5.0
@export var drag_threshold: float = 6.0   # pixels of movement before a press counts as a drag
@onready var page_turn: AudioStreamPlayer = $"../../XpmonsterTurningPageInABook419580"
var is_reading := false
var _stage := 0            # 0 = closed, 1 = news1, 2 = news2
var _stage_id := 0         # bumps on every stage change so old timers can bail out
var _can_advance := false
var _page: TextureRect = null
var _fit_scale := 1.0
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var _saved_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _cam: Camera3D = null
var _hint: Label = null


func _ready() -> void:
	# Default node paths for this scene layout (Area3D is under "newspaper", which is under the scene root)
	if news_layer == null: news_layer = get_node_or_null("../../news")
	if background_blur == null: background_blur = get_node_or_null("../../news/BackgroundBlur")
	if news1 == null: news1 = get_node_or_null("../../news/news1")
	if news2 == null: news2 = get_node_or_null("../../news/news2")
	if door_ending == null: door_ending = get_node_or_null("../../door/Area3D")

	if news_layer == null or news1 == null or news2 == null:
		push_warning("newsinteract: news CanvasLayer / news1 / news2 not found, assign them in the inspector.")
		return

	# Small helper text at the bottom of the screen
	_hint = Label.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 24)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -24.0
	news_layer.add_child(_hint)

	_hide_all()


## Called by the player's raycast click, same convention as doorending.gd
func interact() -> void:
	if is_reading or news_layer == null:
		return
	_open()


func _hide_all() -> void:
	news_layer.visible = false
	if background_blur: background_blur.visible = false
	news1.visible = false
	news2.visible = false
	if _hint: _hint.text = ""


func _open() -> void:
	is_reading = true
	_pressing = false
	_dragged = false
	_saved_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_camera_enabled(false)

	news_layer.visible = true
	if background_blur: background_blur.visible = true
	news2.visible = false
	_go_to_stage(1)


func _go_to_stage(stage: int) -> void:
	_stage = stage
	_stage_id += 1
	var my_id := _stage_id

	if page_turn:
		page_turn.play()

	news1.visible = stage == 1
	news2.visible = stage == 2
	_fit_page(news1 if stage == 1 else news2)

	_can_advance = false
	_update_hint()
	var delay := advance_delay if stage == 1 else close_delay
	await get_tree().create_timer(delay, false).timeout
	if my_id != _stage_id or not is_reading:
		return
	_can_advance = true
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	var base := "Scroll to zoom  •  Drag to move"
	if not _can_advance:
		_hint.text = base
	elif _stage == 1:
		_hint.text = base + "  •  Click to turn the page"
	else:
		_hint.text = base + "  •  Click to put the newspaper down"


func _close() -> void:
	var finished := _stage == 2
	is_reading = false
	_stage = 0
	_stage_id += 1
	_can_advance = false
	_pressing = false
	_dragged = false
	_hide_all()
	Input.mouse_mode = _saved_mouse_mode
	_set_camera_enabled(true)

	if finished and door_ending != null:
		door_ending.newspaper_read = true   # setter in doorending.gd reveals "Go Out"


func _set_camera_enabled(enabled: bool) -> void:
	if not enabled and _cam == null:
		_cam = get_tree().get_first_node_in_group("player_camera") as Camera3D
		if _cam == null:
			_cam = get_viewport().get_camera_3d()
	if _cam == null:
		return
	_cam.set_process(enabled)
	_cam.set_process_input(enabled)
	_cam.set_physics_process(enabled)
	if enabled:
		_cam = null


# ---------------- zoom / drag ----------------
func _fit_page(page: TextureRect) -> void:
	_page = page
	var view := get_viewport().get_visible_rect().size
	var size := page.size
	if size.y <= 0.0:
		size = page.texture.get_size() if page.texture else Vector2(1294, 2000)
	_fit_scale = view.y / size.y   # fit the full height on screen
	page.pivot_offset = Vector2.ZERO
	page.scale = Vector2.ONE * _fit_scale
	page.position = (view - size * _fit_scale) * 0.5


func _zoom_at(mouse: Vector2, factor: float) -> void:
	if _page == null:
		return
	var s0 := _page.scale.x
	var s1 := clampf(s0 * factor, _fit_scale * min_zoom_factor, _fit_scale * max_zoom_factor)
	if is_equal_approx(s0, s1):
		return
	var image_point := (mouse - _page.position) / s0   # point of the image under the cursor
	_page.scale = Vector2.ONE * s1
	_page.position = mouse - image_point * s1           # keep it under the cursor
	_clamp_page()


func _clamp_page() -> void:
	var view := get_viewport().get_visible_rect().size
	var size := _page.size * _page.scale
	var pos := _page.position
	# If the page is smaller than the screen on an axis, centre it; otherwise keep it covering the screen
	pos.x = (view.x - size.x) * 0.5 if size.x <= view.x else clampf(pos.x, view.x - size.x, 0.0)
	pos.y = (view.y - size.y) * 0.5 if size.y <= view.y else clampf(pos.y, view.y - size.y, 0.0)
	_page.position = pos


func _on_click() -> void:
	if not _can_advance:
		return
	if _stage == 1:
		_go_to_stage(2)
	elif _stage == 2:
		_close()


func _input(event: InputEvent) -> void:
	if not is_reading or Engine.get_meta("menu_paused", false):
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed: _zoom_at(mb.position, zoom_step)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed: _zoom_at(mb.position, 1.0 / zoom_step)
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_pressing = true
					_dragged = false
					_press_pos = mb.position
					
				else:
					# Only a press that happened while reading, and wasn't a drag, counts as a click
					var was_click := _pressing and not _dragged
					_pressing = false
					if was_click:
						_on_click()
			MOUSE_BUTTON_RIGHT:
				if mb.pressed: _close()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pressing:
		var mm := event as InputEventMouseMotion
		if not _dragged and mm.position.distance_to(_press_pos) > drag_threshold:
			_dragged = true
		if _dragged and _page != null:
			_page.position += mm.relative
			_clamp_page()
		get_viewport().set_input_as_handled()
