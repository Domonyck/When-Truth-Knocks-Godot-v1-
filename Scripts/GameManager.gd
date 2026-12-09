extends Node

@onready var door: Area3D = get_node_or_null("../SubViewportContainer/SubViewport/door/Area3D")
@onready var witness_target: Marker3D = get_node_or_null("../WitnessTarget")
@onready var wrong: AudioStreamPlayer = get_node_or_null("../WrongDecision")
@onready var jumpscare: CanvasLayer = get_node_or_null("../Jumpscare")
@onready var jumpscare_audio: AudioStreamPlayer = get_node_or_null("../Jumpscare/Fnaf4NightmareJumpscareSoundEffect")
# 6 AM ending sounds (children of GameManager). Add an AudioStreamPlayer named "HeavyBreathing" for the last beat.
@onready var jumpscare_texture: TextureRect = get_node_or_null("../Jumpscare/TextureRect")
@onready var jumpscare_color_rect: ColorRect = get_node_or_null("../Jumpscare/ColorRect")
@onready var alarm_sound: AudioStreamPlayer = get_node_or_null("Alarm")
@onready var knock_1: AudioStreamPlayer = get_node_or_null("Knock1")
@onready var knock_2: AudioStreamPlayer = get_node_or_null("Knock2")
@onready var knock_3: AudioStreamPlayer = get_node_or_null("Knock3")
@onready var knock_4: AudioStreamPlayer = get_node_or_null("Knock4")
@onready var heavy_breathing: AudioStreamPlayer = get_node_or_null("HeavyBreathing")
@onready var static_noise: AudioStreamPlayer = get_node_or_null("StaticNoise")
@export var dialogue_ui: CanvasLayer 
@export var name_label: RichTextLabel 
@export var dialogue_label: RichTextLabel 
@export var Accept: Button
@export var Decline: Button
@export var fade_in_duration: float = 1.5
@export var characters_parent: Node3D
@export_group("Maya Poster Focus")
@export var wanted_poster_texture: Texture2D
@onready var news_audio: AudioStreamPlayer = $news_report
@onready var poster_focus_layer: CanvasLayer = get_node_or_null("PosterFocusLayer")
@onready var poster_blur_rect: ColorRect = get_node_or_null("PosterFocusLayer/BackgroundBlur")
@onready var wanted_poster_rect: TextureRect = get_node_or_null("PosterFocusLayer/WantedPoster")

var poster_pause_active: bool = false

# --- INTRO TUTORIAL SCREENS (shown after the intro dialogue, before the clock starts) ---
@export_group("Intro Tutorials")
@export var tutorial_click_delay: float = 2.0   # seconds a tutorial must be on screen before a click can advance it
@onready var tutorial_rects: Array[TextureRect] = [
	get_node_or_null("PosterFocusLayer/tutorial1"),
	get_node_or_null("PosterFocusLayer/tutorial2"),
	get_node_or_null("PosterFocusLayer/tutorial3"),
]
@export var tutorial_fade_duration: float = 0.5  # fade-in of each tutorial, and fade-out of the last one
var _tutorial_tween: Tween = null
var tutorial_active: bool = false
var tutorial_index: int = 0
var tutorial_can_advance: bool = false

# --- TIME MANAGEMENT VARIABLES ---
@export_group("Time Management")
@export var clock_label: Label
var real_time_passed: float = 0.0
const REAL_SECONDS_PER_GAME_HOUR: float = 120.0 # 120 seconds = 2 real minutes
var shift_ended: bool = false
# --- RANDOM JUMPSCARE ---
@export_group("Jumpscare")
@export var jumpscare_start_time: float = 420.0   # 8 real minutes of shift time
@export var jumpscare_roll_interval: float = 10.0 # how often it rolls the dice after 8 min
@export_range(0.0, 1.0) var jumpscare_chance: float = 0.15 # chance per roll
@export var jumpscare_duration: float = 2.0       # visible + audio length
@export var jumpscare_cooldown: float = 100.0     # seconds after a jumpscare before it can be rolled again
var jumpscare_pending: bool = false   # chance succeeded, waiting for player to leave PC/board
var _jumpscare_cooldown_left: float = 0.0
var jumpscare_playing: bool = false
var _jumpscare_roll_timer: float = 0.0
# ---------------------------------
@export_group("Witness Spawning")
@export var witness_interval: float = 40.0      # base time between witnesses
@export var wrong_decision_penalty: float = 20.0 # extra delay for a wrong choice
var next_witness_timer: float = 40.0

# --- OPENING MONOLOGUE ---
@export_group("Intro Monologue")
@export var play_intro: bool = true
@export var intro_start_delay: float = 1.0   # wait for the scene/fade to settle before the box appears
@export var intro_lines: Array[String] = [
	"A deafening crack of thunder jolts me awake. Damn... I must've dozed off.",
	"How long was I out? The rain's gotten worse... and I still have work to do.",
	"Right. The case. Can't afford to lose track of time.",
	"Maya Reyes. Sixteen when she went missing. Ten years have passed, and despite all the searches and investigations, nobody ever found out what happened to her.",
	"Funny how I ended up with this one. Asked around for something to work on, and they handed me a case that's been sitting untouched for years. Didn't seem like anyone was particularly eager to take it.",
	"Well, I suppose that's what happens when you're the new guy. Still, I need to start somewhere. Maybe I can finally show them what I'm capable of.",
	"I have until six in the morning to put this report together. I'll need to speak with the locals, go through whatever records are left, and make sense of anything that might help explain her disappearance.",
	"People will come knocking. I'll hear them out, but I can't take everything at face value. Ten years is a long time. Memories fade, details get mixed up, and some people might have their own reasons for keeping quiet.",
	"Something about tonight feels strange. Maybe it's just the storm, or maybe I'm more tired than I thought. Either way, I need to keep my head clear.",
	"Alright... let's get started.",
]
var in_intro: bool = false              # true from load until the monologue is finished (pauses clock + witnesses)
var intro_dialogue_open: bool = false   # true while the box is up and clicks advance it
var intro_index: int = 0
var intro_played: bool = false

var witnesses: Array[Node] = []
var active_witness: Node3D = null
var active_witness_id: String = ""
var current_testimony
var current_conversation: Array[StoryData.DialogueLine] = []
var conversation_index: int = 0
var in_conversation: bool = false
var _active_type_tween: Tween = null
var current_witness_id: String = ""
var returning_witnesses: Array[Node] = []
# Dictionary to store each witness's starting global transform
var initial_transforms: Dictionary = {}
var clock_label_1: Label = null
var clock_label_2: Label = null
var waiting_for_door := false
var witness_exiting := false
var welcome_already_shown: bool = false
var _run_id: int = 0   # bumps on every reset so stale awaits can bail out

# --- GENERIC INNER MONOLOGUE (used by the game-over sequence in anomaly.gd) ---
signal monologue_finished
var monologue_open: bool = false
var monologue_lines: Array[String] = []
var monologue_index: int = 0
var _monologue_unlock_camera: bool = true
var _box_fade_tween: Tween = null
# True while the game-over sequence runs: freezes clock / witness spawning / jumpscares.
var gameover_sequence_active: bool = false
@export_group("Door Warning")
@export var door_warning_delay: float = 5.0     # seconds after a knock before the "!" appears
@export var door_warning_duration: float = 3.0  # how long the "!" flashes
var _knock_id: int = 0
var _warning_shown: bool = false
# --- CASE SOLVED ENDING (main room -> white news screen -> "A week later" -> MainRoomEnding) ---
@export_group("Case Solved Ending")
## When the last true testimony is accepted (StoryData.TRUE_TESTIMONY_CAP reached) the ending starts by itself.
## Turn this off if you would rather call start_case_solved_ending() from your own trigger.
@export var trigger_ending_on_true_cap: bool = true
@export_file("*.tscn") var ending_scene_path: String = "res://MainRoomEnding.tscn"
@export var week_later_text: String = "A Week Later"
@export var week_later_font: Font
var case_solved_active: bool = false
var _ending_overlay: CanvasLayer = null
var _ending_rect: ColorRect = null
var _ending_label: Label = null
var case_solved_monologue: Array[String] = [
	"[b]I did it![/b] I actually did it... The truth is out. It's finally over.",
	"Ha... haha... I can breathe again. All those lies, half-truths and dead ends, and the last piece just fell into place.",
	"But when I look back at everything this case dragged into the light, there's no real joy in it. Poverty cornered those people. Hunger and desperation turned ordinary families into something unrecognizable.",
	"And Maya... sixteen years old, and her whole life was misery. A girl who should've been in school, at the dinner table, dreaming up a future. Instead, the people who should have protected her used her to survive.",
	"Life can be so cruel to the ones with the least. And nobody was ever looking out for her.",
	"No time to celebrate, though. People who profit from this won't take kindly to whoever exposed them. I should keep a low profile for now. Stay quiet. Stay careful.",
]
var case_solved_news: Array[String] = [
	"[outline_size=1][color=black][b]News Anchor:[/b] Breaking news this hour. The parents of Maya Reyes have been sentenced to imprisonment for exploiting their own daughter.[/color][/outline_size]",
	"[outline_size=1][color=black][b]News Anchor:[/b] Authorities say the couple, pushed to the edge by extreme poverty, used their child to make ends meet.[/color][/outline_size]",
	"[outline_size=1][color=black][b]News Anchor:[/b] Investigators now believe this was no isolated case. A massive syndicate has been manipulating struggling families into using their own children for exploitation, and the families' desperation was the weapon.[/color][/outline_size]",
	"[outline_size=1][color=black][b]News Anchor:[/b] Maya Reyes herself has still not been found. But thanks to the newly surfaced information, the trafficking of children, and the case of Maya Reyes, will be brought to light once more.[/color][/outline_size]",
]

# --- 6 AM ENDING ---
const SIX_AM_SCENE: String = "res://gameover1.tscn"
var six_am_static_delay: float = 0.0   # seconds after the heavy breathing starts before the static noise kicks in
var six_am_alarm_delay: float = 2.0   # seconds between the alarm starting and the investigator speaking
var six_am_monologue_alarm: Array[String] = [
	"Gah! What the... the alarm?! Why is it going off?",
	"...Wait. Six in the morning? Already? I didn't even notice the time pass.",
	"Fine. It's not finished, but it doesn't matter. I'll just finish it tomorrow.",
]
var six_am_monologue_knock_1: Array[String] = [
	"Hm? Someone's at the door... who could it be at this hour?",
	"[b]Come in![/b]",
]
var six_am_monologue_knock_2: Array[String] = [
	"Still nothing. No answer, no footsteps... and now another knock.",
	"Heh... right. It's got to be a prank. Some kid with too much free time. Ha... ha.",
]
var six_am_monologue_panic: Array[String] = [
	"[b]What the hell was that?![/b]",
	"Who the f$@k is out there?! S-stop it! [b]I SAID STO-[/b]",
	"(The player starts panicking and is stunned in place)"
]

func _ready() -> void:
	add_to_group("game_manager") 
	StoryData.case_completed.connect(_on_case_completed)
	if characters_parent:
		witnesses = characters_parent.get_children()

	for witness in witnesses:
		if witness is Node3D:
			initial_transforms[witness] = witness.global_transform
		witness.visible = false
		
	_end_jumpscare()

	for t in tutorial_rects:
		if t:
			t.visible = false

	if wanted_poster_rect:
		if wanted_poster_texture:
			wanted_poster_rect.texture = wanted_poster_texture
		wanted_poster_rect.visible = false
	if poster_blur_rect:
		poster_blur_rect.visible = false

	next_witness_timer = witness_interval
	if door:
		door.visitor_revealed.connect(_on_visitor_revealed)
	if Accept:
		Accept.pressed.connect(_on_accept_pressed)
	if Decline:
		Decline.pressed.connect(_on_decline_pressed)

	if play_intro:
		_start_intro()

func register_clock_1(label: Label) -> void:
	clock_label_1 = label

func register_clock_2(label: Label) -> void:
	clock_label_2 = label
	
func _on_case_completed(_case_id: String) -> void:
	if not trigger_ending_on_true_cap:
		return
	# is_run_complete() is true only once all 4 interview cases are typed,
	# so this only passes for the final manuscript.
	if not StoryData.is_run_complete():
		return
	# Brief pause so the player sees "[Current Report Done]" before the cutscene
	await _seq_wait(1.5)
	if not is_inside_tree():
		return
	start_case_solved_ending()

func update_clocks(time_str_1: String, time_str_2: String) -> void:
	if is_instance_valid(clock_label_1):
		clock_label_1.text = time_str_1
	if is_instance_valid(clock_label_2):
		clock_label_2.text = time_str_2

func _input(event: InputEvent) -> void:
	if not in_conversation and not intro_dialogue_open and not poster_pause_active and not monologue_open and not tutorial_active:
		return

	var advance_pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance_pressed = true
	elif event.is_action_pressed("ui_accept"):
		advance_pressed = true

	if not advance_pressed:
		return

	get_viewport().set_input_as_handled()

	# Tutorial screens: clicks are ignored until the delay has passed.
	if tutorial_active:
		if tutorial_can_advance:
			_advance_tutorial()
		return

	# First input after the poster appears dismisses it and continues the intro.
	if poster_pause_active:
		_hide_wanted_poster_focus()
		intro_index += 1
		if intro_index < intro_lines.size():
			_play_intro_line(intro_index)
		else:
			_end_intro()
		return

	# If text is still typing out, finish the current line immediately.
	if _active_type_tween and _active_type_tween.is_valid() and _active_type_tween.is_running():
		_active_type_tween.kill()
		if dialogue_label:
			dialogue_label.visible_characters = -1
		return

	# Generic monologue (game-over sequence): click advances / closes it.
	if monologue_open:
		monologue_index += 1
		if monologue_index < monologue_lines.size():
			_play_monologue_line(monologue_index)
		else:
			_end_monologue()
		return

	# Show the wanted poster after the Maya Reyes line (intro line index 3).
	if intro_dialogue_open:
		if intro_index == 3:
			_show_wanted_poster_focus()
			return

		intro_index += 1
		if intro_index < intro_lines.size():
			_play_intro_line(intro_index)
		else:
			_end_intro()
		return

	# Otherwise move to the next conversation line or into the testimony.
	conversation_index += 1
	if conversation_index < current_conversation.size():
		_play_conversation_line(conversation_index)
	else:
		_show_testimony_line()

func _show_wanted_poster_focus() -> void:
	if wanted_poster_rect == null:
		push_warning("GameManager: PosterFocusLayer/WantedPoster TextureRect is missing.")
		return
	if wanted_poster_rect.texture == null:
		push_warning("GameManager: Assign the wanted poster image to wanted_poster_texture or WantedPoster.texture.")
		return

	poster_pause_active = true
	wanted_poster_rect.visible = true
	if poster_blur_rect:
		poster_blur_rect.visible = true

func _hide_wanted_poster_focus() -> void:
	poster_pause_active = false
	if wanted_poster_rect:
		wanted_poster_rect.visible = false
	if poster_blur_rect:
		poster_blur_rect.visible = false

func _process(delta: float) -> void:
	# 1. FLOATING NAME TAG LOGIC
	if Engine.get_meta("menu_paused", false):
		return
	if active_witness and name_label and name_label.visible:
		var camera = get_viewport().get_camera_3d()
		if camera:
			var target_pos = active_witness.global_position
			
			if not camera.is_position_behind(target_pos):
				var screen_pos = camera.unproject_position(target_pos)
				
				var vertical_pixel_offset = 180.0
				name_label.global_position = Vector2(
					screen_pos.x - (name_label.size.x / 2),
					screen_pos.y - vertical_pixel_offset
				)
	if not shift_ended and not in_intro and not gameover_sequence_active:
		if active_witness == null and not witness_exiting and not waiting_for_door:
			_merge_returning()
		_refill_witnesses_if_stuck()
	# 2. TIME SHIFT LOGIC (frozen while the opening monologue is running)
	if not shift_ended and not in_intro and not gameover_sequence_active:
		if not is_witness_busy() and not witnesses.is_empty() and not _is_blackout_active():   # <--- UPDATED
			next_witness_timer -= delta
			if next_witness_timer <= 0.0:
				_knock_for_next_witness()
		real_time_passed += delta
		_update_jumpscare_roll(delta)
		
		var current_hour = int(real_time_passed / REAL_SECONDS_PER_GAME_HOUR)
		
		var display_hour = current_hour
		if display_hour == 0:
			display_hour = 12
			
		if clock_label:
			clock_label.text = get_time_string()
			
		if current_hour >= 6:
			shift_ended = true
			_on_6_am_reached()

func _knock_for_next_witness() -> void:
	print("knock check: witnesses=", witnesses.size(), " busy=", is_witness_busy(), " waiting=", waiting_for_door, " blackout=", _is_blackout_active(), " timer=", next_witness_timer)
	if door == null or _is_blackout_active():   # <--- UPDATED
		return
	# Never knock while an anomaly event / life-lost sound is running.
	# next_witness_timer is already <= 0, so this retries every frame until it's clear.
	if _is_anomaly_active():
		return
	if door.is_open or door.is_animating or door.choosing or door.at_breaker or door.traveling:
		return
	waiting_for_door = true
	door.trigger_knock()
	_watch_unanswered_knock()
## Shows the warning cue if the player hasn't opened the door a few seconds after a knock.
func _watch_unanswered_knock() -> void:
	_knock_id += 1
	var my_knock := _knock_id
	var my_run := _run_id
	var start_ms := Time.get_ticks_msec()

	await get_tree().create_timer(door_warning_delay, true).timeout

	print("[Warning] waited ", (Time.get_ticks_msec() - start_ms) / 1000.0, "s (setting: ", door_warning_delay, "s)")

	# Bail out if anything changed while we waited
	if my_run != _run_id or not is_inside_tree():
		return                      # game was reset
	if my_knock != _knock_id:
		return                      # a newer knock replaced this one
	if not waiting_for_door or gameover_sequence_active:
		return                      # door was opened, or an ending started

	_warning_shown = true
	WarningCue.show_message("OPEN THE DOOR", 10.0)
	
func _on_6_am_reached() -> void:
	print("6:00 AM REACHED! The shift is over.")
	if clock_label:
		clock_label.text = "6:00 AM"
	_play_six_am_sequence()

# ---------------- CASE SOLVED ENDING ----------------
# monologue (camera locked on WitnessTarget) -> fade to white -> news dialogue -> white to black
# -> "A week later" -> MainRoomEnding.tscn (the black overlay survives the scene change and fades out there)
func _ending_cancelled(my_run: int) -> bool:
	return my_run != _run_id or not is_inside_tree() or not case_solved_active

func start_case_solved_ending() -> void:
	if case_solved_active or gameover_sequence_active:
		return
	if dominic.is_game_over():
		return
	case_solved_active = true
	var my_run := _run_id

	# Let the witness that was just accepted finish leaving through the door
	var waited := 0.0
	while (witness_exiting or active_witness != null) and waited < 6.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if _ending_cancelled(my_run): return

	begin_gameover_sequence()              # freezes clock / witnesses / jumpscares, locks door + PC + board
	dominic.begin_external_sequence()      # freezes anomalies
	_clear_witness_for_ending()
	hide_time()
	await dominic.exit_overlays_for_cutscene()
	if _ending_cancelled(my_run): return
	set_interactions_locked(true, true)
	await _seq_wait(0.6)
	if _ending_cancelled(my_run): return

	# 1) Joy, relief, reflection, "keep a low profile" (camera stays locked on the marker)
	await play_monologue(case_solved_monologue, false)
	if _ending_cancelled(my_run): return
	await _seq_wait(0.4)

	# 2) Fade to white, then the news plays in the same dialogue box
	_create_ending_overlay()
	if dialogue_ui:
		dialogue_ui.layer = _ending_overlay.layer + 1   # box must sit above the white screen
	var to_white := create_tween()
	to_white.tween_property(_ending_rect, "color:a", 1.0, 2.0)
	await to_white.finished
	if _ending_cancelled(my_run):
		if news_audio and news_audio.playing:
			news_audio.stop()
		return
	if news_audio and news_audio.stream:
		news_audio.play()
	await _seq_wait(0.8)
	if _ending_cancelled(my_run):
		if news_audio and news_audio.playing:
			news_audio.stop()
		return
	await play_monologue(case_solved_news, false)
	if _ending_cancelled(my_run):
		if news_audio and news_audio.playing:
			news_audio.stop()
		return
	await _seq_wait(0.6)

	# 3) White is replaced by black with the "A week later" card
	if news_audio and news_audio.playing:
		news_audio.stop()
	_ending_rect.color = Color.BLACK
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	var card := create_tween()
	card.tween_property(_ending_label, "modulate:a", 1.0, 1.5)
	await card.finished
	if _ending_cancelled(my_run): return
	await _seq_wait(2.5)
	if _ending_cancelled(my_run): return

	# 4) Hand the black screen to the ending scene, which fades it out
	_ending_overlay.add_to_group("ending_fade_overlay")
	get_tree().change_scene_to_file(ending_scene_path)

func _create_ending_overlay() -> void:
	_free_ending_overlay()
	_ending_overlay = CanvasLayer.new()
	_ending_overlay.layer = 100
	_ending_overlay.name = "EndingFadeOverlay"

	_ending_rect = ColorRect.new()
	_ending_rect.color = Color(1, 1, 1, 0)
	_ending_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_ending_overlay.add_child(_ending_rect)

	_ending_label = Label.new()
	_ending_label.text = week_later_text
	_ending_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if week_later_font:
		_ending_label.add_theme_font_override("font", week_later_font)
	_ending_label.add_theme_font_size_override("font_size", 72)
	_ending_label.add_theme_color_override("font_color", Color.WHITE)
	_ending_label.modulate.a = 0.0
	_ending_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_rect.add_child(_ending_label)

	# On the root so it survives change_scene_to_file()
	get_tree().root.add_child(_ending_overlay)

func _free_ending_overlay() -> void:
	if is_instance_valid(_ending_overlay):
		_ending_overlay.queue_free()
	_ending_overlay = null
	_ending_rect = null
	_ending_label = null

# ---------------- 6 AM ENDING ----------------
# alarm -> monologue -> knock 1 -> monologue -> knock 2 -> monologue -> knock 3 + knock 4 x3
# -> panic monologue -> blackout -> heavy breathing -> fade -> gameover1.tscn
func _six_cancelled(my_run: int) -> bool:
	return my_run != _run_id or not is_inside_tree() or not gameover_sequence_active

func _seq_wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

## Plays a sound and waits for it to finish (capped, so a long or looping stream can't stall the sequence).
func _play_and_wait(player: AudioStreamPlayer, max_wait: float = 6.0) -> void:
	if player == null or player.stream == null:
		await _seq_wait(1.0)
		return
	player.play()
	await _seq_wait(clampf(player.stream.get_length(), 0.5, max_wait))

func _play_six_am_sequence() -> void:
	if gameover_sequence_active:
		return
	if dominic.is_game_over():
		return   # the life-loss game over is already running; let it finish
	var my_run := _run_id
	begin_gameover_sequence()
	dominic.begin_external_sequence()   # freezes anomalies for the whole ending
	_clear_witness_for_ending()
	var start_ms := Time.get_ticks_msec()

	# Alarm starts right away; the player is forced out of the computer / bulletin board meanwhile
	if alarm_sound:
		alarm_sound.play()
	await dominic.exit_overlays_for_cutscene()
	if _six_cancelled(my_run): return
	set_interactions_locked(true, true)
	var elapsed := (Time.get_ticks_msec() - start_ms) / 1000.0
	await _seq_wait(maxf(0.0, six_am_alarm_delay - elapsed))
	if _six_cancelled(my_run): return

	# The camera stays locked on the marker for the whole ending (play_monologue locks it each time)
	await play_monologue(six_am_monologue_alarm, false)
	if _six_cancelled(my_run): return
	if alarm_sound: alarm_sound.stop()
	await _seq_wait(1.5)
	if _six_cancelled(my_run): return

	# Knock 1 -> "who is it?" / "Come in!" -> no reply
	await _play_and_wait(knock_1)
	if _six_cancelled(my_run): return
	await _seq_wait(0.5)
	await play_monologue(six_am_monologue_knock_1, false)
	if _six_cancelled(my_run): return
	await _seq_wait(2.5)   # silence: nobody answers
	if _six_cancelled(my_run): return

	# Knock 2 -> suspicious, laughs it off as a prank
	await _play_and_wait(knock_2)
	if _six_cancelled(my_run): return
	await _seq_wait(0.5)
	await play_monologue(six_am_monologue_knock_2, false)
	if _six_cancelled(my_run): return
	await _seq_wait(2.0)
	if _six_cancelled(my_run): return

	# Knock 3, then knock 4 three times
	await _play_and_wait(knock_3)
	if _six_cancelled(my_run): return
	for i in 3:
		await _play_and_wait(knock_4)
		if _six_cancelled(my_run): return

	# Panic
	await _seq_wait(0.4)
	await play_monologue(six_am_monologue_panic, false)
	if _six_cancelled(my_run): return
	await _seq_wait(0.5)
	if _six_cancelled(my_run): return

	# Blackout (force = true, silent = true), then heavy breathing in the dark
	for lm in get_tree().get_nodes_in_group("light_manager"):
		if lm.has_method("force_blackout"):
			lm.force_blackout(true, true)
	await _seq_wait(2.0)
	if _six_cancelled(my_run): return
	if heavy_breathing == null:
		push_warning("GameManager: add an AudioStreamPlayer named 'HeavyBreathing' under GameManager for the 6 AM ending.")
		_show_breathing_overlay(true)
		await _seq_wait(3.0)
	else:
		_show_breathing_overlay(true)
		heavy_breathing.play()
		# Static noise joins in a few seconds after the breathing starts
		await _seq_wait(six_am_static_delay)
		if _six_cancelled(my_run): return
		if static_noise:
			static_noise.play()
		# Let the breathing finish (capped at 10 s total)
		var remaining := 10.0
		if heavy_breathing.stream:
			remaining = minf(heavy_breathing.stream.get_length(), 10.0)
		await _seq_wait(maxf(1.0, remaining - six_am_static_delay))
	if _six_cancelled(my_run): return
	_show_breathing_overlay(false)

	# Hard cut to black, then the game-over scene (no fade)
	await dominic.cut_to_scene(SIX_AM_SCENE)

## Shows only the jumpscare layer's ColorRect (the shader effect), not the scare picture.
func _show_breathing_overlay(on: bool) -> void:
	if jumpscare == null:
		return
	jumpscare.visible = on
	if jumpscare_texture:
		jumpscare_texture.visible = not on
	if jumpscare_color_rect:
		jumpscare_color_rect.visible = true
	if on and jumpscare_audio:
		jumpscare_audio.stop()   # visual only, no scream

## If a witness is mid-conversation (or still knocking) when 6 AM hits, dismiss them so the ending has the room to itself.
func _clear_witness_for_ending() -> void:
	in_conversation = false
	current_testimony = null
	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null
	if name_label: name_label.visible = false
	if Accept: Accept.visible = false
	if Decline: Decline.visible = false
	if active_witness:
		var w := active_witness
		active_witness = null
		if initial_transforms.has(w):
			w.global_transform = initial_transforms[w]
		w.visible = false
	waiting_for_door = false
	witness_exiting = false
	if door and door.is_open and door.has_method("close_door"):
		door.close_door()

func _on_visitor_revealed() -> void:
	waiting_for_door = false
	if _warning_shown:
		_warning_shown = false
		WarningCue.hide_warning()
	if gameover_sequence_active:
		return   # an ending is playing: no new witnesses
	if witnesses.is_empty() and active_witness == null:
		print("All witnesses have already visited!")
		return

	if active_witness:
		var previous_witness = active_witness
		active_witness = null
		_fade_out_witness(previous_witness, func(): _reveal_next_witness())
	else:
		_reveal_next_witness()

func _reveal_next_witness() -> void:
	for w in returning_witnesses:
		if w != active_witness and not witnesses.has(w):
			witnesses.append(w)
	returning_witnesses.clear()
	if witnesses.is_empty():
		print("No more witnesses left to appear.")
		return
		
	active_witness = witnesses.pick_random() as Node3D
	witnesses.erase(active_witness)
	
	if active_witness:
		active_witness.visible = true
		_fade_in_witness(active_witness)

func _fade_in_witness(witness: Node3D) -> void:
	var tween = create_tween()

	if witness_target == null:
		push_error("CRITICAL: WitnessTarget is missing! The script cannot find it, so movement was skipped.")
	else:
		tween.tween_property(witness, "global_position", witness_target.global_position, fade_in_duration)

	var sprite = witness if "modulate" in witness else _find_sprite_child(witness)
	
	if sprite:
		var current_color = sprite.modulate
		current_color.a = 0.0
		sprite.modulate = current_color
		tween.parallel().tween_property(sprite, "modulate:a", 1.0, fade_in_duration)

	tween.finished.connect(_on_fade_finished)

func _fade_out_witness(witness: Node3D, on_complete_callback: Callable = Callable()) -> void:
	var tween = create_tween()

	if initial_transforms.has(witness):
		var target_transform: Transform3D = initial_transforms[witness]
		tween.tween_property(witness, "global_transform", target_transform, 1.5)

	var sprite = witness if "modulate" in witness else _find_sprite_child(witness)
	if sprite:
		tween.parallel().tween_property(sprite, "modulate:a", 0.0, 1.5)

	tween.finished.connect(func():
		witness.visible = false
		if on_complete_callback.is_valid():
			on_complete_callback.call()
	)

func _find_sprite_child(parent: Node) -> Node:
	for child in parent.get_children():
		if "modulate" in child:
			return child
		else:
			var found = _find_sprite_child(child)
			if found:
				return found
	return null

func _on_fade_finished() -> void:
	if gameover_sequence_active:
		return
	if active_witness:
		active_witness_id = active_witness.name.to_lower()
		if active_witness_id == "classmate1":
			active_witness_id = "classmate1_friend"
		elif active_witness_id == "classmate2":
			active_witness_id = "classmate2_bully"

		current_conversation = StoryData.draw_conversation_for_witness(active_witness_id)
		current_testimony = StoryData.draw_testimony_for_witness(active_witness_id)
		conversation_index = 0

		if name_label:
			name_label.text = "[center][b]" + StoryData.get_witness_display_name(active_witness_id) + "[/b][/center]"
			name_label.visible = true

		if Accept: Accept.visible = false
		if Decline: Decline.visible = false

		if not current_conversation.is_empty():
			in_conversation = true
			_play_conversation_line(0)
		elif current_testimony:
			_show_testimony_line()

	# FADE IN THE UI BOXES
	if dialogue_ui:
		dialogue_ui.visible = true
		if dialogue_ui.get_child_count() > 0:
			var ui_root = dialogue_ui.get_child(0)
			if "modulate" in ui_root:
				ui_root.modulate.a = 0.0
				var tween = create_tween()
				tween.tween_property(ui_root, "modulate:a", 1.0, 0.5)
				var cam = get_tree().get_first_node_in_group("player_camera")
				if cam and cam.has_method("lock_on_target"):
					cam.lock_on_target(active_witness)

func _play_conversation_line(idx: int) -> void:
	if dialogue_label == null or idx >= current_conversation.size():
		return
	var line: StoryData.DialogueLine = current_conversation[idx]
	var speaker_prefix: String = "[b]You:[/b] " if line.speaker == "player" else "[b]" + StoryData.get_witness_display_name(active_witness_id) + ":[/b] "
	dialogue_label.text = speaker_prefix + line.text + "\n[i][color=#aaaaaa](Click to continue...)[/color][/i]"
	dialogue_label.visible_characters = 0

	var total_chars := dialogue_label.get_total_character_count()
	var typing_duration := total_chars * 0.01

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = create_tween()
	_active_type_tween.tween_property(dialogue_label, "visible_characters", total_chars, typing_duration)

func _show_testimony_line() -> void:
	in_conversation = false
	if current_testimony == null or dialogue_label == null:
		return

	dialogue_label.text = current_testimony.text
	dialogue_label.visible_characters = 0

	if Accept: Accept.visible = false
	if Decline: Decline.visible = false

	var total_chars := dialogue_label.get_total_character_count()
	var typing_duration := total_chars * 0.01

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = create_tween()
	_active_type_tween.tween_property(dialogue_label, "visible_characters", total_chars, typing_duration)

	_active_type_tween.finished.connect(func():
		if Accept: Accept.visible = true
		if Decline: Decline.visible = true
	)

# ---------------- OPENING MONOLOGUE ----------------
func _start_intro() -> void:
	if intro_played or intro_lines.is_empty():
		return
	intro_played = true
	in_intro = true   # clock + witness spawning wait until the monologue ends
	dominic.set_events_paused(true)
	var my_run := _run_id

	await get_tree().create_timer(intro_start_delay, false).timeout
	if my_run != _run_id or not is_inside_tree() or not in_intro:
		return

	# Same camera lock the witnesses use (they walk to this marker)
	var cam = get_tree().get_first_node_in_group("player_camera")
	if cam and witness_target and cam.has_method("lock_on_target"):
		cam.lock_on_target(witness_target)

	# Inner monologue: no floating name tag, no Accept/Decline
	if name_label: name_label.visible = false
	if Accept: Accept.visible = false
	if Decline: Decline.visible = false

	# Same dialogue box as the testimonies, with the same fade-in
	if dialogue_ui:
		dialogue_ui.visible = true
		if dialogue_ui.get_child_count() > 0:
			var ui_root = dialogue_ui.get_child(0)
			if "modulate" in ui_root:
				ui_root.modulate.a = 0.0
				create_tween().tween_property(ui_root, "modulate:a", 1.0, 0.5)

	intro_index = 0
	intro_dialogue_open = true
	_play_intro_line(0)

func _play_intro_line(idx: int) -> void:
	if dialogue_label == null or idx >= intro_lines.size():
		return
	var hint := "Click to begin..." if idx == intro_lines.size() - 1 else "Click to continue..."
	dialogue_label.text = "[i]" + intro_lines[idx] + "[/i]\n[i][color=#aaaaaa](" + hint + ")[/color][/i]"
	dialogue_label.visible_characters = 0

	var total_chars := dialogue_label.get_total_character_count()
	var typing_duration := total_chars * 0.01

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = create_tween()
	_active_type_tween.tween_property(dialogue_label, "visible_characters", total_chars, typing_duration)

func _end_intro() -> void:
	_hide_wanted_poster_focus()
	intro_dialogue_open = false
	# NOTE: in_intro stays true here so the clock / witnesses / events stay frozen during the tutorials.
	var my_run := _run_id

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null

	# Fade the box out (camera stays locked until the tutorials are done)
	if dialogue_ui:
		if dialogue_ui.get_child_count() > 0:
			var ui_root = dialogue_ui.get_child(0)
			if "modulate" in ui_root:
				var ui_tween = create_tween()
				ui_tween.tween_property(ui_root, "modulate:a", 0.0, 0.4)
				await ui_tween.finished
		dialogue_ui.visible = false
		if my_run != _run_id or not is_inside_tree() or not in_intro:
			return   # reset happened while fading

	_start_tutorials()

# ---------------- INTRO TUTORIALS ----------------
func _start_tutorials() -> void:
	var has_any := false
	for t in tutorial_rects:
		if t:
			has_any = true
	if not has_any:
		_finish_intro()
		return
	tutorial_active = true
	tutorial_index = -1
	if poster_blur_rect:
		poster_blur_rect.visible = true
	_advance_tutorial()

func _advance_tutorial() -> void:
	var my_run := _run_id
	var prev := tutorial_index
	# Find the next tutorial that exists
	var nxt := prev + 1
	while nxt < tutorial_rects.size() and tutorial_rects[nxt] == null:
		nxt += 1

	# The last tutorial was clicked: fade it out, then start the shift
	if nxt >= tutorial_rects.size():
		tutorial_can_advance = false
		if prev >= 0 and prev < tutorial_rects.size() and tutorial_rects[prev]:
			if _tutorial_tween and _tutorial_tween.is_valid():
				_tutorial_tween.kill()
			_tutorial_tween = create_tween().set_parallel(true)
			_tutorial_tween.tween_property(tutorial_rects[prev], "modulate:a", 0.0, tutorial_fade_duration)
			if poster_blur_rect:
				_tutorial_tween.tween_property(poster_blur_rect, "modulate:a", 0.0, tutorial_fade_duration)
			await _tutorial_tween.finished
			if my_run != _run_id or not is_inside_tree() or not tutorial_active:
				return
		_finish_intro()
		return

	# Fade the next one in on top of the previous (the previous is hidden only once the new one is fully visible,
	# so nothing ever fades out except the last tutorial)
	var prev_rect: TextureRect = null
	if prev >= 0 and prev < tutorial_rects.size():
		prev_rect = tutorial_rects[prev]
	tutorial_index = nxt
	tutorial_can_advance = false
	var rect := tutorial_rects[nxt]
	rect.modulate.a = 0.0
	rect.visible = true
	if _tutorial_tween and _tutorial_tween.is_valid():
		_tutorial_tween.kill()
	_tutorial_tween = create_tween().set_parallel(true)
	_tutorial_tween.tween_property(rect, "modulate:a", 1.0, tutorial_fade_duration)
	if prev < 0 and poster_blur_rect:
		poster_blur_rect.modulate.a = 0.0
		_tutorial_tween.tween_property(poster_blur_rect, "modulate:a", 1.0, tutorial_fade_duration)

	await _tutorial_tween.finished
	if my_run != _run_id or not is_inside_tree() or not tutorial_active or nxt != tutorial_index:
		return
	if prev_rect:
		prev_rect.visible = false
		prev_rect.modulate.a = 1.0

	await get_tree().create_timer(maxf(0.0, tutorial_click_delay - tutorial_fade_duration), false).timeout
	if my_run != _run_id or not is_inside_tree() or not tutorial_active or nxt != tutorial_index:
		return
	tutorial_can_advance = true

func _hide_tutorials() -> void:
	tutorial_active = false
	tutorial_can_advance = false
	tutorial_index = 0
	if _tutorial_tween and _tutorial_tween.is_valid():
		_tutorial_tween.kill()
	_tutorial_tween = null
	for t in tutorial_rects:
		if t:
			t.visible = false
			t.modulate.a = 1.0
	if poster_blur_rect:
		poster_blur_rect.visible = false
		poster_blur_rect.modulate.a = 1.0

## Last step of the intro: everything is closed, so the clock and witness timer finally start.
func _finish_intro() -> void:
	_hide_tutorials()
	in_intro = false
	dominic.set_events_paused(false)
	var cam = get_tree().get_first_node_in_group("player_camera")
	if cam and cam.has_method("unlock_camera"):
		cam.unlock_camera()

# ---------------- GENERIC MONOLOGUE (game over) ----------------
## Called by anomaly.gd right before the game-over monologues.
func begin_gameover_sequence() -> void:
	gameover_sequence_active = true
	jumpscare_pending = false
	set_interactions_locked(true, false)   # door / computer / board can't be clicked during the cutscene

## Locks (or unlocks) clicking on the door, computer and bulletin board.
## include_overlay_flags = false is used while the computer/board may still be closing:
## the extra "is_transitioning" flag would make the exit wait think they are still moving.
var _overlay_flags_locked: bool = false
var _interactions_locked: bool = false
func set_interactions_locked(locked: bool, include_overlay_flags: bool = true) -> void:
	if not locked and not _interactions_locked:
		return   # nothing was locked, leave the scene's own settings alone
	_interactions_locked = locked
	if door:
		door.input_ray_pickable = not locked
		for c in door.get_children():
			if c is CollisionShape3D or c is CollisionPolygon3D:
				c.set_deferred("disabled", locked)
	for script_file in ["computer_transition.gd", "Billboard.gd"]:
		var node = dominic.get_room_node(script_file)
		if node == null:
			continue
		node.input_ray_pickable = not locked
		# interact() on both scripts returns early while is_transitioning is true
		if include_overlay_flags and "is_transitioning" in node:
			if locked:
				node.is_transitioning = true
			elif _overlay_flags_locked:
				node.is_transitioning = false
	if include_overlay_flags:
		_overlay_flags_locked = locked

## Shows an inner monologue in the same dialogue box as the intro.
## Usage: await game_manager.play_monologue(lines)
## Returns once the player has clicked through the last line and the box has faded out.
func play_monologue(lines: Array[String], unlock_camera_after: bool = true) -> void:
	if lines.is_empty() or monologue_open:
		return
	monologue_lines = lines
	monologue_index = 0
	_monologue_unlock_camera = unlock_camera_after

	var cam = get_tree().get_first_node_in_group("player_camera")
	if cam and witness_target and cam.has_method("lock_on_target"):
		cam.lock_on_target(witness_target)

	if name_label: name_label.visible = false
	if Accept: Accept.visible = false
	if Decline: Decline.visible = false

	if _box_fade_tween and _box_fade_tween.is_valid():
		_box_fade_tween.kill()
	if dialogue_ui:
		dialogue_ui.visible = true
		if dialogue_ui.get_child_count() > 0:
			var ui_root = dialogue_ui.get_child(0)
			if "modulate" in ui_root:
				ui_root.modulate.a = 0.0
				_box_fade_tween = create_tween()
				_box_fade_tween.tween_property(ui_root, "modulate:a", 1.0, 0.5)

	monologue_open = true
	_play_monologue_line(0)
	await monologue_finished

func _play_monologue_line(idx: int) -> void:
	if dialogue_label == null or idx >= monologue_lines.size():
		return
	dialogue_label.text = "[i]" + monologue_lines[idx] + "[/i]\n[i][color=#aaaaaa](Click to continue...)[/color][/i]"
	dialogue_label.visible_characters = 0

	var total_chars := dialogue_label.get_total_character_count()
	var typing_duration := total_chars * 0.01

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = create_tween()
	_active_type_tween.tween_property(dialogue_label, "visible_characters", total_chars, typing_duration)

func _end_monologue() -> void:
	monologue_open = false
	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null

	if _monologue_unlock_camera:
		var cam = get_tree().get_first_node_in_group("player_camera")
		if cam and cam.has_method("unlock_camera"):
			cam.unlock_camera()

	if dialogue_ui and dialogue_ui.get_child_count() > 0:
		var ui_root = dialogue_ui.get_child(0)
		if "modulate" in ui_root:
			if _box_fade_tween and _box_fade_tween.is_valid():
				_box_fade_tween.kill()
			_box_fade_tween = create_tween()
			_box_fade_tween.tween_property(ui_root, "modulate:a", 0.0, 0.4)
			await _box_fade_tween.finished
	if dialogue_ui:
		dialogue_ui.visible = false
	monologue_finished.emit()

func _on_close_button_pressed() -> void:
	in_conversation = false
	if name_label:
		name_label.visible = false
		
	var cam = get_tree().get_first_node_in_group("player_camera")
	if cam and cam.has_method("unlock_camera"):
		cam.unlock_camera()

	# 1. FADE OUT THE UI BOXES FIRST
	if dialogue_ui:
		if dialogue_ui.get_child_count() > 0:
			var ui_root = dialogue_ui.get_child(0)
			if "modulate" in ui_root:
				var ui_tween = create_tween()
				ui_tween.tween_property(ui_root, "modulate:a", 0.0, 0.4)
				ui_tween.finished.connect(func(): dialogue_ui.visible = false)
		else:
			dialogue_ui.visible = false
		
	if active_witness:
		var witness_to_dismiss = active_witness
		active_witness = null
		witness_exiting = true   # <--- ADD THIS
		
		if door:
			if door.has_method("open_door"):
				door.open_door()
			elif door.has_method("open"):
				door.open()
			elif door.has_method("interact"):
				door.interact()
		
		var my_run := _run_id
		await get_tree().create_timer(1.5, false).timeout
		if my_run != _run_id or not is_inside_tree():
			return
		
		_fade_out_witness(witness_to_dismiss, func():
			if door:
				if door.has_method("close_door"):
					door.close_door()
				elif door.has_method("close"):
					door.close()
			witness_exiting = false   # <--- ADD THIS
		)

func _on_accept_pressed() -> void:
	var case_solved := false
	if current_testimony:
		if current_testimony.is_true:
			var unlocked_case = StoryData.accept_true_testimony(active_witness_id)
			if unlocked_case != "":
				Notify.show_message("Something has been unlocked.")
				
			next_witness_timer = witness_interval
			case_solved = trigger_ending_on_true_cap and StoryData.get_true_accepted_count() >= StoryData.TRUE_TESTIMONY_CAP
		else:
			_apply_wrong_decision()
	current_testimony = null
	_on_close_button_pressed()

func _on_decline_pressed() -> void:
	if current_testimony and current_testimony.is_true:
		StoryData.release_witness(active_witness_id)
		returning_witnesses.append(active_witness)
	current_testimony = null
	_on_close_button_pressed()
	
func _apply_wrong_decision() -> void:
	wrong.play()
	next_witness_timer = witness_interval + wrong_decision_penalty
	Notify.show_message("You feel like you've made the wrong decision. The next witness won't appear soon...")
	
func hide_time() -> void:
	if clock_label:
		clock_label.get_parent().visible = false 

func show_time() -> void:
	if clock_label:
		clock_label.get_parent().visible = true

func is_witness_busy() -> bool:
	var door_has_visitor: bool = door != null and door.has_visitor
	return in_intro or gameover_sequence_active or case_solved_active or monologue_open or active_witness != null or waiting_for_door or witness_exiting or door_has_visitor

## Used by anomaly.gd to decide if a NEW anomaly may start.
## Unlike is_witness_busy(), a witness who is only knocking / waiting outside
## (door still closed) does NOT block anomalies. Anomalies stay blocked once the
## door is being opened, during the conversation, while the witness leaves,
## and during the intro / monologues / endings.
func is_witness_blocking_anomaly() -> bool:
	var door_in_use: bool = door != null and (door.is_open or door.is_animating)
	return in_intro or gameover_sequence_active or case_solved_active or monologue_open \
		or active_witness != null or witness_exiting or door_in_use

func _is_anomaly_active() -> bool:
	var a = get_tree().get_first_node_in_group("anomaly_manager")
	return a != null and a.has_method("is_anomaly_active") and a.is_anomaly_active()

func _is_blackout_active() -> bool:
	for lm in get_tree().get_nodes_in_group("light_manager"):
		if "is_blackout" in lm and lm.is_blackout:
			return true
	return false
	
func reset_state() -> void:
	_run_id += 1

	# Stop typing / fade tweens
	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null

	_hide_wanted_poster_focus()
	_hide_tutorials()

	# Cancel a game-over monologue / sequence if a reset happens mid-way
	gameover_sequence_active = false
	case_solved_active = false
	_free_ending_overlay()
	set_interactions_locked(false)
	for snd in [alarm_sound, knock_1, knock_2, knock_3, knock_4, heavy_breathing, static_noise]:
		if snd and snd.playing:
			snd.stop()
	if monologue_open:
		monologue_open = false
		monologue_finished.emit()   # unblocks anything awaiting play_monologue()

	# Cancel the opening monologue if a reset happens mid-way (it does not replay)
	if in_intro:
		in_intro = false
		intro_dialogue_open = false
		dominic.set_events_paused(false) 
		var intro_cam = get_tree().get_first_node_in_group("player_camera")
		if intro_cam and intro_cam.has_method("unlock_camera"):
			intro_cam.unlock_camera()

	# Jumpscare
	jumpscare_pending = false
	_jumpscare_cooldown_left = 0.0
	_jumpscare_roll_timer = 0.0
	_end_jumpscare()

	# Time
	real_time_passed = 0.0
	shift_ended = false
	if clock_label:
		clock_label.text = "12:00 AM"

	# Witness pool: rebuild from the original children, put everyone back
	returning_witnesses.clear()
	witnesses.clear()
	if characters_parent:
		witnesses = characters_parent.get_children()
	for witness in witnesses:
		if initial_transforms.has(witness):
			witness.global_transform = initial_transforms[witness]
		witness.visible = false
		var sprite = witness if "modulate" in witness else _find_sprite_child(witness)
		if sprite:
			var c = sprite.modulate
			c.a = 1.0
			sprite.modulate = c

	# Timers and flags
	next_witness_timer = witness_interval
	active_witness = null
	active_witness_id = ""
	current_testimony = null
	current_conversation.clear()
	conversation_index = 0
	in_conversation = false
	waiting_for_door = false
	witness_exiting = false
	welcome_already_shown = false

	# UI
	if name_label:
		name_label.visible = false
	if dialogue_ui:
		dialogue_ui.visible = false
	if Accept: Accept.visible = false
	if Decline: Decline.visible = false
	for snd in [alarm_sound, knock_1, knock_2, knock_3, knock_4, heavy_breathing, static_noise, news_audio]:
		if snd and snd.playing:
			snd.stop()
# ---------------- JUMPSCARE ----------------
func _update_jumpscare_roll(delta: float) -> void:
	if jumpscare_pending or jumpscare_playing:
		return
	if _jumpscare_cooldown_left > 0.0:
		_jumpscare_cooldown_left -= delta
		return
	if real_time_passed < jumpscare_start_time:
		return
	_jumpscare_roll_timer -= delta
	if _jumpscare_roll_timer <= 0.0:
		_jumpscare_roll_timer = jumpscare_roll_interval
		if randf() < jumpscare_chance:
			jumpscare_pending = true   # armed: will fire once the player leaves PC / bulletin board
			print("[Jumpscare] ARMED at ", int(real_time_passed), "s - waiting for player to leave PC/board")

## Called (via group "game_manager") by computer_transition.gd and Billboard.gd
## after the zoom-out animation has finished.
func on_overlay_closed() -> void:
	print("[Jumpscare] overlay closed. pending=", jumpscare_pending, " playing=", jumpscare_playing, " node_found=", jumpscare != null)
	if jumpscare_pending and not jumpscare_playing:
		_play_jumpscare()
		
func get_time_string() -> String:
	var h := int(real_time_passed / REAL_SECONDS_PER_GAME_HOUR)
	if h >= 6:
		return "6:00 AM"
	return "%d:00 AM" % (12 if h == 0 else h)
	
func _play_jumpscare() -> void:
	if jumpscare == null:
		return
	jumpscare_pending = false
	jumpscare_playing = true
	_jumpscare_cooldown_left = jumpscare_cooldown
	_jumpscare_roll_timer = jumpscare_roll_interval
	var my_run := _run_id

	print("[Jumpscare] PLAYING")
	if jumpscare_texture:
		jumpscare_texture.visible = true
	jumpscare.visible = true
	if jumpscare_audio:
		jumpscare_audio.play()

	await get_tree().create_timer(jumpscare_duration, false).timeout
	if my_run != _run_id or not is_inside_tree():
		return   # reset_state() already cleaned up
	_end_jumpscare()
	
func _refill_witnesses_if_stuck() -> void:
	if not witnesses.is_empty() or not returning_witnesses.is_empty():
		return
	if active_witness != null or waiting_for_door or witness_exiting:
		return
	if StoryData.get_true_accepted_count() >= StoryData.TRUE_TESTIMONY_CAP:
		return
	for child in characters_parent.get_children():
		var id := _witness_id_for(child)
		# only bring back witnesses who haven't already had their true line accepted
		if StoryData.witnesses.has(id) and id not in StoryData.accepted_witnesses:
			StoryData.release_witness(id)
			witnesses.append(child)
	Notify.show_message("Someone else is at the door...")

func _witness_id_for(node: Node) -> String:
	var id := node.name.to_lower()
	if id == "classmate1": return "classmate1_friend"
	if id == "classmate2": return "classmate2_bully"
	return id
func _merge_returning() -> void:
	for w in returning_witnesses:
		if not witnesses.has(w):
			witnesses.append(w)
	returning_witnesses.clear()
func _end_jumpscare() -> void:
	jumpscare_playing = false
	if jumpscare:
		jumpscare.visible = false
	if jumpscare_audio:
		jumpscare_audio.stop()

# ---------------- TEST / DEBUG TRIGGER ----------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_END:
			get_viewport().set_input_as_handled()
			test_case_solved_ending()
		elif event.keycode == KEY_PAGEDOWN:
			get_viewport().set_input_as_handled()
			test_game_over_1()
			
func test_game_over_1() -> void:
	if gameover_sequence_active or case_solved_active or shift_ended:
		return
	if dominic.is_game_over():
		return

	# Clear active intro/monologue/conversation/poster states so the ending starts cleanly
	in_intro = false
	intro_dialogue_open = false
	poster_pause_active = false
	in_conversation = false
	current_testimony = null
	if monologue_open:
		monologue_open = false
		monologue_finished.emit()
	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null
	_hide_wanted_poster_focus()
	_hide_tutorials()
	if name_label: name_label.visible = false
	if Accept: Accept.visible = false
	if Decline: Decline.visible = false

	print("[DEBUG] PageDown pressed -> triggering 6 AM ending (game over 1).")
	shift_ended = true
	_on_6_am_reached()
func test_case_solved_ending() -> void:
	if case_solved_active or gameover_sequence_active:
		return

	# Clear active intro/monologue/conversation/poster states so the ending starts cleanly
	in_intro = false
	intro_dialogue_open = false
	poster_pause_active = false
	in_conversation = false
	current_testimony = null
	if monologue_open:
		monologue_open = false
		monologue_finished.emit()

	if _active_type_tween and _active_type_tween.is_valid():
		_active_type_tween.kill()
	_active_type_tween = null

	_hide_wanted_poster_focus()
	_hide_tutorials()
	if name_label:
		name_label.visible = false
	if Accept:
		Accept.visible = false
	if Decline:
		Decline.visible = false

	# Ensure true-testimony cap state reflects a solved case if inspected before/during the ending
	if StoryData and StoryData.has_method("get_true_accepted_count") and "TRUE_TESTIMONY_CAP" in StoryData:
		while StoryData.get_true_accepted_count() < StoryData.TRUE_TESTIMONY_CAP:
			var added := false
			if "witnesses" in StoryData and "accepted_witnesses" in StoryData and StoryData.has_method("accept_true_testimony"):
				for wid in StoryData.witnesses.keys():
					if wid not in StoryData.accepted_witnesses:
						StoryData.accept_true_testimony(wid)
						added = true
						break
			if not added:
				break

	print("[DEBUG] Key '=' pressed -> marking case solved and starting case solved ending.")
	start_case_solved_ending()
