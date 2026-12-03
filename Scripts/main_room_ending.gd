extends Node3D

## MainRoomEnding flow:
##  1. The black "A week later" screen carried over from the main room fades out.
##  2. Camera locks, the investigator talks about checking the newspaper.
##  3. The player explores freely until they have read the newspaper.
##  4. Camera locks again, final lines, then the player is free to leave through the door.

const DIALOGUE_UI_SCENE: PackedScene = preload("res://dialogue_ui.tscn")   # same box GameManager uses
@export var Title: TextureRect
## Where the camera looks while the box is up. Left empty, one is created at the same spot as WitnessTarget in the main room.
@export var lock_target: Marker3D
@export var start_delay: float = 0.8
@export var overlay_fade_duration: float = 2.0
@export var fade_in_duration: float = 0.6

@export_group("End Messages")
## Lines shown one at a time on the black screen. **text** becomes bold + highlight colour.
@export var end_messages: Array[String] = [
	"In the Philippines, **3,892** child abuse cases were served by the Department of Social Welfare and Development in 2024.",
	"Behind every number is a child. A life. **A future that deserves protection.**",
	"A lack of evidence does not mean a lack of victims. **An unresolved case does not mean the search should end.**",
	"Speak up. Report suspected abuse and exploitation. Help protect children.",
	"Do not ignore the missing. Do not silence the unheard.",
]
## Seconds each line takes to fade IN (one value per line, same order as end_messages).
@export var message_fade_in_times: PackedFloat32Array = [2.0, 2.0, 2.0, 2.0, 2.0]
## Seconds each line stays fully visible.
@export var message_hold_times: PackedFloat32Array = [4.0, 4.0, 5.0, 4.0, 4.0]
## Seconds each line takes to fade OUT.
@export var message_fade_out_times: PackedFloat32Array = [1.5, 1.5, 1.5, 1.5, 1.5]
## Pause on black between one line and the next.
@export var message_gap: float = 0.8
@export var highlight_color: Color = Color(0.85, 0.1, 0.1)
@export var message_font: Font
@export var message_bold_font: Font
@export var message_font_size: int = 36
@export var message_color: Color = Color.WHITE
@export var message_max_width: float = 1000.0

@export_group("Title Card")
@export var title_fade_in: float = 2.0
@export var title_hold: float = 4.0
@export var title_fade_out: float = 2.0

@export_group("Credits")
## **text** = heading (uses the bold font + heading colour).
@export_multiline var credits_text: String = "**Project Head**\nDominique Valencia\n\n**Developers**\nChristian Josef Agsao\nJude Homer Olea\nKarl Matthew Bañas\n\n**Special thanks to:**\nKatrina Louise Walton\nKenn Howell De los Reyes\nMariane Ynna Nidea"
@export var credits_font: Font
@export var credits_bold_font: Font
@export var credits_font_size: int = 32
@export var credits_color: Color = Color.WHITE
@export var credits_heading_color: Color = Color.WHITE
## Total time for the credits to travel across the screen.
@export var credits_scroll_duration: float = 18.0
## true = classic credits roll (text rises up the screen). false = text moves downward.
@export var credits_scroll_up: bool = true
@export var credits_fade_in: float = 1.0

@export_group("Final Message")
@export_multiline var final_text: String = "Thank you for stepping into this investigation. Thank you for pursuing the truth, and for giving this story the attention it deserves."
@export var final_fade_in: float = 3.0
@export var final_fade_out: float = 3.0
@export var final_font: Font
@export var final_font_size: int = 36
@export var final_color: Color = Color.WHITE
@export var final_hold: float = 10.0
@export_group("")

signal ending_sequence_finished

@onready var bg1: AudioStreamPlayer = $AndriigSleepSleepMusic576447
@onready var bg2: AudioStreamPlayer = $FreesoundCommunityMorningSmallTownBirdsDovesRobinsCrowsChickadeesGolden19082318937
@onready var bg3: AudioStreamPlayer = $MatthewCWrightAutumnWaltzPianoQuotwaltzOfGoldenDaylightquot582801
var intro_lines: Array[String] = [
	"A week already... time moves strangely after a case like this.",
	"The papers should have caught up with everything by now. I should check the newspaper today.",
]
var outro_lines: Array[String] = [
	"So it's all there in print. The work here is done. It's time I left.",
	"But evil can't truly be removed. Cut it down in one place and it takes root in another, wearing a different face.",
	"And Maya is still missing. Still out there somewhere. But she won't stay lost. Not anymore, not with the whole world finally looking.",
	"Every lie grows heavier the longer it's carried. Sooner or later it breaks, and it won't be long before all of it is exposed.",
	"Darkness only wins when no one is brave enough to keep knocking on its door.",
	"Until another day... until the day truth comes knocking. And when it does, I'll be here to answer.",
]

signal dialogue_finished

var dialogue_ui: CanvasLayer
var name_label: Control
var dialogue_label: RichTextLabel
var accept_button: Control
var decline_button: Control

var _lines: Array[String] = []
var _index: int = 0
var _open: bool = false
var _unlock_camera_after: bool = true
var _type_tween: Tween = null
var _box_tween: Tween = null
var door_closing: bool = false
@onready var newspaper_area: Area3D = get_node_or_null("newspaper/Area3D")
@onready var door_area: Area3D = get_node_or_null("door/Area3D")
@onready var news_layer: CanvasLayer = get_node_or_null("news")


func _ready() -> void:
	if Title == null: Title = get_node_or_null("news/Title")
	dominic.set_events_paused(true)
	_build_dialogue_ui()
	_ensure_lock_target()
	_run_ending()


func _run_ending() -> void:
	_set_interactions_locked(true)
	_lock_camera()   # locked while still hidden behind the black screen

	await _fade_out_carried_overlay()
	await get_tree().create_timer(start_delay, false).timeout

	# 1) "I should check the newspaper today"
	await _play_dialogue(intro_lines)

	# 2) Free exploration until the newspaper has been read
	_set_interactions_locked(false)
	await _wait_for_newspaper_read()

	# 3) Final lines, camera locked again
	_set_interactions_locked(true)
	await get_tree().create_timer(0.6, false).timeout
	await _play_dialogue(outro_lines)
	_set_interactions_locked(false)   # the player can now leave through the door


# ---------------- BLACK "A WEEK LATER" SCREEN FROM THE MAIN ROOM ----------------
func _fade_out_carried_overlay() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	var overlay := get_tree().get_first_node_in_group("ending_fade_overlay")
	if overlay == null:
		return
	var tween := create_tween().set_parallel(true)
	for child in overlay.get_children():
		if child is CanvasItem:
			tween.tween_property(child, "modulate:a", 0.0, overlay_fade_duration)
			for sub in child.get_children():
				if sub is CanvasItem:
					tween.tween_property(sub, "modulate:a", 0.0, overlay_fade_duration * 0.6)
	await tween.finished
	overlay.queue_free()


# ---------------- NEWSPAPER ----------------
func _news_is_open() -> bool:
	if news_layer == null or not news_layer.visible:
		return false
	for n in news_layer.get_children():
		if n is CanvasItem and n.visible:
			return true
	return false

## Returns once the news pages have been opened and then closed again.
func _wait_for_newspaper_read() -> void:
	var was_open := false
	var closed_for := 0.0
	while is_inside_tree():
		await get_tree().process_frame
		if _news_is_open():
			was_open = true
			closed_for = 0.0
		elif was_open:
			closed_for += get_process_delta_time()
			if closed_for >= 0.35:   # small debounce so flipping between pages doesn't count as closing
				return


# ---------------- CAMERA / INTERACTION LOCKS ----------------
func _ensure_lock_target() -> void:
	if lock_target:
		return
	lock_target = Marker3D.new()
	lock_target.name = "DialogueLockTarget"
	add_child(lock_target)
	lock_target.global_position = Vector3(3.3450756, 56.962513, 10.651829)   # same as WitnessTarget in MainRoom

func _get_camera() -> Node:
	var cam := get_tree().get_first_node_in_group("player_camera")
	if cam == null:
		cam = get_node_or_null("Camera3D")
	return cam

func _lock_camera() -> void:
	var cam := _get_camera()
	if cam and lock_target and cam.has_method("lock_on_target"):
		cam.lock_on_target(lock_target)

func _unlock_camera() -> void:
	var cam := _get_camera()
	if cam and cam.has_method("unlock_camera"):
		cam.unlock_camera()

## Stops the newspaper / door from being clicked while the box is up.
func _set_interactions_locked(locked: bool) -> void:
	for area in [newspaper_area, door_area]:
		if area == null:
			continue
		area.input_ray_pickable = not locked
		for c in area.get_children():
			if c is CollisionShape3D or c is CollisionPolygon3D:
				c.set_deferred("disabled", locked)


# ---------------- DIALOGUE BOX (same scene + behaviour as GameManager) ----------------
func _build_dialogue_ui() -> void:
	dialogue_ui = DIALOGUE_UI_SCENE.instantiate()
	add_child(dialogue_ui)
	dialogue_ui.visible = false
	name_label = dialogue_ui.get_node_or_null("Control/NameLabel")
	dialogue_label = dialogue_ui.get_node_or_null("Control/DialogueLabel")
	accept_button = dialogue_ui.get_node_or_null("Control/Accept")
	decline_button = dialogue_ui.get_node_or_null("Control/Decline")

func _play_dialogue(lines: Array[String], unlock_camera_after: bool = true) -> void:
	if lines.is_empty() or _open or dialogue_label == null:
		return
	_lines = lines
	_index = 0
	_unlock_camera_after = unlock_camera_after

	_lock_camera()
	if name_label: name_label.visible = false
	if accept_button: accept_button.visible = false
	if decline_button: decline_button.visible = false

	if _box_tween and _box_tween.is_valid():
		_box_tween.kill()
	dialogue_ui.visible = true
	if dialogue_ui.get_child_count() > 0:
		var ui_root = dialogue_ui.get_child(0)
		if "modulate" in ui_root:
			ui_root.modulate.a = 0.0
			_box_tween = create_tween()
			_box_tween.tween_property(ui_root, "modulate:a", 1.0, 0.5)

	_open = true
	_show_line(0)
	await dialogue_finished

func _show_line(idx: int) -> void:
	if idx >= _lines.size():
		return
	dialogue_label.text = "[i]" + _lines[idx] + "[/i]\n[i][color=#aaaaaa](Click to continue...)[/color][/i]"
	dialogue_label.visible_characters = 0

	var total_chars := dialogue_label.get_total_character_count()
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_type_tween = create_tween()
	_type_tween.tween_property(dialogue_label, "visible_characters", total_chars, total_chars * 0.01)

func _input(event: InputEvent) -> void:
	if not _open or Engine.get_meta("menu_paused", false):
		return

	var advance := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	elif event.is_action_pressed("ui_accept"):
		advance = true
	if not advance:
		return

	get_viewport().set_input_as_handled()

	# First click finishes the typing, the next one advances
	if _type_tween and _type_tween.is_valid() and _type_tween.is_running():
		_type_tween.kill()
		dialogue_label.visible_characters = -1
		return

	_index += 1
	if _index < _lines.size():
		_show_line(_index)
	else:
		_close_dialogue()

func _close_dialogue() -> void:
	_open = false
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_type_tween = null

	if _unlock_camera_after:
		_unlock_camera()

	if dialogue_ui.get_child_count() > 0:
		var ui_root = dialogue_ui.get_child(0)
		if "modulate" in ui_root:
			if _box_tween and _box_tween.is_valid():
				_box_tween.kill()
			_box_tween = create_tween()
			_box_tween.tween_property(ui_root, "modulate:a", 0.0, 0.4)
			await _box_tween.finished
	dialogue_ui.visible = false
	dialogue_finished.emit()
	
func _on_close_door_button_pressed() -> void:
	if door_closing:
		return
		
	door_closing = true
	_set_interactions_locked(true)
	await get_tree().create_timer(0.84).timeout
	cut_to_scene()
	bg1.stop()
	bg2.stop()
	await get_tree().create_timer(2).timeout
	bg3.play()
	await get_tree().create_timer(3).timeout
	await _play_end_sequence()

func cut_to_scene(hold_black: float = 2.0) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	get_tree().root.add_child(layer)
	_black_layer = layer

# ---------------- END SEQUENCE (runs after the door-closing black screen) ----------------
var _end_layer: CanvasLayer
var _black_layer: CanvasLayer   # set by cut_to_scene()

func _play_end_sequence() -> void:
	# Layer 129 sits above the black cover that cut_to_scene() puts on layer 128.
	_end_layer = CanvasLayer.new()
	_end_layer.layer = 129
	_end_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_end_layer)

	# 1) Messages, one at a time: fade in -> hold -> fade out
	for i in end_messages.size():
		await _show_message(i)
		await _wait(message_gap)

	# 2) Title card
	await _show_title()
	await _wait(message_gap)

	# 3) Scrolling credits
	await _roll_credits()
	await _wait(message_gap)

	# 4) Final thank-you (stays on screen)
	await _show_final_text()
	ending_sequence_finished.emit()
	if is_instance_valid(_black_layer):
		_black_layer.queue_free()
	
	get_tree().change_scene_to_file("res://TitleScreen.tscn")


func _show_message(i: int) -> void:
	var label := _make_label(message_font, message_bold_font, message_font_size, message_color)
	label.custom_minimum_size.x = message_max_width
	label.text = "[center]" + _markup(end_messages[i], highlight_color) + "[/center]"
	label.modulate.a = 0.0
	var holder := _add_centered(label)
	await _fade(label, 1.0, _time_at(message_fade_in_times, i, 2.0))
	await _wait(_time_at(message_hold_times, i, 4.0))
	await _fade(label, 0.0, _time_at(message_fade_out_times, i, 1.5))
	holder.queue_free()


func _show_title() -> void:
	if Title == null:
		return
	# Title lives on the "news" layer, which is below the black cover, so move it above.
	if Title.get_parent() != _end_layer:
		Title.reparent(_end_layer)
	Title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	Title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Title.modulate.a = 0.0
	Title.visible = true
	await _fade(Title, 1.0, title_fade_in)
	await _wait(title_hold)
	await _fade(Title, 0.0, title_fade_out)
	Title.visible = false


func _roll_credits() -> void:
	var vp := get_viewport().get_visible_rect().size
	var label := _make_label(credits_font, credits_bold_font, credits_font_size, credits_color)
	label.custom_minimum_size.x = vp.x
	label.text = "[center]" + _markup(credits_text, credits_heading_color) + "[/center]"
	label.modulate.a = 0.0
	_end_layer.add_child(label)
	# let the label lay itself out so its real height is known
	await get_tree().process_frame
	await get_tree().process_frame
	var h := maxf(label.size.y, float(label.get_content_height()))

	var start_y := vp.y if credits_scroll_up else -h
	var end_y := -h if credits_scroll_up else vp.y
	label.position = Vector2(0.0, start_y)

	var fade := create_tween()
	fade.tween_property(label, "modulate:a", 1.0, maxf(credits_fade_in, 0.01))
	var scroll := create_tween()
	scroll.tween_property(label, "position:y", end_y, credits_scroll_duration)
	await scroll.finished
	label.queue_free()


func _show_final_text() -> void:
	var label := _make_label(final_font, null, final_font_size, final_color)
	label.custom_minimum_size.x = message_max_width
	label.text = "[center]" + final_text + "[/center]"
	label.modulate.a = 0.0
	_add_centered(label)
	await _fade(label, 1.0, final_fade_in)
	await _wait(final_hold)
	# Text and music fade out together
	if bg3.playing and final_fade_out > 0.0:
		var audio_tween := create_tween()
		audio_tween.tween_property(bg3, "volume_db", -80.0, final_fade_out)
	await _fade(label, 0.0, final_fade_out)
	bg3.stop()

# ---- helpers ----
## Turns **text** into bold + coloured BBCode.
func _markup(s: String, color: Color) -> String:
	var re := RegEx.new()
	re.compile("\\*\\*(.+?)\\*\\*")
	return re.sub(s, "[b][color=#%s]$1[/color][/b]" % color.to_html(false), true)

func _make_label(font: Font, bold_font: Font, size: int, color: Color) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("default_color", color)
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size)
	if font:
		l.add_theme_font_override("normal_font", font)
	if bold_font:
		l.add_theme_font_override("bold_font", bold_font)
	elif font:
		# no bold font assigned: fake one from the normal font so [b] still matches the style
		var fv := FontVariation.new()
		fv.base_font = font
		fv.variation_embolden = 0.8
		l.add_theme_font_override("bold_font", fv)
	return l

func _add_centered(control: Control) -> CenterContainer:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_layer.add_child(holder)
	holder.add_child(control)
	return holder

func _fade(item: CanvasItem, to: float, duration: float) -> void:
	if duration <= 0.0:
		item.modulate.a = to
		return
	var tw := create_tween()
	tw.tween_property(item, "modulate:a", to, duration)
	await tw.finished

func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout

func _time_at(arr: PackedFloat32Array, i: int, fallback: float) -> float:
	return arr[i] if i < arr.size() else fallback
