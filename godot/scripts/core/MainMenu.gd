extends Control

## FATEHEX — Main Menu Controller (Godot 4)
## Clean 3-section RPG title screen: Нова гра -> Налаштування -> Статистика

## Google Play requires this link inside the game as well as on the store page.
const PRIVACY_POLICY_URL: String = "https://harveeprince.github.io/shadow-labyrint/docs/privacy-policy.html"

@onready var bg_tex: TextureRect = $BgTex
@onready var card_panel: PanelContainer = $CenterBox/Card
@onready var left_hero_art: TextureRect = $LeftHeroArt
@onready var right_hero_art: TextureRect = $RightHeroArt

@onready var main_view: VBoxContainer = $CenterBox/Card/VBox/MainView
@onready var new_game_view: VBoxContainer = $CenterBox/Card/VBox/NewGameView
@onready var settings_view: VBoxContainer = $CenterBox/Card/VBox/SettingsView
@onready var stats_view: VBoxContainer = $CenterBox/Card/VBox/StatsView

@onready var btn_continue: Button = $CenterBox/Card/VBox/MainView/BtnContinue
@onready var btn_continue_run: Button = $CenterBox/Card/VBox/MainView/BtnContinueRun
@onready var btn_run: Button = $CenterBox/Card/VBox/NewGameView/BtnRun
@onready var btn_new_game: Button = $CenterBox/Card/VBox/MainView/BtnNewGame
@onready var btn_settings: Button = $CenterBox/Card/VBox/MainView/BtnSettings
@onready var btn_stats: Button = $CenterBox/Card/VBox/MainView/BtnStats
@onready var btn_quit: Button = $CenterBox/Card/VBox/MainView/BtnQuit

@onready var btn_draft_ai: Button = $CenterBox/Card/VBox/NewGameView/BtnDraftAI
@onready var btn_daily_challenge: Button = $CenterBox/Card/VBox/NewGameView/BtnDailyChallenge
@onready var btn_tutorial: Button = $CenterBox/Card/VBox/NewGameView/BtnTutorial
@onready var arena_panel: PanelContainer = $CenterBox/Card/VBox/NewGameView/ArenaPanel
@onready var btn_arena_prev: Button = $CenterBox/Card/VBox/NewGameView/ArenaPanel/ArenaRow/BtnArenaPrev
@onready var btn_arena_cycle: Button = $CenterBox/Card/VBox/NewGameView/ArenaPanel/ArenaRow/BtnArenaCycle
@onready var btn_arena_next: Button = $CenterBox/Card/VBox/NewGameView/ArenaPanel/ArenaRow/BtnArenaNext
@onready var ai_panel: PanelContainer = $CenterBox/Card/VBox/NewGameView/AiPanel
@onready var btn_ai_prev: Button = $CenterBox/Card/VBox/NewGameView/AiPanel/AiRow/BtnAiPrev
@onready var btn_ai_cycle: Button = $CenterBox/Card/VBox/NewGameView/AiPanel/AiRow/BtnAiCycle
@onready var btn_ai_next: Button = $CenterBox/Card/VBox/NewGameView/AiPanel/AiRow/BtnAiNext
@onready var btn_new_game_back: Button = $CenterBox/Card/VBox/NewGameView/BtnNewGameBack

@onready var vol_panel: PanelContainer = $CenterBox/Card/VBox/SettingsView/VolPanel
@onready var vol_label: Label = $CenterBox/Card/VBox/SettingsView/VolPanel/AudioVBox/VolRow/VolLabel
@onready var vol_slider: HSlider = $CenterBox/Card/VBox/SettingsView/VolPanel/AudioVBox/VolRow/VolSlider
@onready var music_label: Label = $CenterBox/Card/VBox/SettingsView/VolPanel/AudioVBox/MusicRow/MusicLabel
@onready var music_slider: HSlider = $CenterBox/Card/VBox/SettingsView/VolPanel/AudioVBox/MusicRow/MusicSlider
@onready var btn_prog_mode: Button = $CenterBox/Card/VBox/SettingsView/BtnProgMode
@onready var btn_replay_intro: Button = $CenterBox/Card/VBox/SettingsView/BtnReplayIntro
var btn_gfx: Button = null
var btn_lang: Button = null
var btn_privacy: Button = null
@onready var btn_settings_back: Button = $CenterBox/Card/VBox/SettingsView/BtnSettingsBack

@onready var btn_tab_glory: Button = $CenterBox/Card/VBox/StatsView/StatsTabs/BtnTabGlory
@onready var btn_tab_mastery: Button = $CenterBox/Card/VBox/StatsView/StatsTabs/BtnTabMastery
@onready var btn_tab_stats: Button = $CenterBox/Card/VBox/StatsView/StatsTabs/BtnTabStats
@onready var stats_panel: PanelContainer = $CenterBox/Card/VBox/StatsView/StatsPanel
@onready var stats_label: Label = $CenterBox/Card/VBox/StatsView/StatsPanel/StatsScroll/StatsLabel
@onready var btn_stats_back: Button = $CenterBox/Card/VBox/StatsView/BtnStatsBack

var _idle_t: float = 0.0
var _active_glory_tab: String = "glory"
var _menu_loader: DataLoader = null
var _today_daily: Dictionary = {}
var _quit_dialog: ConfirmationDialog = null
var _new_run_dialog: ConfirmationDialog = null
var btn_tab_collection: Button = null
var btn_weekly: Button = null
var _hero_base_y: Vector2 = Vector2.ZERO
var _glory_chip: PanelContainer = null
var _visual_stats_box: VBoxContainer = null
var _start_weekly_next: bool = false


func _ready() -> void:
	UIFx.install(self)
	theme = MenuStyle.menu_theme()
	# First-time player experience: auto-launch Intro Video -> 2v2 Tutorial -> MainMenu
	if not MatchState.first_boot_checked:
		MatchState.first_boot_checked = true
		if not MatchState.is_automated_test_runner(get_tree()) and not MatchState.is_tutorial_completed():
			call_deferred("_launch_first_time_tutorial")
			return
	_load_flanking_champions()
	_spawn_ember_particles()
	SoundFX.ensure_ambient_music(self)
	Telemetry.track_app_open(self)

	_menu_loader = DataLoader.new()
	_menu_loader.load_all("res://data/game_data.json")
	_today_daily = ProgressionSystem.get_daily_challenge(_menu_loader)
	_refresh_daily_button()
	_refresh_prog_mode_button()
	_refresh_stats_view()

	_refresh_continue_button()
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_continue_run.pressed.connect(_on_continue_run_pressed)
	btn_weekly = btn_run.duplicate(0) as Button
	btn_weekly.name = "BtnWeekly"
	btn_run.add_sibling(btn_weekly)
	btn_run.pressed.connect(_on_new_run_pressed.bind(false))
	btn_weekly.pressed.connect(_on_new_run_pressed.bind(true))
	_apply_modern_menu()
	_refresh_weekly_button()
	_refresh_continue_button()

	# Top-level 3-item navigation
	btn_new_game.pressed.connect(func() -> void:
		_refresh_daily_button()
		_show_view("new_game")
	)
	btn_settings.pressed.connect(func() -> void:
		_refresh_prog_mode_button()
		_show_view("settings")
	)
	btn_stats.pressed.connect(func() -> void:
		_refresh_stats_view()
		_show_view("stats")
	)
	btn_quit.pressed.connect(func() -> void:
		SoundFX.play(self, "click")
		get_tree().quit()
	)
	btn_new_game_back.pressed.connect(func() -> void: _show_view("main"))
	btn_settings_back.pressed.connect(func() -> void: _show_view("main"))
	btn_stats_back.pressed.connect(func() -> void: _show_view("main"))
	btn_prog_mode.pressed.connect(_on_toggle_prog_mode)
	btn_replay_intro.pressed.connect(_on_replay_intro_pressed)
	btn_gfx = Button.new()
	btn_gfx.name = "BtnGfx"
	btn_gfx.text = GfxSettings.label()
	btn_prog_mode.add_sibling(btn_gfx)
	MenuStyle.style_card(btn_gfx, MenuStyle.GOLD_SOFT, 16, 44)
	btn_gfx.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		GfxSettings.toggle()
		btn_gfx.text = GfxSettings.label()
	)
	btn_lang = Button.new()
	btn_lang.name = "BtnLang"
	btn_lang.text = Loc.mode_label()
	btn_gfx.add_sibling(btn_lang)
	MenuStyle.style_card(btn_lang, Color(0.45, 0.72, 0.96), 16, 44)
	btn_lang.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		Loc.cycle_mode()
		if _menu_loader != null:
			_menu_loader.refresh_locale()
			_today_daily = ProgressionSystem.get_daily_challenge(_menu_loader)
		_apply_menu_locale()
	)
	btn_privacy = Button.new()
	btn_privacy.name = "BtnPrivacy"
	btn_replay_intro.add_sibling(btn_privacy)
	MenuStyle.style_quiet(btn_privacy, 15, true)
	btn_privacy.custom_minimum_size = Vector2(0, 44)
	btn_privacy.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		OS.shell_open(PRIVACY_POLICY_URL)
	)

	btn_tab_glory.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		_active_glory_tab = "glory"
		_refresh_stats_view()
	)
	btn_tab_mastery.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		_active_glory_tab = "mastery"
		_refresh_stats_view()
	)
	btn_tab_stats.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		_active_glory_tab = "stats"
		_refresh_stats_view()
	)
	btn_tab_collection = Button.new()
	btn_tab_collection.name = "BtnTabCollection"
	btn_tab_collection.text = Loc.s("📚 Колекція")
	btn_tab_collection.custom_minimum_size = btn_tab_stats.custom_minimum_size
	btn_tab_collection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_quiet(btn_tab_collection, 14, true)
	btn_tab_stats.get_parent().add_child(btn_tab_collection)
	btn_tab_collection.get_parent().move_child(btn_tab_collection, btn_tab_mastery.get_index() + 1)
	btn_tab_collection.pressed.connect(func() -> void:
		SoundFX.play(self, "click", -5.0)
		_active_glory_tab = "collection"
		_refresh_stats_view()
	)

	# New Game modes
	btn_draft_ai.pressed.connect(_on_draft_ai_pressed)
	btn_daily_challenge.pressed.connect(_on_daily_challenge_pressed)
	btn_tutorial.pressed.connect(_on_tutorial_pressed)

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

	_apply_menu_locale()
	_show_view("main", false)
	# Menu items slide in one after another when the menu opens.
	var items: Array = []
	for c in main_view.get_children():
		if c is CanvasItem and (c as CanvasItem).visible:
			items.append(c)
	UIFx.stagger_in(items, 0.05)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			_handle_back()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()


## Escape and the Android Back button: step back one screen; on the main screen ask "Вийти?".
func _handle_back() -> void:
	if _quit_dialog != null and _quit_dialog.visible:
		_quit_dialog.hide()
	elif _new_run_dialog != null and _new_run_dialog.visible:
		_new_run_dialog.hide()
	elif not main_view.visible:
		_show_view("main")
	else:
		_ask_quit()


func _ask_quit() -> void:
	if _quit_dialog == null:
		_quit_dialog = ConfirmationDialog.new()
		_quit_dialog.title = "FATEHEX"
		_quit_dialog.theme = ThemeBuilder.get_theme()
		_quit_dialog.confirmed.connect(func() -> void: get_tree().quit())
		add_child(_quit_dialog)
	_quit_dialog.dialog_text = Loc.tr_pair("Вийти з гри?", "Quit the game?")
	_quit_dialog.ok_button_text = Loc.tr_pair("Вийти", "Quit")
	_quit_dialog.cancel_button_text = Loc.tr_pair("Ні", "Cancel")
	_quit_dialog.popup_centered()


func _refresh_continue_button() -> void:
	var save: Dictionary = BattleSave.load_save()
	var run_save: Dictionary = RunState.load_save()
	var run_open: bool = not run_save.is_empty()
	# A battle of the run is continued through "Продовжити похід", not as a separate battle.
	var battle_is_run: bool = str((save.get("match", {}) as Dictionary).get("mode", "")) == "run"
	btn_continue.visible = not save.is_empty() and not battle_is_run
	if btn_continue.visible:
		btn_continue.text = Loc.tr_pair("Продовжити бій\n%s", "Resume Battle\n%s") % BattleSave.describe(save)
	btn_continue_run.visible = run_open
	if run_open:
		var st: String = str(run_save.get("status", "active"))
		var sub: String = Loc.tr_pair("бій %d з %d", "battle %d of %d") % [int(run_save.get("battles_won", 0)) + 1, RunState.total_battles()]
		if st != "active":
			sub = Loc.tr_pair("підсумок походу", "run summary")
		elif battle_is_run:
			sub += Loc.tr_pair(" • бій триває", " • battle in progress")
		btn_continue_run.text = Loc.tr_pair("Продовжити похід\n%s", "Continue Run\n%s") % sub


func _on_continue_run_pressed() -> void:
	SoundFX.play(self, "click")
	RunState.data = {}
	if not RunState.ensure_loaded():
		_refresh_continue_button()
		return
	var save: Dictionary = BattleSave.load_save()
	if str((save.get("match", {}) as Dictionary).get("mode", "")) == "run" and str(RunState.data.get("current_node", "")) != "":
		MatchState.reset()
		BattleSave.pending_resume = save
		UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
		return
	UIFx.change_scene(get_tree(), "res://scenes/run/RunMapScene.tscn")


func _refresh_weekly_button() -> void:
	if btn_weekly == null:
		return
	var cfg: Dictionary = RunState.weekly_config()
	var rec: Dictionary = ProgressionSystem.get_weekly_record(int(cfg["week"]))
	var best: String = (Loc.tr_pair("  •  рекорд %d", "  •  best %d") % int(rec.get("score", 0))) if not rec.is_empty() else ""
	btn_weekly.text = Loc.tr_pair("ТИЖНЕВИЙ ВИКЛИК\n%s %s: %s%s", "WEEKLY CHALLENGE\n%s %s: %s%s") % [str(cfg["rule_icon"]), str(cfg["rule_name"]), str(cfg["rule_desc"]).trim_suffix("."), best]


func _on_new_run_pressed(weekly: bool = false) -> void:
	_start_weekly_next = weekly
	if str(RunState.load_save().get("status", "")) == "active":
		if _new_run_dialog == null:
			_new_run_dialog = ConfirmationDialog.new()
			_new_run_dialog.theme = ThemeBuilder.get_theme()
			_new_run_dialog.confirmed.connect(_start_new_run_draft)
			add_child(_new_run_dialog)
		_new_run_dialog.title = Loc.tr_pair("Похід Лабіринтом", "Labyrinth Run")
		_new_run_dialog.dialog_text = Loc.tr_pair("Почати новий похід?\nПоточний похід буде втрачено.", "Start a new run?\nYour current run progress will be lost.")
		_new_run_dialog.ok_button_text = Loc.tr_pair("Новий похід", "New Run")
		_new_run_dialog.cancel_button_text = Loc.tr_pair("Ні", "Cancel")
		_new_run_dialog.popup_centered()
		return
	_start_new_run_draft()


func _start_new_run_draft() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "run"
	if _start_weekly_next:
		MatchState.run_weekly = RunState.weekly_config()
	UIFx.change_scene(get_tree(), "res://scenes/menus/DraftScene.tscn")


func _on_continue_pressed() -> void:
	var save: Dictionary = BattleSave.load_save()
	if save.is_empty():
		_refresh_continue_button()
		return
	SoundFX.play(self, "click")
	MatchState.reset()
	BattleSave.pending_resume = save
	UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")


func _show_view(view_name: String, play_sfx: bool = true) -> void:
	if play_sfx:
		SoundFX.play(self, "click", -5.0)
	main_view.visible = (view_name == "main")
	new_game_view.visible = (view_name == "new_game")
	settings_view.visible = (view_name == "settings")
	stats_view.visible = (view_name == "stats")
	_set_compact_title(view_name != "main")
	if play_sfx:
		var shown: Control = {"main": main_view, "new_game": new_game_view, "settings": settings_view, "stats": stats_view}.get(view_name, null) as Control
		if shown != null:
			UIFx.pop_in(shown, 0.24, 0.97)
	match view_name:
		"main":
			if btn_continue_run.visible:
				btn_continue_run.grab_focus()
			elif btn_continue.visible:
				btn_continue.grab_focus()
			else:
				btn_new_game.grab_focus()
		"new_game":
			btn_run.grab_focus()
		"settings":
			btn_settings_back.grab_focus()
		"stats":
			btn_stats_back.grab_focus()


func _refresh_stats_view() -> void:
	btn_tab_glory.modulate = Color(1.0, 0.92, 0.56) if _active_glory_tab == "glory" else Color(0.82, 0.82, 0.85)
	btn_tab_mastery.modulate = Color(1.0, 0.92, 0.56) if _active_glory_tab == "mastery" else Color(0.82, 0.82, 0.85)
	btn_tab_stats.modulate = Color(1.0, 0.92, 0.56) if _active_glory_tab == "stats" else Color(0.82, 0.82, 0.85)
	if btn_tab_collection != null:
		btn_tab_collection.modulate = Color(1.0, 0.92, 0.56) if _active_glory_tab == "collection" else Color(0.82, 0.82, 0.85)

	var prof: Dictionary = ProgressionSystem.load_profile()
	stats_panel.custom_minimum_size.y = 390
	var scroll_box: ScrollContainer = stats_label.get_parent() as ScrollContainer
	if scroll_box != null:
		scroll_box.custom_minimum_size.y = 370
	_clear_visual_stats()

	if _active_glory_tab == "glory":
		stats_label.visible = false
		_build_glory_track_ui(prof)
	elif _active_glory_tab == "mastery":
		stats_label.visible = false
		_build_hero_mastery_ui(prof)
	elif _active_glory_tab == "collection":
		stats_label.visible = true
		stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		stats_label.text = "\n".join(_collection_lines(prof))
	else:
		stats_label.visible = true
		var st: Dictionary = PlayerStats.load_stats()
		var w: int = int(st.get("wins", 0))
		var l: int = int(st.get("losses", 0))
		var total: int = w + l
		var wr: int = int(round(float(w) * 100.0 / float(total))) if total > 0 else 0
		var streak: int = int(st.get("streak", 0))
		var best: int = int(st.get("best_streak", 0))
		var top_h: String = "—"
		var top_cnt: int = 0
		var hp: Dictionary = st.get("hero_picks", {})
		for hid_v in hp.keys():
			var c: int = int(hp[hid_v])
			if c > top_cnt:
				top_cnt = c
				top_h = str(hid_v)
		if top_h != "—" and _menu_loader != null:
			var hd: Dictionary = _menu_loader.get_hero(top_h)
			if not hd.is_empty():
				top_h = "%s (%d)" % [str(hd.get("name", top_h)), top_cnt]
		stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats_label.text = Loc.tr_pair(
			"⚔️  Зіграно боїв:  %d\n🏆  Перемог:  %d  (%d%%)\n💀  Поразок:  %d\n🔥  Поточна серія:  %d   •   Рекорд:  %d\n👑  Улюблений герой:  %s",
			"⚔️  Battles Played:  %d\n🏆  Victories:  %d  (%d%%)\n💀  Defeats:  %d\n🔥  Current Streak:  %d   •   Best:  %d\n👑  Favorite Hero:  %s"
		) % [total, w, wr, l, streak, best, top_h]


func _clear_visual_stats() -> void:
	if _visual_stats_box != null and is_instance_valid(_visual_stats_box):
		_visual_stats_box.get_parent().remove_child(_visual_stats_box)
		_visual_stats_box.queue_free()
		_visual_stats_box = null


func _ensure_visual_stats_box() -> VBoxContainer:
	var scroll_box: ScrollContainer = stats_label.get_parent() as ScrollContainer
	_visual_stats_box = VBoxContainer.new()
	_visual_stats_box.name = "VisualStatsBox"
	_visual_stats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_visual_stats_box.add_theme_constant_override("separation", 10)
	scroll_box.add_child(_visual_stats_box)
	return _visual_stats_box


func _make_xp_bar(pct: float, fill_col: Color, label_txt: String, h: float = 18.0) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, h)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pb := ProgressBar.new()
	pb.set_anchors_preset(Control.PRESET_FULL_RECT)
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(pct * 100.0, 0.0, 100.0)
	pb.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.055, 0.05, 0.95)
	bg.border_color = Color(0.42, 0.35, 0.22, 0.7)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	wrap.add_child(pb)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	wrap.add_child(lbl)
	return wrap


func _card_box(border_col: Color, bg_col: Color = Color(0.09, 0.075, 0.06, 0.92)) -> PanelContainer:
	var pnl := PanelContainer.new()
	pnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	pnl.add_theme_stylebox_override("panel", sb)
	return pnl


func _build_glory_track_ui(prof: Dictionary) -> void:
	var root := _ensure_visual_stats_box()
	var gxp: int = int(prof.get("glory_xp", 0))
	var glvl: int = ProgressionSystem.get_glory_level(gxp)
	var gtitle: String = ProgressionSystem.get_glory_title(glvl)
	var in_lvl: int = gxp % ProgressionSystem.GLORY_PER_LEVEL
	var is_max: bool = glvl >= ProgressionSystem.MAX_GLORY_LEVEL

	# 1. Heroic Glory Level Header + Golden XP Bar
	var hdr_card := _card_box(Color(0.95, 0.78, 0.30, 0.95), Color(0.13, 0.10, 0.06, 0.96))
	root.add_child(hdr_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 5)
	hdr_card.add_child(hv)
	var h_lbl := Label.new()
	h_lbl.text = Loc.tr_pair("🏅 %s  •  Рівень Слави %d / %d", "🏅 %s  •  Glory Level %d / %d") % [gtitle, glvl, ProgressionSystem.MAX_GLORY_LEVEL]
	h_lbl.add_theme_font_size_override("font_size", 16)
	h_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	hv.add_child(h_lbl)
	var bar_txt: String = Loc.tr_pair("👑 МАКСИМАЛЬНИЙ РІВЕНЬ (%d XP)", "👑 MAX LEVEL (%d XP)") % gxp if is_max else Loc.tr_pair("%d / %d Слави до Рв.%d", "%d / %d Glory to Lv.%d") % [in_lvl, ProgressionSystem.GLORY_PER_LEVEL, glvl + 1]
	hv.add_child(_make_xp_bar(1.0 if is_max else float(in_lvl) / float(ProgressionSystem.GLORY_PER_LEVEL), Color(0.88, 0.65, 0.16, 0.95), bar_txt, 22.0))
	var sub := Label.new()
	sub.text = Loc.tr_pair(
		"Слава відкриває нових героїв, закляття, юнітів і артефакти.  Перемога: +60  •  Поразка: +25",
		"Glory unlocks new heroes, spells, units & artifacts.  Win: +60  •  Loss: +25"
	)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.82, 0.78, 0.68))
	hv.add_child(sub)

	# 2. Daily Quests with individual progress bars
	var q_hdr := Label.new()
	q_hdr.text = Loc.tr_pair("📋 ДЕННІ ЗАВДАННЯ", "📋 DAILY QUESTS")
	q_hdr.add_theme_font_size_override("font_size", 13)
	q_hdr.add_theme_color_override("font_color", Color(0.96, 0.84, 0.50))
	root.add_child(q_hdr)
	var quests: Array = ProgressionSystem.ensure_daily_quests(prof)
	for q_v in quests:
		if typeof(q_v) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = q_v as Dictionary
		var done: bool = bool(q.get("completed", false))
		var prog: int = int(q.get("progress", 0))
		var targ: int = maxi(1, int(q.get("target", 1)))
		var qc := _card_box(Color(0.35, 0.82, 0.45, 0.9) if done else Color(0.55, 0.48, 0.34, 0.65))
		root.add_child(qc)
		var qv := VBoxContainer.new()
		qv.add_theme_constant_override("separation", 4)
		qc.add_child(qv)
		var qt := Label.new()
		qt.text = Loc.tr_pair("%s %s %s   (+%d Слави)", "%s %s %s   (+%d Glory)") % ["✅" if done else "🎯", str(q.get("icon", "")), str(q.get("title", "")), int(q.get("reward", 50))]
		qt.add_theme_font_size_override("font_size", 13)
		qt.add_theme_color_override("font_color", Color(0.62, 0.96, 0.68) if done else Color(0.95, 0.91, 0.80))
		qv.add_child(qt)
		qv.add_child(_make_xp_bar(float(prog) / float(targ), Color(0.28, 0.74, 0.42, 0.92) if done else Color(0.32, 0.62, 0.88, 0.92), "%d / %d" % [prog, targ], 15.0))

	# 3. Level-by-Level Rewards Track (what Glory actually unlocks!)
	var r_hdr := Label.new()
	r_hdr.text = Loc.tr_pair("🎁 НАГОРОДИ ЗА РІВНЯМИ СЛАВИ", "🎁 GLORY LEVEL REWARDS")
	r_hdr.add_theme_font_size_override("font_size", 13)
	r_hdr.add_theme_color_override("font_color", Color(0.96, 0.84, 0.50))
	root.add_child(r_hdr)
	if _menu_loader != null:
		for lv in range(2, ProgressionSystem.MAX_GLORY_LEVEL + 1):
			var items: Array = ProgressionSystem.unlocks_at_level(lv, _menu_loader)
			if items.is_empty():
				continue
			var reached: bool = glvl >= lv
			var is_next: bool = (lv == glvl + 1)
			var bcol: Color = Color(0.38, 0.82, 0.48, 0.85) if reached else (Color(1.0, 0.82, 0.28, 0.98) if is_next else Color(0.36, 0.32, 0.26, 0.55))
			var bgc: Color = Color(0.08, 0.11, 0.08, 0.85) if reached else (Color(0.15, 0.11, 0.06, 0.95) if is_next else Color(0.07, 0.06, 0.055, 0.78))
			var mc := _card_box(bcol, bgc)
			root.add_child(mc)
			var ml := Label.new()
			var tag: String = Loc.tr_pair("✅ Рв.%d", "✅ Lv.%d") % lv if reached else (Loc.tr_pair("⭐ ДАЛІ · Рв.%d", "⭐ NEXT · Lv.%d") % lv if is_next else Loc.tr_pair("🔒 Рв.%d", "🔒 Lv.%d") % lv)
			ml.text = "%s  →  %s" % [tag, "  •  ".join(items)]
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ml.add_theme_font_size_override("font_size", 12)
			ml.add_theme_color_override("font_color", Color(0.74, 0.94, 0.76) if reached else (Color(1.0, 0.92, 0.56) if is_next else Color(0.68, 0.64, 0.58)))
			mc.add_child(ml)


func _build_hero_mastery_ui(prof: Dictionary) -> void:
	var root := _ensure_visual_stats_box()
	var info := Label.new()
	info.text = Loc.tr_pair(
		"👑 Грай героєм, щоб качати його рівень (1–5). На Рв.3 відкривається альтернативна пасивка!",
		"👑 Play a hero to level up Mastery (1–5). Level 3 unlocks an alternate passive!"
	)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66))
	root.add_child(info)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	root.add_child(grid)

	var heroes: Array = _menu_loader.raw_data.get("heroes", []) if _menu_loader != null else []
	for h_v in heroes:
		var h: Dictionary = h_v as Dictionary
		var hid: String = str(h.get("id", ""))
		var hname: String = str(h.get("name", hid))
		var unlocked: bool = ProgressionSystem.is_hero_unlocked(hid, prof)
		var prog: Dictionary = ProgressionSystem.get_hero_mastery_progress(hid, prof)
		var mlvl: int = int(prog["lvl"])
		var bcol: Color = (Color(0.95, 0.78, 0.28, 0.95) if mlvl >= 3 else Color(0.58, 0.50, 0.34, 0.75)) if unlocked else Color(0.28, 0.25, 0.22, 0.55)
		var card := _card_box(bcol, Color(0.10, 0.085, 0.065, 0.94) if unlocked else Color(0.06, 0.055, 0.05, 0.72))
		grid.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(54, 54)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var p_path: String = "res://assets/heroes/%s.png" % hid
		if ResourceLoader.exists(p_path):
			portrait.texture = load(p_path) as Texture2D
		if not unlocked:
			portrait.modulate = Color(0.62, 0.62, 0.66, 0.92)
		row.add_child(portrait)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		row.add_child(col)

		var nl := Label.new()
		nl.text = "%s  %s" % [hname, ProgressionSystem.get_hero_mastery_badge(mlvl) if unlocked else Loc.tr_pair("🔒 Рв.%d", "🔒 Lv.%d") % ProgressionSystem.get_hero_unlock_level(hid)]
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.54) if unlocked else Color(0.62, 0.60, 0.58))
		col.add_child(nl)

		if unlocked:
			var xp_txt: String = Loc.tr_pair("👑 МАКС (%d XP)", "👑 MAX (%d XP)") % int(prog["xp"]) if bool(prog["is_max"]) else Loc.tr_pair("%d / %d XP до Рв.%d", "%d / %d XP to Lv.%d") % [int(prog["cur"]), int(prog["need"]), mlvl + 1]
			col.add_child(_make_xp_bar(float(prog["pct"]), Color(0.28, 0.60, 0.95, 0.95) if mlvl < 3 else Color(0.92, 0.70, 0.20, 0.95), xp_txt, 15.0))
			var ap: Dictionary = ProgressionSystem.get_hero_alt_passive(hid)
			if mlvl >= 3:
				var use_alt: bool = ProgressionSystem.get_hero_prefers_alt_passive(hid, prof)
				var btn_sw := Button.new()
				btn_sw.text = Loc.tr_pair("🔄 Альт: %s", "🔄 Alt: %s") % str(ap.get("name", "")) if use_alt else Loc.tr_pair("🔄 Базова (перемкнути на Альт)", "🔄 Base (switch to Alt)")
				btn_sw.add_theme_font_size_override("font_size", 11)
				MenuStyle.style_quiet(btn_sw, 11, true)
				btn_sw.custom_minimum_size.y = 24
				btn_sw.pressed.connect(func() -> void:
					SoundFX.play(self, "click", -5.0)
					ProgressionSystem.set_hero_prefers_alt_passive(hid, not use_alt)
					_refresh_stats_view()
				)
				col.add_child(btn_sw)
			else:
				var hint := Label.new()
				hint.text = Loc.tr_pair("Рв.3: %s", "Lv.3: %s") % str(ap.get("name", Loc.tr_pair("Альт. пасивка", "Alt passive")))
				hint.add_theme_font_size_override("font_size", 11)
				hint.add_theme_color_override("font_color", Color(0.70, 0.66, 0.58))
				col.add_child(hint)
		else:
			var lk := Label.new()
			lk.text = Loc.tr_pair("Відкриється на Рівні Слави %d", "Unlocks at Glory Level %d") % ProgressionSystem.get_hero_unlock_level(hid)
			lk.add_theme_font_size_override("font_size", 11)
			lk.add_theme_color_override("font_color", Color(0.58, 0.55, 0.50))
			col.add_child(lk)


func _refresh_daily_button() -> void:
	var md: Dictionary = _today_daily.get("modifier", {})
	var prof: Dictionary = ProgressionSystem.load_profile()
	var ds: String = ProgressionSystem.get_today_str()
	var drecs: Dictionary = prof.get("daily_records", {})
	var done_tag: String = ""
	if drecs.has(ds) and typeof(drecs[ds]) == TYPE_DICTIONARY and bool((drecs[ds] as Dictionary).get("won", false)):
		done_tag = "  ✅ (%d)" % int((drecs[ds] as Dictionary).get("score", 0))
	btn_daily_challenge.text = Loc.tr_pair(
		"ДЕННИЙ ВИКЛИК\nОдин бій з правилом дня: %s %s%s",
		"DAILY CHALLENGE\nOne battle with today's rule: %s %s%s"
	) % [str(md.get("icon", "📅")), str(md.get("name", "")), done_tag]


func _refresh_prog_mode_button() -> void:
	var on: bool = ProgressionSystem.is_progressive_unlock_mode()
	btn_prog_mode.text = Loc.tr_pair(
		"Відкриття за Славу: увімкнено\nГерої та частина юнітів відкриваються з Рівнем Слави",
		"Glory Unlocks: ON\nHeroes and units unlock as your Glory Level grows"
	) if on else Loc.tr_pair(
		"Відкриття за Славу: вимкнено\nУсі герої та юніти доступні одразу",
		"Glory Unlocks: OFF\nAll heroes and units available immediately"
	)


func _on_toggle_prog_mode() -> void:
	SoundFX.play(self, "click", -5.0)
	ProgressionSystem.set_progressive_unlock_mode(not ProgressionSystem.is_progressive_unlock_mode())
	_refresh_prog_mode_button()


func _on_daily_challenge_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	MatchState.daily_challenge = _today_daily.duplicate(true)
	MatchState.arena_scenario = str(_today_daily.get("arena", "ruins"))
	MatchState.forced_seed = int(_today_daily.get("seed", 0))
	MatchState.custom_enemy_build = (_today_daily.get("enemy_build", {}) as Dictionary).duplicate(true)
	UIFx.change_scene(get_tree(), "res://scenes/menus/DraftScene.tscn")


func _process(delta: float) -> void:
	_idle_t += delta
	var sway: float = sin(_idle_t * 1.4) * 4.0
	if right_hero_art:
		right_hero_art.position.y = _hero_base_y.y + sway
	if left_hero_art:
		left_hero_art.position.y = _hero_base_y.x - sway * 0.6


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
	if sid != "random":
		var sc: Dictionary = ArenaScenarios.get_scenario(sid)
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
	btn_ai_cycle.text = SimpleAI.get_difficulty_label(MatchState.ai_difficulty)


func _update_vol_label(pct: float) -> void:
	var icon_s: String = "🔇" if pct <= 1.0 else "🔊"
	vol_label.text = Loc.tr_pair("%s Ефекти: %d%%", "%s SFX: %d%%") % [icon_s, int(round(pct))]


func _on_volume_changed(val: float) -> void:
	SoundFX.set_master_volume(val / 100.0)
	_update_vol_label(val)
	if val > 1.0:
		SoundFX.play(self, "click", -6.0, 0.0)


func _update_music_label(pct: float) -> void:
	var icon_s: String = "🔇" if pct <= 1.0 else "🎵"
	music_label.text = Loc.tr_pair("%s Музика: %d%%", "%s Music: %d%%") % [icon_s, int(round(pct))]


func _on_music_changed(val: float) -> void:
	SoundFX.set_music_volume(val / 100.0)
	_update_music_label(val)


func _on_replay_intro_pressed() -> void:
	SoundFX.play(self, "click")
	UIFx.change_scene(get_tree(), "res://scenes/menus/IntroScene.tscn")


func _on_draft_ai_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	var err: Error = UIFx.change_scene(get_tree(), "res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _launch_first_time_tutorial() -> void:
	MatchState.reset()
	MatchState.mode = "tutorial"
	UIFx.change_scene(get_tree(), "res://scenes/menus/IntroScene.tscn")


func _on_tutorial_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "tutorial"
	var err: Error = UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn for tutorial (err=%d)" % err)


## «Колекція» tab: what runs gave and what Glory opens next.
func _collection_lines(prof: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if _menu_loader == null:
		return lines
	var c: Dictionary = ProgressionSystem.get_collection(prof)
	var glvl: int = ProgressionSystem.get_glory_level(int(prof.get("glory_xp", 0)))
	var medals: Dictionary = c["medals"] as Dictionary
	lines.append(Loc.s("🗺️ ПОХІД ЛАБІРИНТОМ: походів %d, перемог %d, найкраще — %d / %d боїв") % [
		int(c["runs_started"]), int(c["runs_won"]), int(c["best_battles"]), RunState.total_battles()
	])
	lines.append(Loc.s("🥉 %d   🥈 %d   🥇 %d  (медалі за поверхи)   🏵️ %d  (знаки тижня)") % [
		int(medals.get("bronze", 0)), int(medals.get("silver", 0)), int(medals.get("gold", 0)), ProgressionSystem.weekly_badge_count(prof)
	])
	lines.append("")
	var elites: Array = c["elites"] as Array
	lines.append(Loc.s("⭐ ЕЛІТА (%d / %d) — знайдена в Поході, далі купується в Таборі:") % [elites.size(), EliteUnits.ELITES.size()])
	for base_v in EliteUnits.ELITES.keys():
		var eid: String = EliteUnits.elite_id(str(base_v))
		var base_u: Dictionary = _menu_loader.get_unit(str(base_v))
		if elites.has(eid):
			lines.append("   ✅ %s %s ★" % [str(base_u.get("icon", "")), str(base_u.get("name", base_v))])
		else:
			lines.append("   ❔ ??? (%s)" % _faction_name_short(str(base_u.get("faction", ""))))
	lines.append("")
	lines.append(Loc.s("🔓 НАГОРОДИ ПОХОДУ ЗА РІВНЕМ СЛАВИ (зараз Рв. %d):") % glvl)
	lines.append(Loc.s("(⚔️ юніти закриті лише з «Поступовим відкриттям»; 💎 сет, знайдений у Поході, відкривається й у драфті)"))
	for kind_v in [["unit", "units", "⚔️"], ["artifact", "artifactSets", "💎"], ["talent", "talents", "📜"], ["spell", "spells", "✨"]]:
		var kind: String = str(kind_v[0])
		var open_n: int = 0
		var locked: Array = []
		var all_v: Array = _menu_loader.raw_data.get(str(kind_v[1]), []) as Array
		for e_v in all_v:
			var e: Dictionary = e_v as Dictionary
			var id: String = str(e.get("id", ""))
			var need: int = ProgressionSystem.unlock_level(kind, id)
			if ProgressionSystem.is_unlocked(kind, id, prof):
				open_n += 1
			else:
				locked.append([need, str(e.get("name", id))])
		locked.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		lines.append(Loc.s("%s відкрито %d / %d") % [str(kind_v[2]), open_n, all_v.size()])
		for l_v in locked:
			lines.append(Loc.s("   🔒 Рв.%d — %s") % [int(l_v[0]), str(l_v[1])])
	return lines


func _faction_name_short(fid: String) -> String:
	for f_v in (_menu_loader.raw_data.get("factions", []) as Array):
		if str((f_v as Dictionary).get("id", "")) == fid:
			return str((f_v as Dictionary).get("name", fid))
	return fid


# ───────────────────────── look of the menu ─────────────────────────

## Dark side panel on the left with the title and menu, champions on the right,
## Glory level in the bottom-right corner.
func _apply_modern_menu() -> void:
	bg_tex.modulate = Color(0.66, 0.63, 0.66, 1.0)
	($DarkVeil as ColorRect).color = Color(0.02, 0.016, 0.012, 0.30)
	var shade: TextureRect = MenuStyle.side_shade(720.0)
	add_child(shade)
	move_child(shade, ($DarkVeil as ColorRect).get_index() + 1)

	var box: CenterContainer = $CenterBox
	box.anchor_right = 0.0
	box.offset_left = 64.0
	box.offset_right = 64.0 + 500.0
	card_panel.custom_minimum_size = Vector2(500, 0)
	var clear_sb: StyleBoxEmpty = StyleBoxEmpty.new()
	card_panel.add_theme_stylebox_override("panel", clear_sb)
	var vbox: VBoxContainer = $CenterBox/Card/VBox
	vbox.add_theme_constant_override("separation", 8)

	var badge: Label = $CenterBox/Card/VBox/Badge
	badge.text = Loc.s("Тактична арена гексів")
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	badge.add_theme_font_override("font", MenuStyle.font("AlegreyaSC-Medium", 3))
	badge.add_theme_font_size_override("font_size", 17)
	badge.add_theme_color_override("font_color", MenuStyle.GOLD_SOFT)
	var title: Label = $CenterBox/Card/VBox/Title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", MenuStyle.display_font(4))
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_color", Color(0.97, 0.82, 0.48))
	title.add_theme_constant_override("outline_size", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("line_spacing", -14)
	var orn: Label = $CenterBox/Card/VBox/Ornament
	orn.visible = false
	vbox.add_child(MenuStyle.fade_line(320.0))
	vbox.move_child(vbox.get_child(vbox.get_child_count() - 1), orn.get_index() + 1)
	var sub: Label = $CenterBox/Card/VBox/Subtitle
	sub.text = Loc.s("4 фракції · 28 воїнів · 20 героїв · 32 закляття")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", MenuStyle.INK_MUTED)

	# Main view: a plain list, the first entry stands out.
	main_view.add_theme_constant_override("separation", 4)
	btn_new_game.text = Loc.s("Нова гра")
	btn_settings.text = Loc.s("Налаштування")
	btn_stats.text = Loc.s("Шлях слави")
	btn_quit.text = Loc.s("Вихід")
	MenuStyle.style_primary(btn_new_game, 28)
	MenuStyle.style_nav(btn_settings, 26)
	MenuStyle.style_nav(btn_stats, 26)
	MenuStyle.style_nav(btn_quit, 20)
	btn_quit.add_theme_color_override("font_color", MenuStyle.INK_MUTED)
	for b in [btn_continue, btn_continue_run]:
		MenuStyle.style_card(b, MenuStyle.GOLD, 19, 64)

	# New game: cards with a line of description.
	new_game_view.add_theme_constant_override("separation", 7)
	btn_run.text = Loc.s("ПОХІД ЛАБІРИНТОМ\n7 боїв однією армією, втрати лишаються")
	btn_draft_ai.text = Loc.s("ДУЕЛЬ ПРОТИ ШІ\nПовний драфт і один бій")
	btn_tutorial.text = Loc.s("Навчання · основи бою 2×2")
	MenuStyle.style_card(btn_run, Color(0.86, 0.62, 0.26), 17, 58)
	MenuStyle.style_card(btn_weekly, Color(0.62, 0.48, 0.86), 17, 58)
	MenuStyle.style_card(btn_draft_ai, Color(0.78, 0.24, 0.18), 17, 58)
	MenuStyle.style_card(btn_daily_challenge, Color(0.84, 0.54, 0.18), 17, 58)
	MenuStyle.style_card(btn_tutorial, Color(0.42, 0.70, 0.40), 16, 42)
	for b in [btn_arena_prev, btn_arena_next, btn_ai_prev, btn_ai_next, btn_arena_cycle, btn_ai_cycle]:
		MenuStyle.style_quiet(b, 15, true)
	for pnl in [arena_panel, ai_panel, vol_panel, stats_panel]:
		pnl.add_theme_stylebox_override("panel", MenuStyle.recess())
	for b in [btn_new_game_back, btn_settings_back, btn_stats_back]:
		b.text = Loc.s("←  Назад")
		MenuStyle.style_quiet(b, 17)
		b.custom_minimum_size.y = 42
	MenuStyle.style_card(btn_prog_mode, MenuStyle.GOLD_SOFT, 16, 56)
	MenuStyle.style_card(btn_replay_intro, MenuStyle.GOLD_SOFT, 16, 44)
	btn_replay_intro.text = Loc.s("Переглянути вступне відео")
	for b in [btn_tab_glory, btn_tab_mastery, btn_tab_stats, btn_tab_collection]:
		if b != null:
			MenuStyle.style_quiet(b, 14, true)
	var headers: Dictionary = { "NewGameView/NewGameHeader": Loc.s("Обери режим"), "SettingsView/SettingsHeader": Loc.s("Налаштування"), "StatsView/StatsHeader": Loc.s("Шлях слави") }
	for hdr_path in headers.keys():
		var hdr: Label = get_node("CenterBox/Card/VBox/" + str(hdr_path)) as Label
		hdr.text = str(headers[hdr_path])
		MenuStyle.style_header(hdr, 26)
	stats_label.add_theme_font_size_override("font_size", 16)

	# Champions stand together on the right.
	for art in [left_hero_art, right_hero_art]:
		art.anchor_left = 1.0
		art.anchor_right = 1.0
		art.anchor_top = 0.5
		art.anchor_bottom = 0.5
	right_hero_art.offset_left = -470.0
	right_hero_art.offset_right = -10.0
	right_hero_art.offset_top = -250.0
	right_hero_art.offset_bottom = 230.0
	right_hero_art.modulate = Color(1, 0.92, 0.88, 1)
	left_hero_art.flip_h = true
	left_hero_art.offset_left = -690.0
	left_hero_art.offset_right = -360.0
	left_hero_art.offset_top = -170.0
	left_hero_art.offset_bottom = 170.0
	left_hero_art.modulate = Color(0.72, 0.70, 0.68, 0.92)
	_hero_base_y = Vector2(left_hero_art.position.y, right_hero_art.position.y)
	call_deferred("_store_hero_base")

	_build_glory_chip()


func _apply_menu_locale() -> void:
	var badge: Label = get_node_or_null("CenterBox/Card/VBox/Badge") as Label
	if badge != null:
		badge.text = Loc.tr_pair("Тактична арена гексів", "Tactical Hex Arena")
	var sub: Label = get_node_or_null("CenterBox/Card/VBox/Subtitle") as Label
	if sub != null:
		sub.text = Loc.tr_pair("4 фракції · 28 воїнів · 20 героїв · 32 закляття", "4 factions · 28 units · 20 heroes · 32 spells")
	$CenterBox/Card/VBox/NewGameView/ArenaPanel/ArenaRow/ArenaTag.text = Loc.s("🗺️ Арена:")
	$CenterBox/Card/VBox/NewGameView/AiPanel/AiRow/AiTag.text = Loc.s("🤖 ШІ:")
	btn_new_game.text = Loc.tr_pair("Нова гра", "New Game")
	btn_settings.text = Loc.tr_pair("Налаштування", "Settings")
	btn_stats.text = Loc.tr_pair("Шлях слави", "Glory Path")
	btn_quit.text = Loc.tr_pair("Вихід", "Quit")
	btn_run.text = Loc.tr_pair("ПОХІД ЛАБІРИНТОМ\n7 боїв однією армією, втрати лишаються", "LABYRINTH RUN\n7 battles, one army — losses carry over")
	btn_draft_ai.text = Loc.tr_pair("ДУЕЛЬ ПРОТИ ШІ\nПовний драфт і один бій", "DUEL VS AI\nFull draft and a single battle")
	btn_tutorial.text = Loc.tr_pair("Навчання · основи бою 2×2", "Tutorial · 2×2 Combat Basics")
	for b in [btn_new_game_back, btn_settings_back, btn_stats_back]:
		b.text = Loc.tr_pair("←  Назад", "←  Back")
	btn_replay_intro.text = Loc.tr_pair("Переглянути вступне відео", "Watch Intro Video")
	if btn_gfx != null:
		btn_gfx.text = GfxSettings.label()
	if btn_lang != null:
		btn_lang.text = Loc.mode_label()
	if btn_privacy != null:
		btn_privacy.text = Loc.tr_pair("Політика приватності", "Privacy Policy")
	btn_tab_glory.text = Loc.t("menu_tab_path")
	btn_tab_mastery.text = Loc.t("menu_tab_mastery")
	btn_tab_stats.text = Loc.t("menu_tab_stats")
	if btn_tab_collection != null:
		btn_tab_collection.text = Loc.tr_pair("📚 Колекція", "📚 Collection")
	var arena_lbl: Label = get_node_or_null("CenterBox/Card/VBox/NewGameView/ArenaPanel/ArenaRow/ArenaLabel") as Label
	if arena_lbl != null:
		arena_lbl.text = Loc.t("menu_arena_label")
	var ai_lbl: Label = get_node_or_null("CenterBox/Card/VBox/NewGameView/AiPanel/AiRow/AiLabel") as Label
	if ai_lbl != null:
		ai_lbl.text = Loc.t("menu_ai_label")
	var hdrs: Dictionary = {
		"NewGameView/NewGameHeader": Loc.tr_pair("Обери режим", "Choose Mode"),
		"SettingsView/SettingsHeader": Loc.tr_pair("Налаштування", "Settings"),
		"StatsView/StatsHeader": Loc.tr_pair("Шлях слави", "Glory Path")
	}
	for hp in hdrs.keys():
		var h_n: Label = get_node_or_null("CenterBox/Card/VBox/" + str(hp)) as Label
		if h_n != null:
			h_n.text = str(hdrs[hp])
	_refresh_continue_button()
	_refresh_weekly_button()
	_refresh_daily_button()
	_refresh_prog_mode_button()
	_refresh_arena_button()
	_refresh_ai_button()
	_update_vol_label(vol_slider.value)
	_update_music_label(music_slider.value)
	_refresh_stats_view()
	if _glory_chip != null and is_instance_valid(_glory_chip):
		var prof: Dictionary = ProgressionSystem.load_profile()
		var glvl: int = ProgressionSystem.get_glory_level(int(prof.get("glory_xp", 0)))
		var chip_v: VBoxContainer = _glory_chip.get_child(0) as VBoxContainer
		if chip_v != null and chip_v.get_child_count() > 0:
			var cl: Label = chip_v.get_child(0) as Label
			if cl != null:
				cl.text = Loc.tr_pair("Рівень Слави %d  ·  %s", "Glory Level %d  ·  %s") % [glvl, ProgressionSystem.get_glory_title(glvl)]


func _store_hero_base() -> void:
	_hero_base_y = Vector2(left_hero_art.position.y, right_hero_art.position.y)


## Sub-pages keep only a small title so their buttons fit on the screen.
func _set_compact_title(compact: bool) -> void:
	var title: Label = get_node_or_null("CenterBox/Card/VBox/Title") as Label
	if title == null:
		return
	title.add_theme_font_size_override("font_size", 46 if compact else 84)
	for n in ["Badge", "Subtitle", "Spacer"]:
		(get_node("CenterBox/Card/VBox/" + n) as Control).visible = not compact
	if _glory_chip != null:
		_glory_chip.visible = not compact


## Bottom-right: Glory level, title and progress to the next level. Opens «Шлях слави».
func _build_glory_chip() -> void:
	var prof: Dictionary = ProgressionSystem.load_profile()
	var gxp: int = int(prof.get("glory_xp", 0))
	var glvl: int = ProgressionSystem.get_glory_level(gxp)
	_glory_chip = PanelContainer.new()
	_glory_chip.name = "GloryChip"
	var sb: StyleBoxFlat = MenuStyle.recess()
	sb.bg_color = Color(0.04, 0.032, 0.026, 0.82)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	_glory_chip.add_theme_stylebox_override("panel", sb)
	_glory_chip.anchor_left = 1.0
	_glory_chip.anchor_right = 1.0
	_glory_chip.anchor_top = 1.0
	_glory_chip.anchor_bottom = 1.0
	_glory_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_glory_chip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_glory_chip.offset_left = -330.0
	_glory_chip.offset_right = -28.0
	_glory_chip.offset_top = -86.0
	_glory_chip.offset_bottom = -24.0
	add_child(_glory_chip)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glory_chip.add_child(v)
	var l: Label = Label.new()
	l.text = Loc.s("Рівень Слави %d  ·  %s") % [glvl, ProgressionSystem.get_glory_title(glvl)]
	l.add_theme_font_override("font", MenuStyle.item_font())
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", MenuStyle.GOLD)
	v.add_child(l)
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = ProgressionSystem.GLORY_PER_LEVEL
	bar.value = gxp % ProgressionSystem.GLORY_PER_LEVEL if glvl < ProgressionSystem.MAX_GLORY_LEVEL else ProgressionSystem.GLORY_PER_LEVEL
	bar.custom_minimum_size = Vector2(0, 6)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.2, 0.16, 0.1, 0.9)
	bg.set_corner_radius_all(3)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = MenuStyle.GOLD
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	_glory_chip.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_refresh_stats_view()
			_show_view("stats")
	)
	_glory_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
