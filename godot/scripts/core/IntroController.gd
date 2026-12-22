extends Control

## FATEHEX — Dark-Fantasy Cinematic Title Intro
## Plays res://assets/video/intro.ogv if present; otherwise plays an atmospheric in-engine
## dark-fantasy cinematic (Ken Burns pan across painted arenas, embers, lore captions & FATEHEX crest),
## then automatically transitions into the 2v2 Tutorial -> MainMenu!

@onready var backdrop: TextureRect = $Backdrop
@onready var video_player: VideoStreamPlayer = $VideoPlayer
@onready var vignette: ColorRect = $Vignette
@onready var fade_black: ColorRect = $FadeBlack
@onready var title_box: VBoxContainer = $Center/TitleBox
@onready var kicker_lbl: Label = $Center/TitleBox/Kicker
@onready var main_title: Label = $Center/TitleBox/MainTitle
@onready var lore_lbl: Label = $Center/TitleBox/LoreLine
@onready var btn_skip: Button = $BtnSkip

var _finished: bool = false
var _custom_video_mode: bool = false
var _video_elapsed: float = 0.0
var _title_shown: bool = false
var _fade_started: bool = false


func _ready() -> void:
	UIFx.install(self)
	theme = ThemeBuilder.get_theme()
	btn_skip.text = Loc.tr_pair("Пропустити →", "Skip →") if OS.has_feature("mobile") else Loc.t("intro_skip")
	btn_skip.pressed.connect(_finish_to_tutorial)

	_spawn_cinematic_embers()

	var video_path: String = "res://assets/video/intro.ogv"
	if ResourceLoader.exists(video_path):
		_play_custom_video(video_path)
	else:
		SoundFX.ensure_ambient_music(self)
		_play_engine_cinematic()


## Android Back button skips the intro, like Escape.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _finished and is_inside_tree():
		_finish_to_tutorial()


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER):
			_finish_to_tutorial()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			# Allow quick skip on click anywhere after 0.6s
			pass


func _spawn_cinematic_embers() -> void:
	var motes: CPUParticles2D = CPUParticles2D.new()
	motes.position = Vector2(640, 720)
	motes.amount = 42
	motes.lifetime = 5.5
	motes.preprocess = 2.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(680, 30)
	motes.direction = Vector2(0.18, -1.0)
	motes.spread = 32.0
	motes.gravity = Vector2(0, -14.0)
	motes.initial_velocity_min = 32.0
	motes.initial_velocity_max = 78.0
	motes.scale_amount_min = 2.2
	motes.scale_amount_max = 5.2
	motes.color = Color(1.0, 0.78, 0.30, 0.52)
	add_child(motes)
	move_child(motes, 3)


func _play_custom_video(video_path: String) -> void:
	var stream: VideoStream = load(video_path) as VideoStream
	if stream == null:
		SoundFX.ensure_ambient_music(self)
		_play_engine_cinematic()
		return
	# Keep the custom trailer bright & let its own audio shine unobstructed
	SoundFX.pause_ambient_music()
	if vignette != null:
		vignette.color.a = 0.12
	kicker_lbl.visible = false
	lore_lbl.visible = false
	main_title.text = "FATEHEX"
	main_title.visible = true
	title_box.modulate.a = 0.0
	_custom_video_mode = true
	_video_elapsed = 0.0
	_title_shown = false
	_fade_started = false
	video_player.stream = stream
	video_player.visible = true
	video_player.finished.connect(_finish_to_tutorial)
	video_player.play()


func _process(delta: float) -> void:
	if not _custom_video_mode or _finished:
		return
	_video_elapsed += delta
	# Reveal FATEHEX title right when the knight & demon clash swords (~15.6s)
	if not _title_shown and _video_elapsed >= 15.6:
		_title_shown = true
		title_box.pivot_offset = title_box.size * 0.5
		title_box.scale = Vector2(1.14, 1.14)
		var tw_title: Tween = create_tween()
		tw_title.set_parallel(true)
		tw_title.tween_property(title_box, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_title.tween_property(title_box, "scale", Vector2(1.0, 1.0), 0.70).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Smooth fade-to-black & audio fade-out over the final 2 seconds before Tutorial
	if not _fade_started and _video_elapsed >= 22.8:
		_fade_started = true
		var tw_end: Tween = create_tween()
		tw_end.set_parallel(true)
		tw_end.tween_property(fade_black, "modulate:a", 1.0, 1.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw_end.tween_property(video_player, "volume_db", -32.0, 1.8)
		tw_end.tween_property(btn_skip, "modulate:a", 0.0, 0.8)
		tw_end.chain().tween_callback(_finish_to_tutorial)


func _play_engine_cinematic() -> void:
	var slides: Array[Dictionary] = [
		{
			"bg": "res://assets/environments/runic_altar_arena.png",
			"kicker": Loc.s("✦   Е П О Х А   Р О З К О Л У   ✦"),
			"title": "",
			"lore": Loc.s("Чотири народи зійшлися на древній Рунічній Арені...")
		},
		{
			"bg": "res://assets/environments/mountain_pass_arena.png",
			"kicker": Loc.s("✦   М А Г І Я   Т А   С Т А Л Ь   ✦"),
			"title": "",
			"lore": Loc.s("Лише тактика, закляття й вірний стрій принесуть перемогу.")
		},
		{
			"bg": "res://assets/environments/forest_ruins_arena.png",
			"kicker": Loc.s("✦   Т В І Й   П Е Р Ш И Й   Б І Й   ✦"),
			"title": "FATEHEX",
			"lore": Loc.s("Підготуйся до короткого тренування перед дуеллю!")
		}
	]

	for s in slides:
		if _finished or not is_inside_tree():
			return
		var bg_p: String = str(s["bg"])
		if ResourceLoader.exists(bg_p):
			backdrop.texture = load(bg_p) as Texture2D
		kicker_lbl.text = str(s["kicker"])
		main_title.text = str(s["title"])
		main_title.visible = (main_title.text != "")
		lore_lbl.text = str(s["lore"])

		backdrop.pivot_offset = backdrop.size * 0.5
		backdrop.scale = Vector2(1.0, 1.0)
		backdrop.modulate.a = 0.0
		title_box.modulate.a = 0.0

		var tw_in: Tween = create_tween()
		tw_in.set_parallel(true)
		tw_in.tween_property(backdrop, "modulate:a", 0.85, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_in.tween_property(backdrop, "scale", Vector2(1.09, 1.09), 2.8).set_trans(Tween.TRANS_SINE)
		tw_in.tween_property(title_box, "modulate:a", 1.0, 0.85).set_delay(0.20)
		await get_tree().create_timer(2.35).timeout
		if _finished or not is_inside_tree():
			return
		var tw_out: Tween = create_tween()
		tw_out.set_parallel(true)
		tw_out.tween_property(backdrop, "modulate:a", 0.0, 0.50)
		tw_out.tween_property(title_box, "modulate:a", 0.0, 0.45)
		await tw_out.finished

	_finish_to_tutorial()


func _finish_to_tutorial() -> void:
	if _finished or not is_inside_tree():
		return
	_finished = true
	SoundFX.play(self, "click", -5.0, 0.0)
	MatchState.reset()
	MatchState.mode = "tutorial"
	UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
