extends Control

## FATEHEX — Main Menu Controller (Godot 4)

@onready var bg_tex: TextureRect = $BgTex
@onready var card_panel: PanelContainer = $CenterBox/Card
@onready var left_hero_art: TextureRect = $LeftHeroArt
@onready var right_hero_art: TextureRect = $RightHeroArt
@onready var btn_draft_ai: Button = $CenterBox/Card/VBox/BtnDraftAI
@onready var btn_tutorial: Button = $CenterBox/Card/VBox/BtnTutorial
@onready var btn_hotseat: Button = $CenterBox/Card/VBox/SecondaryRow/BtnHotSeat
@onready var btn_quick_3v3: Button = $CenterBox/Card/VBox/SecondaryRow/BtnQuick3v3
@onready var btn_friend_code: Button = $CenterBox/Card/VBox/SecondaryRow/BtnFriendCode
@onready var arena_panel: PanelContainer = $CenterBox/Card/VBox/ArenaPanel
@onready var btn_arena_prev: Button = $CenterBox/Card/VBox/ArenaPanel/ArenaRow/BtnArenaPrev
@onready var btn_arena_cycle: Button = $CenterBox/Card/VBox/ArenaPanel/ArenaRow/BtnArenaCycle
@onready var btn_arena_next: Button = $CenterBox/Card/VBox/ArenaPanel/ArenaRow/BtnArenaNext
@onready var ai_panel: PanelContainer = $CenterBox/Card/VBox/AiPanel
@onready var btn_ai_prev: Button = $CenterBox/Card/VBox/AiPanel/AiRow/BtnAiPrev
@onready var btn_ai_cycle: Button = $CenterBox/Card/VBox/AiPanel/AiRow/BtnAiCycle
@onready var btn_ai_next: Button = $CenterBox/Card/VBox/AiPanel/AiRow/BtnAiNext
@onready var vol_panel: PanelContainer = $CenterBox/Card/VBox/VolPanel
@onready var vol_label: Label = $CenterBox/Card/VBox/VolPanel/AudioVBox/VolRow/VolLabel
@onready var vol_slider: HSlider = $CenterBox/Card/VBox/VolPanel/AudioVBox/VolRow/VolSlider
@onready var music_label: Label = $CenterBox/Card/VBox/VolPanel/AudioVBox/MusicRow/MusicLabel
@onready var music_slider: HSlider = $CenterBox/Card/VBox/VolPanel/AudioVBox/MusicRow/MusicSlider
@onready var stats_label: Label = $CenterBox/Card/VBox/StatsLabel
@onready var friend_overlay: ColorRect = $FriendCodeOverlay
@onready var fc_input: LineEdit = $FriendCodeOverlay/Center/Card/VBox/FcInput
@onready var fc_status: Label = $FriendCodeOverlay/Center/Card/VBox/FcStatus
@onready var btn_fc_paste: Button = $FriendCodeOverlay/Center/Card/VBox/FcBtns/BtnFcPaste
@onready var btn_fc_start: Button = $FriendCodeOverlay/Center/Card/VBox/FcBtns/BtnFcStart
@onready var btn_fc_close: Button = $FriendCodeOverlay/Center/Card/VBox/FcBtns/BtnFcClose

var _idle_t: float = 0.0


func _ready() -> void:
	theme = ThemeBuilder.get_theme()
	# First-time player experience: auto-launch short 2v2 Tutorial with animated intro banner
	if not MatchState.first_boot_checked:
		MatchState.first_boot_checked = true
		if not MatchState.is_automated_test_runner(get_tree()) and not MatchState.is_tutorial_completed():
			call_deferred("_launch_first_time_tutorial")
			return
	_apply_ornate_menu_styling()
	_load_flanking_champions()
	_spawn_ember_particles()
	SoundFX.ensure_ambient_music(self)

	var stats_loader: DataLoader = DataLoader.new()
	if stats_loader.load_all("res://data/game_data.json"):
		stats_label.text = PlayerStats.get_summary_line(stats_loader)
	else:
		stats_label.text = PlayerStats.get_summary_line(null)

	btn_draft_ai.pressed.connect(_on_draft_ai_pressed)
	btn_tutorial.pressed.connect(_on_tutorial_pressed)
	btn_hotseat.pressed.connect(_on_hotseat_pressed)
	btn_quick_3v3.pressed.connect(_on_quick_3v3_pressed)
	btn_friend_code.pressed.connect(_on_friend_code_open)
	btn_fc_paste.pressed.connect(func() -> void:
		fc_input.text = DisplayServer.clipboard_get().strip_edges()
		fc_status.text = ""
	)
	btn_fc_start.pressed.connect(_on_friend_code_start)
	btn_fc_close.pressed.connect(func() -> void: friend_overlay.visible = false)

	btn_arena_prev.pressed.connect(func() -> void: _step_arena(-1))
	btn_arena_next.pressed.connect(func() -> void: _step_arena(1))
	btn_arena_cycle.pressed.connect(func() -> void: _step_arena(1))
	_refresh_arena_button()
	btn_ai_prev.pressed.connect(func() -> void: _step_ai_diff(-1))
	btn_ai_next.pressed.connect(func() -> void: _step_ai_diff(1))
	btn_ai_cycle.pressed.connect(func() -> void: _step_ai_diff(1))
	_refresh_ai_button()

	SoundFX.load_settings()
	vol_slider.set_value_no_signal(round(SoundFX.master_volume * 100.0))
	_update_vol_label(vol_slider.value)
	vol_slider.value_changed.connect(_on_volume_changed)

	music_slider.set_value_no_signal(round(SoundFX.music_volume * 100.0))
	_update_music_label(music_slider.value)
	music_slider.value_changed.connect(_on_music_changed)

	btn_draft_ai.grab_focus()


func _process(delta: float) -> void:
	_idle_t += delta
	var sway: float = sin(_idle_t * 1.6) * 5.0
	if left_hero_art:
		left_hero_art.offset_top = -220.0 + sway
	if right_hero_art:
		right_hero_art.offset_top = -220.0 - sway


func _apply_ornate_menu_styling() -> void:
	# Ornate central stone-and-gold crest panel
	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = Color(0.068, 0.056, 0.048, 0.93)
	card_sb.border_color = Color(0.84, 0.65, 0.26, 0.96)
	card_sb.set_border_width_all(3)
	card_sb.set_corner_radius_all(8)
	card_sb.content_margin_left = 30
	card_sb.content_margin_right = 30
	card_sb.content_margin_top = 24
	card_sb.content_margin_bottom = 22
	card_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.80)
	card_sb.shadow_size = 22
	card_panel.add_theme_stylebox_override("panel", card_sb)

	# Inlaid dark bronze recess for the audio bar
	var vol_sb: StyleBoxFlat = StyleBoxFlat.new()
	vol_sb.bg_color = Color(0.045, 0.038, 0.032, 0.92)
	vol_sb.border_color = Color(0.46, 0.36, 0.18, 0.72)
	vol_sb.set_border_width_all(1)
	vol_sb.set_corner_radius_all(5)
	vol_sb.content_margin_left = 14
	vol_sb.content_margin_right = 14
	vol_sb.content_margin_top = 8
	vol_sb.content_margin_bottom = 8
	vol_panel.add_theme_stylebox_override("panel", vol_sb)
	arena_panel.add_theme_stylebox_override("panel", vol_sb.duplicate() as StyleBoxFlat)
	ai_panel.add_theme_stylebox_override("panel", vol_sb.duplicate() as StyleBoxFlat)

	# Primary Hero CTA: Royal Crimson & Gilded Gold
	ThemeBuilder.apply_button_variant(
		btn_draft_ai,
		Color(0.36, 0.11, 0.08, 0.98),
		Color(0.50, 0.16, 0.10, 1.0),
		Color(0.94, 0.74, 0.28, 1.0),
		Color(1.0, 0.88, 0.44, 1.0)
	)
	btn_draft_ai.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76, 1.0))

	# Tutorial Button: Forest Emerald & Antique Gold
	ThemeBuilder.apply_button_variant(
		btn_tutorial,
		Color(0.10, 0.24, 0.16, 0.97),
		Color(0.15, 0.34, 0.22, 1.0),
		Color(0.56, 0.78, 0.42, 0.92),
		Color(0.76, 0.96, 0.56, 1.0)
	)

	# Secondary Modes: Sculpted Dark Steel-Bronze
	ThemeBuilder.apply_button_variant(
		btn_hotseat,
		Color(0.14, 0.12, 0.10, 0.96),
		Color(0.22, 0.18, 0.13, 0.99),
		Color(0.64, 0.50, 0.24, 0.90),
		Color(0.94, 0.76, 0.34, 1.0)
	)
	ThemeBuilder.apply_button_variant(
		btn_quick_3v3,
		Color(0.12, 0.13, 0.17, 0.96),
		Color(0.18, 0.20, 0.28, 0.99),
		Color(0.54, 0.58, 0.76, 0.88),
		Color(0.80, 0.86, 1.0, 1.0)
	)
	ThemeBuilder.apply_button_variant(
		btn_friend_code,
		Color(0.16, 0.10, 0.20, 0.96),
		Color(0.26, 0.16, 0.32, 0.99),
		Color(0.68, 0.48, 0.84, 0.90),
		Color(0.88, 0.70, 1.0, 1.0)
	)


func _load_flanking_champions() -> void:
	var left_path: String = "res://assets/units/iron_sentinel_idle.png"
	var right_path: String = "res://assets/units/pit_fiend_idle.png"
	if ResourceLoader.exists(left_path):
		left_hero_art.texture = load(left_path)
	if ResourceLoader.exists(right_path):
		right_hero_art.texture = load(right_path)


func _spawn_ember_particles() -> void:
	var motes: CPUParticles2D = CPUParticles2D.new()
	motes.position = Vector2(640, 680)
	motes.amount = 28
	motes.lifetime = 6.0
	motes.preprocess = 3.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(640, 40)
	motes.direction = Vector2(0.15, -1.0)
	motes.spread = 28.0
	motes.gravity = Vector2(0, -10.0)
	motes.initial_velocity_min = 24.0
	motes.initial_velocity_max = 58.0
	motes.scale_amount_min = 2.0
	motes.scale_amount_max = 4.5
	motes.color = Color(1.0, 0.82, 0.36, 0.42)
	add_child(motes)
	move_child(motes, 2)


func _step_arena(delta_idx: int) -> void:
	SoundFX.play(self, "click", -5.0)
	var order: Array[String] = ArenaScenarios.SCENARIO_ORDER
	var cur: int = order.find(MatchState.arena_scenario)
	if cur < 0:
		cur = 1
	var nxt: int = (cur + delta_idx + order.size()) % order.size()
	MatchState.arena_scenario = order[nxt]
	_refresh_arena_button()


func _refresh_arena_button() -> void:
	var sid: String = MatchState.arena_scenario
	btn_arena_cycle.text = ArenaScenarios.get_display_label(sid)
	if sid == "random":
		btn_arena_cycle.tooltip_text = "Випадкова арена з 4 тактичних карт перед кожним боєм"
	else:
		var sc: Dictionary = ArenaScenarios.get_scenario(sid)
		btn_arena_cycle.tooltip_text = str(sc.get("desc", ""))
		var bg_p: String = str(sc.get("bg_path", ""))
		if bg_tex and bg_p != "" and ResourceLoader.exists(bg_p):
			bg_tex.texture = load(bg_p) as Texture2D


func _step_ai_diff(delta_idx: int) -> void:
	SoundFX.play(self, "click", -5.0)
	var order: Array[String] = ["novice", "tactician", "veteran"]
	var cur: int = order.find(MatchState.ai_difficulty)
	if cur < 0:
		cur = 1
	var nxt: int = (cur + delta_idx + order.size()) % order.size()
	MatchState.ai_difficulty = order[nxt]
	_refresh_ai_button()


func _refresh_ai_button() -> void:
	var d: String = MatchState.ai_difficulty
	btn_ai_cycle.text = SimpleAI.get_difficulty_label(d)
	match d:
		"novice":
			btn_ai_cycle.tooltip_text = "Спокійний суперник: менше фокусить стрільців, іноді пропускає закляття"
		"veteran":
			btn_ai_cycle.tooltip_text = "Жорсткий суперник: фокусить стрільців, ловить без відповіді, активно кастує"
		_:
			btn_ai_cycle.tooltip_text = "Збалансований тактичний ШІ"


func _update_vol_label(pct: float) -> void:
	var icon_s: String = "🔇" if pct <= 1.0 else "🔊"
	vol_label.text = "%s Ефекти: %d%%" % [icon_s, int(round(pct))]


func _on_volume_changed(val: float) -> void:
	SoundFX.set_master_volume(val / 100.0)
	_update_vol_label(val)
	if val > 1.0:
		SoundFX.play(self, "click", -6.0, 0.0)


func _update_music_label(pct: float) -> void:
	var icon_s: String = "🔇" if pct <= 1.0 else "🎵"
	music_label.text = "%s Музика: %d%%" % [icon_s, int(round(pct))]


func _on_music_changed(val: float) -> void:
	SoundFX.set_music_volume(val / 100.0)
	_update_music_label(val)


func _on_friend_code_open() -> void:
	SoundFX.play(self, "click")
	fc_status.text = ""
	friend_overlay.visible = true
	fc_input.grab_focus()


func _on_friend_code_start() -> void:
	var decoded: Dictionary = MatchState.decode_build_code(fc_input.text)
	if decoded.is_empty():
		fc_status.text = "⚠️ Некоректний код! Має починатися з FH1-..."
		return
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	MatchState.custom_enemy_build = decoded
	get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")


func _on_draft_ai_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _launch_first_time_tutorial() -> void:
	MatchState.reset()
	MatchState.mode = "tutorial"
	get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_tutorial_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "tutorial"
	var err: Error = get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn for tutorial (err=%d)" % err)


func _on_hotseat_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "hotseat"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _on_quick_3v3_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "quick3v3"
	var err: Error = get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn (err=%d)" % err)
