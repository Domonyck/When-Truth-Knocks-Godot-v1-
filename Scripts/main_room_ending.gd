extends Node3D

## MainRoomEnding flow:
##  1. The black "A week later" screen carried over from the main room fades out.
##  2. Camera locks, the investigator talks about checking the newspaper.
##  3. The player explores freely until they have read the newspaper.
##  4. Camera locks again, final lines, then the player is free to leave through the door.

const DIALOGUE_UI_SCENE: PackedScene = preload("res://dialogue_ui.tscn")   # same box GameManager uses

## Where the camera looks while the box is up. Left empty, one is created at the same spot as WitnessTarget in the main room.
@export var lock_target: Marker3D
@export var start_delay: float = 0.8
@export var overlay_fade_duration: float = 2.0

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

@onready var newspaper_area: Area3D = get_node_or_null("newspaper/Area3D")
@onready var door_area: Area3D = get_node_or_null("door/Area3D")
@onready var news_layer: CanvasLayer = get_node_or_null("news")


func _ready() -> void:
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
