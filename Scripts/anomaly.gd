extends Node

@onready var sound_1: AudioStreamPlayer = $FreesoundCommunityWalkingThroughGrass80308
@onready var sound_2: AudioStreamPlayer = $FreesoundCommunityRunningOnGrassWithWetFeet7030
@onready var sound_3: AudioStreamPlayer = $FloraphonicGlassKnock1189096
@onready var sound_4: AudioStreamPlayer = $FloraphonicGlassKnock12189878
@onready var wrong: AudioStreamPlayer = $WrongDecision
@onready var life_lost_1: AudioStreamPlayer = $FastBanging
@onready var life_lost_2: AudioStreamPlayer = $MediumFastBanging
@onready var life_lost_3: AudioStreamPlayer = $SuperFastBanging
var elapsed_time: float = 0.0
var cooldown_timer: float = 0.0

# Variable to hold the local 3D animation player when in a 3D level
var room_anim_player: AnimationPlayer = null
signal blinds_timer_expired

# Emitted when the hidden lives run out. Hook your game-over screen to this if you prefer signals.
signal lives_exhausted

# ------------------------------------------------------------------
# HIDDEN LIVES / "SECURE THE ROOM" CHALLENGE
# ------------------------------------------------------------------
const MAX_LIVES: int = 4

# Optional: scene to load when the lives run out (e.g. "res://GameOver.tscn").
# Leave empty to only emit the lives_exhausted signal.
const GAME_OVER_SCENE: String = "res://gameover2.tscn"

# Game-over sequence timings (seconds)
const GAME_OVER_FADE_OUT: float = 1.5   # fade to black before switching scene
const GAME_OVER_FADE_IN: float = 1.2    # fade from black on the game-over scene
const GAME_OVER_DOOR_HOLD: float = 1.2  # how long the open door stays visible before the fade
const GAME_OVER_CREAK_PAUSE_FRACTION: float = 0.5  # the door creak sound pauses at this point of its length (0.5 = halfway, 1.0 = never)

# Inner monologues played when the last life is lost (edit the text freely)
var gameover_monologue_1: Array[String] = [
	"Why is it so quiet all of a sudden? Even the storm outside has gone still...",
	"And the witnesses... nobody has knocked in a long while. Why aren't they coming anymore?",
]
var gameover_monologue_2: Array[String] = [
	"Again?! Another blackout? This is the last thing I need right now.",
	"Flickering lights, strange noises, and now the power dying at random... What is wrong with this night?",
]
var _run_id: int = 0   # bumps on reset so a running game-over sequence can bail out
# True while GameManager runs its own cutscene (6 AM ending) and borrows the helpers below
var _external_sequence: bool = false

# Seconds the player gets to secure the room, depending on which event played
const WINDOW_NORMAL_WALK: float = 12.5
const WINDOW_FAST_WALK: float = 6.0
const WINDOW_NORMAL_TAP: float = 3.0
const WINDOW_FAST_TAP: float = 3.0
# Seconds the warning stays on screen before game over kicks in.
const GAME_OVER_DELAY: float = 3.0
# Seconds the exclamation-mark warning shows BEFORE the event starts.
# This lead time is NOT part of the event's "secure the room" window.
const WARNING_LEAD_TIME: float = 5.0

# static_body_3d.gd automatically re-opens the blinds 7 seconds after they are closed.
# true  = blinds count as secured if the player closed them at any point during the window
# false = blinds must be closed at the exact moment the time runs out
const BLINDS_COUNT_IF_CLOSED_DURING_WINDOW: bool = true

# Scripts we look for in the room (matched by file name, so node names/paths don't matter).
const SCRIPT_TABLE_LAMP: String = "tablelamp.gd"
const SCRIPT_WALL_LAMP: String = "walllamp.gd"
const SCRIPT_CEILING_FAN: String = "ceilingfan.gd"
const SCRIPT_BLINDS: String = "static_body_3d.gd"
const SCRIPT_COMPUTER: String = "computer_transition.gd"
const SCRIPT_BILLBOARD: String = "Billboard.gd"

var _lives: int = MAX_LIVES
var _challenge_active: bool = false
var _warning_active: bool = false   # true while the pre-event warning is on screen
var _challenge_timer: float = 0.0
var _game_over: bool = false
var _blinds_closed_seen: bool = false
var _node_cache: Dictionary = {}

# While true, nothing in this script advances: no new events, no event cooldown,
# no challenge countdown. The generator minigame turns this on and off.
var events_paused: bool = false

# Life-lost sounds that are waiting for a witness knock / visit to finish.
var _pending_life_audio: Array[int] = []

var blinds_timer: Timer
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("anomaly_manager")   # lets GameManager ask is_anomaly_active()
	_schedule_next_event()
	blinds_timer = Timer.new()
	blinds_timer.one_shot = true
	blinds_timer.process_mode = Node.PROCESS_MODE_ALWAYS # Ticks during 2D overlays
	blinds_timer.timeout.connect(_on_blinds_timer_timeout)
	add_child(blinds_timer)
# anomaly_4.gd (dominic autoload)

# Add this function to clear all active state
func stop_all_audio() -> void:
	if sound_1 and sound_1.playing: sound_1.stop()
	if sound_2 and sound_2.playing: sound_2.stop()
	if sound_3 and sound_3.playing: sound_3.stop()
	if sound_4 and sound_4.playing: sound_4.stop()
	if wrong and wrong.playing: wrong.stop()
	if life_lost_1 and life_lost_1.playing: life_lost_1.stop()
	if life_lost_2 and life_lost_2.playing: life_lost_2.stop()
	if life_lost_3 and life_lost_3.playing: life_lost_3.stop()

func start_blinds_timer(duration: float = 7.0) -> void:
	blinds_timer.start(duration)

func stop_blinds_timer() -> void:
	blinds_timer.stop()

func _on_blinds_timer_timeout() -> void:
	blinds_timer_expired.emit()

# Called by generator.gd: freeze all anomaly activity during the repair minigame.
# Timers resume exactly where they left off when it ends.
func set_events_paused(paused: bool) -> void:
	events_paused = paused
	if paused:
		stop_all_audio()

# Fully reset state when returning to the title screen
func reset_state() -> void:
	_run_id += 1
	_external_sequence = false
	events_paused = false
	stop_all_audio()
	if blinds_timer:
		blinds_timer.stop()
	elapsed_time = 0.0
	cooldown_timer = 0.0
	room_anim_player = null

	# Reset the hidden lives / challenge
	_lives = MAX_LIVES
	_challenge_active = false
	_warning_active = false
	_challenge_timer = 0.0
	_blinds_closed_seen = false
	_game_over = false
	_node_cache.clear()
	_pending_life_audio.clear()

	_schedule_next_event()

# ------------------------------------------------------------------
# WITNESS <-> ANOMALY EXCLUSION
# ------------------------------------------------------------------

# True while a witness is knocking, at the door, being interviewed or leaving
# (GameManager.is_witness_busy() also covers the opening monologue).
func _witness_event_active() -> bool:
	var gm = get_tree().get_first_node_in_group("game_manager")
	return gm != null and gm.has_method("is_witness_busy") and gm.is_witness_busy()

# Used ONLY to decide whether a new anomaly may start. A witness who is just
# knocking / waiting outside the closed door no longer blocks anomalies; an open
# door, an interview, a leaving witness, monologues and endings still do.
func _witness_blocks_new_anomaly() -> bool:
	var gm = get_tree().get_first_node_in_group("game_manager")
	if gm == null:
		return false
	if gm.has_method("is_witness_blocking_anomaly"):
		return gm.is_witness_blocking_anomaly()
	return _witness_event_active()   # fallback to the old behaviour

# GameManager asks this before it knocks. True while an anomaly event is running:
# its sound, its "secure the room" countdown, or a life-lost sound (even a queued one).
func is_anomaly_active() -> bool:
	if _warning_active or _challenge_active or not _pending_life_audio.is_empty():
		return true
	for p in [sound_1, sound_2, sound_3, sound_4, life_lost_1, life_lost_2, life_lost_3]:
		if p and p.playing:
			return true
	return false

func _flush_pending_life_audio() -> void:
	if _pending_life_audio.is_empty() or _witness_event_active():
		return
	_play_life_lost_audio(_pending_life_audio.pop_front())

func _process(delta: float) -> void:
	var menu_paused: bool = Engine.get_meta("menu_paused", false)
	if blinds_timer:
		blinds_timer.paused = menu_paused
	if menu_paused:
		return
	if get_tree().current_scene and get_tree().current_scene.scene_file_path.get_file() == "TitleScreen.tscn":
		return
	if _game_over or events_paused:
		return
	elapsed_time += delta
	cooldown_timer -= delta

	# Never start an anomaly while a witness is being interviewed / leaving / the door is open.
	# A witness that is only waiting outside the closed door does NOT block it.
	# The cooldown stays at <= 0, so it fires the moment the witness is done.
	if cooldown_timer <= 0.0 and not _witness_blocks_new_anomaly():
		_trigger_random_event()
		_schedule_next_event()

	_update_challenge(delta)
	_flush_pending_life_audio()

func _schedule_next_event() -> void:
	var total_minutes := elapsed_time / 60.0
	var min_delay: float
	var max_delay: float

	if total_minutes < 3.0:
		min_delay = 75.0
		max_delay = 100.0
	elif total_minutes < 6.0:
		min_delay = 60.0
		max_delay = 100.0
	elif total_minutes < 9.0:
		min_delay = 60.0
		max_delay = 80.0
	else:
		min_delay = 45.0
		max_delay = 70.0

	cooldown_timer = randf_range(min_delay, max_delay)

func _trigger_random_event() -> void:
	var roll := randi_range(1, 4)
	var window: float
	var anim_name: String
	var player: AudioStreamPlayer

	match roll:
		1:
			anim_name = "normal_walk"
			player = sound_1
			window = WINDOW_NORMAL_WALK
		2:
			anim_name = "fast_walk"
			player = sound_2
			window = WINDOW_FAST_WALK
		3:
			anim_name = "normal_tap"
			player = sound_3
			window = WINDOW_NORMAL_TAP
		4:
			anim_name = "fast_tap"
			player = sound_4
			window = WINDOW_FAST_TAP

	# 1) Warning first. The challenge timer is NOT running yet.
	var my_run := _run_id
	_warning_active = true
	await WarningCue.show_warning(WARNING_LEAD_TIME)
	_warning_active = false
	if my_run != _run_id or _game_over:
		return   # reset or game over happened during the warning

	# 2) Warning is over: the event plays and its own time window starts now
	_play_event(anim_name, player)
	_begin_challenge(window)


func _play_event(anim_name: String, sound_player: AudioStreamPlayer) -> void:
	# Called right after the warning ends: play the anomaly sound.
	if sound_player:
		if sound_player.stream != null:
			print("PLAYING AUDIO: ", sound_player.name)
			sound_player.play()
		else:
			print_debug("ERROR: Sound player ", sound_player.name, " has no AudioStream assigned!")
	else:
		print_debug("ERROR: sound_player reference is null!")

	# Start the room animation after the warning ends.
	if room_anim_player:
		print("Available animations: ", room_anim_player.get_animation_list())

		if room_anim_player.has_animation(anim_name):
			room_anim_player.play(anim_name)
		else:
			print_debug("Animation '", anim_name, "' not found on AnimationPlayer!")


# ==================================================================
# HIDDEN LIVES / CHALLENGE LOGIC
# ==================================================================

func _begin_challenge(window: float) -> void:
	# If a challenge is already running, let it finish instead of stacking a second one
	if _challenge_active or _game_over:
		return
	_challenge_active = true
	_blinds_closed_seen = false
	_challenge_timer = window
	print("CHALLENGE STARTED: ", _challenge_timer, "s to secure the room (lives hidden: ", _lives, ")")

func _update_challenge(delta: float) -> void:
	if not _challenge_active:
		return
	_challenge_timer -= delta
	
	if BLINDS_COUNT_IF_CLOSED_DURING_WINDOW and not _blinds_closed_seen:
		var blinds_node := _get_room_node(SCRIPT_BLINDS)
		if blinds_node and _blinds_are_closed(blinds_node):
			_blinds_closed_seen = true
	
	if _challenge_timer <= 0.0:
		_challenge_active = false
		_resolve_challenge()

# Time is up: check the room, take a life if anything is left unsecured
# Time is up: check the room, take a life if anything is left unsecured
func _resolve_challenge() -> void:
	var missing: Array[String] = _get_missing_requirements()
	if missing.is_empty():
		print("CHALLENGE PASSED. Lives left: ", _lives)
		return

	_lives -= 1
	print("CHALLENGE FAILED (", ", ".join(missing), "). Lives left: ", _lives)

	if _lives > 0:
		var life_lost_index := MAX_LIVES - _lives
		# Queued: plays right away unless a witness is knocking/present, then waits.
		_pending_life_audio.append(life_lost_index)
		_flush_pending_life_audio()

	Notify.show_message(_build_warning(missing))

	if _lives <= 0:
		_trigger_game_over()

func _play_life_lost_audio(loss_number: int) -> void:
	var player: AudioStreamPlayer = null
	match loss_number:
		1:
			player = life_lost_1
		2:
			player = life_lost_2
		3:
			player = life_lost_3
		_:
			return

	if player == null:
		push_warning("Anomaly: life lost audio player #%d is null." % loss_number)
		return
	if player.stream == null:
		push_warning("Anomaly: '%s' has no AudioStream assigned." % player.name)
		return
	player.play()

# Returns the keys of everything the player failed to secure:
# "table_lamp", "wall_lamp", "ceiling_fan", "blinds", "door"
func _get_missing_requirements() -> Array[String]:
	var missing: Array[String] = []

	var table_lamp := _get_room_node(SCRIPT_TABLE_LAMP)
	if table_lamp and not _lights_are_off(table_lamp):
		missing.append("table_lamp")

	var wall_lamp := _get_room_node(SCRIPT_WALL_LAMP)
	if wall_lamp and not _lights_are_off(wall_lamp):
		missing.append("wall_lamp")

	var fan := _get_room_node(SCRIPT_CEILING_FAN)
	if fan and not _lights_are_off(fan):
		missing.append("ceiling_fan")

	var blinds := _get_room_node(SCRIPT_BLINDS)
	var blinds_ok: bool = _blinds_closed_seen if BLINDS_COUNT_IF_CLOSED_DURING_WINDOW else (blinds == null or _blinds_are_closed(blinds))
	if blinds and not blinds_ok:
		missing.append("blinds")

	if not _door_is_locked():
		missing.append("door")

	return missing

func _build_warning(missing: Array[String]) -> String:
	var messages := {
		"table_lamp": "The table lamp is still on...",
		"wall_lamp": "The wall lamp is still on...",
		"ceiling_fan": "The ceiling light is still on...",
		"blinds": "The blinds are still open... something is watching.",
		"door": "The door isn't locked... it's not safe.",
	}
	var lines: Array[String] = []
	for key in missing:
		lines.append(messages.get(key, "Something is not secured."))
	return "\n".join(lines)

func _trigger_game_over() -> void:
	_game_over = true
	_challenge_active = false
	stop_blinds_timer()
	var my_run := _run_id
	# Let the player read the last warning before everything ends
	await get_tree().create_timer(GAME_OVER_DELAY).timeout
	if _sequence_cancelled(my_run):
		print("[GameOver] cancelled during the delay (run=", my_run, "/", _run_id, " _game_over=", _game_over, ")")
		return # reset_state() was called while waiting
	stop_all_audio()
	print("ALL LIVES LOST - GAME OVER")
	lives_exhausted.emit()
	print("[GameOver] starting sequence")
	await _play_game_over_sequence(my_run)

# ------------------------------------------------------------------
# GAME-OVER SEQUENCE
# monologue 1 -> forced blackout -> monologue 2 -> door opens -> fade -> gameover2.tscn
# ------------------------------------------------------------------
func _sequence_cancelled(my_run: int) -> bool:
	return my_run != _run_id or not (_game_over or _external_sequence) or not is_inside_tree()

func is_game_over() -> bool:
	return _game_over
	
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_PAGEUP:
		get_viewport().set_input_as_handled()
		test_game_over_2()

func test_game_over_2() -> void:
	if _game_over or _external_sequence:
		return
	var gm = get_tree().get_first_node_in_group("game_manager")
	if gm != null and (gm.get("gameover_sequence_active") or gm.get("case_solved_active")):
		return
	print("[DEBUG] PageUp pressed -> triggering lives-lost game over (game over 2).")
	_lives = 0
	_trigger_game_over()
# ---- Helpers GameManager uses for the 6 AM ending ----
## Freezes all anomaly activity and lets the helpers below run outside a life-loss game over.
func begin_external_sequence() -> void:
	_external_sequence = true
	_challenge_active = false
	set_events_paused(true)

func exit_overlays_for_cutscene() -> void:
	await _exit_overlays_for_game_over(_run_id)

## Public lookup of a room node by script file name (used by GameManager to lock interactions).
func get_room_node(script_file: String) -> Node:
	return _get_room_node(script_file)

## Instant cut to black, then switch scene (no fade). The black layer survives the scene change.
func cut_to_scene(scene_path: String, hold_black: float = 2.0) -> void:
	var my_run := _run_id
	var layer := CanvasLayer.new()
	layer.layer = 128
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	add_child(layer)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	await get_tree().create_timer(hold_black).timeout
	if _sequence_cancelled(my_run):
		layer.queue_free()
		return
	if scene_path != "":
		get_tree().change_scene_to_file(scene_path)
		await get_tree().process_frame
		await get_tree().process_frame
	layer.queue_free()

func fade_to_scene(scene_path: String) -> void:
	await _fade_to_game_over_scene(_run_id, scene_path)

func _play_game_over_sequence(my_run: int) -> void:
	var gm = get_tree().get_first_node_in_group("game_manager")
	if gm == null or not gm.has_method("play_monologue"):
		# No GameManager (e.g. a 2D level): skip the cinematic and go straight to game over
		await _fade_to_game_over_scene(my_run)
		return

	# Wait until no witness is around and the player isn't in the middle of something
	# (generator trip, choosing at the door...), so the monologue box is free to show.
	var wait_frames := 0
	while _witness_event_active() or _door_is_busy(gm):
		if not is_instance_valid(gm) or gm.get("gameover_sequence_active"):
			print("[GameOver] aborted: the 6 AM ending is running")
			return   # the 6 AM ending took over
		wait_frames += 1
		if wait_frames % 120 == 1:
			print("[GameOver] waiting: witness_busy=", _witness_event_active(), " door_busy=", _door_is_busy(gm))
		await get_tree().process_frame
		if _sequence_cancelled(my_run):
			print("[GameOver] cancelled while waiting (run/_game_over changed)")
			return

	# Freeze clock, witness knocks and jumpscares from here on
	gm.begin_gameover_sequence()

	# If the computer or bulletin board is open, force the player out of it first
	# and wait for the zoom-out to finish. The monologue only starts after that.
	await _exit_overlays_for_game_over(my_run)
	if _sequence_cancelled(my_run):
		return
	if gm.has_method("set_interactions_locked"):
		gm.set_interactions_locked(true, true)

	# 1) "Why is it so quiet? Why are no witnesses coming?"
	await gm.play_monologue(gameover_monologue_1)
	if _sequence_cancelled(my_run):
		return
	await get_tree().create_timer(0.8).timeout
	if _sequence_cancelled(my_run):
		return

	# 2) Forced blackout (force = true ignores the witness check, silent = true hides the toast)
	for lm in get_tree().get_nodes_in_group("light_manager"):
		if lm.has_method("force_blackout"):
			lm.force_blackout(true, true)
	await get_tree().create_timer(2.5).timeout
	if _sequence_cancelled(my_run):
		return

	# 3) "Another blackout?!" (camera stays locked on the door afterwards)
	await gm.play_monologue(gameover_monologue_2, false)
	if _sequence_cancelled(my_run):
		return
	await get_tree().create_timer(0.5).timeout
	if _sequence_cancelled(my_run):
		return

	# 4) Door opens with its own animation
	await _open_door_for_game_over(gm, my_run)
	if _sequence_cancelled(my_run):
		return
	await get_tree().create_timer(GAME_OVER_DOOR_HOLD).timeout
	if _sequence_cancelled(my_run):
		return

	# 5) Fade to black -> gameover2.tscn -> fade back in
	await _fade_to_game_over_scene(my_run)

## Forces the computer / bulletin board closed (if open or still zooming in) and waits
## until the camera is back in the room. Gives up after 10 s so the game can never hang here.
func _exit_overlays_for_game_over(my_run: int) -> void:
	var waited := 0.0
	while waited < 10.0:
		var busy := false

		var computer := _get_room_node(SCRIPT_COMPUTER)
		if computer and "is_desktop_open" in computer:
			if computer.is_desktop_open and not computer.is_transitioning:
				computer.force_shutdown_desktop()   # closes overlay, unpauses, zooms camera back
				busy = true
			elif computer.is_desktop_open or computer.is_transitioning:
				busy = true   # still zooming in/out: wait for it

		var board := _get_room_node(SCRIPT_BILLBOARD)
		if board and "is_billboard_open" in board:
			if board.is_billboard_open and not board.is_transitioning:
				# Freeing the overlay triggers Billboard.gd's own zoom_out_camera()
				for overlay in get_tree().get_nodes_in_group("bulletinboard_overlay"):
					if not overlay.is_queued_for_deletion():
						overlay.queue_free()
				busy = true
			elif board.is_billboard_open or board.is_transitioning:
				busy = true

		if not busy:
			break
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
		if _sequence_cancelled(my_run):
			return

	# Small breather so the monologue doesn't start the instant the camera lands
	await get_tree().create_timer(0.5).timeout

func _door_is_busy(gm) -> bool:
	var door = gm.get("door")
	if door == null:
		return false
	for prop in ["choosing", "at_breaker", "traveling", "is_animating"]:
		if prop in door and door.get(prop):
			return true
	return false

func _open_door_for_game_over(gm, my_run: int) -> void:
	var door = gm.get("door")
	if door == null:
		return
	if not ("is_open" in door and door.is_open):
		# Same fallbacks GameManager uses when it opens the door for a leaving witness
		if door.has_method("open_door"):
			door.open_door()
		elif door.has_method("open"):
			door.open()
		elif door.has_method("interact"):
			door.interact()
	# The door animation plays fully; only the creak SOUND is paused partway through
	# (same idea as door.gd's creak_sound.stream_paused = true).
	var creak := door.get("creak_sound") as AudioStreamPlayer
	if creak:
		_pause_creak_partway(creak, my_run)

	# Give the animation time to start, then wait for it to finish (max 5 s)
	await get_tree().create_timer(0.2).timeout
	var waited := 0.0
	while "is_animating" in door and door.is_animating and waited < 5.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
		if _sequence_cancelled(my_run):
			return

func _pause_creak_partway(sound: AudioStreamPlayer, my_run: int) -> void:
	if GAME_OVER_CREAK_PAUSE_FRACTION >= 1.0 or sound.stream == null:
		return
	await get_tree().create_timer(sound.stream.get_length() * GAME_OVER_CREAK_PAUSE_FRACTION).timeout
	if _sequence_cancelled(my_run):
		return
	if is_instance_valid(sound) and sound.playing:
		sound.stream_paused = true

func _fade_to_game_over_scene(my_run: int, scene_path: String = GAME_OVER_SCENE) -> void:
	# The overlay lives on this autoload, so it survives the scene change
	var layer := CanvasLayer.new()
	layer.layer = 128
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var rect := ColorRect.new()
	rect.color = Color.BLACK
	rect.modulate.a = 0.0
	rect.mouse_filter = Control.MOUSE_FILTER_STOP   # block clicks during the fade
	layer.add_child(rect)
	add_child(layer)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fade_out := create_tween()
	fade_out.tween_property(rect, "modulate:a", 1.0, GAME_OVER_FADE_OUT)
	await fade_out.finished
	if _sequence_cancelled(my_run):
		layer.queue_free()
		return

	if scene_path != "":
		get_tree().change_scene_to_file(scene_path)
		# Let the new scene load and render a couple of frames before revealing it
		await get_tree().process_frame
		await get_tree().process_frame

	var fade_in := create_tween()
	fade_in.tween_property(rect, "modulate:a", 0.0, GAME_OVER_FADE_IN)
	await fade_in.finished
	layer.queue_free()

# ------------------------------------------------------------------
# Room state helpers
# ------------------------------------------------------------------

# Finds (and caches) the node in the current scene that uses the given script file.
# Returns null if it doesn't exist (e.g. a 2D level), which simply skips that requirement.
func _get_room_node(script_file: String) -> Node:
	var cached = _node_cache.get(script_file)
	if cached != null and is_instance_valid(cached) and cached.is_inside_tree():
		return cached
	_node_cache.erase(script_file)

	var root := get_tree().current_scene
	if root == null:
		return null
	var found := _find_node_by_script(root, script_file)
	if found:
		_node_cache[script_file] = found
	return found

func _find_node_by_script(node: Node, script_file: String) -> Node:
	var s: Script = node.get_script()
	if s and s.resource_path.get_file() == script_file:
		return node
	for child in node.get_children():
		var found := _find_node_by_script(child, script_file)
		if found:
			return found
	return null

# The lamp / wall lamp / fan scripts all export a `lights` array, so we read the real
# light state instead of depending on each script's internal variables.
func _lights_are_off(node: Node) -> bool:
	if not ("lights" in node):
		push_warning("Anomaly: %s has no 'lights' array, treating it as off." % node.name)
		return true
	for l in node.get("lights"):
		if l == null or not (l is Node3D):
			continue
		var lit: bool = l.is_visible_in_tree()
		if "light_energy" in l and l.light_energy <= 0.0:
			lit = false
		if lit:
			return false
	return true

# static_body_3d.gd exports open_mesh / closed_mesh; blinds are closed when the closed mesh is showing.
func _blinds_are_closed(node: Node) -> bool:
	var closed_mesh = node.get("closed_mesh")
	if closed_mesh is Node3D:
		return closed_mesh.visible
	var open_mesh = node.get("open_mesh")
	if open_mesh is Node3D:
		return not open_mesh.visible
	push_warning("Anomaly: blinds script has no open_mesh/closed_mesh, treating as closed.")
	return true

# The lock state lives on the player camera (camera_3d.gd -> is_door_locked).
# The camera adds itself to the "player_camera" group. No camera (e.g. a 2D level) = skipped.
func _door_is_locked() -> bool:
	var cam := get_tree().get_first_node_in_group("player_camera")
	if cam == null or not ("is_door_locked" in cam):
		return true
	return bool(cam.get("is_door_locked"))
