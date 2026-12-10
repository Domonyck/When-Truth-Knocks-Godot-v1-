extends CanvasLayer

const TYPEWRITER_FONT: FontFile = preload("res://WindowsDesktop/JMH Typewriter.otf")

var _label: Label
var _timer_label: Label
var _panel: PanelContainer
var _tween: Tween
var _notification_id: int = 0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root_control := Control.new()
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.offset_left = 80
	_panel.offset_top = 80

	var transparent_style := StyleBoxEmpty.new()
	_panel.add_theme_stylebox_override("panel", transparent_style)

	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.offset_left = 24
	_panel.offset_top = 24
	root_control.add_child(_panel)

	var container := VBoxContainer.new()
	container.add_theme_constant_override("separation", 4)
	_panel.add_child(container)

	_label = Label.new()
	_label.add_theme_font_override("font", TYPEWRITER_FONT)
	_label.add_theme_font_size_override("font_size", 36)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.add_theme_color_override("font_color", Color.WHITE)
	container.add_child(_label)

	_timer_label = Label.new()
	_timer_label.add_theme_font_override("font", TYPEWRITER_FONT)
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	container.add_child(_timer_label)


func show_warning(duration: float = 2.0) -> void:
	_notification_id += 1
	var current_id := _notification_id

	if _tween and _tween.is_valid():
		_tween.kill()

	_label.text = "!"
	_timer_label.text = ""

	_label.add_theme_font_size_override("font_size", 100)
	_label.add_theme_color_override("font_color", Color.RED)

	_panel.modulate.a = 1.0

	# Rapidly flash the warning.
	_tween = create_tween()
	_tween.set_loops()

	_tween.tween_property(_panel, "modulate:a", 0.15, 0.12)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.12)

	# Keep the warning visible for the requested duration.
	await get_tree().create_timer(duration).timeout

	# Stop if another notification replaced this one.
	if current_id != _notification_id:
		return

	if _tween and _tween.is_valid():
		_tween.kill()

	_panel.modulate.a = 0.0

	# Restore the normal message appearance.
	_label.add_theme_font_size_override("font_size", 36)
	_label.add_theme_color_override("font_color", Color.WHITE)


func show_message(text: String, duration: float = 10.0, blink: bool = true) -> void:
	_notification_id += 1
	var current_id := _notification_id

	if _tween and _tween.is_valid():
		_tween.kill()

	_label.text = text
	_label.add_theme_font_size_override("font_size", 36)
	_label.add_theme_color_override("font_color", Color.DARK_ORANGE if blink else Color.WHITE)

	_panel.modulate.a = 1.0

	# Same rapid flash as show_warning()
	if blink:
		_tween = create_tween()
		_tween.set_loops()
		_tween.tween_property(_panel, "modulate:a", 0.15, 0.12)
		_tween.tween_property(_panel, "modulate:a", 1.0, 0.12)

	var remaining := duration

	while remaining > 0.0:
		await get_tree().create_timer(0.1).timeout

		if current_id != _notification_id:
			return

		remaining -= 0.1

	_timer_label.text = ""

	# Stop the blinking, then fade out as before
	if _tween and _tween.is_valid():
		_tween.kill()
	_panel.modulate.a = 1.0

	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.4)
	
func hide_warning() -> void:
	_notification_id += 1          # makes any pending show_warning() await exit early
	if _tween and _tween.is_valid():
		_tween.kill()
	_panel.modulate.a = 0.0
	_label.add_theme_font_size_override("font_size", 36)
	_label.add_theme_color_override("font_color", Color.WHITE)
