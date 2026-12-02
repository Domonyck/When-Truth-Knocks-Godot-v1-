extends Area3D

signal ending_reached
signal door_closed_final

@onready var animation_player: AnimationPlayer = $"../AnimationPlayer"
@onready var creak_sound: AudioStreamPlayer = $OpenAndCloseCreakingDoorwav36256

@export var go_out_button: Button
@export var go_back_button: Button
@export var close_door_button: Button
@export var ending_marker: Marker3D
@export var zoom_duration: float = 2.0

var _menu_paused := false
var is_open := false
var is_animating := false
var choosing := false
var awaiting_final_close := false
var is_transitioning := false
var newspaper_read := false:
	set(value):
		newspaper_read = value
		if choosing:
			_set_buttons_visible(true)

var _saved_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _active_camera: Camera3D = null
var _original_transform: Transform3D
var _has_original := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_set_buttons_visible(false)
	_set_final_button_visible(false)

	if go_out_button != null:
		go_out_button.pressed.connect(_on_go_out)
	if go_back_button != null:
		go_back_button.pressed.connect(_on_go_back)
	if close_door_button != null:
		close_door_button.pressed.connect(_on_close_door_confirmed)


func _process(_delta: float) -> void:
	var menu_paused: bool = Engine.get_meta("menu_paused", false)
	if menu_paused != _menu_paused:
		_menu_paused = menu_paused
		_apply_pause_mode(menu_paused)


func _apply_pause_mode(freeze: bool) -> void:
	var mode := Node.PROCESS_MODE_PAUSABLE if freeze else Node.PROCESS_MODE_ALWAYS
	animation_player.process_mode = mode
	creak_sound.process_mode = mode


func interact() -> void:
	if is_animating or choosing or awaiting_final_close or is_transitioning:
		return

	if not is_open:
		await _open_door()
		# Same as door.gd: let the creak play for 1 second, then pause it and show the choices
		await get_tree().create_timer(1.0).timeout
		# Make sure the player hasn't already closed the door during this 1 second wait
		if is_open and not is_animating:
			creak_sound.stream_paused = true
			_show_choices()
	else:
		_close_door()


func open_door() -> void:
	if is_open or is_animating or is_transitioning:
		return
	await _open_door()


func close_door() -> void:
	if not is_open or is_animating or is_transitioning:
		return
	_close_door()


func _open_door() -> void:
	is_animating = true
	is_open = true
	creak_sound.stream_paused = false
	creak_sound.play()
	animation_player.play("door_open")
	await animation_player.animation_finished
	is_animating = false


func _close_door() -> void:
	is_animating = true
	is_open = false
	creak_sound.stream_paused = false
	if not creak_sound.playing:
		creak_sound.play()
	animation_player.play("door_open", -1, -1.58, true)
	await animation_player.animation_finished
	is_animating = false


func _show_choices() -> void:
	choosing = true
	_saved_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_buttons_visible(true)


func _hide_choices(restore_mouse := true, keep_audio_paused := false) -> void:
	choosing = false
	if not keep_audio_paused:
		creak_sound.stream_paused = false   # an option was chosen: let the creak continue
	_set_buttons_visible(false)
	if restore_mouse:
		Input.mouse_mode = _saved_mouse_mode


func _set_buttons_visible(value: bool) -> void:
	if go_back_button != null:
		go_back_button.visible = value

	# "Go Out" only appears if choosing is active AND newspaper_read is true
	if go_out_button != null:
		go_out_button.visible = value and newspaper_read


func _set_final_button_visible(value: bool) -> void:
	if close_door_button != null:
		close_door_button.visible = value


func _on_go_back() -> void:
	creak_sound.stream_paused = false
	_hide_choices()

	if _active_camera != null and _has_original:
		await _move_camera_to(_original_transform, 0.8)
		_restore_camera_control()
		_has_original = false

	_close_door()


func _on_go_out() -> void:
	if not newspaper_read or is_transitioning or awaiting_final_close:
		return

	# Keep audio paused while the camera moves out to ending_marker
	_hide_choices(false, true)
	_set_final_button_visible(false)
	creak_sound.stream_paused = true

	_active_camera = get_tree().get_first_node_in_group("player_camera") as Camera3D
	if _active_camera == null:
		_active_camera = get_viewport().get_camera_3d()

	if _active_camera == null or ending_marker == null:
		# Don't leave the player stuck with hidden choices and paused audio if a reference is missing.
		creak_sound.stream_paused = false
		is_transitioning = false
		_show_choices()
		return

	is_transitioning = true
	_original_transform = _active_camera.global_transform
	_has_original = true

	_active_camera.set_process(false)
	_active_camera.set_process_input(false)
	_active_camera.set_physics_process(false)

	await _move_camera_to(ending_marker.global_transform, zoom_duration)
	is_transitioning = false

	# Final confirmation prompt once camera reaches ending_marker
	awaiting_final_close = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_final_button_visible(true)
	ending_reached.emit()


func _on_close_door_confirmed() -> void:
	if not awaiting_final_close:
		return

	awaiting_final_close = false
	_set_final_button_visible(false)
	Input.mouse_mode = _saved_mouse_mode

	# Resume creak audio and play/resume door closing animation
	creak_sound.stream_paused = false
	if not creak_sound.playing:
		creak_sound.play()

	await _close_door()
	door_closed_final.emit()


func _move_camera_to(target_transform: Transform3D, duration: float) -> void:
	if _active_camera == null:
		return

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_active_camera, "global_transform", target_transform, duration)
	await tween.finished


func _restore_camera_control() -> void:
	if _active_camera == null:
		return
	_active_camera.set_process(true)
	_active_camera.set_process_input(true)
	_active_camera.set_physics_process(true)
