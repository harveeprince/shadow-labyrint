extends Node2D

## FATEHEX — Godot 4 Combat Controller
## Full Build Integration: Hero Stats + Artifact Sets + Talents + Dynamic 32-Spell Spellbook + Mobile Pinch-Zoom & Attack Confirmation

@onready var arena_bg: Sprite2D = $ArenaBg
@onready var board: IsoHexBoard = $IsoHexBoard
@onready var units_layer: Node2D = $UnitsLayer
@onready var camera: Camera2D = $Camera2D
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var mana_label: Label = $HUD/TopBar/ManaLabel
@onready var log_label: Label = $HUD/BottomBar/LogLabel

@onready var confirm_bar: HBoxContainer = $HUD/ConfirmBar
@onready var confirm_label: Label = $HUD/ConfirmBar/ConfirmLabel
@onready var btn_confirm_attack: Button = $HUD/ConfirmBar/BtnConfirmAttack
@onready var btn_cancel_attack: Button = $HUD/ConfirmBar/BtnCancelAttack
@onready var spell_bar: HBoxContainer = $HUD/SpellBar

@onready var deploy_bar: HBoxContainer = $HUD/DeployBar
@onready var deploy_label: Label = $HUD/DeployBar/DeployLabel
@onready var btn_start_battle: Button = $HUD/DeployBar/BtnStartBattle

@onready var end_overlay: ColorRect = $HUD/EndOverlay
@onready var end_title: Label = $HUD/EndOverlay/Center/Card/VBox/EndTitle
@onready var end_stats: Label = $HUD/EndOverlay/Center/Card/VBox/EndStats
@onready var btn_rematch: Button = $HUD/EndOverlay/Center/Card/VBox/BtnRematch
@onready var btn_new_draft: Button = $HUD/EndOverlay/Center/Card/VBox/BtnNewDraft
@onready var btn_end_feedback: Button = $HUD/EndOverlay/Center/Card/VBox/BtnEndFeedback
@onready var btn_copy_build: Button = $HUD/EndOverlay/Center/Card/VBox/BtnCopyBuild
@onready var btn_end_menu: Button = $HUD/EndOverlay/Center/Card/VBox/BtnEndMenu

@onready var feedback_overlay: ColorRect = $HUD/FeedbackOverlay
@onready var fb_meta: Label = $HUD/FeedbackOverlay/Center/Card/VBox/FbMeta
@onready var fb_text: TextEdit = $HUD/FeedbackOverlay/Center/Card/VBox/FbText
@onready var fb_status: Label = $HUD/FeedbackOverlay/Center/Card/VBox/FbStatus
@onready var btn_fb_shot: Button = $HUD/FeedbackOverlay/Center/Card/VBox/FbBtns/BtnFbShot
@onready var btn_fb_save: Button = $HUD/FeedbackOverlay/Center/Card/VBox/FbBtns/BtnFbSave
@onready var btn_fb_close: Button = $HUD/FeedbackOverlay/Center/Card/VBox/FbBtns/BtnFbClose

@onready var pause_overlay: ColorRect = $HUD/PauseOverlay
@onready var pause_vol_label: Label = $HUD/PauseOverlay/Center/Card/VBox/VolRow/PauseVolLabel
@onready var pause_vol_slider: HSlider = $HUD/PauseOverlay/Center/Card/VBox/VolRow/PauseVolSlider
@onready var pause_music_label: Label = $HUD/PauseOverlay/Center/Card/VBox/MusicRow/PauseMusicLabel
@onready var pause_music_slider: HSlider = $HUD/PauseOverlay/Center/Card/VBox/MusicRow/PauseMusicSlider
@onready var btn_pause_resume: Button = $HUD/PauseOverlay/Center/Card/VBox/BtnPauseResume
@onready var btn_pause_speed: Button = $HUD/PauseOverlay/Center/Card/VBox/BtnPauseSpeed
@onready var btn_pause_restart: Button = $HUD/PauseOverlay/Center/Card/VBox/BtnPauseRestart
@onready var btn_pause_feedback: Button = $HUD/PauseOverlay/Center/Card/VBox/BtnPauseFeedback
@onready var btn_pause_exit: Button = $HUD/PauseOverlay/Center/Card/VBox/BtnPauseExit

@onready var mini_log_label: Label = $HUD/MiniLogBg/MiniLogLabel
@onready var inspector_card: PanelContainer = $HUD/InspectorCard
@onready var insp_title: Label = $HUD/InspectorCard/VBox/InspTitle
@onready var insp_body: Label = $HUD/InspectorCard/VBox/InspBody
@onready var tutorial_bar: PanelContainer = $HUD/TutorialBar
@onready var tut_label: Label = $HUD/TutorialBar/HBox/TutLabel
@onready var turn_order_bg: PanelContainer = $HUD/TurnOrderBg
@onready var turn_order_bar: HBoxContainer = $HUD/TurnOrderBg/TurnOrderBar
@onready var btn_speed: Button = $HUD/BottomBar/BtnSpeed
@onready var btn_auto: Button = $HUD/BottomBar/BtnAuto

var loader: DataLoader = DataLoader.new()
var units: Array[UnitNode] = []
var active_unit: UnitNode = null
var hero_left: Node2D = null
var hero_right: Node2D = null
var round_num: int = 1
var is_busy: bool = false
var auto_battle_enabled: bool = false
var _shift_threat_held: bool = false
var winner: int = -1
var active_scenario_id: String = "ruins"
var current_match_seed: int = 0
var replay_actions: Array[Dictionary] = []
var _last_feedback_shot: String = ""
var is_deploying: bool = false
var deploy_side: int = 0
var deploy_selected_unit: UnitNode = null
var spells_cast_count: int = 0
var p1_melee_hits: int = 0
var p1_ranged_hits: int = 0
var p1_spells_cast: int = 0
var p1_rune_rounds: int = 0
var _last_daily_share_text: String = ""
var _last_end_rew: Dictionary = {}
var _last_end_hero_id: String = ""
var _pending_end_xp_bars: Array = []
var battle_start_msec: int = 0
var side_damage_dealt: Array[int] = [0, 0]
var side_healing_done: Array[int] = [0, 0]
var side_stacks_killed: Array[int] = [0, 0]
var unit_damage_map: Dictionary = {} # key "side|name" -> { name, side, dmg, kills }
var _tutorial_active: bool = false
var _tutorial_done_steps: Dictionary = {} # deploy, inspect, move, ranged, melee, spell
var _log_history: Array[String] = []
var _long_press_timer: float = 0.0
var _long_press_active: bool = false
var _long_press_pos: Vector2 = Vector2.ZERO

# Per-side resolved build state (index 0 = P1, index 1 = P2)
var side_builds: Array[Dictionary] = [{}, {}]
var side_stats: Array[Dictionary] = [{}, {}]
var hero_names: Array[String] = [Loc.s("Ліра Небесна"), Loc.s("Асмодей")]
var side_mana: Array[int] = [100, 100]
var side_max_mana: Array[int] = [100, 100]
var side_spell_power: Array[int] = [5, 5]
var side_spell_dmg_pct: Array[int] = [0, 0]
var side_morale: Array[int] = [10, 10]
var side_cast_this_round: Array[bool] = [false, false]
var side_spell_ids: Array = [[], []]
var pending_spell: String = ""
var _spell_buttons: Dictionary = {} # spell_id -> Button
var _spell_bar_owner: int = -1

# Desktop pan + Mobile multi-touch / pinch-zoom
var _panning: bool = false
var _pan_start_mouse: Vector2 = Vector2.ZERO
var _pan_start_cam: Vector2 = Vector2.ZERO
var _touch_points: Dictionary = {}
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: Vector2 = Vector2.ONE
var _touch_dragged: bool = false

# Attack Confirmation (tap 1 = preview, tap 2 or button = execute)
var _pending_attack: Dictionary = {}
## Touch melee aiming: tap an enemy -> yellow hexes show where you can strike from;
## tap one to pick the angle, tap the enemy again (or ✅) to strike. On by default on phones.
var touch_aim_mode: bool = false
var _pending_aoe_cell: Vector2i = Vector2i(-1, -1)

# Battle save (Android): a snapshot is written at the start of every turn.
var _resumed_from_save: bool = false
var _autosave_turn_counter: int = 0


func _ready() -> void:
	UIFx.install(self)
	Loc.localize_scene(self)
	units_layer.y_sort_enabled = true
	camera.position = Vector2(0, 8)
	camera.zoom = Vector2(1.12, 1.12)

	if not loader.load_all("res://data/game_data.json"):
		status_label.text = Loc.s("Помилка завантаження data/game_data.json")
		return

	_install_arena_vignette()
	if _is_touch_device():
		# No keyboard on phones: drop hotkey hints from button labels.
		$HUD/BottomBar/BtnWait.text = Loc.s("⏳ Чекати")
		$HUD/BottomBar/BtnDefend.text = Loc.s("🛡️ Захист")
	$HUD/BottomBar/BtnWait.pressed.connect(_on_wait_pressed)
	$HUD/BottomBar/BtnDefend.pressed.connect(_on_defend_pressed)
	$HUD/BottomBar/BtnZoomIn.pressed.connect(func() -> void: _zoom_step(1.15))
	$HUD/BottomBar/BtnZoomOut.pressed.connect(func() -> void: _zoom_step(0.87))
	btn_speed.pressed.connect(_on_speed_toggled)
	btn_speed.text = "⏩ 2×" if UnitNode.anim_speed > 1.5 else "⏩ 1×"
	btn_auto.pressed.connect(_on_auto_battle_toggled)
	$HUD/TutorialBar/HBox/BtnTutClose.pressed.connect(func() -> void:
		_tutorial_active = false
		tutorial_bar.visible = false
		$HUD/MiniLogBg.visible = true
	)
	$HUD/BottomBar/BtnFeedback.pressed.connect(_open_feedback_modal)
	$HUD/BottomBar/BtnMenu.pressed.connect(_open_pause_menu)

	btn_pause_resume.pressed.connect(func() -> void: pause_overlay.visible = false)
	btn_pause_speed.pressed.connect(func() -> void:
		_on_speed_toggled()
		btn_pause_speed.text = Loc.s("⏩ Швидкість бою: %s") % ("2×" if UnitNode.anim_speed > 1.5 else "1×")
	)
	btn_pause_restart.pressed.connect(func() -> void:
		pause_overlay.visible = false
		_start_battle()
	)
	btn_pause_feedback.pressed.connect(func() -> void:
		pause_overlay.visible = false
		_open_feedback_modal()
	)
	btn_pause_exit.pressed.connect(func() -> void:
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")
	)
	pause_vol_slider.value_changed.connect(func(val: float) -> void:
		SoundFX.set_master_volume(val / 100.0)
		var ic: String = "🔇" if val <= 1.0 else "🔊"
		pause_vol_label.text = Loc.tr_pair("%s Ефекти: %d%%", "%s SFX: %d%%") % [ic, int(round(val))]
	)
	pause_music_slider.value_changed.connect(func(val: float) -> void:
		SoundFX.set_music_volume(val / 100.0)
		var ic: String = "🔇" if val <= 1.0 else "🎵"
		pause_music_label.text = Loc.tr_pair("%s Музика: %d%%", "%s Music: %d%%") % [ic, int(round(val))]
	)
	btn_copy_build.pressed.connect(_on_copy_my_build_code)
	SoundFX.ensure_ambient_music(self)

	btn_start_battle.pressed.connect(_on_start_battle_pressed)
	btn_rematch.pressed.connect(_start_battle)
	btn_end_feedback.pressed.connect(_open_feedback_modal)
	btn_fb_shot.pressed.connect(_on_feedback_screenshot)
	btn_fb_save.pressed.connect(_on_feedback_save)
	btn_fb_close.pressed.connect(func() -> void: feedback_overlay.visible = false)
	btn_new_draft.pressed.connect(func() -> void:
		if MatchState.mode == "run":
			UIFx.change_scene(get_tree(), "res://scenes/run/RunMapScene.tscn")
			return
		var next_mode: String = "hotseat" if MatchState.mode == "hotseat" else "ai"
		MatchState.reset()
		MatchState.mode = next_mode
		UIFx.change_scene(get_tree(), "res://scenes/menus/DraftScene.tscn")
	)
	btn_end_menu.pressed.connect(func() -> void:
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")
	)

	btn_confirm_attack.visible = false
	btn_cancel_attack.visible = false
	btn_cancel_attack.pressed.connect(_on_cancel_bar_pressed)
	btn_confirm_attack.pressed.connect(_on_confirm_attack_pressed)
	touch_aim_mode = _is_touch_device()
	confirm_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	confirm_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_setup_top_bar()
	_install_arena_vignette()
	_apply_hud_locale()
	if _is_touch_device():
		_enlarge_hud_for_phone()
	_apply_mobile_safe_area()
	get_viewport().size_changed.connect(_apply_mobile_safe_area)

	# Apply classic HoMM3 / Arcanum dark-fantasy bronze-and-stone UI theme to HUD
	var ui_theme: Theme = ThemeBuilder.get_theme()
	for hud_child in $HUD.get_children():
		if hud_child is Control:
			(hud_child as Control).theme = ui_theme

	_start_battle()


func _apply_hud_locale() -> void:
	var b_wait: Button = get_node_or_null("HUD/BottomBar/BtnWait") as Button
	if b_wait != null:
		b_wait.text = Loc.t("battle_wait")
	var b_def: Button = get_node_or_null("HUD/BottomBar/BtnDefend") as Button
	if b_def != null:
		b_def.text = Loc.t("battle_defend")
	btn_auto.text = Loc.t("battle_auto")
	var b_menu: Button = get_node_or_null("HUD/BottomBar/BtnMenu") as Button
	if b_menu != null:
		b_menu.text = Loc.t("battle_menu")
	btn_start_battle.text = Loc.t("battle_start")
	btn_confirm_attack.text = Loc.t("battle_attack_confirm")
	btn_rematch.text = Loc.t("battle_rematch")
	btn_new_draft.text = Loc.tr_pair("🗺️ На карту Походу", "🗺️ Back to Run Map") if MatchState.mode == "run" else Loc.t("battle_new_draft")
	btn_end_feedback.text = Loc.t("battle_feedback")
	btn_end_menu.text = Loc.t("battle_main_menu")
	btn_pause_resume.text = Loc.t("battle_resume")
	btn_pause_restart.text = Loc.t("battle_restart")
	btn_pause_feedback.text = Loc.t("battle_feedback")
	btn_pause_exit.text = Loc.t("battle_exit_menu")
	btn_fb_shot.text = Loc.t("fb_screenshot")
	btn_fb_save.text = Loc.t("fb_save_copy")
	btn_fb_close.text = Loc.t("fb_close")
	if fb_text != null:
		fb_text.placeholder_text = Loc.t("fb_placeholder")
	if deploy_label != null:
		deploy_label.text = Loc.t("battle_deploy_hint")
	var pause_title: Label = get_node_or_null("HUD/PauseOverlay/Center/Card/VBox/Title") as Label
	if pause_title != null:
		pause_title.text = Loc.t("battle_pause_title")
	var pause_hk: Label = get_node_or_null("HUD/PauseOverlay/Center/Card/VBox/HotkeysHint") as Label
	if pause_hk != null:
		pause_hk.text = Loc.t("battle_pause_hotkeys")
	var fb_title: Label = get_node_or_null("HUD/FeedbackOverlay/Center/Card/VBox/Title") as Label
	if fb_title != null:
		fb_title.text = Loc.t("fb_title")
	if insp_title != null:
		insp_title.text = Loc.t("battle_inspector")
	if pause_vol_label != null:
		pause_vol_label.text = Loc.tr_pair("🔊 Ефекти: %d%%", "🔊 SFX: %d%%") % int(round(SoundFX.master_volume * 100.0))
	if pause_music_label != null:
		pause_music_label.text = Loc.tr_pair("🎵 Музика: %d%%", "🎵 Music: %d%%") % int(round(SoundFX.music_volume * 100.0))
	if confirm_bar != null:
		confirm_bar.offset_top -= 14.0
		confirm_bar.offset_bottom -= 14.0


func _apply_mobile_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win: Vector2i = DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	var scale_x: float = vp_size.x / float(win.x)
	var left_pad: float = maxf(14.0, float(safe.position.x) * scale_x + 8.0)
	var right_pad: float = maxf(14.0, float(win.x - (safe.position.x + safe.size.x)) * scale_x + 8.0)
	var bottom_bar: HBoxContainer = $HUD/BottomBar
	bottom_bar.offset_left = left_pad
	bottom_bar.offset_right = -right_pad
	if _top_row != null:
		_top_row.offset_left = left_pad
		_top_row.offset_right = -right_pad


var _top_row: HBoxContainer = null


## Top bar as one row: the round/unit text takes the free space and is shortened with "…",
## the mana text on the right is always shown whole (it was cut off on narrow phones).
func _setup_top_bar() -> void:
	var bar: Control = $HUD/TopBar
	_top_row = HBoxContainer.new()
	_top_row.name = "TopRow"
	_top_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top_row.offset_left = 14.0
	_top_row.offset_right = -14.0
	_top_row.add_theme_constant_override("separation", 16)
	_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_top_row)
	for lbl in [status_label, mana_label]:
		bar.remove_child(lbl)
		_top_row.add_child(lbl)
		lbl.size_flags_vertical = Control.SIZE_FILL
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.clip_text = true
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_label.custom_minimum_size.x = 120.0
	mana_label.size_flags_horizontal = Control.SIZE_SHRINK_END


## Phones: bigger text in the top bar, hints, log and unit card (it was hard to read on a 6.5" screen).
func _enlarge_hud_for_phone() -> void:
	var bar: ColorRect = $HUD/TopBar
	bar.offset_bottom = 58.0
	status_label.add_theme_font_size_override("font_size", 20)
	mana_label.add_theme_font_size_override("font_size", 19)
	tut_label.add_theme_font_size_override("font_size", 18)
	tutorial_bar.offset_top = 66.0
	tutorial_bar.offset_left = -480.0
	tutorial_bar.offset_right = 480.0
	confirm_label.add_theme_font_size_override("font_size", 18)
	confirm_bar.offset_left = -470.0
	confirm_bar.offset_right = 470.0
	confirm_bar.offset_top = -178.0
	var mini_bg: ColorRect = $HUD/MiniLogBg
	mini_bg.offset_top = 66.0
	mini_bg.offset_right = 470.0
	mini_bg.offset_bottom = 170.0
	mini_log_label.add_theme_font_size_override("font_size", 16)
	mini_log_label.max_lines_visible = 4
	insp_title.add_theme_font_size_override("font_size", 23)
	insp_body.add_theme_font_size_override("font_size", 17)
	inspector_card.offset_left = -260.0
	inspector_card.offset_right = 260.0
	inspector_card.offset_top = -200.0
	inspector_card.offset_bottom = 200.0
	turn_order_bg.offset_top = 66.0
	log_label.add_theme_font_size_override("font_size", 16)


func _is_human_turn() -> bool:
	return active_unit != null and (active_unit.side == 0 or MatchState.mode == "hotseat")


func _zoom_step(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clamp(Vector2(0.85, 0.85), Vector2(2.1, 2.1))
	_clamp_camera()


## Area the camera centre may move in: the hex field plus a margin (so the flank heroes stay reachable).
func _camera_bounds() -> Rect2:
	var r := Rect2(board.to_global(HexMath.hex_to_iso(Vector2i(0, 0), board.hex_radius)), Vector2.ZERO)
	for c in [Vector2i(HexMath.COLS - 1, 0), Vector2i(0, HexMath.ROWS - 1), Vector2i(HexMath.COLS - 1, HexMath.ROWS - 1)]:
		r = r.expand(board.to_global(HexMath.hex_to_iso(c, board.hex_radius)))
	# Symmetric around x = 0 (the heroes stand on both flanks of the field)
	var half_w: float = maxf(absf(r.position.x), absf(r.end.x))
	r = Rect2(Vector2(-half_w, r.position.y), Vector2(half_w * 2.0, r.size.y)).expand(Vector2(0, 8)) # start position
	return r.grow_individual(150.0, 110.0, 150.0, 60.0)


## Keeps the camera over the battlefield: a finger drag can no longer fly off the map.
func _clamp_camera() -> void:
	if camera.zoom.x <= 1.05 and camera.zoom.y <= 1.05:
		camera.position = Vector2(0, 8)
		return
	var b: Rect2 = _camera_bounds()
	# Zoomed in: the view stays inside the area. Zoomed out: the whole area stays inside the view.
	var half_view: Vector2 = get_viewport_rect().size * 0.5 / camera.zoom
	var a: Vector2 = b.position + half_view
	var z: Vector2 = b.end - half_view
	camera.position = camera.position.clamp(a.min(z), a.max(z))


func _on_speed_toggled() -> void:
	UnitNode.anim_speed = 2.0 if UnitNode.anim_speed < 1.5 else 1.0
	btn_speed.text = "⏩ 2×" if UnitNode.anim_speed > 1.5 else "⏩ 1×"
	SoundFX.play(self, "click", -6.0, 0.0)


func _on_auto_battle_toggled() -> void:
	if _tutorial_active and _get_tutorial_stage() != "done":
		_set_log(Loc.s("🎓 У навчанні Автобій вимкнено — виконай кроки вручну!"))
		return
	auto_battle_enabled = not auto_battle_enabled
	_refresh_auto_button()
	SoundFX.play(self, "click", -5.0, 0.0)
	if auto_battle_enabled:
		_set_log(Loc.s("🤖 Автобій увімкнено (Esc — зупинити).") if not _is_touch_device() else Loc.s("🤖 Автобій увімкнено (натисни ще раз, щоб зупинити)."))
		if not is_deploying and not is_busy and winner == -1 and active_unit != null and _is_human_turn():
			_run_ai_turn()
	else:
		_set_log(Loc.s("🤖 Автобій вимкнено — керування у гравця."))


func _refresh_auto_button() -> void:
	if btn_auto == null:
		return
	btn_auto.text = Loc.s("🤖 Авто: ON") if auto_battle_enabled else Loc.s("🤖 Авто")
	btn_auto.modulate = Color(1.0, 0.90, 0.45, 1.0) if auto_battle_enabled else Color.WHITE


func _mark_tutorial_step(step_key: String) -> void:
	if not _tutorial_active:
		return
	if not _tutorial_done_steps.has(step_key):
		_tutorial_done_steps[step_key] = true
		_refresh_tutorial_banner()


func _refresh_tutorial_banner() -> void:
	if not _tutorial_active:
		tutorial_bar.visible = false
		$HUD/MiniLogBg.visible = true
		return
	tutorial_bar.visible = true
	$HUD/MiniLogBg.visible = false
	var is_mob: bool = _is_touch_device()
	var insp_hint: String = Loc.s("затисни пальцем на юніті (~0.4с)") if is_mob else Loc.s("затисни ПКМ на юніті або квадраті закляття")
	var start_hint: String = Loc.s("кнопку «⚔️ Почати бій!»") if is_mob else Loc.s("«⚔️ Почати бій!» (або Space)")

	var spell_key_hint: String = "" if is_mob else Loc.s(" (або клавішу 1)")
	var cancel_hint: String = "" if is_mob else Loc.s(" (Esc — скасувати)")
	var tap: String = Loc.s("торкнись") if is_mob else Loc.s("клікни")
	if not _tutorial_done_steps.has("deploy"):
		tut_label.text = Loc.s("🎓 Крок 1/6 — Розстановка: %s юніта і перестав у жовту зону, потім натисни %s.") % [tap, start_hint]
	elif not _tutorial_done_steps.has("inspect"):
		tut_label.text = Loc.s("🎓 Крок 2/6 — Інспектор: %s, щоб побачити стати й ефекти.") % insp_hint
	elif not _tutorial_done_steps.has("move"):
		tut_label.text = Loc.s("🎓 Крок 3/6 — Рух: %s будь-який вільний підсвічений гекс, щоб пересунути воїна.") % tap
	elif not _tutorial_done_steps.has("ranged"):
		tut_label.text = Loc.s("🎓 Крок 4/6 — Постріл: на ході Штормового Стрільця %s ворога здалеку (≤5 гексів = 100%% урону!).") % tap
	elif not _tutorial_done_steps.has("melee"):
		if active_unit != null and active_unit.side == 0 and not _has_melee_attack_target():
			tut_label.text = Loc.s("🎓 Крок 5/6 — Ближня атака: підійди воїном ближче до ворога (%s підсвічений гекс), щоб дістати мечем!") % tap
		elif touch_aim_mode:
			tut_label.text = Loc.s("🎓 Крок 5/6 — Ближня атака: торкнись ворога, обери жовтий гекс, звідки бити, і торкнись ворога ще раз!")
		else:
			tut_label.text = Loc.s("🎓 Крок 5/6 — Ближня атака: наведи курсор на край гекса ворога (обери кут удару) і клікни!")
	elif not _tutorial_done_steps.has("spell"):
		tut_label.text = Loc.s("🎓 Крок 6/6 — Магія: натисни на квадрат Вогняної кулі знизу%s і кинь по ворогу!%s") % [spell_key_hint, cancel_hint]
	else:
		if is_mob:
			tut_label.text = Loc.s("🎉 Навчання пройдено! Кнопки «Чекати» і «Захист» на панелі, закляття знизу. Добивай ворога!")
		else:
			tut_label.text = Loc.s("🎉 Навчання пройдено! Гарячі клавіші: W (Чекати), D (Захист), 1–4 (Закляття), Esc (Скасувати). Добивай ворога!")


## Touch phones/tablets have no keyboard: hide hotkey hints there.
func _is_touch_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _clear_pending_attack() -> void:
	_pending_attack.clear()
	confirm_bar.visible = false
	btn_cancel_attack.visible = false
	btn_confirm_attack.visible = false
	board.spell_targets.clear()
	board.approach_cells.clear()
	board.clear_hover_arrows()


## ✕ on the confirm bar: cancels a spell being aimed or a touch attack being aimed.
func _on_cancel_bar_pressed() -> void:
	if pending_spell != "":
		_cancel_pending_spell()
	elif not _pending_attack.is_empty():
		_clear_pending_attack()
		board.queue_redraw()
		_set_log(Loc.s("Атаку скасовано."))


func _cancel_pending_spell() -> void:
	if pending_spell == "":
		return
	pending_spell = ""
	_pending_aoe_cell = Vector2i(-1, -1)
	board.aoe_preview.clear()
	board.spell_targets.clear()
	confirm_bar.visible = false
	btn_confirm_attack.visible = false
	btn_confirm_attack.text = Loc.t("battle_attack_confirm")
	btn_cancel_attack.visible = false
	_refresh_highlights()
	_set_log(Loc.tr_pair("Каст скасовано.", "Spell cancelled."))


var _hero_idle_t: float = 0.0
var _tab_order_shown: bool = false


func _process(delta: float) -> void:
	# Gentle breathing idle for full-body flank heroes
	_hero_idle_t += delta * 2.4
	var hb: float = 1.0 + sin(_hero_idle_t) * 0.022
	if hero_left != null and hero_left.has_meta("hero_spr"):
		var sl: Sprite2D = hero_left.get_meta("hero_spr") as Sprite2D
		var bs: float = float(hero_left.get_meta("base_scale", 1.0))
		sl.scale = Vector2(bs / hb, bs * hb)
	if hero_right != null and hero_right.has_meta("hero_spr"):
		var sr: Sprite2D = hero_right.get_meta("hero_spr") as Sprite2D
		var bs2: float = float(hero_right.get_meta("base_scale", 1.0))
		sr.scale = Vector2(bs2 / hb, bs2 * hb)
	# Mobile long-press (>= 0.35s) opens classic HoMM3 Unit Inspector
	if _long_press_active and not _touch_dragged and _touch_points.size() == 1:
		_long_press_timer += delta
		if _long_press_timer >= 0.35 and not inspector_card.visible:
			_show_inspector_at_screen_pos(_long_press_pos)


func _get_flank_hero_side_at_world(world_pos: Vector2) -> int:
	if hero_left != null and world_pos.distance_to(hero_left.position) < 82.0:
		return 0
	if hero_right != null and world_pos.distance_to(hero_right.position) < 82.0:
		return 1
	return -1


func _show_hero_inspector(side: int) -> void:
	if side < 0 or side > 1:
		return
	var st: Dictionary = side_stats[side]
	var bld: Dictionary = side_builds[side]
	var hero_id: String = str(st.get("hero_id", "lyra"))
	var h_def: Dictionary = loader.get_hero(hero_id)
	var faction_ua: Dictionary = { "humans": Loc.s("Люди"), "tieflings": Loc.s("Тіфлінги"), "elves": Loc.s("Ельфи"), "dwarves": Loc.s("Гноми") }
	var fac_txt: String = str(faction_ua.get(str(h_def.get("faction", "")), Loc.s("Фракція")))
	var h_title: String = str(h_def.get("title", Loc.s("Герой")))
	var passive_txt: String = str(h_def.get("passiveDesc", "—"))
	if bool(bld.get("useAltPassive", false)):
		var alt_p: Dictionary = ProgressionSystem.get_hero_alt_passive(hero_id)
		passive_txt = "%s: %s" % [str(alt_p.get("name", "")), str(alt_p.get("desc", ""))]

	var art_id: String = str(bld.get("artifactSetId", ""))
	var art_txt: String = Loc.s("немає")
	if art_id != "":
		for aset in loader.raw_data.get("artifactSets", []):
			if str((aset as Dictionary).get("id", "")) == art_id:
				art_txt = str((aset as Dictionary).get("name", art_id))
				break
	var worn: Array = bld.get("artifacts", []) as Array if typeof(bld.get("artifacts")) == TYPE_ARRAY else []
	if not worn.is_empty():
		var parts: Array[String] = []
		for pid_v in worn:
			var p: Dictionary = ArtifactItems.get_piece(str(pid_v), loader)
			parts.append("%s %s (%s)" % [str(p.get("icon", "")), str(p.get("name", "")), ArtifactItems.describe_bonus(p.get("bonus", {}) as Dictionary)])
		for sp_v in ArtifactItems.set_progress(worn, loader):
			if bool(sp_v["complete"]):
				parts.append(Loc.s("%s: повний сет, %s") % [str(sp_v["name"]), ArtifactItems.describe_bonus(loader.get_artifact_set(str(sp_v["set"])).get("setBonus", {}) as Dictionary)])
		art_txt = "; ".join(parts)

	var tal_names: Array[String] = []
	for tid_v in bld.get("talentIds", []):
		var tid: String = str(tid_v)
		for t_obj in loader.raw_data.get("talents", []):
			if str((t_obj as Dictionary).get("id", "")) == tid:
				tal_names.append(str((t_obj as Dictionary).get("name", tid)))
				break
	var tal_txt: String = ", ".join(tal_names) if not tal_names.is_empty() else Loc.s("немає")

	var sp_names: Array[String] = []
	for sid_v in side_spell_ids[side]:
		var sp_d: Dictionary = loader.get_spell(str(sid_v))
		if not sp_d.is_empty():
			sp_names.append(str(sp_d.get("name", str(sid_v))))
	var sp_txt: String = ", ".join(sp_names) if not sp_names.is_empty() else Loc.s("немає")

	insp_title.text = "👑 %s (%s • %s)" % [hero_names[side], h_title, fac_txt]
	insp_body.text = Loc.s("⚔️ Атака: +%d  •  🛡️ Захист: +%d  •  🔮 Сила магії: %d\n💧 Мана: %d / %d  •  🦅 Мораль: %d%%  •  🍀 Удача: +%d%%\n✨ Опір магії: +%d%%  •  👟 Швидкість: +%d\n\n📜 Пасивка: %s\n🧰 Артефакти: %s\n⭐ Таланти: %s\n📖 Закляття: %s") % [
		int(st.get("attack", 0)), int(st.get("defense", 0)), int(st.get("spell_power", 4)),
		side_mana[side], side_max_mana[side], side_morale[side], int(st.get("luck", 0)),
		int(st.get("magic_resist", 0)), int(st.get("speed", 0)),
		passive_txt, art_txt, tal_txt, sp_txt
	]
	var hero_ab: Array = StatSheet.split_ability(passive_txt) if bool(bld.get("useAltPassive", false)) else [Loc.s("Пасивка"), passive_txt]
	_show_sheet({
		"name": hero_names[side],
		"subtitle": "%s · %s" % [h_title, fac_txt],
		"stats": [
			[Loc.s("Атака"), "+%d" % int(st.get("attack", 0))], [Loc.s("Захист"), "+%d" % int(st.get("defense", 0))],
			[Loc.s("Сила магії"), str(int(st.get("spell_power", 4)))], [Loc.s("Мана"), "%d / %d" % [side_mana[side], side_max_mana[side]]],
			[Loc.s("Мораль"), "%d%%" % side_morale[side]], [Loc.s("Удача"), "+%d%%" % int(st.get("luck", 0))],
			[Loc.s("Опір магії"), "+%d%%" % int(st.get("magic_resist", 0))], [Loc.s("Швидкість"), "+%d" % int(st.get("speed", 0))],
		],
		"ability_title": str(hero_ab[0]) if str(hero_ab[0]) != "" else Loc.s("Пасивка"),
		"ability": str(hero_ab[1]),
		"extra": [Loc.s("Артефакти: ") + art_txt, Loc.s("Таланти: ") + tal_txt, Loc.s("Закляття: ") + sp_txt],
	})
	inspector_card.visible = true
	_mark_tutorial_step("inspect")


func _show_inspector_at_screen_pos(screen_pos: Vector2) -> void:
	var world_pos: Vector2 = get_canvas_transform().affine_inverse() * screen_pos
	var h_side: int = _get_flank_hero_side_at_world(world_pos)
	if h_side != -1:
		_show_hero_inspector(h_side)
		return
	var local_pos: Vector2 = board.to_local(world_pos)
	var cell: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
	var u: UnitNode = _get_unit_at(cell, true)
	if u == null or not u.visible:
		return # hidden units (hot-seat P1 army during P2 deploy) must not be inspectable
	var d: Dictionary = u.def
	var st: Dictionary = u.to_rule_state()
	var total_atk: int = int(d.get("attack", 8)) + int(st["hero_atk"]) + int(st["buff_atk"])
	var total_def: int = int(d.get("defense", 8)) + int(st["hero_def"]) + int(st["buff_def"])
	var owner_name: String = hero_names[u.side]
	var status_str: String = Loc.s("☠️ ЗАГИБЛИЙ (можна воскресити)") if u.count <= 0 else (Loc.s("Кількість: %d / %d  •  HP: %d / %d") % [u.count, u.initial_count, u.top_hp, int(d.get("hp", 10))])
	var effects: Array[String] = []
	if u.haste_turns > 0: effects.append(Loc.s("💨 Прискорення (%d х.)") % u.haste_turns)
	if u.chill_turns > 0: effects.append(Loc.s("❄️ Сповільнення (%d х.)") % u.chill_turns)
	if u.buff_atk_turns > 0: effects.append(Loc.s("🩸 Атака +%d (%d х.)") % [u.buff_atk_val, u.buff_atk_turns])
	if u.weakness_turns > 0: effects.append(Loc.s("💧 Слабкість -5 Атаки (%d х.)") % u.weakness_turns)
	if u.buff_def_turns > 0: effects.append(Loc.s("🪨 Захист +%d (%d х.)") % [u.buff_def_val, u.buff_def_turns])
	if u.prayer_turns > 0: effects.append(Loc.s("🙏 Молитва +3 Атака/+3 Захист/+2 Швидк. (%d х.)") % u.prayer_turns)
	if u.shield_turns > 0: effects.append(Loc.s("🛡️ Кам'яний щит -25%% (%d х.)") % u.shield_turns)
	if u.fire_shield_turns > 0: effects.append(Loc.s("🔥 Вогняний щит 25%% (%d х.)") % u.fire_shield_turns)
	if u.curse_turns > 0: effects.append(Loc.s("☠️ Прокляття: мін. урон (%d х.)") % u.curse_turns)
	if u.blind_turns > 0: effects.append(Loc.s("🙈 Осліплення (%d х.)") % u.blind_turns)
	if u.fortune_turns > 0: effects.append(Loc.s("🍀 Вдалий удар +35%% (%d х.)") % u.fortune_turns)
	if u.precision_turns > 0: effects.append(Loc.s("🎯 Влучність +30%% (%d х.)") % u.precision_turns)
	if u.active_rune != "":
		var r_inf: Dictionary = ArenaScenarios.get_rune_info(u.active_rune)
		if not r_inf.is_empty():
			effects.append("%s (%s)" % [str(r_inf["name"]), str(r_inf["desc"])])
	var eff_block: String = (Loc.s("\n✨ Активні ефекти: ") + ", ".join(effects)) if not effects.is_empty() else ""

	var is_ranged_u: bool = bool(d.get("isRanged", false))
	var is_fly_u: bool = bool(d.get("isFlying", false))
	var combat_type_s: String = (Loc.s("🏹 Стрілець (стріл: %d • 100%% ≤5 гексів, 50%% далі/впритул)") % u.ammo) if is_ranged_u else Loc.s("⚔️ Лише ближній бій (не стріляє)")
	var move_type_s: String = Loc.s("🦅 Літає (перелітає перешкоди)") if is_fly_u else Loc.s("🥾 Наземний (обходить перешкоди)")
	var ret_status_s: String = Loc.s("♾️ Безкінечна") if bool(d.get("infiniteRetaliation", false)) else (Loc.s("❌ Вже витрачена в раунді") if u.retaliated_this_round else Loc.s("✅ Готова"))
	var traits: Array[String] = []
	if bool(d.get("noRetaliation", false)):
		traits.append(Loc.s("⚡ Ворог не відповідає"))
	if BattleEngine.is_morale_immune(d):
		traits.append(Loc.s("🗿 Імунітет до моралі"))
	var traits_line: String = ("\n🏷️ " + "  •  ".join(traits)) if not traits.is_empty() else ""

	var min_d: int = int(d.get("minDmg", 3))
	var max_d: int = int(d.get("maxDmg", 6))
	var stack_cnt: int = maxi(1, u.count)
	var atk_bonus: int = int(st["hero_atk"]) + int(st["buff_atk"])
	var def_bonus: int = int(st["hero_def"]) + int(st["buff_def"])

	insp_title.text = Loc.s("%s %s  •  Рівень %d (%s)") % [str(d.get("icon", "⚔️")), str(d.get("name", "")), int(d.get("tier", 1)), owner_name]
	insp_body.text = Loc.s("%s\n%s\n↩️ Контратака: %s%s\n\n❤️ %s\n💥 Урон (1 боєць): %d–%d  •  Весь стек (×%d): %d–%d\n⚔️ Атака: %d (база %d %+d)  •  🛡️ Захист: %d (база %d %+d)\n👟 Хід: %d гексів  •  ✨ Опір магії: %d%%  •  🍀 Удача: %d%%\n📜 Особливість: %s%s") % [
		combat_type_s, move_type_s, ret_status_s, traits_line,
		status_str,
		min_d, max_d, stack_cnt, min_d * stack_cnt, max_d * stack_cnt,
		total_atk, int(d.get("attack", 8)), atk_bonus,
		total_def, int(d.get("defense", 8)), def_bonus,
		u.get_effective_speed(), u.get_effective_magic_resist(), u.get_effective_luck(),
		str(d.get("ability", "—")), eff_block
	]
	var u_spec: Dictionary = StatSheet.unit_spec(d, u.count, {
		"ammo": u.ammo,
		"attack": ("%d (%+d)" % [total_atk, atk_bonus]) if atk_bonus != 0 else str(total_atk),
		"defense": ("%d (%+d)" % [total_def, def_bonus]) if def_bonus != 0 else str(total_def),
		"speed": u.get_effective_speed(),
		"magic_resist": u.get_effective_magic_resist(),
		"hp": "%d / %d" % [u.top_hp, int(d.get("hp", 10))] if u.count > 0 else "—",
		"extra_stats": [
			[Loc.s("Удача"), "%d%%" % u.get_effective_luck()],
			[Loc.s("Контратака"), "∞" if bool(d.get("infiniteRetaliation", false)) else (Loc.s("вже була") if u.retaliated_this_round else Loc.s("готова"))],
		],
	})
	u_spec["count"] = ("×%d / %d" % [u.count, u.initial_count]) if u.count > 0 else Loc.s("загинув")
	u_spec["subtitle"] = Loc.s("%s · армія %s") % [str(u_spec["subtitle"]), owner_name]
	var u_extra: Array = []
	if not traits.is_empty():
		u_extra.append("  ·  ".join(traits))
	if not effects.is_empty():
		u_extra.append(Loc.s("Ефекти: ") + ", ".join(effects))
	u_spec["extra"] = u_extra
	_show_sheet(u_spec)
	inspector_card.visible = true
	_mark_tutorial_step("inspect")


## Inspector in the «Таблиця» look: the sheet replaces the title and text lines.
func _show_sheet(spec: Dictionary) -> void:
	_clear_sheet()
	insp_title.visible = false
	insp_body.visible = false
	var sheet: VBoxContainer = StatSheet.build(spec, 15, 400.0)
	insp_body.get_parent().add_child(sheet)
	# The card keeps its centre: grow up and down from the scene's size.
	inspector_card.reset_size()
	inspector_card.reset_size.call_deferred()


func _clear_sheet() -> void:
	insp_title.visible = true
	insp_body.visible = true
	var old: Node = insp_body.get_parent().get_node_or_null("StatSheet")
	if old != null:
		old.get_parent().remove_child(old)
		old.queue_free()
	inspector_card.reset_size()


func _hide_inspector() -> void:
	inspector_card.visible = false


func _apply_resolved_side(side: int, build: Dictionary) -> void:
	side_builds[side] = build.duplicate(true)
	var resolved: Dictionary = MatchState.resolve_build_stats(build, loader)
	if not MatchState.daily_challenge.is_empty():
		var mod_d: Dictionary = MatchState.daily_challenge.get("modifier", {})
		MatchState.apply_daily_modifier(resolved, str(mod_d.get("id", "")))
	side_stats[side] = resolved
	hero_names[side] = str(resolved.get("hero_name", Loc.s("Герой")))
	side_max_mana[side] = int(resolved.get("max_mana", 100))
	if MatchState.mode == "run" and RunState.weekly_rule() == "mana_x2":
		side_max_mana[side] *= 2
	side_mana[side] = side_max_mana[side]
	side_spell_power[side] = int(resolved.get("spell_power", 4))
	side_spell_dmg_pct[side] = int(resolved.get("spell_dmg_pct", 0))
	side_morale[side] = BattleEngine.compute_army_morale(build.get("army", []), loader)
	side_spell_ids[side] = resolved.get("spell_ids", [])


func _rebuild_spell_bar(owner_side: int) -> void:
	_spell_bar_owner = owner_side
	_spell_buttons.clear()
	for child in spell_bar.get_children():
		spell_bar.remove_child(child)
		child.queue_free()

	var ids: Array = side_spell_ids[owner_side]
	var btn_idx: int = 0
	for sid_v in ids:
		var sid: String = str(sid_v)
		var sp: Dictionary = loader.get_spell(sid)
		if sp.is_empty():
			continue
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(60, 60)
		var sp_art_path: String = "res://assets/spells/%s.png" % sid
		var has_art: bool = ResourceLoader.exists(sp_art_path)
		btn.icon = (load(sp_art_path) as Texture2D) if has_art else CardArt.get_spell_emblem(str(sp.get("school", "fire")), sid)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.text = ""
		btn.tooltip_text = Loc.s("%s %s (%d мани)\n%s\n(ПКМ — деталі)") % [
			str(sp.get("icon", "🔮")), str(sp.get("name", sid)), int(sp.get("mana", 10)), str(sp.get("desc", ""))
		]

		# Clean framed icon (custom PNG when present, or high-contrast framed CardArt silhouette)
		if false and not has_art:
			var glyph: Label = Label.new()
			glyph.text = str(sp.get("icon", "🔮"))
			glyph.anchors_preset = Control.PRESET_FULL_RECT
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glyph.add_theme_font_size_override("font_size", 22)
			glyph.add_theme_color_override("font_outline_color", Color.BLACK)
			glyph.add_theme_constant_override("outline_size", 3)
			btn.add_child(glyph)

		var cost_lbl: Label = Label.new()
		cost_lbl.text = str(int(sp.get("mana", 10)))
		cost_lbl.position = Vector2(32, 38)
		cost_lbl.size = Vector2(26, 20)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_lbl.add_theme_font_size_override("font_size", 12)
		cost_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
		cost_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		cost_lbl.add_theme_constant_override("outline_size", 3)
		btn.add_child(cost_lbl)

		btn.pressed.connect(func() -> void: _select_spell(sid))
		btn.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_RIGHT:
					if mb.pressed:
						_show_spell_inspector(sid, owner_side)
					else:
						_hide_inspector()
		)
		btn.position = Vector2(float(btn_idx) * 70.0, 0.0)
		btn.size = Vector2(60.0, 60.0)
		btn_idx += 1
		spell_bar.add_child(btn)
		_spell_buttons[sid] = btn
	spell_bar.queue_sort()


func _show_spell_inspector(spell_id: String, caster_side: int) -> void:
	var sp: Dictionary = loader.get_spell(spell_id)
	if sp.is_empty():
		return
	var school_ua: Dictionary = { "fire": Loc.s("🔥 Вогонь"), "water": Loc.s("❄️ Вода"), "air": Loc.s("⚡ Повітря"), "earth": Loc.s("🪨 Земля") }
	var sc_txt: String = str(school_ua.get(str(sp.get("school", "")), Loc.s("✨ Магія")))
	var sp_type: String = str(sp.get("type", "damage"))
	var power_line: String = ""
	if sp_type in ["damage", "aoe_damage", "chain_damage", "global_damage", "enemy_global_damage", "heal", "resurrect"]:
		var pwr: int = _compute_spell_power_value(sp, caster_side)
		power_line = Loc.s("\n💥 Сила з твоїм героєм: %d") % pwr
	elif sp_type == "buff" or sp_type == "debuff":
		power_line = Loc.s("\n⏱️ Тривалість: %d раунди") % int(sp.get("duration", 3))
	_clear_sheet()
	insp_title.text = "%s %s" % [str(sp.get("icon", "🔮")), str(sp.get("name", spell_id))]
	insp_body.text = Loc.s("Школа: %s  •  Рівень: %d\n💧 Вартість: %d мани%s\n\n%s") % [
		sc_txt, int(sp.get("level", 1)), int(sp.get("mana", 10)), power_line, str(sp.get("desc", ""))
	]
	inspector_card.visible = true
	_mark_tutorial_step("inspect")


func _start_battle() -> void:
	var resume: Dictionary = BattleSave.pending_resume
	BattleSave.pending_resume = {}
	_resumed_from_save = not resume.is_empty()
	_autosave_turn_counter = 0
	if _resumed_from_save:
		BattleSave.apply_match_state(resume)
	elif MatchState.mode != "tutorial":
		# A new battle replaces the old save, even before its first turn.
		BattleSave.clear()
	is_busy = false
	auto_battle_enabled = false
	_refresh_auto_button()
	winner = -1
	board.threat_cells.clear()
	round_num = 1
	spells_cast_count = 0
	p1_melee_hits = 0
	p1_ranged_hits = 0
	p1_spells_cast = 0
	p1_rune_rounds = 0
	_last_daily_share_text = ""
	battle_start_msec = Time.get_ticks_msec()
	var daily_seed: int = int(MatchState.daily_challenge.get("seed", 0)) if not MatchState.daily_challenge.is_empty() else 0
	current_match_seed = daily_seed if daily_seed > 0 else (MatchState.forced_seed if MatchState.forced_seed > 0 else randi_range(100000, 999999))
	if _resumed_from_save:
		current_match_seed = int(resume.get("seed", current_match_seed))
	seed(current_match_seed)
	replay_actions.clear()
	_last_feedback_shot = ""
	feedback_overlay.visible = false
	pause_overlay.visible = false
	side_damage_dealt = [0, 0]
	side_healing_done = [0, 0]
	side_stacks_killed = [0, 0]
	unit_damage_map.clear()
	_log_history.clear()
	auto_battle_enabled = false
	_refresh_auto_button()
	turn_order_bg.visible = false
	spell_bar.visible = false
	$HUD/MiniLogBg.visible = not tutorial_bar.visible
	side_cast_this_round = [false, false]
	pending_spell = ""
	_spell_bar_owner = -1
	end_overlay.visible = false
	inspector_card.visible = false
	_clear_pending_attack()
	board.aoe_preview.clear()
	board.deploy_cells.clear()

	for child in units_layer.get_children():
		child.queue_free()
	units.clear()

	var sc_id: String = "ruins" if MatchState.mode == "tutorial" else ArenaScenarios.resolve_id(MatchState.arena_scenario)
	if _resumed_from_save:
		sc_id = str(resume.get("scenario_id", sc_id))
	active_scenario_id = sc_id
	SoundFX.play_music_theme(self, active_scenario_id)
	var scenario: Dictionary = ArenaScenarios.get_scenario(sc_id)
	if arena_bg:
		var bg_path: String = str(scenario.get("bg_path", "res://assets/environments/forest_ruins_arena.png"))
		if ResourceLoader.exists(bg_path):
			var bg_tex: Texture2D = load(bg_path) as Texture2D
			if bg_tex:
				arena_bg.texture = bg_tex
				var bg_s: float = 1382.4 / maxf(1.0, float(bg_tex.get_width()))
				arena_bg.scale = Vector2(bg_s, bg_s)
		arena_bg.modulate = scenario["bg_tint"] as Color
	board.obstacles = ArenaScenarios.solid_cells(scenario)
	board.terrain = (scenario.get("terrain", {}) as Dictionary).duplicate()
	board.rune_hexes = (scenario["runes"] as Dictionary).duplicate()
	board.hazards = ArenaScenarios.hazard_cells(scenario)
	# First meeting with bog / thorns / forest / river: a short tip (once per player).
	for hz_v in board.hazards.values():
		if str(hz_v) in ["bog", "thorns", "forest"]:
			Hints.show_once.call_deferred(self, str(hz_v))
	for t_v in board.terrain.values():
		if str(t_v) == "river" or str(t_v) == "chasm":
			Hints.show_once.call_deferred(self, "river")
			break
	# Living map effects (fog, leaves, snow, sparks...): visual only
	ArenaAmbience.spawn(self, sc_id, board, units_layer)
	var obs_idx: int = 0
	for obs_cell in board.obstacles.keys():
		var t_kind: String = str(board.terrain.get(obs_cell, ""))
		if t_kind == "river" or t_kind == "chasm":
			continue # drawn flat by the board
		_spawn_ruin_prop(obs_cell as Vector2i, obs_idx, t_kind)
		obs_idx += 1

	var use_draft: bool = (MatchState.mode != "quick3v3" and MatchState.mode != "tutorial") and (not MatchState.p1_build.is_empty()) and (not MatchState.p2_build.is_empty())
	_tutorial_active = (MatchState.mode == "tutorial")
	_tutorial_done_steps.clear()
	if MatchState.mode == "tutorial":
		_setup_tutorial_battle()
	elif use_draft:
		_setup_drafted_battle()
	else:
		_setup_quick_3v3_battle()

	# The armies appear one stack after another, both sides at once.
	var side_idx: Array[int] = [0, 0]
	for u in units:
		u.play_spawn_in(0.12 + 0.07 * float(side_idx[u.side]))
		side_idx[u.side] += 1

	if _resumed_from_save:
		_restore_from_snapshot(resume, scenario)
		return

	_rebuild_spell_bar(0)
	_sync_unit_runes()
	_refresh_tutorial_banner()
	_enter_deploy_phase(0)
	if MatchState.mode == "tutorial":
		_play_tutorial_intro_banner()
	else:
		_set_log(Loc.s("🗺️ Арена: %s %s") % [str(scenario["icon"]), str(scenario["name"])])


func _has_melee_attack_target() -> bool:
	for v in board.attackable.values():
		if str(v) == "melee":
			return true
	return false


func _get_tutorial_stage() -> String:
	if not _tutorial_active:
		return "done"
	for st_key in ["deploy", "inspect", "move", "ranged", "melee", "spell"]:
		if not _tutorial_done_steps.has(st_key):
			return st_key
	return "done"


func _is_tutorial_action_allowed(action_kind: String) -> bool:
	if not _tutorial_active:
		return true
	var stage: String = _get_tutorial_stage()
	if stage == "done":
		return true
	if stage == action_kind:
		return true
	var is_mob: bool = _is_touch_device()
	var msgs: Dictionary = {
		"deploy": Loc.s("🎓 Крок 1/6: спершу перестав юніта (або натисни «⚔️ Почати бій!»%s).") % ("" if is_mob else " / Space"),
		"inspect": Loc.s("🎓 Крок 2/6: спочатку відкрий Інспектор (ПКМ по юніту або довгий тап)!"),
		"move": Loc.s("🎓 Крок 3/6: спочатку зроби рух на вільний підсвічений гекс!"),
		"ranged": Loc.s("🎓 Крок 4/6: спочатку вистріли Штормовим Стрільцем по ворогу!"),
		"melee": Loc.s("🎓 Крок 5/6: спочатку виконай ближню атаку під кутом по ворогу!"),
		"spell": Loc.s("🎓 Крок 6/6: спочатку застосуй закляття Вогняної кулі (квадрат знизу%s)!") % ("" if is_mob else Loc.s(" або клавіша 1"))
	}
	_set_log(str(msgs.get(stage, Loc.s("🎓 Виконай поточний крок навчання!"))))
	return false


func _setup_tutorial_battle() -> void:
	var b1: Dictionary = {
		"heroId": "lyra",
		"army": [
			{ "unitId": "iron_sentinel", "count": 8 },
			{ "unitId": "storm_archer", "count": 14 }
		],
		"spellIds": ["fireball", "haste", "lightning_bolt", "cure"],
		"artifactSetId": "gods_balance",
		"talentIds": ["offense", "archery"]
	}
	var b2: Dictionary = {
		"heroId": "asmodeus",
		"army": [
			{ "unitId": "stone_defender", "count": 6 },
			{ "unitId": "bearded_devil", "count": 5 }
		],
		"spellIds": ["curse"],
		"artifactSetId": "",
		"talentIds": []
	}
	_apply_resolved_side(0, b1)
	_apply_resolved_side(1, b2)

	hero_left = _spawn_hero_node("lyra", hero_names[0], 0, Vector2(-490, -55), "iron_sentinel")
	hero_right = _spawn_hero_node("asmodeus", hero_names[1], 1, Vector2(490, -55), "bearded_devil")

	# Iron Sentinel goes 1st in Round 1 & 2 (haste 2 turns -> Step 3 Move + Step 5 Melee!), Storm Archer goes for Step 4 Ranged!
	var tank: UnitNode = _spawn_unit("iron_sentinel", 0, Vector2i(1, 4), 8)
	if tank:
		tank.haste_turns = 2
	_spawn_unit("storm_archer", 0, Vector2i(0, 2), 14)
	# Enemies positioned so they CANNOT rush-kill the Archer before Step 4, yet are in melee reach on Round 2 for Step 5!
	_spawn_unit("stone_defender", 1, Vector2i(6, 5), 6)
	_spawn_unit("bearded_devil", 1, Vector2i(7, 2), 5)


func _enter_deploy_phase(side: int) -> void:
	is_deploying = true
	deploy_side = side
	deploy_selected_unit = null
	active_unit = null
	board.reachable.clear()
	board.attackable.clear()
	board.clear_hover_arrows()
	board.deploy_cells.clear()
	board.active_cell = Vector2i(-1, -1)
	board.active_tail = Vector2i(-1, -1)

	# Talent «Тактика» widens the zone from 2 to 4 columns.
	var cols: int = clampi(int((side_stats[side] as Dictionary).get("deploy_cols", 2)), 2, 4)
	var min_col: int = 0 if side == 0 else HexMath.COLS - cols
	var max_col: int = cols - 1 if side == 0 else HexMath.COLS - 1
	for r in range(HexMath.ROWS):
		for c in range(min_col, max_col + 1):
			if not board.obstacles.has(Vector2i(c, r)):
				board.deploy_cells[Vector2i(c, r)] = true
	board.queue_redraw()

	spell_bar.visible = false
	deploy_bar.visible = true
	var p_label: String = hero_names[side]
	deploy_label.text = Loc.s("🛡️ Розстановка (%s): %s юніта і перестав у жовту зону") % [p_label, Loc.s("торкнись") if _is_touch_device() else Loc.s("клікни")]
	if cols > 2:
		deploy_label.text += Loc.s("  ⚡ Тактика: зона ширша")
		if side == 0:
			Hints.show_once(self, "tactics")
	btn_start_battle.text = Loc.s("✅ Готово → Г2") if (MatchState.mode == "hotseat" and side == 0) else Loc.s("⚔️ Почати бій!")
	status_label.text = Loc.tr_pair("Арена 11×9 | ФАЗА РОЗСТАНОВКИ: %s (колонки %d–%d)", "Arena 11×9 | DEPLOYMENT: %s (columns %d–%d)") % [p_label, min_col + 1, max_col + 1]
	_set_log(Loc.s("🛡️ Клікни по своєму стеку, потім по жовтому гексу (або іншому стеку, щоб поміняти місцями)."))


func _on_start_battle_pressed() -> void:
	if not is_deploying:
		return
	if MatchState.mode == "hotseat" and deploy_side == 0:
		_enter_deploy_phase(1)
		_show_pass_device_overlay()
		return
	_hide_pass_device_overlay()
	_set_side_units_visible(0, true)
	is_deploying = false
	deploy_selected_unit = null
	board.deploy_cells.clear()
	deploy_bar.visible = false
	spell_bar.visible = true
	_mark_tutorial_step("deploy")
	var p1_s: Dictionary = side_stats[0]
	var art_info: String = (" • %s" % str(p1_s.get("artifact_name", ""))) if str(p1_s.get("artifact_name", "")) != "" else ""
	_set_log(Loc.s("⚔️ %s (Атака +%d / Захист +%d / Сила магії %d%s) — Бій почався!") % [
		hero_names[0], int(p1_s.get("attack", 0)), int(p1_s.get("defense", 0)), int(p1_s.get("spell_power", 4)), art_info
	])
	_start_new_round(true)


var pass_device_overlay: ColorRect = null


## Hot-seat: hide Player 1's army and ask to hand the device over, so Player 2
## doesn't see where Player 1 deployed. P1 units reappear when the battle starts.
func _show_pass_device_overlay() -> void:
	_set_side_units_visible(0, false)
	if pass_device_overlay != null and is_instance_valid(pass_device_overlay):
		pass_device_overlay.visible = true
		return
	pass_device_overlay = ColorRect.new()
	pass_device_overlay.name = "PassDeviceOverlay"
	pass_device_overlay.color = Color(0.02, 0.02, 0.03, 1.0)
	pass_device_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pass_device_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	$HUD.add_child(pass_device_overlay)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pass_device_overlay.add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)
	var title: Label = Label.new()
	title.text = Loc.s("📱 Передай пристрій Гравцю 2")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	box.add_child(title)
	var sub: Label = Label.new()
	sub.text = Loc.s("%s, твоя черга розставляти армію.\nРозстановку Гравця 1 приховано.") % hero_names[1]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	box.add_child(sub)
	var btn: Button = Button.new()
	btn.text = Loc.s("✋ Я Гравець 2, почати")
	btn.custom_minimum_size = Vector2(320, 72)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(func() -> void:
		SoundFX.play(self, "click")
		_hide_pass_device_overlay()
	)
	box.add_child(btn)


func _hide_pass_device_overlay() -> void:
	if pass_device_overlay != null and is_instance_valid(pass_device_overlay):
		pass_device_overlay.visible = false


func _set_side_units_visible(side: int, vis: bool) -> void:
	for u in units:
		if u.side == side:
			u.visible = vis


func _setup_quick_3v3_battle() -> void:
	var b1: Dictionary = {
		"heroId": "lyra",
		"spellIds": ["fireball", "lightning_bolt", "haste", "cure"],
		"artifactSetId": "gods_balance",
		"talentIds": ["offense", "sorcery"]
	}
	var b2: Dictionary = {
		"heroId": "asmodeus",
		"spellIds": ["fireball", "curse", "slow", "ice_bolt"],
		"artifactSetId": "hellfire_pact",
		"talentIds": ["armorer", "luck"]
	}
	_apply_resolved_side(0, b1)
	_apply_resolved_side(1, b2)

	hero_left = _spawn_hero_node("lyra", hero_names[0], 0, Vector2(-490, -55), "iron_sentinel")
	hero_right = _spawn_hero_node("asmodeus", hero_names[1], 1, Vector2(490, -55), "bearded_devil")

	_spawn_unit("iron_sentinel", 0, Vector2i(0, 4), 6)
	_spawn_unit("storm_archer", 0, Vector2i(0, 2), 14)
	_spawn_unit("fire_elemental", 0, Vector2i(0, 6), 5)

	_spawn_unit("bearded_devil", 1, Vector2i(10, 4), 10)
	_spawn_unit("erinyes", 1, Vector2i(10, 2), 5)
	_spawn_unit("ice_devil", 1, Vector2i(10, 6), 3)


func _setup_drafted_battle() -> void:
	_apply_resolved_side(0, MatchState.p1_build)
	_apply_resolved_side(1, MatchState.p2_build)

	var h1_id: String = str(side_stats[0].get("hero_id", "lyra"))
	var h2_id: String = str(side_stats[1].get("hero_id", "asmodeus"))
	var army1: Array = MatchState.p1_build.get("army", [])
	var army2: Array = MatchState.p2_build.get("army", [])
	var fb1: String = str((army1[0] as Dictionary).get("unitId", "iron_sentinel")) if not army1.is_empty() else "iron_sentinel"
	var fb2: String = str((army2[0] as Dictionary).get("unitId", "bearded_devil")) if not army2.is_empty() else "bearded_devil"

	hero_left = _spawn_hero_node(h1_id, hero_names[0], 0, Vector2(-490, -55), fb1)
	hero_right = _spawn_hero_node(h2_id, hero_names[1], 1, Vector2(490, -55), fb2)

	# Small armies spread along their edge instead of lining up from the top.
	var rows: Array[int] = HexMath.spread_rows(army1.size())
	for i in range(mini(army1.size(), rows.size())):
		var slot: Dictionary = army1[i]
		_spawn_unit(str(slot.get("unitId", "")), 0, Vector2i(0, rows[i]), int(slot.get("count", 1)))
	rows = HexMath.spread_rows(army2.size())
	for i in range(mini(army2.size(), rows.size())):
		var slot: Dictionary = army2[i]
		_spawn_unit(str(slot.get("unitId", "")), 1, Vector2i(10, rows[i]), int(slot.get("count", 1)))


func _spawn_hero_node(hero_id: String, display_name: String, side: int, pos: Vector2, fallback_unit_id: String = "") -> Node2D:
	var h: Node2D = Node2D.new()
	h.position = pos
	h.z_index = 6

	var hero_def: Dictionary = loader.get_hero(hero_id)
	var faction: String = str(hero_def.get("faction", "humans"))
	var idle_path: String = "res://assets/heroes/sprites/%s_idle.png" % hero_id
	var cast_path: String = "res://assets/heroes/sprites/%s_cast.png" % hero_id
	if not ResourceLoader.exists(idle_path):
		idle_path = "res://assets/heroes/sprites/%s_idle.png" % faction
		cast_path = "res://assets/heroes/sprites/%s_cast.png" % faction

	var has_full_body: bool = ResourceLoader.exists(idle_path)

	# Ground shadow ellipse
	var sh: Polygon2D = Polygon2D.new()
	var spts: PackedVector2Array = PackedVector2Array()
	for i in range(20):
		var a: float = float(i) / 20.0 * TAU
		spts.append(Vector2(cos(a) * 44.0, sin(a) * 16.0 + 44.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.58)
	h.add_child(sh)

	if has_full_body:
		# HoMM3-style team base ring at feet
		var ring: Line2D = Line2D.new()
		ring.width = 3.0
		ring.default_color = Color(0.98, 0.78, 0.18, 0.92) if side == 0 else Color(0.95, 0.26, 0.24, 0.92)
		var rpts: PackedVector2Array = PackedVector2Array()
		for i in range(29):
			var a: float = float(i) / 28.0 * TAU
			rpts.append(Vector2(cos(a) * 42.0, sin(a) * 15.0 + 44.0))
		ring.points = rpts
		h.add_child(ring)

		var idle_tex: Texture2D = load(idle_path) as Texture2D
		var cast_tex: Texture2D = (load(cast_path) as Texture2D) if ResourceLoader.exists(cast_path) else idle_tex
		var spr: Sprite2D = Sprite2D.new()
		spr.texture = idle_tex
		var target_h: float = 148.0
		var base_s: float = target_h / maxf(1.0, float(idle_tex.get_height()))
		spr.scale = Vector2(base_s, base_s)
		spr.offset = Vector2(0, -float(idle_tex.get_height()) * 0.45)
		spr.position = Vector2(0, 44.0)
		spr.modulate = Color(1.12, 1.10, 1.08, 1.0)
		if side == 1:
			spr.flip_h = true
		h.add_child(spr)

		h.set_meta("hero_spr", spr)
		h.set_meta("idle_tex", idle_tex)
		h.set_meta("cast_tex", cast_tex)
		h.set_meta("base_scale", base_s)
		h.set_meta("side", side)
	else:
		var ring: Polygon2D = Polygon2D.new()
		var rpts: PackedVector2Array = PackedVector2Array()
		for i in range(32):
			var a: float = float(i) / 32.0 * TAU
			rpts.append(Vector2(cos(a) * 44.0, sin(a) * 44.0))
		ring.polygon = rpts
		ring.color = Color(0.95, 0.74, 0.16, 1.0) if side == 0 else Color(0.92, 0.24, 0.24, 1.0)
		h.add_child(ring)

		var spr: Sprite2D = Sprite2D.new()
		var tex_path: String = "res://assets/heroes/%s.png" % hero_id
		if not ResourceLoader.exists(tex_path) and fallback_unit_id != "":
			tex_path = "res://assets/units/%s.png" % fallback_unit_id
		if ResourceLoader.exists(tex_path):
			var tex: Texture2D = load(tex_path)
			if tex:
				spr.texture = tex
				var s: float = 80.0 / maxf(1.0, float(tex.get_width()))
				spr.scale = Vector2(s, s)
				if side == 1:
					spr.flip_h = true
				var shader: Shader = Shader.new()
				shader.code = UnitNode.CIRCLE_SHADER_CODE
				var mat: ShaderMaterial = ShaderMaterial.new()
				mat.shader = shader
				spr.material = mat
		h.add_child(spr)

	var lbl: Label = Label.new()
	lbl.text = display_name
	lbl.position = Vector2(-78, 56)
	lbl.size = Vector2(156, 22)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56) if side == 0 else Color(1.0, 0.6, 0.6))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	h.add_child(lbl)

	units_layer.add_child(h)
	return h


func _animate_hero_cast(hero_node: Node2D, aura_color: Color) -> void:
	if hero_node == null:
		return
	var side_i: int = int(hero_node.get_meta("side", 0))
	var cast_dir: float = 1.0 if side_i == 0 else -1.0

	# Swap to full-body casting pose sprite!
	var spr: Sprite2D = (hero_node.get_meta("hero_spr") as Sprite2D) if hero_node.has_meta("hero_spr") else null
	if spr != null and hero_node.has_meta("cast_tex"):
		spr.texture = hero_node.get_meta("cast_tex") as Texture2D

	# Burst arcane particles from raised staff / casting hand
	var p: CPUParticles2D = CPUParticles2D.new()
	p.position = Vector2(28.0 * cast_dir, -34.0)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 30
	p.lifetime = 0.50
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 125.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.5
	p.color = aura_color
	hero_node.add_child(p)
	get_tree().create_timer(0.65).timeout.connect(p.queue_free)

	# Glowing magic circle flash at hero's feet
	var m_ring: Line2D = Line2D.new()
	m_ring.width = 4.0
	m_ring.default_color = aura_color
	var mr_pts: PackedVector2Array = PackedVector2Array()
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		mr_pts.append(Vector2(cos(a) * 52.0, sin(a) * 19.0 + 44.0))
	m_ring.points = mr_pts
	hero_node.add_child(m_ring)
	var rtw: Tween = create_tween()
	rtw.tween_property(m_ring, "modulate:a", 0.0, 0.48 / UnitNode.anim_speed)
	rtw.tween_callback(m_ring.queue_free)

	var orig_p: Vector2 = hero_node.position
	var orig_s: Vector2 = hero_node.scale
	var orig_m: Color = hero_node.modulate
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(hero_node, "position", orig_p + Vector2(14.0 * cast_dir, -6.0), 0.16 / UnitNode.anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero_node, "scale", orig_s * 1.12, 0.16 / UnitNode.anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero_node, "modulate", Color(1.32, 1.32, 1.42, 1.0), 0.16 / UnitNode.anim_speed)
	await tw.finished
	await get_tree().create_timer(0.18 / UnitNode.anim_speed).timeout
	var tw2: Tween = create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(hero_node, "position", orig_p, 0.18 / UnitNode.anim_speed)
	tw2.tween_property(hero_node, "scale", orig_s, 0.18 / UnitNode.anim_speed)
	tw2.tween_property(hero_node, "modulate", orig_m, 0.18 / UnitNode.anim_speed)
	await tw2.finished
	if spr != null and hero_node.has_meta("idle_tex"):
		spr.texture = hero_node.get_meta("idle_tex") as Texture2D


## Hero reaction on stack kill: cheer (raised arm/staff + golden sparks) or grief (slump + head shake).
func _animate_hero_reaction(side_i: int, cheer: bool) -> void:
	if not UIFx.enabled(get_tree()):
		return
	var hero_node: Node2D = hero_left if side_i == 0 else hero_right
	if hero_node == null or not is_instance_valid(hero_node) or bool(hero_node.get_meta("reacting", false)):
		return
	hero_node.set_meta("reacting", true)
	var spr: Sprite2D = (hero_node.get_meta("hero_spr") as Sprite2D) if hero_node.has_meta("hero_spr") else null
	var orig_p: Vector2 = hero_node.position
	var orig_s: Vector2 = hero_node.scale
	var orig_m: Color = hero_node.modulate
	var sp: float = UnitNode.anim_speed
	if cheer:
		if spr != null and hero_node.has_meta("cast_tex"):
			spr.texture = hero_node.get_meta("cast_tex") as Texture2D
		var p: CPUParticles2D = CPUParticles2D.new()
		p.position = Vector2(0, -32)
		p.emitting = true
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = 18
		p.lifetime = 0.55
		p.direction = Vector2(0, -1)
		p.spread = 65.0
		p.initial_velocity_min = 45.0
		p.initial_velocity_max = 110.0
		p.scale_amount_min = 3.5
		p.scale_amount_max = 6.5
		p.color = Color(1.0, 0.88, 0.34, 0.95)
		hero_node.add_child(p)
		get_tree().create_timer(0.75).timeout.connect(func() -> void:
			if is_instance_valid(p):
				p.queue_free()
		)
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(hero_node, "position:y", orig_p.y - 16.0, 0.16 / sp).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(hero_node, "scale", Vector2(orig_s.x * 1.05, orig_s.y * 1.14), 0.16 / sp).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(hero_node, "modulate", Color(1.24, 1.18, 1.0, 1.0), 0.16 / sp)
		tw.chain().tween_interval(0.24 / sp)
		tw.chain().tween_property(hero_node, "position:y", orig_p.y, 0.22 / sp).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(hero_node, "scale", orig_s, 0.22 / sp)
		tw.parallel().tween_property(hero_node, "modulate", orig_m, 0.22 / sp)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(hero_node):
				if spr != null and is_instance_valid(spr) and hero_node.has_meta("idle_tex"):
					spr.texture = hero_node.get_meta("idle_tex") as Texture2D
				hero_node.set_meta("reacting", false)
		)
	else:
		var twg: Tween = create_tween()
		twg.set_parallel(true)
		twg.tween_property(hero_node, "position:y", orig_p.y + 8.0, 0.16 / sp).set_trans(Tween.TRANS_SINE)
		twg.tween_property(hero_node, "scale", Vector2(orig_s.x * 1.06, orig_s.y * 0.88), 0.16 / sp).set_trans(Tween.TRANS_SINE)
		twg.tween_property(hero_node, "modulate", Color(0.86, 0.72, 0.72, 1.0), 0.16 / sp)
		twg.chain().tween_property(hero_node, "position:x", orig_p.x - 6.0, 0.08 / sp)
		twg.chain().tween_property(hero_node, "position:x", orig_p.x + 6.0, 0.09 / sp)
		twg.chain().tween_property(hero_node, "position:x", orig_p.x, 0.08 / sp)
		twg.chain().tween_property(hero_node, "position:y", orig_p.y, 0.24 / sp).set_trans(Tween.TRANS_SINE)
		twg.parallel().tween_property(hero_node, "scale", orig_s, 0.24 / sp)
		twg.parallel().tween_property(hero_node, "modulate", orig_m, 0.24 / sp)
		twg.chain().tween_callback(func() -> void:
			if is_instance_valid(hero_node):
				hero_node.set_meta("reacting", false)
		)


func _spawn_ruin_prop(cell: Vector2i, prop_idx: int = 0, kind: String = "") -> void:
	var prop: Node2D = Node2D.new()
	prop.position = HexMath.hex_to_iso(cell, board.hex_radius)
	prop.z_index = 5
	var d: float = HexMath.get_row_depth_scale(float(cell.y))
	prop.scale = Vector2(d, d)

	var sh: Polygon2D = Polygon2D.new()
	var spts: PackedVector2Array = PackedVector2Array()
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		spts.append(Vector2(cos(a) * 34.0 + 6.0, sin(a) * 14.0 + 4.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.54)
	prop.add_child(sh)

	# A rocky ridge is a row of boulders of slightly different size and facing.
	var is_ridge: bool = (kind == "ridge")
	var tex_path: String = "res://assets/environments/prop_%d.png" % (1 if is_ridge else prop_idx % 4)
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		if tex:
			var spr: Sprite2D = Sprite2D.new()
			spr.texture = tex
			var s: float = 70.0 / maxf(1.0, float(tex.get_height()))
			if is_ridge:
				s *= 0.92 + 0.10 * float((cell.x * 3 + cell.y) % 3)
				spr.flip_h = ((cell.x + cell.y) % 2) == 1
			spr.scale = Vector2(s, s)
			spr.offset = Vector2(0, -float(tex.get_height()) * 0.42)
			prop.add_child(spr)
			units_layer.add_child(prop)
			return

	var base: Polygon2D = Polygon2D.new()
	base.polygon = PackedVector2Array([
		Vector2(-26, 6), Vector2(-22, -26), Vector2(-4, -38),
		Vector2(16, -30), Vector2(24, -8), Vector2(22, 8), Vector2(0, 14)
	])
	base.color = Color(0.22, 0.25, 0.27, 1.0)
	prop.add_child(base)

	var lit: Polygon2D = Polygon2D.new()
	lit.polygon = PackedVector2Array([
		Vector2(-22, -26), Vector2(-4, -38), Vector2(16, -30), Vector2(6, -12), Vector2(-14, -10)
	])
	lit.color = Color(0.38, 0.43, 0.44, 0.95)
	prop.add_child(lit)

	var moss: Polygon2D = Polygon2D.new()
	moss.polygon = PackedVector2Array([
		Vector2(-16, -24), Vector2(-2, -33), Vector2(8, -26), Vector2(0, -16), Vector2(-12, -16)
	])
	moss.color = Color(0.18, 0.36, 0.20, 0.85)
	prop.add_child(moss)

	units_layer.add_child(prop)


func _spawn_unit(unit_id: String, side: int, cell: Vector2i, count: int) -> UnitNode:
	var u_def: Dictionary = loader.get_unit(unit_id)
	if u_def.is_empty():
		return null
	var node: UnitNode = UnitNode.new()
	units_layer.add_child(node)
	node.setup(u_def, side, cell, count, board.hex_radius)
	node.apply_side_bonuses(side_stats[side])
	units.append(node)
	return node


const MAX_ROUNDS: int = 50


func _start_new_round(is_first: bool) -> void:
	if not is_first:
		round_num += 1
		SoundFX.play(self, "round_horn", -2.5, 0.03)
		if round_num > MAX_ROUNDS:
			winner = 2 # Draw / Stalemate cap
			round_num = MAX_ROUNDS
			active_unit = null
			status_label.text = Loc.tr_pair("⚖️ НІЧИЯ! Досягнуто ліміт %d раундів.", "⚖️ DRAW! Reached %d-round limit.") % MAX_ROUNDS
			# Same path as win/loss so the draw is recorded in stats, quests, Glory and replay (report N6).
			_show_end_overlay(2)
			return
	side_cast_this_round = [false, false]
	var p1_held_rune_this_round: bool = false
	for u in units:
		if u.count <= 0:
			continue
		u.acted = false
		u.waited = false
		u.defending = false
		u.overwatch_ready = false
		u.sync_defend_badge()
		u.retaliated_this_round = false
		u.morale_used_this_round = false
		u.hit_this_round = false
		if not is_first:
			u.tick_round_effects()
			if u.side == 0 and u.active_rune != "":
				p1_held_rune_this_round = true
			if u.active_rune == "mana":
				side_mana[u.side] = mini(side_max_mana[u.side], side_mana[u.side] + 10)
				u.spawn_impact_sparks(Color(0.76, 0.42, 1.0))
				_set_log(Loc.s("✨ Руна Мани: %s отримує +10 мани!") % hero_names[u.side])
			u.refresh_badges()
	if p1_held_rune_this_round:
		p1_rune_rounds += 1
	_sync_unit_runes()
	_advance_turn()


func _sync_unit_runes() -> void:
	for u in units:
		var new_rune: String = ""
		if u.count > 0:
			for oc in u.occupied_cells():
				if board.rune_hexes.has(oc):
					new_rune = str(board.rune_hexes[oc])
					break
		if u.active_rune != new_rune:
			u.active_rune = new_rune
			u.refresh_badges()
			if new_rune != "":
				var r_inf: Dictionary = ArenaScenarios.get_rune_info(new_rune)
				if not r_inf.is_empty():
					u.spawn_impact_sparks(r_inf["color"] as Color)


func _advance_turn() -> void:
	_clear_pending_attack()
	if _check_winner():
		_update_spell_buttons()
		return
	_autosave_battle()

	var unacted: Array[UnitNode] = []
	var waited: Array[UnitNode] = []
	for u in units:
		if u.count <= 0 or u.acted:
			continue
		if u.waited:
			waited.append(u)
		else:
			unacted.append(u)

	if unacted.is_empty() and waited.is_empty():
		_start_new_round(false)
		return

	unacted.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		var sa: int = a.get_effective_speed()
		var sb: int = b.get_effective_speed()
		if sa != sb:
			return sa > sb
		var ta: int = int(a.def.get("tier", 1))
		var tb: int = int(b.def.get("tier", 1))
		if ta != tb:
			return ta > tb
		return a.side < b.side
	)
	waited.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		var sa: int = a.get_effective_speed()
		var sb: int = b.get_effective_speed()
		if sa != sb:
			return sa < sb
		var ta: int = int(a.def.get("tier", 1))
		var tb: int = int(b.def.get("tier", 1))
		if ta != tb:
			return ta < tb
		return a.side < b.side
	)

	active_unit = unacted[0] if not unacted.is_empty() else waited[0]
	# In Tutorial mode, ensure the exact unit required for the current step acts first (no soft-lock on wrong unit!)
	if _tutorial_active:
		var tut_stage: String = _get_tutorial_stage()
		var pool: Array[UnitNode] = unacted if not unacted.is_empty() else waited
		if tut_stage == "move" or tut_stage == "melee":
			for cand in pool:
				if cand.side == 0 and not bool(cand.def.get("isRanged", false)):
					active_unit = cand
					break
		elif tut_stage == "ranged":
			for cand in pool:
				if cand.side == 0 and bool(cand.def.get("isRanged", false)):
					active_unit = cand
					break
		# Safety net: never trap the player on the wrong unit type during a locked tutorial step!
		if active_unit.side == 0:
			var is_ranged_u: bool = bool(active_unit.def.get("isRanged", false))
			if tut_stage == "melee" and is_ranged_u:
				active_unit.acted = true
				_advance_turn()
				return
			if tut_stage == "ranged" and not is_ranged_u:
				active_unit.acted = true
				_advance_turn()
				return
	for u in units:
		u.set_active_turn(u == active_unit)
	_update_occluders()
	pending_spell = ""
	board.aoe_preview.clear()
	board.spell_targets.clear()

	# Blinded unit skips its turn
	if active_unit.blind_turns > 0:
		active_unit.acted = true
		_set_log(Loc.s("🙈 %s осліплений і пропускає хід!") % str(active_unit.def.get("name", "")))
		_advance_turn()
		return

	if _is_human_turn() and _spell_bar_owner != active_unit.side:
		_rebuild_spell_bar(active_unit.side)

	_refresh_highlights()
	_update_spell_buttons()
	_refresh_turn_order_bar()
	if _tutorial_active:
		_refresh_tutorial_banner()

	if (active_unit.side == 1 and MatchState.mode != "hotseat") or auto_battle_enabled:
		_run_ai_turn()


func _check_winner() -> bool:
	var p1_alive: int = 0
	var p2_alive: int = 0
	for u in units:
		if u.count > 0:
			if u.side == 0:
				p1_alive += 1
			else:
				p2_alive += 1
	if p2_alive == 0:
		winner = 0
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.aoe_preview.clear()
		board.active_cell = Vector2i(-1, -1)
		board.active_tail = Vector2i(-1, -1)
		board.queue_redraw()
		status_label.text = Loc.tr_pair("🏆 ПЕРЕМОГА %s! (Раунд %d)", "🏆 VICTORY — %s! (Round %d)") % [hero_names[0], round_num]
		_show_end_overlay(0)
		return true
	if p1_alive == 0:
		winner = 1
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.aoe_preview.clear()
		board.active_cell = Vector2i(-1, -1)
		board.active_tail = Vector2i(-1, -1)
		board.queue_redraw()
		var win_txt: String = hero_names[1] if MatchState.mode == "hotseat" else Loc.s("ШІ (") + hero_names[1] + ")"
		status_label.text = Loc.tr_pair("💀 ПЕРЕМОГА %s (Раунд %d)", "💀 VICTORY: %s (Round %d)") % [win_txt, round_num]
		_show_end_overlay(1)
		return true
	return false


## Reward rows for the end screen: [label, value]; label "" = a note line.
var _end_rows: Array = []


func _show_end_overlay(win_side: int) -> void:
	BattleSave.clear()
	_end_rows.clear()
	var p1_stacks: int = 0
	var p1_units: int = 0
	var p2_stacks: int = 0
	var p2_units: int = 0
	for u in units:
		if u.count > 0:
			if u.side == 0:
				p1_stacks += 1
				p1_units += u.count
			else:
				p2_stacks += 1
				p2_units += u.count
	var is_draw: bool = win_side == 2
	if is_draw:
		end_title.text = Loc.tr_pair("⚖️ НІЧИЯ (Ліміт раундів)", "⚖️ DRAW (Round Limit)")
		end_title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.66))
	elif win_side == 0:
		SoundFX.play(self, "victory", -3.0, 0.0)
		if MatchState.mode == "tutorial":
			MatchState.mark_tutorial_completed()
			end_title.text = Loc.tr_pair("🎓 НАВЧАННЯ ПРОЙДЕНО!", "🎓 TUTORIAL COMPLETE!")
		else:
			end_title.text = Loc.tr_pair("🏆 ПЕРЕМОГА — %s!", "🏆 VICTORY — %s!") % hero_names[0]
		end_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	else:
		var lbl: String = hero_names[1] if MatchState.mode == "hotseat" else Loc.s("ШІ (") + hero_names[1] + ")"
		end_title.text = Loc.tr_pair("💀 ПОРАЗКА — %s", "💀 DEFEAT — %s") % lbl
		end_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45))
	var elapsed_sec: int = maxi(1, int((Time.get_ticks_msec() - battle_start_msec) / 1000))
	var mins: int = int(elapsed_sec / 60)
	var secs: int = elapsed_sec % 60
	var dur_str: String = ("%d:%02d" % [mins, secs]) if mins > 0 else (Loc.s("%dс") % secs)

	var mvp_name: String = "—"
	var mvp_dmg: int = 0
	var mvp_kills: int = 0
	for k in unit_damage_map.keys():
		var rec: Dictionary = unit_damage_map[k]
		if str(rec["name"]).begins_with("🔮 "):
			continue # MVP is a stack; hero spell damage still counts in side totals
		if int(rec["dmg"]) > mvp_dmg:
			mvp_dmg = int(rec["dmg"])
			mvp_kills = int(rec["kills"])
			var tag_s: String = "🟡" if int(rec["side"]) == 0 else "🔴"
			mvp_name = "%s %s" % [tag_s, str(rec["name"])]
	var mvp_line: String = (Loc.s("🏅 MVP бою: %s (%d ур., %d вбито)") % [mvp_name, mvp_dmg, mvp_kills]) if mvp_dmg > 0 else Loc.s("🏅 MVP бою: —")

	var replay_path: String = _save_replay_file()
	var reward_block: String = ""
	if MatchState.mode == "run":
		reward_block += _apply_run_result(win_side == 0)
	if MatchState.mode != "tutorial" and MatchState.mode != "hotseat" and not MatchState.is_automated_test_runner(get_tree()):
		var p1_hid: String = str(side_stats[0].get("hero_id", ""))
		PlayerStats.record_match(win_side == 0, p1_hid, is_draw)
		var telem: Dictionary = {
			"spells_cast": p1_spells_cast,
			"melee_hits": p1_melee_hits,
			"ranged_hits": p1_ranged_hits,
			"rune_rounds": p1_rune_rounds
		}
		var rew: Dictionary = ProgressionSystem.record_battle_result(
			win_side == 0, p1_hid, round_num, p1_stacks, telem, MatchState.daily_challenge
		)
		Telemetry.track(self, "battle_finish", {
			"mode": MatchState.mode,
			"won": win_side == 0,
			"rounds": round_num,
			"hero": p1_hid
		})
		_last_end_rew = rew
		_last_end_hero_id = p1_hid
		var lvl_up_s: String = (Loc.s("  ⬆️ РІВЕНЬ СЛАВИ %d!") % int(rew["new_glory_lvl"])) if int(rew["new_glory_lvl"]) > int(rew["prev_glory_lvl"]) else ""
		var m_up_s: String = (Loc.s("  👑 МАЙСТЕРНІСТЬ Рв.%d!") % int(rew["new_mastery_lvl"])) if int(rew["new_mastery_lvl"]) > int(rew["prev_mastery_lvl"]) else ""
		reward_block += Loc.s("\n🏅 Шлях слави: +%d Слави%s  •  Досвід героя: +%d XP%s") % [
			int(rew["glory_gain"]), lvl_up_s, int(rew["hero_xp_gain"]), m_up_s
		]
		var opened_now: Array = []
		for lv in range(int(rew["prev_glory_lvl"]) + 1, int(rew["new_glory_lvl"]) + 1):
			opened_now.append_array(ProgressionSystem.unlocks_at_level(lv, loader))
		if not opened_now.is_empty():
			reward_block += Loc.s("\n🔓 Відкрито: ") + ", ".join(opened_now)
			_end_rows.append([Loc.s("🔓 Відкрито"), ", ".join(opened_now)])
		for q_v in (rew.get("completed_quests", []) as Array):
			_end_rows.append([Loc.s("✅ Завдання"), str(q_v)])
		var cq: Array = rew.get("completed_quests", [])
		if not cq.is_empty():
			reward_block += Loc.s("\n✅ Завдання: ") + ", ".join(cq)
		if bool(rew.get("is_daily", false)):
			var d_score: int = int(rew.get("daily_score", 0))
			_last_daily_share_text = ProgressionSystem.format_daily_share_text(
				MatchState.daily_challenge, win_side == 0, d_score, round_num, p1_stacks
			)
			reward_block += Loc.s("\n📅 Денний виклик — Очки: %d") % d_score
			_end_rows.append([Loc.s("Денний виклик"), Loc.s("%d очок") % d_score])

	end_stats.text = Loc.s("⏱️ Час: %s  •  Раундів: %d  •  🔮 Заклять: %d  •  🎲 Seed: #%d\n%s\n⚔️ Шкода: %d vs %d  •  💚 Зцілення: %d vs %d\n☠️ Знищено стеків: %d vs %d\n%s: %s (%s)  |  %s: %s (%s)%s\n💾 Повтор збережено: %s") % [
		dur_str, round_num, spells_cast_count, current_match_seed,
		mvp_line,
		side_damage_dealt[0], side_damage_dealt[1],
		side_healing_done[0], side_healing_done[1],
		side_stacks_killed[0], side_stacks_killed[1],
		hero_names[0], _plural_ua(p1_stacks, Loc.s("стек"), Loc.s("стеки"), Loc.s("стеків")), _plural_ua(p1_units, Loc.s("боєць"), Loc.s("бійці"), Loc.s("бійців")),
		hero_names[1], _plural_ua(p2_stacks, Loc.s("стек"), Loc.s("стеки"), Loc.s("стеків")), _plural_ua(p2_units, Loc.s("боєць"), Loc.s("бійці"), Loc.s("бійців")),
		reward_block,
		replay_path.get_file()
	]
	auto_battle_enabled = false
	_refresh_auto_button()
	turn_order_bg.visible = false
	spell_bar.visible = false
	$HUD/MiniLogBg.visible = false
	btn_copy_build.visible = (_last_daily_share_text != "")
	btn_copy_build.text = Loc.s("📅 Скопіювати результат Денного виклику")
	btn_new_draft.visible = (MatchState.mode != "tutorial")
	var is_run: bool = MatchState.mode == "run"
	btn_new_draft.text = Loc.tr_pair("🗺️ До мапи Походу", "🗺️ To Run Map") if is_run else Loc.t("battle_new_draft")
	btn_rematch.visible = not is_run # no retries inside a run: losses must matter
	if is_run:
		btn_copy_build.visible = false
	_build_end_sheet(win_side, dur_str, mvp_name, mvp_dmg, mvp_kills, p1_stacks, p1_units, p2_stacks, p2_units, replay_path.get_file())
	if UIFx.enabled(get_tree()):
		# Let the last blow and the fall finish before the results come up.
		end_overlay.visible = false
		await get_tree().create_timer(0.6).timeout
		if not is_inside_tree():
			return
	UIFx.show_overlay(end_overlay)
	_play_end_xp_bar_anims()
	var sheet_node: Node = end_title.get_parent().get_node_or_null("EndSheet")
	if sheet_node != null:
		UIFx.stagger_in(sheet_node.get_children(), 0.08)
	if MatchState.mode == "tutorial" and win_side == 0 and not MatchState.is_automated_test_runner(get_tree()):
		_auto_return_to_menu_after_tutorial()


## "3 стеки", "5 стеків", "21 стек": Ukrainian plural for counts.
static func _plural_ua(n: int, one: String, few: String, many: String) -> String:
	var n100: int = absi(n) % 100
	var n10: int = absi(n) % 10
	var word: String = many
	if Loc.is_en():
		word = one if absi(n) == 1 else many
	elif n10 == 1 and n100 != 11:
		word = one
	elif n10 >= 2 and n10 <= 4 and (n100 < 12 or n100 > 14):
		word = few
	return "%d %s" % [n, word]


func _auto_return_to_menu_after_tutorial() -> void:
	await get_tree().create_timer(3.2).timeout
	if is_inside_tree() and end_overlay.visible and MatchState.mode == "tutorial" and winner == 0:
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")


func _play_tutorial_intro_banner() -> void:
	var veil: ColorRect = ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.02, 0.03, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	$HUD.add_child(veil)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 225)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.060, 0.048, 0.96)
	sb.border_color = Color(0.96, 0.78, 0.30, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	sb.shadow_size = 24
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var top_tag: Label = Label.new()
	top_tag.text = "✦   F A T E H E X   ✦"
	top_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_tag.add_theme_font_size_override("font_size", 16)
	top_tag.add_theme_color_override("font_color", Color(0.92, 0.76, 0.34, 0.95))
	top_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	top_tag.add_theme_constant_override("outline_size", 4)
	top_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top_tag)

	var big_title: Label = Label.new()
	big_title.text = Loc.s("⚔️  НАВЧАННЯ  ⚔️")
	big_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_title.add_theme_font_size_override("font_size", 54)
	big_title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.48, 1.0))
	big_title.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 1.0))
	big_title.add_theme_constant_override("outline_size", 7)
	big_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(big_title)

	var line_lbl: Label = Label.new()
	line_lbl.text = "━━━━━━━━━━  ❖  ━━━━━━━━━━"
	line_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_lbl.add_theme_font_size_override("font_size", 14)
	line_lbl.add_theme_color_override("font_color", Color(0.88, 0.70, 0.30, 0.92))
	line_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = Loc.s("6 швидких кроків — і ти готовий до дуелі!")
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 17)
	sub_lbl.add_theme_color_override("font_color", Color(0.94, 0.91, 0.82, 0.96))
	sub_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	sub_lbl.add_theme_constant_override("outline_size", 4)
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sub_lbl)

	card.pivot_offset = Vector2(300, 112)
	card.scale = Vector2(0.86, 0.86)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(veil, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.35)
	tw.chain().tween_property(veil, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(veil.queue_free)


func _update_spell_buttons() -> void:
	var s: int = active_unit.side if _is_human_turn() else 0
	var cur_mana: int = side_mana[s]
	var cur_max: int = side_max_mana[s]
	var casted: bool = side_cast_this_round[s]
	mana_label.text = Loc.tr_pair("💧 Мана: %d/%d %s", "💧 Mana: %d/%d %s") % [cur_mana, cur_max, Loc.tr_pair("• Каст: ❌", "• Cast: ❌") if casted else Loc.tr_pair("• Каст: ✅", "• Cast: ✅")]
	var can_cast: bool = (not is_busy) and winner == -1 and _is_human_turn() and not casted
	for sid_v in _spell_buttons.keys():
		var sid: String = str(sid_v)
		var btn: Button = _spell_buttons[sid] as Button
		var sp: Dictionary = loader.get_spell(sid)
		var cost: int = int(sp.get("mana", 10))
		btn.disabled = (not can_cast) or (cur_mana < cost)


func _select_spell(spell_id: String) -> void:
	if is_busy or winner != -1 or not _is_human_turn():
		return
	if not _is_tutorial_action_allowed("spell"):
		return
	var s: int = active_unit.side
	if side_cast_this_round[s]:
		return
	var sp: Dictionary = loader.get_spell(spell_id)
	if sp.is_empty():
		return
	var cost: int = int(sp.get("mana", 10))
	if side_mana[s] < cost:
		_set_log(Loc.s("⚠️ Недостатньо мани для %s!") % str(sp.get("name", spell_id)))
		return

	_clear_pending_attack()
	var target_mode: String = str(sp.get("target", "enemy"))
	# Instant-cast global / mass spells execute immediately
	if target_mode == "all_allies" or target_mode == "all_enemies" or target_mode == "all_units":
		pending_spell = spell_id
		await _cast_pending_spell(active_unit.cell)
		return

	if pending_spell == spell_id:
		pending_spell = ""
		board.aoe_preview.clear()
		_refresh_highlights()
		_set_log(Loc.s("Каст скасовано."))
		return

	pending_spell = spell_id
	board.reachable.clear()
	board.attackable.clear()
	board.spell_targets.clear()
	var sp_type: String = str(sp.get("type", "damage"))
	if target_mode == "enemy":
		for u in units:
			if u.count > 0 and u.side != s:
				for oc in u.occupied_cells():
					board.spell_targets[oc] = true
	elif target_mode == "ally":
		for u in units:
			if u.side == s and (u.count > 0 or sp_type == "resurrect"):
				for oc in u.occupied_cells():
					board.spell_targets[oc] = true
	elif target_mode == "empty_hex":
		for r in range(HexMath.ROWS):
			for c in range(HexMath.COLS):
				var hc: Vector2i = Vector2i(c, r)
				if not board.obstacles.has(hc) and _get_unit_at(hc) == null:
					board.spell_targets[hc] = true
	board.queue_redraw()
	confirm_label.text = Loc.s("%s %s (%d мани): обери підсвічену ціль!") % [str(sp.get("icon", "🔮")), str(sp.get("name", "")), cost]
	btn_cancel_attack.text = Loc.tr_pair("✕ Скасувати", "✕ Cancel")
	btn_cancel_attack.visible = true
	confirm_bar.visible = true
	_set_log(Loc.s("%s %s (%d мани): %s") % [str(sp.get("icon", "🔮")), str(sp.get("name", "")), cost, str(sp.get("desc", Loc.s("Оберіть ціль")))])


func _get_blocked_cells(exclude: UnitNode) -> Dictionary:
	var blocked: Dictionary = board.obstacles.duplicate()
	for u in units:
		if u.count > 0 and u != exclude:
			for oc in u.occupied_cells():
				blocked[oc] = true
	return blocked


## Hex distance between two units (closest hexes; big units cover 2 hexes).
func _unit_gap(a: UnitNode, b: UnitNode) -> int:
	return HexMath.cells_distance(a.occupied_cells(), b.occupied_cells())


func _is_enemy_adjacent(u: UnitNode) -> bool:
	for other in units:
		if other.count > 0 and other.side != u.side and _unit_gap(u, other) == 1:
			return true
	return false


func _can_shoot(u: UnitNode) -> bool:
	return bool(u.def.get("isRanged", false)) and u.ammo > 0 and not _is_enemy_adjacent(u)


func _refresh_highlights() -> void:
	if active_unit == null:
		return
	board.active_cell = active_unit.cell
	var speed: int = active_unit.get_effective_speed()
	var is_flying: bool = bool(active_unit.def.get("isFlying", false))
	board.active_tail = active_unit.cell + HexMath.tail_offset(active_unit.size, active_unit.side) if active_unit.is_big() else Vector2i(-1, -1)
	board.move_tail = HexMath.tail_offset(active_unit.size, active_unit.side)
	board.reachable = HexMath.get_reachable_hexes(active_unit.cell, speed, is_flying, _get_blocked_cells(active_unit), board.move_tail, ArenaScenarios.stop_cells(board.hazards))
	board.attackable.clear()

	var can_ranged: bool = _can_shoot(active_unit)
	for u in units:
		if u.count <= 0 or u.side == active_unit.side:
			continue
		var mode: String = ""
		var gap: int = _unit_gap(active_unit, u)
		if can_ranged and gap > 1:
			mode = "ranged"
		elif gap == 1:
			mode = "melee"
		elif not HexMath.melee_slots(active_unit.cell, active_unit.size, active_unit.side, u.occupied_cells(), board.reachable).is_empty():
			mode = "melee"
		if mode != "":
			# Every hex of the target is clickable (big units have 2)
			for oc in u.occupied_cells():
				board.attackable[oc] = mode

	board.queue_redraw()
	var owner_txt: String = Loc.tr_pair("🟡 ХІД Г1", "🟡 P1 TURN") if active_unit.side == 0 else (Loc.tr_pair("🔴 ХІД Г2", "🔴 P2 TURN") if MatchState.mode == "hotseat" else Loc.tr_pair("🔴 ХІД ШІ...", "🔴 AI TURN..."))
	status_label.text = Loc.tr_pair("Раунд %d | %s: %s (×%d) • HP %d/%d • Швидкість %d", "Round %d | %s: %s (×%d) • HP %d/%d • Speed %d") % [
		round_num,
		owner_txt,
		str(active_unit.def.get("name", "")),
		active_unit.count,
		active_unit.top_hp,
		int(active_unit.def.get("hp", 10)),
		speed
	]


func _compute_round_turn_order() -> Array[UnitNode]:
	var unacted: Array[UnitNode] = []
	var waited: Array[UnitNode] = []
	for u in units:
		if u.count <= 0 or u.acted:
			continue
		if u.waited:
			waited.append(u)
		else:
			unacted.append(u)
	unacted.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		var sa: int = a.get_effective_speed()
		var sb: int = b.get_effective_speed()
		if sa != sb:
			return sa > sb
		var ta: int = int(a.def.get("tier", 1))
		var tb: int = int(b.def.get("tier", 1))
		if ta != tb:
			return ta > tb
		return a.side < b.side
	)
	waited.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		var sa: int = a.get_effective_speed()
		var sb: int = b.get_effective_speed()
		if sa != sb:
			return sa < sb
		var ta: int = int(a.def.get("tier", 1))
		var tb: int = int(b.def.get("tier", 1))
		if ta != tb:
			return ta < tb
		return a.side < b.side
	)
	var ordered: Array[UnitNode] = []
	ordered.append_array(unacted)
	ordered.append_array(waited)
	return ordered


func _refresh_turn_order_bar() -> void:
	if turn_order_bg == null or turn_order_bar == null:
		return
	for c in turn_order_bar.get_children():
		turn_order_bar.remove_child(c)
		c.queue_free()
	if is_deploying or winner != -1 or _tutorial_active:
		turn_order_bg.visible = false
		return
	var ordered: Array[UnitNode] = _compute_round_turn_order()
	if ordered.is_empty():
		turn_order_bg.visible = false
		return
	var max_slots: int = mini(6, ordered.size())
	for i in range(max_slots):
		var u: UnitNode = ordered[i]
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(48, 48)
		slot.clip_contents = true
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		var is_cur: bool = (u == active_unit)
		sb.bg_color = Color(0.16, 0.12, 0.05, 0.96) if is_cur else (Color(0.10, 0.09, 0.06, 0.90) if u.side == 0 else Color(0.14, 0.06, 0.06, 0.90))
		sb.border_color = Color(1.0, 0.90, 0.34, 1.0) if is_cur else (Color(0.84, 0.66, 0.24, 0.90) if u.side == 0 else Color(0.88, 0.28, 0.24, 0.90))
		sb.set_border_width_all(3 if is_cur else 2)
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(2)
		slot.add_theme_stylebox_override("panel", sb)

		var box: Control = Control.new()
		box.custom_minimum_size = Vector2(42, 42)
		box.clip_contents = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(box)

		var p_path: String = "res://assets/units/%s_idle.png" % u.art_id
		if not ResourceLoader.exists(p_path):
			p_path = "res://assets/units/%s.png" % u.art_id
		if ResourceLoader.exists(p_path):
			var tr: TextureRect = TextureRect.new()
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(40, 40)
			tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tr.texture = load(p_path) as Texture2D
			tr.flip_h = (u.side == 1)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(tr)

		var cnt_lbl: Label = Label.new()
		cnt_lbl.text = str(u.count)
		cnt_lbl.position = Vector2(16, 25)
		cnt_lbl.size = Vector2(26, 17)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt_lbl.add_theme_font_size_override("font_size", 11)
		cnt_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.65) if u.side == 0 else Color(1.0, 0.72, 0.70))
		cnt_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		cnt_lbl.add_theme_constant_override("outline_size", 3)
		box.add_child(cnt_lbl)

		if is_cur:
			var now_lbl: Label = Label.new()
			now_lbl.text = "▶"
			now_lbl.position = Vector2(2, 0)
			now_lbl.size = Vector2(16, 16)
			now_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			now_lbl.add_theme_font_size_override("font_size", 10)
			now_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.34))
			now_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			now_lbl.add_theme_constant_override("outline_size", 2)
			box.add_child(now_lbl)

		turn_order_bar.add_child(slot)
	var fit_w: float = float(max_slots * 48 + maxi(0, max_slots - 1) * 6 + 18)
	turn_order_bg.offset_left = -14.0 - fit_w
	turn_order_bg.offset_right = -14.0
	turn_order_bg.visible = true


func _record_combat_damage(attacker_side: int, source_name: String, dmg: int, killed: int, destroyed_stack: bool) -> void:
	if attacker_side < 0 or attacker_side > 1 or dmg <= 0:
		return
	side_damage_dealt[attacker_side] += dmg
	if destroyed_stack:
		side_stacks_killed[attacker_side] += 1
		_animate_hero_reaction(attacker_side, true)
		_animate_hero_reaction(1 - attacker_side, false)
	var key: String = "%d|%s" % [attacker_side, source_name]
	if not unit_damage_map.has(key):
		unit_damage_map[key] = { "name": source_name, "side": attacker_side, "dmg": 0, "kills": 0 }
	var rec: Dictionary = unit_damage_map[key]
	rec["dmg"] = int(rec["dmg"]) + dmg
	rec["kills"] = int(rec["kills"]) + killed


func _set_turn_order_overlay(show: bool) -> void:
	_tab_order_shown = show
	if not show:
		for u in units:
			u.set_turn_order_badge(0)
		if pending_spell == "":
			confirm_bar.visible = false
		return
	var ordered: Array[UnitNode] = _compute_round_turn_order()
	var idx_map: Dictionary = {}
	var names: Array[String] = []
	for i in range(ordered.size()):
		var u: UnitNode = ordered[i]
		idx_map[u] = i + 1
		if i < 6:
			var tag: String = "🟡" if u.side == 0 else "🔴"
			names.append("%d.%s%s" % [i + 1, tag, str(u.def.get("name", ""))])
	for u in units:
		u.set_turn_order_badge(int(idx_map.get(u, 0)))
	if not names.is_empty():
		confirm_label.text = Loc.s("📋 Черга раунду %d: %s") % [round_num, " → ".join(names)]
		confirm_bar.visible = true


func _update_threat_cells(target_enemy: UnitNode, all_enemies: bool = false) -> void:
	board.threat_cells.clear()
	if is_deploying or winner != -1:
		board.queue_redraw()
		return
	var my_side: int = active_unit.side if active_unit != null else 0
	var sources: Array[UnitNode] = []
	if target_enemy != null and target_enemy.count > 0 and target_enemy.side != my_side:
		sources.append(target_enemy)
	elif all_enemies:
		for u in units:
			if u.count > 0 and u.side != my_side:
				sources.append(u)
	for en in sources:
		var spd: int = en.get_effective_speed()
		var fly: bool = bool(en.def.get("isFlying", false))
		var reach: Dictionary = HexMath.get_reachable_hexes(en.cell, spd, fly, _get_blocked_cells(en), HexMath.tail_offset(en.size, en.side), ArenaScenarios.stop_cells(board.hazards))
		for rc_v in reach.keys():
			for fc in HexMath.footprint(rc_v as Vector2i, en.size, en.side):
				board.threat_cells[fc] = true
		for oc in en.occupied_cells():
			for n_c in HexMath.get_neighbors(oc):
				if not board.obstacles.has(n_c) and not en.occupies(n_c):
					board.threat_cells[n_c] = true
	board.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# HoMM3 Keyboard Hotkeys: W (Wait), D (Defend), Esc (Cancel/Stop Auto), Space/Enter (Start), 1-4 (Spells), Tab (Turn Order), Shift (Threat Range)
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.keycode == KEY_TAB and not ke.echo:
			_set_turn_order_overlay(ke.pressed)
			get_viewport().set_input_as_handled()
			return
		if ke.keycode == KEY_SHIFT and not ke.echo:
			_shift_threat_held = ke.pressed
			if _shift_threat_held:
				var hov_en: UnitNode = _get_unit_at(board.hover_cell)
				_update_threat_cells(hov_en if (hov_en != null and active_unit != null and hov_en.side != active_unit.side) else null, true)
			else:
				board.threat_cells.clear()
				board.queue_redraw()
			return
		if ke.pressed and not ke.echo:
			match ke.keycode:
				KEY_W:
					_on_wait_pressed()
					return
				KEY_D:
					_on_defend_pressed()
					return
				KEY_ESCAPE:
					_handle_back(false)
					return
				KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
					if is_deploying:
						_on_start_battle_pressed()
					return
				KEY_1, KEY_2, KEY_3, KEY_4:
					if not is_deploying and _is_human_turn():
						var idx: int = int(ke.keycode) - int(KEY_1)
						var ids: Array = side_spell_ids[active_unit.side]
						if idx >= 0 and idx < ids.size():
							_select_spell(str(ids[idx]))
					return

	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			_touch_points[te.index] = te.position
			_touch_dragged = false
			if _touch_points.size() == 1:
				_long_press_active = true
				_long_press_timer = 0.0
				_long_press_pos = te.position
			else:
				_long_press_active = false
				_hide_inspector()
			if _touch_points.size() == 2:
				var keys: Array = _touch_points.keys()
				var p0: Vector2 = _touch_points[keys[0]]
				var p1: Vector2 = _touch_points[keys[1]]
				_pinch_start_dist = p0.distance_to(p1)
				_pinch_start_zoom = camera.zoom
		else:
			_touch_points.erase(te.index)
			_long_press_active = false
			var was_insp: bool = inspector_card.visible
			if was_insp:
				_hide_inspector()
			elif _touch_points.is_empty() and not _touch_dragged:
				# Clean tap-on-release for touchscreens (never triggers on drag or long-press!)
				var world_p: Vector2 = get_canvas_transform().affine_inverse() * te.position
				_handle_board_click_at_world(world_p)
			if _touch_points.size() < 2:
				_pinch_start_dist = 0.0
		return

	if event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		_touch_points[de.index] = de.position
		if _touch_points.size() == 2:
			var keys: Array = _touch_points.keys()
			var p0: Vector2 = _touch_points[keys[0]]
			var p1: Vector2 = _touch_points[keys[1]]
			var cur_dist: float = p0.distance_to(p1)
			if _pinch_start_dist > 10.0:
				camera.zoom = (_pinch_start_zoom * (cur_dist / _pinch_start_dist)).clamp(Vector2(0.85, 0.85), Vector2(2.1, 2.1))
				_clamp_camera()
			_touch_dragged = true
		elif _touch_points.size() == 1 and de.relative.length() > 3.5:
			_long_press_active = false
			_hide_inspector()
			# If aiming an AoE spell on touch, sliding 1 finger moves the 7-hex blast preview live!
			if pending_spell != "":
				var sp_drag: Dictionary = loader.get_spell(pending_spell)
				if str(sp_drag.get("target", "")) == "hex_aoe":
					var drag_world: Vector2 = get_canvas_transform().affine_inverse() * de.position
					var drag_cell: Vector2i = HexMath.iso_to_hex(board.to_local(drag_world), board.hex_radius)
					if HexMath.in_bounds(drag_cell) and drag_cell != _pending_aoe_cell:
						_preview_touch_aoe(drag_cell)
					_touch_dragged = true
					return
			# Only pan the camera when zoomed in (> 1.06x); at default zoom the full arena stays rock-steady.
			if camera.zoom.x > 1.06:
				camera.position -= de.relative / camera.zoom
				_clamp_camera()
				_touch_dragged = true
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_step(1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_step(0.91)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			# Classic HoMM3: Hold RMB on any unit to inspect full stats, release to close!
			if mb.pressed:
				_show_inspector_at_screen_pos(mb.position)
			else:
				_hide_inspector()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
			_pan_start_mouse = mb.position
			_pan_start_cam = camera.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			# Ignore synthesized mouse events from touchscreens (handled cleanly on touch release)
			if mb.device == -1 and OS.has_feature("mobile"):
				return
			if _touch_dragged:
				_touch_dragged = false
				return
			_handle_board_click()

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if touch_aim_mode and not _pending_attack.is_empty():
			return # touch aiming owns the arrows and the confirm bar
		if _panning:
			var delta_m: Vector2 = (mm.position - _pan_start_mouse) / camera.zoom
			camera.position = _pan_start_cam - delta_m
			_clamp_camera()
		else:
			var local_pos: Vector2 = board.to_local(get_global_mouse_position())
			var h: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
			var cell_changed: bool = (h != board.hover_cell)
			var is_hovering_melee_enemy: bool = (
				not is_busy and winner == -1 and _is_human_turn() and pending_spell == ""
				and HexMath.in_bounds(h) and board.attackable.has(h) and str(board.attackable[h]) == "melee"
			)
			if cell_changed or is_hovering_melee_enemy:
				board.hover_cell = h
				var hov_u: UnitNode = _get_unit_at(h)
				if cell_changed:
					for u in units:
						u.set_hovered(u == hov_u)
					_update_occluders(hov_u)
				board.aoe_preview.clear()
				board.clear_hover_arrows()
				board.hover_tail = Vector2i(-1, -1)
				if pending_spell == "" and not _tab_order_shown:
					var hov_hero: int = _get_flank_hero_side_at_world(get_global_mouse_position())
					if hov_hero != -1:
						confirm_label.text = Loc.s("👑 %s — клікни (або ПКМ), щоб відкрити картку героя") % hero_names[hov_hero]
						confirm_bar.visible = true
					else:
						confirm_bar.visible = false

				if pending_spell != "" and HexMath.in_bounds(h):
					var sp: Dictionary = loader.get_spell(pending_spell)
					if str(sp.get("target", "")) == "hex_aoe":
						board.aoe_preview[h] = true
						for n in HexMath.get_neighbors(h):
							board.aoe_preview[n] = true
					if hov_u != null:
						confirm_label.text = Loc.s("%s %s → Ціль: %s (×%d)") % [str(sp.get("icon", "🔮")), str(sp.get("name", "")), str(hov_u.def.get("name", "")), hov_u.count]
						confirm_bar.visible = true
				elif not is_busy and winner == -1 and _is_human_turn() and HexMath.in_bounds(h):
					var hovered_enemy: UnitNode = _get_unit_at(h)
					if hovered_enemy != null and hovered_enemy.side != active_unit.side and board.attackable.has(h):
						var atk_mode: String = str(board.attackable[h])
						var is_ranged: bool = (atk_mode == "ranged")
						var move_cell: Vector2i = _find_melee_approach_cell(active_unit.cell, h, is_ranged, local_pos)
						if not is_ranged and move_cell != active_unit.cell:
							board.path_preview = HexMath.reconstruct_path(active_unit.cell, move_cell, board.reachable)
						board.attack_arrow_from = move_cell
						board.attack_arrow_to = h
						board.attack_arrow_ranged = is_ranged
						_update_attack_tactical_preview(active_unit, hovered_enemy, move_cell, is_ranged)
						var est: Dictionary = CombatRules.estimate_attack(active_unit.to_rule_state(), _cover_state(hovered_enemy), is_ranged)
						var mode_lbl: String = (Loc.s("🏹 Постріл (50% дальн.)") if bool(est.get("is_half_range", false)) else Loc.s("🏹 Постріл (100%)")) if is_ranged else (Loc.s("⚔️ Удар впритул") if move_cell == active_unit.cell else Loc.s("⚔️ Ближня атака"))
						var ret_s: String = Loc.s(" • ↩️ Буде відповідь!") if bool(est.get("retaliates", false)) else Loc.s(" • ✅ Без відповіді")
						if is_ranged and _in_forest(hovered_enemy):
							ret_s += Loc.s(" • 🌲 ліс: -%d%%") % int(round(ArenaScenarios.FOREST_COVER_PCT * 100.0))
						confirm_label.text = Loc.s("%s → %s: %d–%d ур. (☠ %d–%d)%s") % [
							mode_lbl, str(hovered_enemy.def.get("name", "")),
							int(est["min_dmg"]), int(est["max_dmg"]),
							int(est["min_kills"]), int(est["max_kills"]),
							ret_s
						]
						confirm_bar.visible = true
					elif hovered_enemy != null and hovered_enemy.side != active_unit.side:
						# Show enemy movement/threat range automatically when hovering an out-of-reach enemy!
						_update_threat_cells(hovered_enemy, false)
					elif hovered_enemy == null and board.reachable.has(h):
						if not _shift_threat_held:
							board.threat_cells.clear()
						board.path_preview = HexMath.reconstruct_path(active_unit.cell, h, board.reachable)
						if active_unit.is_big():
							board.hover_tail = h + board.move_tail
						if board.rune_hexes.has(h):
							var r_inf: Dictionary = ArenaScenarios.get_rune_info(str(board.rune_hexes[h]))
							if not r_inf.is_empty():
								confirm_label.text = "%s: %s" % [str(r_inf["name"]), str(r_inf["desc"])]
								confirm_bar.visible = true
						else:
							for fc in HexMath.footprint(h, active_unit.size, active_unit.side):
								if board.hazards.has(fc):
									var hz_inf: Dictionary = ArenaScenarios.get_hazard_info(str(board.hazards[fc]))
									if not hz_inf.is_empty():
										confirm_label.text = "%s: %s" % [str(hz_inf["name"]), str(hz_inf["desc"])]
										confirm_bar.visible = true
									break
					elif hovered_enemy == null and board.terrain.has(h):
						var t_inf: Dictionary = ArenaScenarios.get_terrain_info(str(board.terrain[h]))
						if not t_inf.is_empty():
							confirm_label.text = "%s: %s" % [str(t_inf["name"]), str(t_inf["desc"])]
							confirm_bar.visible = true

				board.queue_redraw()


## HoMM3-style directional melee approach:
## - If ALREADY adjacent: clicking anywhere near center strikes in place; aiming near an outer edge toward another reachable neighbor lets you flank!
## - If approaching from afar: compares direction angle from enemy center to cursor so you can smoothly pick ANY reachable hex (including behind!) without sliding off the enemy hex.
func _find_melee_approach_cell(from_cell: Vector2i, target_cell: Vector2i, is_ranged: bool, mouse_local_pos: Vector2 = Vector2.INF) -> Vector2i:
	if is_ranged or active_unit == null:
		return from_cell
	var target_u: UnitNode = _get_unit_at(target_cell)
	var target_cells: Array[Vector2i] = target_u.occupied_cells() if target_u != null else [target_cell]
	var a_size: int = active_unit.size
	var a_side: int = active_unit.side
	var is_adj: bool = HexMath.cells_distance(HexMath.footprint(from_cell, a_size, a_side), target_cells) == 1
	# Head positions from which our footprint touches the target (current spot first when already adjacent)
	var candidates: Array[Vector2i] = HexMath.melee_slots(from_cell, a_size, a_side, target_cells, board.reachable)
	if candidates.is_empty():
		return from_cell
	if mouse_local_pos != Vector2.INF:
		var t_pos: Vector2 = target_u.position if target_u != null else HexMath.hex_to_iso(target_cell, board.hex_radius)
		var m_vec: Vector2 = mouse_local_pos - t_pos
		# If already adjacent and cursor is inside central 58% of enemy hex -> always strike directly in place!
		if is_adj and m_vec.length() < board.hex_radius * 0.58:
			return from_cell
		if m_vec.length_squared() > 9.0:
			var m_dir: Vector2 = m_vec.normalized()
			var best_angle_cell: Vector2i = candidates[0]
			var best_dot: float = -2.0
			for cand in candidates:
				# Direction from the target to the hex of our footprint that would touch it
				var touch: Vector2i = cand
				for fc in HexMath.footprint(cand, a_size, a_side):
					if HexMath.cells_distance([fc], target_cells) == 1:
						touch = fc
						break
				var c_dir: Vector2 = (HexMath.hex_to_iso(touch, board.hex_radius) - t_pos).normalized()
				var dot_v: float = m_dir.dot(c_dir)
				if dot_v > best_dot:
					best_dot = dot_v
					best_angle_cell = cand
			return best_angle_cell
	if is_adj:
		return from_cell
	var best_cell: Vector2i = candidates[0]
	var best_d: int = 999
	for cand in candidates:
		var node_info: Dictionary = board.reachable[cand]
		var d_val: int = int(node_info["dist"])
		if d_val < best_d:
			best_d = d_val
			best_cell = cand
	return best_cell


func _handle_board_click() -> void:
	await _handle_board_click_at_world(get_global_mouse_position())


func _handle_board_click_at_world(world_pos: Vector2) -> void:
	var h_side: int = _get_flank_hero_side_at_world(world_pos)
	if h_side != -1:
		if inspector_card.visible:
			_hide_inspector()
		else:
			_show_hero_inspector(h_side)
		return
	if inspector_card.visible:
		_hide_inspector()
	if is_deploying:
		_handle_deploy_click_at_world(world_pos)
		return
	if is_busy or winner != -1 or not _is_human_turn():
		return

	var local_pos: Vector2 = board.to_local(world_pos)
	var cell: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
	if not HexMath.in_bounds(cell):
		return

	if pending_spell != "":
		var sp_tap: Dictionary = loader.get_spell(pending_spell)
		if touch_aim_mode and str(sp_tap.get("target", "")) == "hex_aoe":
			if cell == _pending_aoe_cell:
				_pending_aoe_cell = Vector2i(-1, -1)
				btn_confirm_attack.visible = false
				btn_confirm_attack.text = Loc.t("battle_attack_confirm")
				await _cast_pending_spell(cell)
			else:
				_preview_touch_aoe(cell)
			return
		_pending_aoe_cell = Vector2i(-1, -1)
		btn_confirm_attack.visible = false
		btn_confirm_attack.text = Loc.t("battle_attack_confirm")
		await _cast_pending_spell(cell)
		return

	var clicked_enemy: UnitNode = _get_unit_at(cell)
	if touch_aim_mode and not _pending_attack.is_empty():
		if await _handle_touch_aim_tap(cell, clicked_enemy):
			return
	if clicked_enemy != null and clicked_enemy.side != active_unit.side and board.attackable.has(cell):
		var atk_mode: String = str(board.attackable[cell])
		var is_ranged: bool = (atk_mode == "ranged")
		if not _is_tutorial_action_allowed("ranged" if is_ranged else "melee"):
			return
		var move_cell: Vector2i = _find_melee_approach_cell(active_unit.cell, cell, is_ranged, local_pos)
		if touch_aim_mode and not is_ranged:
			var slots: Array[Vector2i] = HexMath.melee_slots(active_unit.cell, active_unit.size, active_unit.side, clicked_enemy.occupied_cells(), board.reachable)
			if slots.size() > 1:
				_begin_touch_aim(clicked_enemy, slots, move_cell)
				return
		_clear_pending_attack()
		board.queue_redraw()
		await _execute_attack(active_unit, clicked_enemy, move_cell, is_ranged)
		return

	if clicked_enemy == null and board.reachable.has(cell):
		# Allow moving closer during melee step if no enemy is in melee reach yet
		var tut_st: String = _get_tutorial_stage()
		if _tutorial_active and tut_st != "done" and tut_st != "move":
			if not (tut_st == "melee" and not _has_melee_attack_target()):
				_is_tutorial_action_allowed("move")
				return
		_clear_pending_attack()
		board.queue_redraw()
		await _execute_move(active_unit, cell)


## Touch melee: shows every hex the active unit can strike `target` from.
func _begin_touch_aim(target: UnitNode, slots: Array[Vector2i], move_cell: Vector2i) -> void:
	_clear_pending_attack()
	_pending_attack = { "target": target, "move_cell": move_cell, "is_ranged": false, "slots": slots }
	for c in slots:
		board.approach_cells[c] = true
	_refresh_touch_aim_preview()
	SoundFX.play(self, "click", -8.0, 0.05)


func _refresh_touch_aim_preview() -> void:
	var target: UnitNode = _pending_attack["target"] as UnitNode
	var move_cell: Vector2i = _pending_attack["move_cell"] as Vector2i
	board.clear_hover_arrows()
	if move_cell != active_unit.cell:
		board.path_preview = HexMath.reconstruct_path(active_unit.cell, move_cell, board.reachable)
	board.attack_arrow_from = move_cell
	board.attack_arrow_to = target.cell
	board.attack_arrow_ranged = false
	_update_attack_tactical_preview(active_unit, target, move_cell, false)
	var est: Dictionary = CombatRules.estimate_attack(active_unit.to_rule_state(), target.to_rule_state(), false)
	var ret_s: String = Loc.tr_pair(" • ↩️ відповідь", " • ↩️ retaliates") if bool(est.get("retaliates", false)) else Loc.tr_pair(" • ✅ без відповіді", " • ✅ no retaliation")
	confirm_label.text = Loc.tr_pair(
		"⚔️ %s: %d–%d ур.%s\nТоркнись жовтого гекса — звідки бити. Ще раз по ворогу — удар.",
		"⚔️ %s: %d–%d dmg%s\nTap a yellow hex to choose attack tile, or tap enemy again to strike."
	) % [
		str(target.def.get("name", "")), int(est["min_dmg"]), int(est["max_dmg"]), ret_s
	]
	confirm_bar.visible = true
	btn_confirm_attack.text = Loc.t("battle_attack_confirm")
	btn_confirm_attack.visible = true
	btn_cancel_attack.visible = true
	board.queue_redraw()


## Second tap while aiming. Returns true when the tap was used here.
func _handle_touch_aim_tap(cell: Vector2i, clicked_unit: UnitNode) -> bool:
	var target: UnitNode = _pending_attack["target"] as UnitNode
	if clicked_unit != null and clicked_unit == target:
		await _on_confirm_attack_pressed()
		return true
	var slots: Array = _pending_attack.get("slots", [])
	for slot in slots:
		var head: Vector2i = slot
		if head == cell or HexMath.footprint(head, active_unit.size, active_unit.side).has(cell):
			if head == (_pending_attack["move_cell"] as Vector2i):
				await _on_confirm_attack_pressed()
			else:
				_pending_attack["move_cell"] = head
				_refresh_touch_aim_preview()
				SoundFX.play(self, "click", -10.0, 0.05)
			return true
	# Another enemy: start aiming at it instead (normal handling below)
	if clicked_unit != null and clicked_unit.side != active_unit.side and board.attackable.has(cell):
		_clear_pending_attack()
		return false
	# Anywhere else: just cancel the aim
	_clear_pending_attack()
	board.queue_redraw()
	return true


func _handle_deploy_click_at_world(world_pos: Vector2) -> void:
	var local_pos: Vector2 = board.to_local(world_pos)
	var cell: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
	if not board.deploy_cells.has(cell):
		deploy_selected_unit = null
		for u in units:
			u.set_active_turn(false)
		board.active_cell = Vector2i(-1, -1)
		board.active_tail = Vector2i(-1, -1)
		board.queue_redraw()
		return

	var clicked_u: UnitNode = _get_unit_at(cell)
	if deploy_selected_unit == null:
		if clicked_u != null and clicked_u.side == deploy_side:
			deploy_selected_unit = clicked_u
			for u in units:
				u.set_active_turn(u == deploy_selected_unit)
			board.active_cell = clicked_u.cell
			board.active_tail = clicked_u.cell + HexMath.tail_offset(clicked_u.size, clicked_u.side) if clicked_u.is_big() else Vector2i(-1, -1)
			board.queue_redraw()
			_set_log(Loc.s("🛡️ Обрано %s — %s вільний жовтий гекс або інший стек для обміну.") % [str(clicked_u.def.get("name", "")), Loc.s("торкнись") if _is_touch_device() else Loc.s("клікни")])
		return

	if clicked_u == deploy_selected_unit:
		deploy_selected_unit = null
		for u in units:
			u.set_active_turn(false)
		board.active_cell = Vector2i(-1, -1)
		board.active_tail = Vector2i(-1, -1)
		board.queue_redraw()
		return

	if clicked_u == null:
		var dest: Vector2i = cell
		if deploy_selected_unit.is_big():
			# A big unit fills both deploy columns of the clicked row
			dest = Vector2i(1 if deploy_side == 0 else HexMath.COLS - 2, cell.y)
			var row_busy: bool = false
			for fc in HexMath.footprint(dest, deploy_selected_unit.size, deploy_side):
				var other: UnitNode = _get_unit_at(fc)
				if other != null and other != deploy_selected_unit:
					row_busy = true
			if row_busy:
				_set_log(Loc.s("🐉 %s займає 2 клітинки: обери ряд, де обидві жовті клітинки вільні.") % str(deploy_selected_unit.def.get("name", "")))
				return
		deploy_selected_unit.place_at_cell(dest, board.hex_radius)
		_set_log(Loc.s("🛡️ %s переставлено на (%d, %d).") % [str(deploy_selected_unit.def.get("name", "")), dest.x + 1, dest.y + 1])
	elif clicked_u.side == deploy_side and (deploy_selected_unit.is_big() != clicked_u.is_big()):
		_set_log(Loc.s("🐉 Велику істоту (2 клітинки) не можна обміняти зі звичайним стеком: постав її у вільний ряд."))
		return
	elif clicked_u.side == deploy_side:
		var old_cell: Vector2i = deploy_selected_unit.cell
		deploy_selected_unit.place_at_cell(clicked_u.cell, board.hex_radius)
		clicked_u.place_at_cell(old_cell, board.hex_radius)
		_set_log(Loc.s("🔄 %s та %s помінялися місцями.") % [str(deploy_selected_unit.def.get("name", "")), str(clicked_u.def.get("name", ""))])

	deploy_selected_unit = null
	for u in units:
		u.set_active_turn(false)
	board.active_cell = Vector2i(-1, -1)
	board.active_tail = Vector2i(-1, -1)
	board.queue_redraw()


func _preview_touch_aoe(center_cell: Vector2i) -> void:
	_pending_aoe_cell = center_cell
	board.aoe_preview.clear()
	board.aoe_preview[center_cell] = true
	for n in HexMath.get_neighbors(center_cell):
		board.aoe_preview[n] = true
	var sp: Dictionary = loader.get_spell(pending_spell)
	var caster_side: int = active_unit.side if active_unit != null else 0
	var foes: int = 0
	var allies: int = 0
	var seen: Dictionary = {}
	for c in board.aoe_preview.keys():
		var u: UnitNode = _get_unit_at(c as Vector2i)
		if u != null and u.count > 0 and not seen.has(u):
			seen[u] = true
			if u.side == caster_side:
				allies += 1
			else:
				foes += 1
	var hit_info: String = Loc.tr_pair("Ворогів: %d", "Enemies: %d") % foes
	if allies > 0:
		hit_info += Loc.tr_pair(" • ⚠️ Своїх: %d", " • ⚠️ Allies: %d") % allies
	confirm_label.text = "%s %s (%d %s) • %s" % [
		str(sp.get("icon", "🔥")), str(sp.get("name", "")),
		board.aoe_preview.size(), Loc.tr_pair("гексів", "hexes"), hit_info
	]
	btn_confirm_attack.text = Loc.tr_pair("✅ Каст!", "✅ Cast!")
	btn_confirm_attack.visible = true
	btn_cancel_attack.visible = true
	confirm_bar.visible = true
	board.queue_redraw()


func _on_confirm_attack_pressed() -> void:
	if is_busy or winner != -1 or not _is_human_turn():
		return
	if pending_spell != "" and _pending_aoe_cell != Vector2i(-1, -1):
		var c: Vector2i = _pending_aoe_cell
		_pending_aoe_cell = Vector2i(-1, -1)
		btn_confirm_attack.visible = false
		btn_confirm_attack.text = Loc.t("battle_attack_confirm")
		await _cast_pending_spell(c)
		return
	if _pending_attack.is_empty():
		return
	var target: UnitNode = _pending_attack["target"] as UnitNode
	var move_cell: Vector2i = _pending_attack["move_cell"] as Vector2i
	var is_ranged: bool = bool(_pending_attack["is_ranged"])
	_clear_pending_attack()
	if target != null and target.count > 0:
		await _execute_attack(active_unit, target, move_cell, is_ranged)


func _spell_school_color(school: String) -> Color:
	match school:
		"fire": return Color(1.0, 0.50, 0.14)
		"water": return Color(0.35, 0.85, 1.0)
		"air": return Color(0.72, 0.90, 1.0)
		"earth": return Color(0.75, 0.62, 0.35)
		_: return Color(0.95, 0.85, 0.45)


func _compute_spell_power_value(sp: Dictionary, caster_side: int) -> int:
	var base_p: float = float(sp.get("basePower", 40))
	var mult: float = float(sp.get("spMult", 18))
	var raw: float = base_p + float(side_spell_power[caster_side]) * mult
	var pct: int = side_spell_dmg_pct[caster_side]
	var sp_type: String = str(sp.get("type", "damage"))
	var st: Dictionary = side_stats[caster_side]
	if sp_type == "heal" or sp_type == "resurrect":
		pct += int(st.get("heal_pct", 0))
	else:
		var bonus_school: String = str(st.get("school_bonus_school", ""))
		if bonus_school != "" and str(sp.get("school", "")) == bonus_school:
			pct += int(st.get("school_bonus_pct", 0))
	return maxi(1, int(round(raw * (1.0 + float(pct) / 100.0))))


func _apply_spell_damage_to_unit(u: UnitNode, raw_dmg: int, col: Color, spell_school: String = "") -> Dictionary:
	var resist: int = u.get_effective_magic_resist()
	var t_mult: float = CombatRules.terrain_spell_multiplier(spell_school, _unit_terrains(u))
	var dmg: int = maxi(1, int(round(float(raw_dmg) * t_mult * (1.0 - float(resist) / 100.0))))
	u.blind_turns = 0
	var res: Dictionary = u.apply_damage(dmg)
	var killed: int = int(res["killed"])
	var destroyed: bool = bool(res["destroyed"])
	var caster_s: int = active_unit.side if active_unit != null else (1 - u.side)
	_record_combat_damage(caster_s, "🔮 " + hero_names[caster_s], dmg, killed, destroyed)
	var combo_s: String = ""
	if t_mult > 1.0:
		combo_s = " ⚡+25%" if spell_school == "air" else " 🔥+25%"
	var tag: String = "-%d%s%s" % [dmg, combo_s, " (☠%d)" % killed if killed > 0 else ""]
	u.animate_hit_flash(tag, col)
	return { "dmg": dmg, "killed": killed }


func _apply_status_effect(u: UnitNode, effect: String, duration: int, col: Color) -> void:
	var label_txt: String = effect
	match effect:
		"bloodlust":
			u.buff_atk_val = maxi(u.buff_atk_val, 5)
			u.buff_atk_turns = maxi(u.buff_atk_turns, duration)
			label_txt = "🩸 +5 ATK"
		"slayer":
			u.buff_atk_val = maxi(u.buff_atk_val, 6)
			u.buff_atk_turns = maxi(u.buff_atk_turns, duration)
			label_txt = "🗡️ +6 ATK"
		"weakness":
			u.weakness_turns = maxi(u.weakness_turns, duration)
			label_txt = "💧 -5 ATK"
		"stone_skin":
			u.buff_def_val = maxi(u.buff_def_val, 6)
			u.buff_def_turns = maxi(u.buff_def_turns, duration)
			label_txt = "🪨 +6 DEF"
		"prayer":
			u.prayer_turns = maxi(u.prayer_turns, duration)
			label_txt = "🙏 +3/+3/+2 SPD"
		"haste":
			u.haste_turns = maxi(u.haste_turns, duration)
			label_txt = "💨 +3 SPD"
		"slow":
			u.chill_turns = maxi(u.chill_turns, duration)
			label_txt = "🐌 -2 SPD"
		"curse":
			u.curse_turns = maxi(u.curse_turns, duration)
			label_txt = Loc.s("☠️ Прокляття")
		"blind":
			u.blind_turns = maxi(u.blind_turns, duration)
			label_txt = Loc.s("🙈 Осліплення")
		"fire_shield":
			u.fire_shield_turns = maxi(u.fire_shield_turns, duration)
			label_txt = Loc.s("🔥 Щит")
		"fortune":
			u.fortune_turns = maxi(u.fortune_turns, duration)
			label_txt = Loc.s("🍀 +35% Удача")
		"precision":
			u.precision_turns = maxi(u.precision_turns, duration)
			label_txt = Loc.s("🎯 +30% Стріл.")
		"shield":
			u.shield_turns = maxi(u.shield_turns, duration)
			label_txt = Loc.s("🛡️ -25% ур.")
	u.refresh_badges()
	u.spawn_impact_sparks(col)
	u.animate_hit_flash(label_txt, col)


func _cast_pending_spell(cell: Vector2i) -> void:
	var spell_id: String = pending_spell
	var sp: Dictionary = loader.get_spell(spell_id)
	if sp.is_empty():
		pending_spell = ""
		return

	var cost: int = int(sp.get("mana", 10))
	var target_mode: String = str(sp.get("target", "enemy"))
	var sp_type: String = str(sp.get("type", "damage"))
	var target: UnitNode = _get_unit_at(cell, sp_type == "resurrect")
	var caster_side: int = active_unit.side
	var caster_hero: Node2D = hero_left if caster_side == 0 else hero_right
	var caster_name: String = hero_names[caster_side]
	var sp_name: String = str(sp.get("name", spell_id))
	var sp_icon: String = str(sp.get("icon", "🔮"))
	var col: Color = _spell_school_color(str(sp.get("school", "fire")))

	# Validate target before consuming mana
	if target_mode == "enemy" and (target == null or target.side == caster_side):
		_set_log(Loc.s("⚠️ Оберіть ворожий стек для %s!") % sp_name)
		return
	if target_mode == "ally" and (target == null or target.side != caster_side):
		_set_log(Loc.s("⚠️ Оберіть союзний стек для %s!") % sp_name)
		return
	if target_mode == "empty_hex" and (target != null or board.obstacles.has(cell)):
		_set_log(Loc.s("⚠️ Оберіть вільний гекс для призову!"))
		return

	is_busy = true
	pending_spell = ""
	board.aoe_preview.clear()
	board.spell_targets.clear()
	confirm_bar.visible = false
	btn_cancel_attack.visible = false
	side_mana[caster_side] -= cost
	side_cast_this_round[caster_side] = true
	spells_cast_count += 1
	_record_replay_action("spell", { "side": caster_side, "spell": spell_id, "cell": [cell.x, cell.y] })
	if caster_side == 0:
		p1_spells_cast += 1
		_mark_tutorial_step("spell")
	_update_spell_buttons()

	await _animate_hero_cast(caster_hero, col)
	var power: int = _compute_spell_power_value(sp, caster_side)

	if sp_type == "damage":
		if spell_id == "implosion":
			await _spawn_implosion_vfx(target.position)
		elif str(sp.get("school", "")) == "air":
			_spawn_lightning_vfx(target.position)
		elif caster_hero:
			var ox: float = 34.0 if caster_side == 0 else -34.0
			await _animate_projectile(caster_hero.position + Vector2(ox, -16), target.position, col)
		_shake_camera(9.0 if spell_id == "implosion" else 7.0)
		var sp_res: Dictionary = _apply_spell_damage_to_unit(target, power, col, str(sp.get("school", "")))
		await get_tree().create_timer(0.35).timeout
		_set_log(Loc.s("%s %s → %s (%s): %d урону (вбито %d)!") % [sp_icon, caster_name, str(target.def.get("name", "")), sp_name, int(sp_res["dmg"]), int(sp_res["killed"])])

	elif sp_type == "aoe_damage":
		var center_pos: Vector2 = HexMath.hex_to_iso(cell, board.hex_radius)
		if spell_id == "meteor_shower":
			await _spawn_meteor_shower_vfx(center_pos)
		elif spell_id == "frost_ring":
			_spawn_frost_ring_vfx(center_pos)
		else:
			if caster_hero:
				var ox: float = 34.0 if caster_side == 0 else -34.0
				await _animate_projectile(caster_hero.position + Vector2(ox, -16), center_pos, col)
			_spawn_fireball_vfx(center_pos, col)
		_shake_camera(9.5)
		var area: Array[Vector2i] = [cell]
		for n in HexMath.get_neighbors(cell):
			area.append(n)
		var hits: int = 0
		var tot_dmg: int = 0
		var tot_kills: int = 0
		var aoe_hit: Array[UnitNode] = []
		for h in area:
			var u: UnitNode = _get_unit_at(h)
			if u != null and not aoe_hit.has(u):
				aoe_hit.append(u)
				var r_aoe: Dictionary = _apply_spell_damage_to_unit(u, power, col, str(sp.get("school", "")))
				tot_dmg += int(r_aoe["dmg"])
				tot_kills += int(r_aoe["killed"])
				hits += 1
		await get_tree().create_timer(0.45).timeout
		_set_log(Loc.s("%s %s → %s: %d урону по %d стеках (вбито %d)!") % [sp_icon, caster_name, sp_name, tot_dmg, hits, tot_kills])

	elif sp_type == "chain_damage":
		var jumps: int = int(sp.get("jumps", 3))
		var cur_target: UnitNode = target
		var cur_dmg: int = power
		var hit_list: Array[UnitNode] = []
		var tot_dmg: int = 0
		var tot_kills: int = 0
		for _step in range(jumps + 1):
			if cur_target == null:
				break
			_spawn_lightning_vfx(cur_target.position)
			var r_ch: Dictionary = _apply_spell_damage_to_unit(cur_target, cur_dmg, col, str(sp.get("school", "")))
			tot_dmg += int(r_ch["dmg"])
			tot_kills += int(r_ch["killed"])
			hit_list.append(cur_target)
			cur_dmg = maxi(1, int(round(float(cur_dmg) * 0.5)))
			var next_u: UnitNode = null
			var best_d: int = 999
			for u in units:
				# The lightning jumps to the nearest stack of either side: it can hit your own troops too.
				if u.count > 0 and not hit_list.has(u):
					var d: int = _unit_gap(cur_target, u)
					if d < best_d:
						best_d = d
						next_u = u
			cur_target = next_u
			await get_tree().create_timer(0.14).timeout
		_shake_camera(8.0)
		_set_log(Loc.s("%s %s → %s: %d урону по %d цілях (вбито %d)!") % [sp_icon, caster_name, sp_name, tot_dmg, hit_list.size(), tot_kills])

	elif sp_type == "global_damage" or sp_type == "enemy_global_damage":
		_shake_camera(10.0)
		var hits: int = 0
		var tot_dmg: int = 0
		var tot_kills: int = 0
		for u in units:
			if u.count <= 0:
				continue
			if sp_type == "enemy_global_damage" and u.side == caster_side:
				continue
			_spawn_fireball_vfx(u.position, col)
			var r_gl: Dictionary = _apply_spell_damage_to_unit(u, power, col, str(sp.get("school", "")))
			tot_dmg += int(r_gl["dmg"])
			tot_kills += int(r_gl["killed"])
			hits += 1
		await get_tree().create_timer(0.45).timeout
		_set_log(Loc.s("%s %s → %s: %d урону по %d стеках (вбито %d)!") % [sp_icon, caster_name, sp_name, tot_dmg, hits, tot_kills])

	elif sp_type == "heal" or sp_type == "resurrect":
		SoundFX.play(self, "buff", -3.5)
		var targets: Array[UnitNode] = []
		if target_mode == "all_allies":
			for u in units:
				if u.count > 0 and u.side == caster_side:
					targets.append(u)
		elif target != null:
			targets.append(target)
		var total_healed_all: int = 0
		for u in targets:
			var max_hp: int = maxi(1, int(u.def.get("hp", 10)))
			var actual_heal: int = 0
			if sp_type == "resurrect":
				var before_total: int = 0 if u.count <= 0 else (u.count - 1) * max_hp + u.top_hp
				var r_res: Dictionary = CombatRules.calculate_resurrection(u.count, u.top_hp, u.initial_count, max_hp, power)
				u.revive(int(r_res["new_count"]), int(r_res["new_top_hp"]))
				var after_total: int = (u.count - 1) * max_hp + u.top_hp
				actual_heal = maxi(0, after_total - before_total)
			else:
				var before_hp: int = u.top_hp
				u.top_hp = mini(max_hp, u.top_hp + power)
				actual_heal = maxi(0, u.top_hp - before_hp)
				u.refresh_badges()
			total_healed_all += actual_heal
			u.chill_turns = 0
			u.curse_turns = 0
			u.blind_turns = 0
			u.weakness_turns = 0
			u.refresh_badges()
			u.spawn_impact_sparks(Color(0.35, 0.95, 0.55))
			_spawn_light_pillar_vfx(u.position, Color(1.0, 0.92, 0.45) if sp_type == "resurrect" else Color(0.45, 0.98, 0.62))
			u.animate_hit_flash("+%d HP" % actual_heal, Color(0.35, 0.95, 0.55))
		side_healing_done[caster_side] += total_healed_all
		await get_tree().create_timer(0.35).timeout
		_set_log(Loc.s("%s %s застосував %s (+%d HP)!") % [sp_icon, caster_name, sp_name, total_healed_all])

	elif sp_type == "buff" or sp_type == "debuff":
		SoundFX.play(self, "buff", -4.0)
		var effect: String = str(sp.get("effect", "haste"))
		var dur: int = int(sp.get("duration", 3))
		var targets: Array[UnitNode] = []
		if target_mode == "all_allies":
			for u in units:
				if u.count > 0 and u.side == caster_side:
					targets.append(u)
		elif target_mode == "all_enemies":
			for u in units:
				if u.count > 0 and u.side != caster_side:
					targets.append(u)
		elif target != null:
			targets.append(target)
		for u in targets:
			_apply_status_effect(u, effect, dur, col)
			if effect == "prayer":
				_spawn_light_pillar_vfx(u.position, Color(1.0, 0.94, 0.50))
		await get_tree().create_timer(0.35).timeout
		_set_log(Loc.s("%s %s наклав %s (%d ціл.)!") % [sp_icon, caster_name, sp_name, targets.size()])

	elif sp_type == "summon":
		var cnt: int = maxi(1, int(round(float(sp.get("basePower", 2)) + float(side_spell_power[caster_side]) * float(sp.get("spMult", 0.6)))))
		var summoned: UnitNode = _spawn_unit("dwarf_earth_elem", caster_side, cell, cnt)
		if summoned:
			summoned.acted = true # Newly summoned stack acts starting next round
			summoned.spawn_impact_sparks(col)
		_set_log(Loc.s("%s %s прикликав Елементалів Землі (×%d)!") % [sp_icon, caster_name, cnt])
		# A summon works once per battle for each side (no army of summoned golems).
		var left: Array = (side_spell_ids[caster_side] as Array).duplicate()
		left.erase(spell_id)
		side_spell_ids[caster_side] = left

	is_busy = false
	if not _check_winner():
		_refresh_highlights()
	_update_spell_buttons()
	_refresh_turn_order_bar()
	if _tutorial_active:
		_refresh_tutorial_banner()


func _spawn_slash_vfx(target_pos: Vector2, from_left: bool) -> void:
	var arc: Line2D = Line2D.new()
	arc.position = target_pos + Vector2(0, -44)
	arc.width = 7.0
	arc.default_color = Color(1.0, 0.94, 0.72, 0.95)
	var pts: PackedVector2Array = PackedVector2Array()
	var dir: float = 1.0 if from_left else -1.0
	for i in range(9):
		var t: float = float(i) / 8.0
		var ang: float = lerpf(-1.1, 1.1, t)
		pts.append(Vector2(cos(ang) * 32.0 * dir, sin(ang) * 38.0))
	arc.points = pts
	add_child(arc)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "modulate:a", 0.0, 0.22)
	tw.tween_property(arc, "scale", Vector2(1.25, 1.25), 0.22)
	tw.chain().tween_callback(arc.queue_free)


## Sweeping 2-hex arcane/emerald breath stream for Ancient Fey Drake.
func _spawn_dragon_breath_vfx(from_pos: Vector2, mid_pos: Vector2, end_pos: Vector2) -> void:
	SoundFX.play(self, "fireball", -4.0)
	var outer: Line2D = Line2D.new()
	outer.z_index = 42
	outer.width = 24.0
	outer.default_color = Color(0.22, 0.92, 0.62, 0.82)
	outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
	outer.end_cap_mode = Line2D.LINE_CAP_ROUND
	outer.points = PackedVector2Array([from_pos + Vector2(0, -48), mid_pos + Vector2(0, -34), end_pos + Vector2(0, -28)])
	add_child(outer)

	var core: Line2D = Line2D.new()
	core.z_index = 43
	core.width = 10.0
	core.default_color = Color(0.82, 1.0, 0.90, 0.95)
	core.begin_cap_mode = Line2D.LINE_CAP_ROUND
	core.end_cap_mode = Line2D.LINE_CAP_ROUND
	core.points = outer.points
	add_child(core)

	var p: CPUParticles2D = CPUParticles2D.new()
	p.z_index = 44
	p.position = end_pos + Vector2(0, -26)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = 28
	p.lifetime = 0.42
	p.spread = 160.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 140.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	p.color = Color(0.35, 1.0, 0.72, 0.92)
	add_child(p)

	var dur: float = 0.36 / UnitNode.anim_speed
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(outer, "width", 40.0, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(outer, "modulate:a", 0.0, dur)
	tw.tween_property(core, "width", 2.0, dur)
	tw.tween_property(core, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(func() -> void:
		outer.queue_free()
		core.queue_free()
	)
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)


## Wide golden hammer shockwave arc for Mountain Titan Cleave.
func _spawn_cleave_arc_vfx(center_pos: Vector2, from_left: bool) -> void:
	var arc: Line2D = Line2D.new()
	arc.z_index = 42
	arc.position = center_pos + Vector2(0, -34)
	arc.width = 12.0
	arc.default_color = Color(1.0, 0.78, 0.28, 0.95)
	arc.begin_cap_mode = Line2D.LINE_CAP_ROUND
	arc.end_cap_mode = Line2D.LINE_CAP_ROUND
	var pts: PackedVector2Array = PackedVector2Array()
	var dir: float = 1.0 if from_left else -1.0
	for i in range(13):
		var t: float = float(i) / 12.0
		var ang: float = lerpf(-1.35, 1.35, t)
		pts.append(Vector2(cos(ang) * 62.0 * dir, sin(ang) * 44.0))
	arc.points = pts
	add_child(arc)
	var dur: float = 0.28 / UnitNode.anim_speed
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(arc, "scale", Vector2(1.38, 1.38), dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(arc, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(arc.queue_free)


func _spawn_fireball_vfx(pos: Vector2, col: Color = Color(1.0, 0.52, 0.12, 0.95)) -> void:
	SoundFX.play(self, "fireball", -3.0)
	var p: CPUParticles2D = CPUParticles2D.new()
	p.position = pos + Vector2(0, -18)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 42
	p.lifetime = 0.55
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 200.0
	p.gravity = Vector2(0, -40)
	p.scale_amount_min = 6.0
	p.scale_amount_max = 13.0
	p.color = col
	add_child(p)
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)


func _spawn_lightning_vfx(target_pos: Vector2) -> void:
	SoundFX.play(self, "lightning", -3.5)
	var line: Line2D = Line2D.new()
	line.width = 5.0
	line.default_color = Color(0.65, 0.92, 1.0, 1.0)
	var top: Vector2 = target_pos + Vector2(SoundFX._rng().randf_range(-24, 24), -380)
	var pts: PackedVector2Array = PackedVector2Array([top])
	for i in range(1, 7):
		var t: float = float(i) / 7.0
		var pt: Vector2 = top.lerp(target_pos + Vector2(0, -40), t) + Vector2(SoundFX._rng().randf_range(-22, 22), 0)
		pts.append(pt)
	pts.append(target_pos + Vector2(0, -32))
	line.points = pts
	add_child(line)
	var tw: Tween = create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.34)
	tw.tween_callback(line.queue_free)


func _spawn_meteor_shower_vfx(center_pos: Vector2) -> void:
	SoundFX.play(self, "fireball", -2.5)
	var offsets: Array[Vector2] = [Vector2(-38, -14), Vector2(34, -22), Vector2(-12, 20), Vector2(22, 12)]
	for i in range(offsets.size()):
		var impact_pt: Vector2 = center_pos + offsets[i]
		var start_pt: Vector2 = impact_pt + Vector2(-180, -340)
		var rock: Node2D = Node2D.new()
		rock.position = start_pt
		rock.z_index = 40
		var poly: Polygon2D = Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(-10, -8), Vector2(8, -10), Vector2(12, 4), Vector2(2, 12), Vector2(-12, 6)])
		poly.color = Color(1.0, 0.55, 0.14, 1.0)
		rock.add_child(poly)
		var trail: CPUParticles2D = CPUParticles2D.new()
		trail.emitting = true
		trail.amount = 18
		trail.lifetime = 0.28
		trail.spread = 25.0
		trail.color = Color(1.0, 0.42, 0.08, 0.95)
		trail.scale_amount_min = 4.0
		trail.scale_amount_max = 8.0
		rock.add_child(trail)
		add_child(rock)
		var tw: Tween = create_tween()
		tw.tween_property(rock, "position", impact_pt, 0.20 / UnitNode.anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			_spawn_fireball_vfx(impact_pt, Color(1.0, 0.44, 0.10))
			_shake_camera(5.0)
			rock.queue_free()
		)
		await get_tree().create_timer(0.08 / UnitNode.anim_speed).timeout
	await get_tree().create_timer(0.18 / UnitNode.anim_speed).timeout


func _spawn_frost_ring_vfx(center_pos: Vector2) -> void:
	SoundFX.play(self, "buff", -2.5)
	var ring: Line2D = Line2D.new()
	ring.position = center_pos
	ring.width = 7.0
	ring.z_index = 38
	ring.default_color = Color(0.55, 0.94, 1.0, 0.95)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 18.0))
	ring.points = pts
	add_child(ring)
	# 8 crystalline ice shards bursting radially
	for k in range(8):
		var ang: float = float(k) / 8.0 * TAU
		var shard: Polygon2D = Polygon2D.new()
		shard.position = center_pos + Vector2(cos(ang) * 22.0, sin(ang) * 14.0)
		shard.rotation = ang
		shard.z_index = 39
		shard.polygon = PackedVector2Array([Vector2(-6, -4), Vector2(18, 0), Vector2(-6, 4)])
		shard.color = Color(0.76, 0.97, 1.0, 0.95)
		add_child(shard)
		var stw: Tween = create_tween()
		stw.set_parallel(true)
		stw.tween_property(shard, "position", center_pos + Vector2(cos(ang) * 95.0, sin(ang) * 60.0), 0.36 / UnitNode.anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		stw.tween_property(shard, "modulate:a", 0.0, 0.38 / UnitNode.anim_speed)
		stw.chain().tween_callback(shard.queue_free)
	var rtw: Tween = create_tween()
	rtw.set_parallel(true)
	rtw.tween_property(ring, "scale", Vector2(3.4, 3.4), 0.38 / UnitNode.anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	rtw.tween_property(ring, "modulate:a", 0.0, 0.40 / UnitNode.anim_speed)
	rtw.chain().tween_callback(ring.queue_free)


func _spawn_implosion_vfx(target_pos: Vector2) -> void:
	SoundFX.play(self, "lightning", -2.0)
	var center: Vector2 = target_pos + Vector2(0, -34)
	var vortex: Line2D = Line2D.new()
	vortex.position = center
	vortex.width = 6.0
	vortex.scale = Vector2(2.8, 2.8)
	vortex.z_index = 40
	vortex.default_color = Color(0.68, 0.24, 1.0, 0.96)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 26.0))
	vortex.points = pts
	add_child(vortex)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(vortex, "scale", Vector2(0.15, 0.15), 0.24 / UnitNode.anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(vortex, "rotation", PI * 1.5, 0.24 / UnitNode.anim_speed)
	await tw.finished
	vortex.queue_free()
	_spawn_fireball_vfx(target_pos, Color(0.62, 0.22, 0.98))


func _spawn_light_pillar_vfx(target_pos: Vector2, col: Color) -> void:
	var beam: ColorRect = ColorRect.new()
	beam.position = target_pos + Vector2(-24, -360)
	beam.size = Vector2(48, 370)
	beam.z_index = 38
	beam.color = Color(col.r, col.g, col.b, 0.58)
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(beam)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(beam, "modulate:a", 0.0, 0.55 / UnitNode.anim_speed)
	tw.tween_property(beam, "scale:x", 1.45, 0.55 / UnitNode.anim_speed)
	tw.chain().tween_callback(beam.queue_free)


## Units drawn in front of (below on screen) and overlapping the focused unit fade out,
## so a big T6-T7 creature can't hide the stack whose turn it is or that you hover.
func _update_occluders(hover_u: UnitNode = null) -> void:
	var focus: Array[UnitNode] = []
	if active_unit != null and active_unit.count > 0:
		focus.append(active_unit)
	if hover_u != null and hover_u.count > 0 and hover_u != active_unit:
		focus.append(hover_u)
	for u in units:
		var occl: bool = false
		if u.count > 0 and not focus.has(u):
			for f in focus:
				var dy: float = u.position.y - f.position.y
				if dy > 0.0 and dy < 110.0 and absf(u.position.x - f.position.x) < 80.0:
					occl = true
					break
		u.set_occluding(occl)


func _get_unit_at(cell: Vector2i, include_dead: bool = false) -> UnitNode:
	var dead_fallback: UnitNode = null
	for u in units:
		if u.occupies(cell):
			if u.count > 0:
				return u
			elif include_dead and dead_fallback == null:
				dead_fallback = u
	return dead_fallback


func _animate_projectile(from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	var proj: Node2D = Node2D.new()
	proj.position = from_pos + Vector2(0, -44)
	var target_pt: Vector2 = to_pos + Vector2(0, -44)
	proj.rotation = (target_pt - proj.position).angle()

	var bolt: Polygon2D = Polygon2D.new()
	bolt.polygon = PackedVector2Array([
		Vector2(-16, -2.5), Vector2(10, -2.5), Vector2(18, 0), Vector2(10, 2.5), Vector2(-16, 2.5)
	])
	bolt.color = col
	proj.add_child(bolt)

	var trail: CPUParticles2D = CPUParticles2D.new()
	trail.emitting = true
	trail.amount = 14
	trail.lifetime = 0.22
	trail.spread = 20.0
	trail.initial_velocity_min = 10.0
	trail.initial_velocity_max = 30.0
	trail.scale_amount_min = 2.5
	trail.scale_amount_max = 5.0
	trail.color = col
	proj.add_child(trail)

	add_child(proj)
	# Arrows and bolts fly in an arc (higher for longer shots), turning along the flight.
	var start: Vector2 = proj.position
	var dist: float = start.distance_to(target_pt)
	var peak: Vector2 = (start + target_pt) * 0.5 + Vector2(0, -clampf(dist * 0.22, 18.0, 110.0))
	var dur: float = clampf(0.18 + dist / 2400.0, 0.22, 0.42) / UnitNode.anim_speed
	var fly: Callable = func(t: float) -> void:
		var a: Vector2 = start.lerp(peak, t)
		var b: Vector2 = peak.lerp(target_pt, t)
		var p: Vector2 = a.lerp(b, t)
		proj.rotation = (b - a).angle()
		proj.position = p
	var tw: Tween = create_tween()
	tw.tween_method(fly, 0.0, 1.0, dur).set_trans(Tween.TRANS_LINEAR)
	await tw.finished
	proj.queue_free()


func _shake_camera(intensity: float = 6.0) -> void:
	var orig: Vector2 = camera.offset
	var tw: Tween = create_tween()
	tw.tween_property(camera, "offset", orig + Vector2(intensity, -intensity * 0.6), 0.04)
	tw.tween_property(camera, "offset", orig + Vector2(-intensity, intensity * 0.6), 0.05)
	tw.tween_property(camera, "offset", orig, 0.06)


## Soft dark-fantasy edge vignette framing the battlefield behind HUD controls.
func _install_arena_vignette() -> void:
	var hud: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
	if hud == null or hud.get_node_or_null("ArenaVignette") != null:
		return
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.02, 0.015, 0.01, 0.03), Color(0.015, 0.01, 0.008, 0.18)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var vig := TextureRect.new()
	vig.name = "ArenaVignette"
	vig.texture = tex
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(vig)
	hud.move_child(vig, 0)


## Shows Dragon Breath 2nd hex, Titan Cleave arc, and Knockback landing/wall-slam on the board.
func _update_attack_tactical_preview(attacker: UnitNode, defender: UnitNode, move_cell: Vector2i, is_ranged: bool) -> void:
	board.breath_preview_cell = Vector2i(-1, -1)
	board.cleave_preview_cells.clear()
	board.knockback_preview_cell = Vector2i(-1, -1)
	board.knockback_wall_slam = false
	if is_ranged or attacker == null or defender == null:
		return
	var atk_cells: Array[Vector2i] = HexMath.footprint(move_cell, attacker.size, attacker.side)
	var def_cells: Array[Vector2i] = defender.occupied_cells()
	if bool(attacker.def.get("dragonBreath", false)):
		board.breath_preview_cell = CombatRules.step_beyond_unit(atk_cells, def_cells)
	if int(attacker.def.get("cleavePct", 0)) > 0:
		board.cleave_preview_cells = CombatRules.cleave_arc_cells(atk_cells, def_cells)
	if bool(attacker.def.get("knockback", false)):
		var kb: Vector2i = CombatRules.knockback_head_cell(atk_cells, defender.cell, defender.size, defender.side, _get_blocked_cells(defender))
		if kb != Vector2i(-1, -1):
			board.knockback_preview_cell = kb
		else:
			board.knockback_wall_slam = true


func _execute_move(unit: UnitNode, dest: Vector2i) -> void:
	is_busy = true
	_record_replay_action("move", { "side": unit.side, "unit": unit.unit_id, "from": [unit.cell.x, unit.cell.y], "to": [dest.x, dest.y] })
	var path: Array[Vector2i] = HexMath.reconstruct_path(unit.cell, dest, board.reachable)
	await unit.animate_walk_path(path, board.hex_radius)
	_sync_unit_runes()
	_apply_thorns(unit)
	await _trigger_overwatch(unit)
	unit.acted = true
	if unit.side == 0:
		_mark_tutorial_step("move")
	_set_log(Loc.s("👣 %s перемістився на (%d, %d).") % [str(unit.def.get("name", "")), dest.x + 1, dest.y + 1])
	is_busy = false
	_advance_turn()


## Rule state of a defender, with forest cover marked.
func _cover_state(u: UnitNode) -> Dictionary:
	var st: Dictionary = u.to_rule_state()
	st["in_cover"] = _in_forest(u)
	return st


## A stack with any of its hexes in the forest is covered from shots.
func _in_forest(u: UnitNode) -> bool:
	if u == null:
		return false
	for oc in u.occupied_cells():
		if str(board.hazards.get(oc, "")) == "forest":
			return true
	return false


## Thorns: a stack that ends its move with a hex on thorns loses 10% of its health,
## but never its last creature.
func _apply_thorns(u: UnitNode) -> void:
	if u == null or u.count <= 0:
		return
	var on_thorns: bool = false
	for oc in u.occupied_cells():
		if str(board.hazards.get(oc, "")) == "thorns":
			on_thorns = true
			break
	if not on_thorns:
		return
	var max_hp: int = int(u.def.get("hp", 10))
	var total: int = (u.count - 1) * max_hp + u.top_hp
	var dmg: int = mini(maxi(1, int(round(float(total) * ArenaScenarios.THORNS_DMG_PCT))), total - 1)
	if dmg <= 0:
		return
	var res: Dictionary = u.apply_damage(dmg)
	var killed: int = int(res["killed"])
	var tag: String = "🌵 -%d%s" % [dmg, " (☠%d)" % killed if killed > 0 else ""]
	u.animate_hit_flash(tag, Color(0.86, 0.36, 0.22))
	_set_log(Loc.s("🌵 %s поранився об терни: -%d здоров'я%s.") % [str(u.def.get("name", "")), dmg, (Loc.s(", загинуло %d") % killed) if killed > 0 else ""])


## Terrain & hazard types under a unit's footprint (for terrain + magic combos).
func _unit_terrains(u: UnitNode) -> Array[String]:
	var out: Array[String] = []
	if u == null:
		return out
	for oc in u.occupied_cells():
		var t: String = str(board.terrain.get(oc, ""))
		if t != "" and not out.has(t):
			out.append(t)
		var hz: String = str(board.hazards.get(oc, ""))
		if hz != "" and not out.has(hz):
			out.append(hz)
	return out


func _alive_rule_states() -> Array:
	var out: Array = []
	for u in units:
		if u.count > 0:
			out.append(u.to_rule_state())
	return out


## Ground melee units in Defend stance intercept the first enemy that moves adjacent (75% dmg, no retaliation).
func _trigger_overwatch(mover: UnitNode) -> void:
	if mover == null or mover.count <= 0:
		return
	for guard in units:
		if guard.count <= 0 or guard.side == mover.side or not guard.overwatch_ready or guard.blind_turns > 0:
			continue
		if _unit_gap(guard, mover) != 1:
			continue
		guard.overwatch_ready = false
		SoundFX.play(self, "melee", -3.0)
		await guard.animate_attack_lunge(mover.position)
		_spawn_slash_vfx(mover.position, guard.position.x < mover.position.x)
		_shake_camera(5.0)
		var ow_roll: Dictionary = _compute_damage(guard, mover, false, true)
		var ow_dmg: int = maxi(1, int(round(float(ow_roll["dmg"]) * CombatRules.OVERWATCH_DMG_MULT)))
		mover.hit_this_round = true
		var ow_res: Dictionary = mover.apply_damage(ow_dmg)
		var ow_killed: int = int(ow_res["killed"])
		_record_combat_damage(guard.side, str(guard.def.get("name", "")), ow_dmg, ow_killed, bool(ow_res["destroyed"]))
		if mover.count <= 0:
			SoundFX.play(self, "death", -2.5)
		await mover.animate_hit_flash("🛡️ -%d" % ow_dmg, Color(0.95, 0.80, 0.35))
		_set_log(Loc.s("🛡️ Перехоплення! %s вдарив %s: %d урону (вбито %d)") % [
			str(guard.def.get("name", "")), str(mover.def.get("name", "")), ow_dmg, ow_killed
		])
		if mover.count <= 0:
			return


func _compute_damage(attacker: UnitNode, defender: UnitNode, is_ranged: bool, is_retaliation: bool = false) -> Dictionary:
	var min_d: int = int(attacker.def.get("minDmg", 3))
	var max_d: int = min_d if attacker.curse_turns > 0 else int(attacker.def.get("maxDmg", 6))
	var base: float = 0.0
	for _i in range(attacker.count):
		base += float(randi_range(min_d, max_d))
	var alive_st: Array = _alive_rule_states()
	var atk_state: Dictionary = attacker.to_rule_state()
	atk_state["aura_melee_pct"] = CombatRules.infernal_aura_melee_pct(atk_state, alive_st)
	var def_state: Dictionary = _cover_state(defender)
	def_state["aura_taken_pct"] = CombatRules.infernal_aura_taken_pct(def_state, alive_st)
	var mod: float = CombatRules.compute_damage_multiplier(atk_state, def_state, is_ranged)
	var lucky: bool = (not is_retaliation) and (randf() * 100.0 < float(attacker.get_effective_luck()))
	if lucky:
		mod *= 1.75
	return { "dmg": maxi(1, int(round(base * mod))), "lucky": lucky }


func _execute_attack(attacker: UnitNode, defender: UnitNode, move_cell: Vector2i, is_ranged: bool) -> void:
	is_busy = true
	if move_cell != attacker.cell:
		var path: Array[Vector2i] = HexMath.reconstruct_path(attacker.cell, move_cell, board.reachable)
		await attacker.animate_walk_path(path, board.hex_radius)
		_sync_unit_runes()
		_apply_thorns(attacker)
		await _trigger_overwatch(attacker)
		if attacker.count <= 0:
			attacker.acted = true
			is_busy = false
			_advance_turn()
			return

	# Show clear strike arrow during attack so it's always obvious WHO hits WHOM!
	board.attack_arrow_from = attacker.cell
	board.attack_arrow_to = defender.cell
	board.attack_arrow_ranged = is_ranged
	board.queue_redraw()

	if is_ranged:
		attacker.ammo = maxi(0, attacker.ammo - 1)
		if attacker.side == 0:
			_mark_tutorial_step("ranged")
		SoundFX.play(self, "ranged", -4.0)
		await attacker.animate_ranged_attack(defender.position)
		var p_col: Color = Color(0.45, 0.85, 1.0) if attacker.side == 0 else Color(1.0, 0.45, 0.25)
		await _animate_projectile(attacker.position, defender.position, p_col)
	else:
		if attacker.side == 0:
			_mark_tutorial_step("melee")
		await attacker.animate_attack_lunge(defender.position)
		_spawn_slash_vfx(defender.position, attacker.position.x < defender.position.x)
		SoundFX.play(self, "melee", -3.5)

	board.clear_hover_arrows()
	board.queue_redraw()

	var roll: Dictionary = _compute_damage(attacker, defender, is_ranged)
	var dmg: int = int(roll["dmg"])
	var lucky: bool = bool(roll["lucky"])
	var is_t7: bool = int(attacker.def.get("tier", 1)) >= 7
	_shake_camera((11.5 if is_t7 else 9.5) if lucky else (7.5 if is_t7 else 5.5))
	if lucky:
		SoundFX.play(self, "buff", -3.0)
	# Check retaliation eligibility BEFORE waking up a blinded defender (HoMM3 rule: blinded unit does NOT retaliate on waking hit!)
	var can_retaliate: bool = CombatRules.will_retaliate(attacker.def, defender.to_rule_state(), is_ranged)
	if not MatchState.daily_challenge.is_empty():
		var d_mod_id: String = str((MatchState.daily_challenge.get("modifier", {}) as Dictionary).get("id", ""))
		if d_mod_id == "no_retal_r1" and round_num == 1:
			can_retaliate = false
	if attacker.side == 0:
		if is_ranged:
			p1_ranged_hits += 1
		else:
			p1_melee_hits += 1
	# During active Tutorial steps, protect player units from being wiped out before completing the tutorial!
	if _tutorial_active and _get_tutorial_stage() != "done" and defender.side == 0:
		var max_hp_d: int = int(defender.def.get("hp", 10))
		var cur_tot: int = (defender.count - 1) * max_hp_d + defender.top_hp
		dmg = mini(dmg, maxi(1, cur_tot - max_hp_d))
	defender.blind_turns = 0
	defender.hit_this_round = true
	var res: Dictionary = defender.apply_damage(dmg)
	var killed: int = int(res["killed"])
	var destroyed: bool = bool(res["destroyed"])
	_record_combat_damage(attacker.side, str(attacker.def.get("name", "")), dmg, killed, destroyed)
	_record_replay_action("attack", { "side": attacker.side, "unit": attacker.unit_id, "target": defender.unit_id, "ranged": is_ranged, "dmg": dmg, "killed": killed, "lucky": lucky })
	var tag: String = "%s-%d%s" % [Loc.s("🍀 КРІТ! ") if lucky else "", dmg, " (☠%d)" % killed if killed > 0 else ""]
	if lucky:
		SoundFX.play(self, "crit", -2.0, 0.05)
		SoundFX.haptic(28)
	await defender.animate_hit_flash(tag, Color(1.0, 0.92, 0.30) if lucky else Color(1.0, 0.35, 0.30), lucky)
	if destroyed and attacker.count > 0:
		attacker.animate_victory_cheer()
	_set_log(Loc.s("%s %s → %s: %d урону%s (вбито %d)") % [
		"🏹" if is_ranged else "⚔️",
		str(attacker.def.get("name", "")),
		str(defender.def.get("name", "")),
		dmg,
		Loc.s(" 🍀УДАЧА!") if lucky else "",
		killed
	])

	# Passive: Ice Devil chill on hit
	if not destroyed and bool(attacker.def.get("chillOnHit", false)):
		defender.chill_turns = 2
		defender.spawn_impact_sparks(Color(0.45, 0.88, 1.0))

	# Passive: Dragon Breath (hits the hex directly behind the struck target — friend or foe!)
	if not is_ranged and bool(attacker.def.get("dragonBreath", false)):
		var beyond_cell: Vector2i = CombatRules.step_beyond_unit(attacker.occupied_cells(), defender.occupied_cells())
		if beyond_cell != Vector2i(-1, -1):
			SoundFX.play(self, "dragon_breath", -2.5)
			_shake_camera(7.0)
			SoundFX.haptic(30)
			_spawn_dragon_breath_vfx(attacker.position, defender.position, HexMath.hex_to_iso(beyond_cell, board.hex_radius))
			var second_u: UnitNode = _get_unit_at(beyond_cell)
			if second_u != null and second_u != defender and second_u != attacker and second_u.count > 0:
				var br_dmg: int = int(_compute_damage(attacker, second_u, false, true)["dmg"])
				second_u.blind_turns = 0
				second_u.hit_this_round = true
				var br_res: Dictionary = second_u.apply_damage(br_dmg)
				var br_killed: int = int(br_res["killed"])
				_record_combat_damage(attacker.side, str(attacker.def.get("name", "")), br_dmg, br_killed, bool(br_res["destroyed"]))
				await second_u.animate_hit_flash("🐉 -%d" % br_dmg, Color(0.35, 0.95, 0.72))
				_set_log(Loc.s("🐉 Дихання %s зачепило %s: %d урону (вбито %d)") % [
					str(attacker.def.get("name", "")), str(second_u.def.get("name", "")), br_dmg, br_killed
				])

	# Passive: Mountain Titan Cleave (splashes reduced melee damage to adjacent enemy hexes)
	var cleave_pct: int = int(attacker.def.get("cleavePct", 0))
	if not is_ranged and cleave_pct > 0:
		var arc_cells: Array[Vector2i] = CombatRules.cleave_arc_cells(attacker.occupied_cells(), defender.occupied_cells())
		var cleaved: Array[UnitNode] = []
		for ac in arc_cells:
			var cu: UnitNode = _get_unit_at(ac)
			if cu != null and cu != defender and cu.side != attacker.side and cu.count > 0 and not cleaved.has(cu):
				cleaved.append(cu)
		if not cleaved.is_empty():
			SoundFX.play(self, "cleave_heavy", -2.5)
			SoundFX.haptic(32)
			_spawn_cleave_arc_vfx(attacker.position, attacker.position.x < defender.position.x)
			_shake_camera(8.5)
		for cu in cleaved:
			var cl_dmg: int = maxi(1, int(round(float(_compute_damage(attacker, cu, false, true)["dmg"]) * float(cleave_pct) / 100.0)))
			cu.blind_turns = 0
			cu.hit_this_round = true
			var cl_res: Dictionary = cu.apply_damage(cl_dmg)
			var cl_killed: int = int(cl_res["killed"])
			_record_combat_damage(attacker.side, str(attacker.def.get("name", "")), cl_dmg, cl_killed, bool(cl_res["destroyed"]))
			_spawn_slash_vfx(cu.position, attacker.position.x < cu.position.x)
			await cu.animate_hit_flash("🔨 -%d" % cl_dmg, Color(1.0, 0.72, 0.25))
			_set_log(Loc.s("🔨 Дуговий удар %s → %s: %d урону (вбито %d)") % [
				str(attacker.def.get("name", "")), str(cu.def.get("name", "")), cl_dmg, cl_killed
			])

	# Passive: Knockback (push 1 hex away; if blocked, +20% wall-slam bonus damage!)
	if not is_ranged and not destroyed and bool(attacker.def.get("knockback", false)):
		var kb_head: Vector2i = CombatRules.knockback_head_cell(
			attacker.occupied_cells(), defender.cell, defender.size, defender.side, _get_blocked_cells(defender)
		)
		if kb_head != Vector2i(-1, -1):
			SoundFX.play(self, "knockback_slam", -2.5)
			_shake_camera(5.5)
			SoundFX.haptic(24)
			await defender.animate_knockback_to(kb_head, board.hex_radius)
			_sync_unit_runes()
			_apply_thorns(defender)
			if defender.count <= 0:
				destroyed = true
			_set_log(Loc.s("💥 %s відкинув %s на 1 гекс!") % [str(attacker.def.get("name", "")), str(defender.def.get("name", ""))])
		else:
			var slam_dmg: int = maxi(1, int(round(float(dmg) * CombatRules.KNOCKBACK_COLLISION_BONUS)))
			SoundFX.play(self, "knockback_slam", -1.5)
			_shake_camera(7.5)
			SoundFX.haptic(32)
			var slam_res: Dictionary = defender.apply_damage(slam_dmg)
			var slam_killed: int = int(slam_res["killed"])
			if bool(slam_res["destroyed"]):
				destroyed = true
			_record_combat_damage(attacker.side, str(attacker.def.get("name", "")), slam_dmg, slam_killed, bool(slam_res["destroyed"]))
			await defender.animate_hit_flash("💥 -%d" % slam_dmg, Color(1.0, 0.55, 0.20))
			_set_log(Loc.s("💥 Удар об перешкоду: +%d урону по %s!") % [slam_dmg, str(defender.def.get("name", ""))])

	# Fire Shield (buff 25% or Fire Elemental passive 15%)
	if not is_ranged and not destroyed and attacker.count > 0:
		var ref_pct: float = 0.25 if defender.fire_shield_turns > 0 else (0.15 if defender.unit_id == "fire_elemental" else 0.0)
		if ref_pct > 0.0:
			var ref_dmg: int = maxi(1, int(round(float(dmg) * ref_pct)))
			attacker.apply_damage(ref_dmg)
			await attacker.animate_hit_flash("🔥-%d" % ref_dmg, Color(1.0, 0.55, 0.15))

	# Retaliation in melee (evaluated before Blind was cleared!)
	if not destroyed and attacker.count > 0 and can_retaliate:
		defender.retaliated_this_round = true
		defender.refresh_badges()
		await get_tree().create_timer(0.24 / UnitNode.anim_speed).timeout
		SoundFX.play(self, "melee", -3.0)
		await defender.animate_attack_lunge(attacker.position)
		_spawn_slash_vfx(attacker.position, defender.position.x < attacker.position.x)
		_shake_camera(4.5)
		var ret_roll: Dictionary = _compute_damage(defender, attacker, false, true)
		var ret_dmg: int = int(ret_roll["dmg"])
		attacker.hit_this_round = true
		var ret_res: Dictionary = attacker.apply_damage(ret_dmg)
		var ret_killed: int = int(ret_res["killed"])
		_record_combat_damage(defender.side, str(defender.def.get("name", "")), ret_dmg, ret_killed, bool(ret_res["destroyed"]))
		if attacker.count <= 0:
			SoundFX.play(self, "death", -2.5)
		await attacker.animate_hit_flash("-%d" % ret_dmg, Color(1.0, 0.6, 0.2))
		_set_log(Loc.s("↩️ %s відповів: %d урону (вбито %d)") % [str(defender.def.get("name", "")), ret_dmg, ret_killed])

	# HoMM3 Morale check: extra turn once per round (disabled during scripted tutorial steps so RNG never breaks step order!)
	var allow_morale: bool = (not _tutorial_active) or (_get_tutorial_stage() == "done")
	if allow_morale and attacker.count > 0 and not attacker.morale_used_this_round and not BattleEngine.is_morale_immune(attacker.def):
		if randf() * 100.0 < float(side_morale[attacker.side]):
			attacker.morale_used_this_round = true
			attacker.acted = false
			SoundFX.play(self, "buff", -3.0)
			attacker.spawn_impact_sparks(Color(1.0, 0.92, 0.35))
			await attacker.animate_hit_flash(Loc.s("🦅 МОРАЛЬ!"), Color(1.0, 0.94, 0.38))
			_set_log(Loc.s("🦅 Висока мораль! %s отримує додатковий хід!") % str(attacker.def.get("name", "")))
			is_busy = false
			_advance_turn()
			return

	attacker.acted = true
	is_busy = false
	_advance_turn()


func _run_ai_turn() -> void:
	is_busy = true
	await get_tree().create_timer(0.36 / UnitNode.anim_speed).timeout
	if winner != -1 or active_unit == null:
		is_busy = false
		return

	var ai_side: int = active_unit.side
	var diff_mode: String = MatchState.ai_difficulty if ai_side == 1 else "tactician"
	# AI Tactical Spellcasting (once per round, using side's drafted spellbook & mana!)
	if not side_cast_this_round[ai_side]:
		var ai_spell: Dictionary = SimpleAI.choose_spell(
			ai_side,
			side_mana[ai_side],
			side_spell_ids[ai_side],
			loader,
			units,
			board.obstacles,
			side_spell_power[ai_side],
			side_spell_dmg_pct[ai_side],
			diff_mode
		)
		if not ai_spell.is_empty():
			pending_spell = str(ai_spell["spell_id"])
			await _cast_pending_spell(ai_spell["cell"] as Vector2i)
			if winner != -1 or active_unit == null or active_unit.count <= 0:
				is_busy = false
				if winner == -1:
					_advance_turn()
				return
			is_busy = true
			await get_tree().create_timer(0.25).timeout

	var act: Dictionary = SimpleAI.choose_action(active_unit, units, board.obstacles, diff_mode, board.hazards)
	var act_type: String = str(act.get("type", "defend"))
	match act_type:
		"attack":
			await _execute_attack(active_unit, act["target"] as UnitNode, act["move_cell"] as Vector2i, bool(act["ranged"]))
		"move":
			await _execute_move(active_unit, act["cell"] as Vector2i)
		_:
			active_unit.defending = true
			active_unit.overwatch_ready = CombatRules.can_overwatch_defend(active_unit.def)
			active_unit.acted = true
			_set_log(Loc.s("🛡️ %s зайняв охоронну стійку (перехоплення).") % str(active_unit.def.get("name", "")) if active_unit.overwatch_ready else Loc.s("🛡️ %s зайняв оборону.") % str(active_unit.def.get("name", "")))
			await _play_stance_anim(active_unit, "defend")
			is_busy = false
			_advance_turn()


func _on_wait_pressed() -> void:
	if is_busy or not _is_human_turn() or active_unit.waited:
		return
	_clear_pending_attack()
	_record_replay_action("wait", { "side": active_unit.side, "unit": active_unit.unit_id })
	active_unit.waited = true
	_set_log(Loc.s("⏳ %s очікує.") % str(active_unit.def.get("name", "")))
	is_busy = true
	await _play_stance_anim(active_unit, "wait")
	is_busy = false
	_advance_turn()


func _on_defend_pressed() -> void:
	if is_busy or not _is_human_turn():
		return
	_clear_pending_attack()
	_record_replay_action("defend", { "side": active_unit.side, "unit": active_unit.unit_id })
	active_unit.defending = true
	active_unit.overwatch_ready = CombatRules.can_overwatch_defend(active_unit.def)
	if active_unit.overwatch_ready:
		SoundFX.play(self, "overwatch_arm", -4.0)
	active_unit.acted = true
	_set_log(Loc.s("🛡️ %s зайняв охоронну стійку (+25%% захисту, перехоплення).") % str(active_unit.def.get("name", "")) if active_unit.overwatch_ready else Loc.s("🛡️ %s зайняв оборону (+25%% захисту).") % str(active_unit.def.get("name", "")))
	is_busy = true
	await _play_stance_anim(active_unit, "defend")
	is_busy = false
	_advance_turn()


## Short Wait / Defend animation (skipped in automated test runs, where the badge is set at once).
func _play_stance_anim(u: UnitNode, kind: String) -> void:
	if u == null or u.count <= 0:
		return
	SoundFX.play(self, "defend_shield" if kind == "defend" else "click", -2.5 if kind == "defend" else -3.5, 0.04)
	if MatchState.is_automated_test_runner(get_tree()):
		u.sync_defend_badge()
		return
	if kind == "defend":
		await u.animate_defend()
	else:
		await u.animate_wait()


func _record_replay_action(kind: String, payload: Dictionary) -> void:
	var entry: Dictionary = { "round": round_num, "type": kind }
	for k in payload.keys():
		entry[k] = payload[k]
	replay_actions.append(entry)


func _save_replay_file() -> String:
	DirAccess.make_dir_recursive_absolute("user://replays")
	var data: Dictionary = {
		"seed": current_match_seed,
		"mode": MatchState.mode,
		"arena": active_scenario_id,
		"ai_difficulty": MatchState.ai_difficulty,
		"rounds": round_num,
		"winner": winner,
		"p1_hero": hero_names[0],
		"p2_hero": hero_names[1],
		"actions": replay_actions
	}
	var json_str: String = JSON.stringify(data, "\t")
	var last_path: String = "user://replays/last_match.json"
	var f: FileAccess = FileAccess.open(last_path, FileAccess.WRITE)
	if f:
		f.store_string(json_str)
		f.close()
	var seed_path: String = "user://replays/match_%d.json" % current_match_seed
	var f2: FileAccess = FileAccess.open(seed_path, FileAccess.WRITE)
	if f2:
		f2.store_string(json_str)
		f2.close()
	_prune_old_replays(MAX_SAVED_REPLAYS)
	return seed_path


const MAX_SAVED_REPLAYS: int = 20


## Keeps only the newest `keep` match_*.json replays (last_match.json is always kept).
static func _prune_old_replays(keep: int) -> void:
	var dir: DirAccess = DirAccess.open("user://replays")
	if dir == null:
		return
	var files: Array = []
	for fname in dir.get_files():
		if fname.begins_with("match_") and fname.ends_with(".json"):
			var path: String = "user://replays/" + fname
			files.append({ "path": path, "mtime": FileAccess.get_modified_time(path) })
	if files.size() <= keep:
		return
	files.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["mtime"]) > int(b["mtime"]))
	for i in range(keep, files.size()):
		DirAccess.remove_absolute(str(files[i]["path"]))


func _on_copy_my_build_code() -> void:
	if _last_daily_share_text != "":
		DisplayServer.clipboard_set(_last_daily_share_text)
		btn_copy_build.text = Loc.s("✅ Результат виклику скопійовано! (Ctrl+V)")
		SoundFX.play(self, "click", -4.0)
		return
	var code: String = MatchState.encode_build_code(side_builds[0])
	if code == "":
		return
	DisplayServer.clipboard_set(code)
	btn_copy_build.text = Loc.s("✅ Код армії скопійовано! (Ctrl+V другу)")
	SoundFX.play(self, "click", -4.0)


func _open_pause_menu() -> void:
	if pause_overlay == null:
		return
	SoundFX.load_settings()
	var pct: float = round(SoundFX.master_volume * 100.0)
	pause_vol_slider.set_value_no_signal(pct)
	pause_vol_label.text = Loc.s("%s Ефекти: %d%%") % ["🔇" if pct <= 1.0 else "🔊", int(pct)]
	var mpct: float = round(SoundFX.music_volume * 100.0)
	pause_music_slider.set_value_no_signal(mpct)
	pause_music_label.text = Loc.s("%s Музика: %d%%") % ["🔇" if mpct <= 1.0 else "🎵", int(mpct)]
	btn_pause_speed.text = Loc.s("⏩ Швидкість бою: %s") % ("2×" if UnitNode.anim_speed > 1.5 else "1×")
	btn_pause_exit.text = Loc.s("🚪 В меню (бій збережено)") if _can_autosave() else Loc.s("🚪 Вийти в Головне Меню")
	btn_pause_restart.visible = MatchState.mode != "run"
	UIFx.show_overlay(pause_overlay)
	SoundFX.play(self, "click", -5.0, 0.0)


func _open_feedback_modal() -> void:
	if feedback_overlay == null:
		return
	fb_meta.text = Loc.s("Режим: %s  •  Арена: %s  •  ШІ: %s  •  Раунд: %d  •  Seed: #%d") % [
		MatchState.mode, active_scenario_id, SimpleAI.get_difficulty_label(MatchState.ai_difficulty),
		round_num, current_match_seed
	]
	fb_status.text = ""
	UIFx.show_overlay(feedback_overlay)
	fb_text.grab_focus()


func _on_feedback_screenshot() -> void:
	DirAccess.make_dir_recursive_absolute("user://feedback")
	feedback_overlay.visible = false
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	UIFx.show_overlay(feedback_overlay)
	if img != null:
		var path: String = "user://feedback/shot_%d.png" % current_match_seed
		img.save_png(path)
		_last_feedback_shot = ProjectSettings.globalize_path(path)
		fb_status.text = Loc.s("📸 Скріншот збережено: %s") % _last_feedback_shot


func _on_feedback_save() -> void:
	DirAccess.make_dir_recursive_absolute("user://feedback")
	var replay_p: String = _save_replay_file()
	var comment: String = fb_text.text.strip_edges()
	var report: String = Loc.s("=== FATEHEX ВІДГУК ТЕСТУВАЛЬНИКА ===\nРежим: %s | Арена: %s | ШІ: %s | Раунд: %d | Seed: #%d\nКоментар: %s\nПовтор: %s%s\n") % [
		MatchState.mode, active_scenario_id, MatchState.ai_difficulty, round_num, current_match_seed,
		comment if comment != "" else Loc.s("(без коментаря)"),
		ProjectSettings.globalize_path(replay_p),
		(Loc.s("\nСкріншот: ") + _last_feedback_shot) if _last_feedback_shot != "" else ""
	]
	var out_path: String = "user://feedback/feedback_%d.txt" % current_match_seed
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()
	DisplayServer.clipboard_set(report)
	fb_status.text = Loc.s("✅ Збережено та скопійовано в буфер! (Ctrl+V у чат)")
	SoundFX.play(self, "click", -4.0)


func _set_log(msg: String) -> void:
	# The bottom bar has no room for long log lines (they got cut with "…"), and the same
	# text is already shown in the mini log top-left, so the bottom label stays an empty spacer.
	log_label.text = ""
	log_label.tooltip_text = msg
	_log_history.push_front(msg)
	if _log_history.size() > 40:
		_log_history.resize(40)
	if mini_log_label:
		var top4: Array[String] = []
		for i in range(mini(4, _log_history.size())):
			top4.append(_log_history[i])
		mini_log_label.text = "\n".join(top4)


# ───────────────────────── Android: battle save, background pause, Back button ─────────────────────────

func _can_autosave() -> bool:
	return not is_deploying and winner == -1 and not _tutorial_active and BattleSave.is_resumable_mode(MatchState.mode)


## Writes the battle state at the start of a turn, so a killed app comes back to this same turn.
func _autosave_battle() -> void:
	if not _can_autosave():
		return
	_autosave_turn_counter += 1
	BattleSave.write(_build_battle_snapshot())


func _build_battle_snapshot() -> Dictionary:
	var saved_units: Array = []
	for u in units:
		saved_units.append(u.to_save_dict())
	var saved_log: Array = []
	for line in _log_history:
		saved_log.append(line)
	return {
		"match": {
			"mode": MatchState.mode,
			"ai_difficulty": MatchState.ai_difficulty,
			"p1_build": MatchState.p1_build.duplicate(true),
			"p2_build": MatchState.p2_build.duplicate(true),
			"custom_enemy_build": MatchState.custom_enemy_build.duplicate(true),
			"daily_challenge": MatchState.daily_challenge.duplicate(true),
		},
		"seed": current_match_seed,
		"scenario_id": active_scenario_id,
		"round_num": round_num,
		"turn_counter": _autosave_turn_counter,
		"hero_names": [hero_names[0], hero_names[1]],
		"side_mana": [side_mana[0], side_mana[1]],
		"side_cast_this_round": [side_cast_this_round[0], side_cast_this_round[1]],
		"side_morale": [side_morale[0], side_morale[1]],
		"spells_cast_count": spells_cast_count,
		"p1_melee_hits": p1_melee_hits,
		"p1_ranged_hits": p1_ranged_hits,
		"p1_spells_cast": p1_spells_cast,
		"p1_rune_rounds": p1_rune_rounds,
		"side_damage_dealt": [side_damage_dealt[0], side_damage_dealt[1]],
		"side_healing_done": [side_healing_done[0], side_healing_done[1]],
		"side_stacks_killed": [side_stacks_killed[0], side_stacks_killed[1]],
		"unit_damage_map": unit_damage_map.duplicate(true),
		"replay_actions": replay_actions.duplicate(true),
		"elapsed_msec": Time.get_ticks_msec() - battle_start_msec,
		"log": saved_log,
		"units": saved_units,
	}


## Puts a saved battle back on the board and skips deployment. Called from _start_battle
## after the scenario, heroes and side stats are set up from the saved builds.
func _restore_from_snapshot(snap: Dictionary, scenario: Dictionary) -> void:
	# The setup functions spawned fresh armies: swap them for the saved stacks, in the saved
	# order, so that ties in turn order fall the same way as before.
	for u in units:
		units_layer.remove_child(u)
		u.queue_free()
	units.clear()
	for d_v in (snap.get("units", []) as Array):
		if typeof(d_v) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = d_v as Dictionary
		var side_i: int = clampi(int(d.get("side", 0)), 0, 1)
		var cell_v: Variant = d.get("cell", Vector2i.ZERO)
		var cell_i: Vector2i = cell_v as Vector2i if typeof(cell_v) == TYPE_VECTOR2I else Vector2i.ZERO
		var node: UnitNode = _spawn_unit(str(d.get("unit_id", "")), side_i, cell_i, maxi(1, int(d.get("initial_count", 1))))
		if node != null:
			node.apply_save_dict(d, board.hex_radius)

	round_num = maxi(1, int(snap.get("round_num", 1)))
	_autosave_turn_counter = int(snap.get("turn_counter", 0))
	for i in range(2):
		side_mana[i] = clampi(int((snap.get("side_mana", side_mana) as Array)[i]), 0, side_max_mana[i])
		side_cast_this_round[i] = bool((snap.get("side_cast_this_round", [false, false]) as Array)[i])
		side_morale[i] = int((snap.get("side_morale", side_morale) as Array)[i])
		side_damage_dealt[i] = int((snap.get("side_damage_dealt", [0, 0]) as Array)[i])
		side_healing_done[i] = int((snap.get("side_healing_done", [0, 0]) as Array)[i])
		side_stacks_killed[i] = int((snap.get("side_stacks_killed", [0, 0]) as Array)[i])
	spells_cast_count = int(snap.get("spells_cast_count", 0))
	p1_melee_hits = int(snap.get("p1_melee_hits", 0))
	p1_ranged_hits = int(snap.get("p1_ranged_hits", 0))
	p1_spells_cast = int(snap.get("p1_spells_cast", 0))
	p1_rune_rounds = int(snap.get("p1_rune_rounds", 0))
	unit_damage_map = (snap.get("unit_damage_map", {}) as Dictionary).duplicate(true)
	replay_actions.assign(snap.get("replay_actions", []) as Array)
	battle_start_msec = Time.get_ticks_msec() - maxi(0, int(snap.get("elapsed_msec", 0)))
	_log_history.clear()
	var saved_log: Array = snap.get("log", []) as Array
	for i in range(saved_log.size() - 1, -1, -1):
		_set_log(str(saved_log[i]))
	# Same seed + turn number gives the same dice after a resume as a fresh run of this turn.
	seed(current_match_seed + _autosave_turn_counter * 7919)

	is_deploying = false
	deploy_selected_unit = null
	deploy_bar.visible = false
	board.deploy_cells.clear()
	spell_bar.visible = true
	_rebuild_spell_bar(0)
	_sync_unit_runes()
	_refresh_tutorial_banner()
	_set_log(Loc.s("💾 Бій відновлено: раунд %d, арена %s %s") % [round_num, str(scenario.get("icon", "")), str(scenario.get("name", ""))])
	# The turn starts on the next frame, once the scene is fully in the tree.
	call_deferred("_advance_turn")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_on_app_backgrounded()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			# On desktop, alt-tab must not pop the pause menu; on a phone focus-out means the app was left.
			if OS.has_feature("mobile"):
				_on_app_backgrounded()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back(true)


## The app went to the background: the snapshot from the start of this turn is already on disk,
## so only the pause menu is needed, so the player does not come back into a running battle.
func _on_app_backgrounded() -> void:
	if not is_inside_tree() or end_overlay == null:
		return
	if is_deploying or end_overlay.visible:
		return
	if auto_battle_enabled:
		auto_battle_enabled = false
		_refresh_auto_button()
	if not pause_overlay.visible:
		_open_pause_menu()


## Escape on a keyboard and the Android Back button: close whatever is open on top,
## otherwise open the pause menu. On the end screen the phone's Back leads to the main menu.
func _handle_back(from_system_back: bool) -> void:
	if feedback_overlay.visible:
		feedback_overlay.visible = false
	elif pause_overlay.visible:
		pause_overlay.visible = false
	elif auto_battle_enabled:
		auto_battle_enabled = false
		_refresh_auto_button()
		_set_log(Loc.s("🤖 Автобій зупинено."))
	elif inspector_card.visible:
		_hide_inspector()
	elif pending_spell != "":
		_cancel_pending_spell()
	elif not end_overlay.visible:
		_open_pause_menu()
	elif from_system_back:
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")


# ───────────────────────── «Похід Лабіринтом» ─────────────────────────

## Hands the battle result to the run: survivors become the army for the next battle.
## Returns a line for the end screen.
func _apply_run_result(won: bool) -> String:
	if not RunState.ensure_loaded():
		return ""
	var survivors: Array = []
	for u in units:
		if u.side == 0 and u.count > 0:
			survivors.append({ "unitId": u.unit_id, "count": u.count })
	var res: Dictionary = RunState.finish_battle(won, survivors, round_num)
	var run_val: String = Loc.s("Бій %d/%d  •  💀 -%d") % [int(RunState.data.get("battles_won", 0)), RunState.total_battles(), int(res.get("lost_units", 0))]
	if int(res.get("gold", 0)) > 0:
		run_val += "  •  💰 +%d" % int(res["gold"])
	_end_rows.append([Loc.s("🗺️ Похід"), run_val])
	var joined: Dictionary = res.get("joined", {}) as Dictionary
	if not joined.is_empty():
		var ju: Dictionary = loader.get_unit(str(joined["unitId"]))
		_end_rows.append([Loc.s("⚔️ Новий загін"), "%s %s ×%d" % [str(ju.get("icon", "")), str(ju.get("name", "")), int(joined["count"])]])
	if int(res.get("gold_glory", 0)) > 0:
		_end_rows.append([Loc.s("💰 Золото → Слава"), Loc.s("+%d Слави") % int(res["gold_glory"])])
	if str(res.get("floor_cleared", "")) != "":
		_end_rows.append([Loc.s("🏅 Поверх"), Loc.s("%s +%d Слави") % [str(res["floor_cleared"]), int(res["floor_glory"])]])
	match str(res.get("status", "")):
		"won": _end_rows.append(["", Loc.s("🏆 Лабіринт пройдено!")])
		"lost": _end_rows.append(["", Loc.s("💀 Похід завершено")])
	if RunState.is_weekly() and str(res.get("status", "")) != "active":
		_end_rows.append([Loc.s("🗓️ Тижневий виклик"), Loc.s("%d очок") % int(RunState.data.get("weekly_score", 0))])
	var line: String = Loc.s("\n🗺️ Похід: пройдено боїв %d / %d  •  загинуло наших: %d") % [
		int(RunState.data.get("battles_won", 0)), RunState.total_battles(), int(res.get("lost_units", 0))
	]
	if int(res.get("gold", 0)) > 0:
		line += Loc.s("  •  💰 +%d золота") % int(res["gold"])
	if not joined.is_empty():
		line += Loc.s("\n🛡️ До армії приєдналися: %s ×%d") % [str(loader.get_unit(str(joined["unitId"])).get("name", "")), int(joined["count"])]
	if RunState.has_pending_reward():
		line += Loc.s("\n🎁 На мапі чекає нагорода на вибір")
	if str(res.get("floor_cleared", "")) != "":
		line += Loc.s("\n%s Поверх пройдено!  •  📚 +%d Слави") % [str(res["floor_cleared"]), int(res.get("floor_glory", 0))]
		if int(res.get("floor_lvl_up", 0)) > 0:
			var opened: Array = ProgressionSystem.unlocks_at_level(int(res["floor_lvl_up"]), loader)
			if not opened.is_empty():
				line += Loc.s("\n🔓 Відкрито для нагород: ") + ", ".join(opened)
	match str(res.get("status", "")):
		"won":
			line += Loc.s("\n🏆 Лабіринт пройдено!")
		"lost":
			line += Loc.s("\n💀 Похід завершено: армія не встояла.")
	if RunState.is_weekly() and str(res.get("status", "")) != "active":
		line += Loc.s("\n🗓️ Тижневий виклик: %d очок") % int(RunState.data.get("weekly_score", 0))
	return line


# ───────────────────────── end screen look ─────────────────────────

## End screen in the menu's style: big title, battle numbers side by side, a rewards block,
## the main button first. The old one-line texts stay in end_title/end_stats (hidden).
func _build_end_sheet(win_side: int, dur_str: String, mvp_name: String, mvp_dmg: int, mvp_kills: int,
		p1_stacks: int, p1_units: int, p2_stacks: int, p2_units: int, replay_file: String) -> void:
	var vbox: VBoxContainer = end_title.get_parent() as VBoxContainer
	var card: PanelContainer = vbox.get_parent() as PanelContainer
	var old: Node = vbox.get_node_or_null("EndSheet")
	if old != null:
		vbox.remove_child(old)
		old.queue_free()
	card.custom_minimum_size = Vector2(620, 0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.042, 0.97)
	sb.border_color = Color(0.80, 0.63, 0.30, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	card.add_theme_stylebox_override("panel", sb)
	vbox.add_theme_constant_override("separation", 8)
	end_title.visible = false
	end_stats.visible = false

	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.name = "EndSheet"
	sheet.add_theme_constant_override("separation", 8)
	vbox.add_child(sheet)
	vbox.move_child(sheet, end_title.get_index() + 1)

	var title_s: String = Loc.s("Перемога")
	var col: Color = Color(0.97, 0.82, 0.45)
	if win_side == 2:
		title_s = Loc.s("Нічия")
		col = Color(0.88, 0.84, 0.70)
	elif win_side == 1:
		title_s = Loc.s("Поразка")
		col = Color(0.92, 0.42, 0.36)
	elif MatchState.mode == "tutorial":
		title_s = Loc.s("Навчання пройдено")
	var t: Label = _end_label(title_s, 46, col, MenuStyle.display_font(3))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(t)
	var who: String = hero_names[0] if win_side != 1 else (hero_names[1] if MatchState.mode == "hotseat" else Loc.s("ШІ · ") + hero_names[1])
	var sub: Label = _end_label(Loc.s("%s  ·  раунд %d  ·  %s") % [who, round_num, dur_str], 16, Color(0.72, 0.67, 0.58))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet.add_child(sub)
	var line: TextureRect = MenuStyle.fade_line(560.0, 0.55)
	sheet.add_child(line)

	# Battle numbers: our side | enemy side.
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	sheet.add_child(grid)
	var head_cols: Array = [["", Color(0, 0, 0, 0)], [hero_names[0], Color(0.96, 0.82, 0.45)], [hero_names[1], Color(0.92, 0.55, 0.48)]]
	for hc in head_cols:
		var hl: Label = _end_label(str(hc[0]), 15, hc[1], MenuStyle.item_font())
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if str(hc[0]) != "" else HORIZONTAL_ALIGNMENT_LEFT
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(hl)
	var rows: Array = [
		[Loc.tr_pair("Шкода", "Damage"), str(side_damage_dealt[0]), str(side_damage_dealt[1])],
		[Loc.s("Зцілення"), str(side_healing_done[0]), str(side_healing_done[1])],
		[Loc.s("Знищено загонів"), str(side_stacks_killed[0]), str(side_stacks_killed[1])],
		[Loc.s("Лишилось"), Loc.s("%d загонів · %d") % [p1_stacks, p1_units], Loc.s("%d загонів · %d") % [p2_stacks, p2_units]],
	]
	for r in rows:
		for i in range(3):
			var l: Label = _end_label(str(r[i]), 17, Color(0.93, 0.89, 0.80) if i == 0 else Color(1.0, 0.95, 0.84), MenuStyle.body_font() if i == 0 else MenuStyle.font("AlegreyaSans-Bold"))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(l)
	if mvp_dmg > 0:
		var mvp: Label = _end_label(Loc.s("Найкращий загін бою: %s — %d урону, %d вбито") % [mvp_name.substr(2) if mvp_name.length() > 2 else mvp_name, mvp_dmg, mvp_kills], 15, Color(0.72, 0.67, 0.58))
		sheet.add_child(mvp)

	if not _end_rows.is_empty() or not _last_end_rew.is_empty():
		var box: PanelContainer = PanelContainer.new()
		var bsb: StyleBoxFlat = StyleBoxFlat.new()
		bsb.bg_color = Color(0.10, 0.08, 0.06, 0.9)
		bsb.border_color = Color(0.79, 0.64, 0.29)
		bsb.border_width_left = 3
		bsb.set_corner_radius_all(3)
		bsb.content_margin_left = 14
		bsb.content_margin_right = 12
		bsb.content_margin_top = 8
		bsb.content_margin_bottom = 8
		box.add_theme_stylebox_override("panel", bsb)
		sheet.add_child(box)
		var rv: VBoxContainer = VBoxContainer.new()
		rv.add_theme_constant_override("separation", 6)
		box.add_child(rv)
		rv.add_child(_end_label(Loc.tr_pair("Нагороди", "Rewards"), 18, Color(0.93, 0.76, 0.40), MenuStyle.item_font()))
		_pending_end_xp_bars.clear()
		if not _last_end_rew.is_empty():
			var prof_now: Dictionary = ProgressionSystem.load_profile()
			var g_gain: int = int(_last_end_rew.get("glory_gain", 0))
			var gxp: int = int(_last_end_rew.get("glory_xp", int(prof_now.get("glory_xp", 0))))
			var g_prev_xp: int = maxi(0, gxp - g_gain)
			var glvl: int = int(_last_end_rew.get("new_glory_lvl", ProgressionSystem.get_glory_level(gxp)))
			var g_up: bool = glvl > int(_last_end_rew.get("prev_glory_lvl", glvl))
			var g_in: int = gxp % ProgressionSystem.GLORY_PER_LEVEL
			var g_prev_in: int = g_prev_xp % ProgressionSystem.GLORY_PER_LEVEL
			var g_is_max: bool = glvl >= ProgressionSystem.MAX_GLORY_LEVEL
			var g_from_pct: float = 1.0 if (g_is_max and not g_up) else float(g_prev_in) / float(ProgressionSystem.GLORY_PER_LEVEL)
			var g_to_pct: float = 1.0 if g_is_max else float(g_in) / float(ProgressionSystem.GLORY_PER_LEVEL)
			var g_lbl: String = Loc.s("🏅 Шлях слави · Рв.%d  (+%d)%s") % [glvl, g_gain, Loc.s("  ⬆️ НОВИЙ РІВЕНЬ!") if g_up else ""]
			var g_bar_txt: String = Loc.s("👑 МАКС") if g_is_max else "%d / %d" % [g_in, ProgressionSystem.GLORY_PER_LEVEL]
			rv.add_child(_make_end_xp_bar(g_from_pct, g_to_pct, g_up, Color(0.90, 0.68, 0.18, 0.96), g_lbl, g_bar_txt))
			if _last_end_hero_id != "":
				var mp: Dictionary = ProgressionSystem.get_hero_mastery_progress(_last_end_hero_id, prof_now)
				var h_gain: int = int(_last_end_rew.get("hero_xp_gain", 0))
				var mlvl: int = int(mp["lvl"])
				var prev_mlvl: int = int(_last_end_rew.get("prev_mastery_lvl", mlvl))
				var m_up: bool = mlvl > prev_mlvl
				var prev_xp: int = maxi(0, int(mp["xp"]) - h_gain)
				var prev_floor: int = ProgressionSystem.MASTERY_THRESHOLDS[clampi(prev_mlvl - 1, 0, ProgressionSystem.MASTERY_THRESHOLDS.size() - 1)]
				var prev_next: int = ProgressionSystem.MASTERY_THRESHOLDS[clampi(prev_mlvl, 0, ProgressionSystem.MASTERY_THRESHOLDS.size() - 1)]
				var m_from_pct: float = 1.0 if prev_mlvl >= ProgressionSystem.MASTERY_THRESHOLDS.size() else clampf(float(prev_xp - prev_floor) / float(maxi(1, prev_next - prev_floor)), 0.0, 1.0)
				var m_lbl: String = Loc.s("👑 %s · Рв.%d  (+%d XP)%s") % [hero_names[0], mlvl, h_gain, Loc.s("  ⭐ НОВИЙ РІВЕНЬ!") if m_up else ""]
				var m_bar_txt: String = Loc.s("👑 МАКС") if bool(mp["is_max"]) else "%d / %d XP" % [int(mp["cur"]), int(mp["need"])]
				rv.add_child(_make_end_xp_bar(m_from_pct, float(mp["pct"]), m_up, Color(0.28, 0.60, 0.95, 0.96) if mlvl < 3 else Color(0.95, 0.76, 0.24, 0.96), m_lbl, m_bar_txt))
		for row_v in _end_rows:
			var row: Array = row_v as Array
			if str(row[0]) == "":
				var note: Label = _end_label(str(row[1]), 14, Color(0.92, 0.86, 0.72))
				note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				note.custom_minimum_size.x = 520
				rv.add_child(note)
				continue
			var h: HBoxContainer = HBoxContainer.new()
			var a: Label = _end_label(str(row[0]), 15, Color(0.84, 0.80, 0.72))
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(a)
			var b: Label = _end_label(str(row[1]), 15, Color(1.0, 0.92, 0.70), MenuStyle.font("AlegreyaSans-Bold"))
			h.add_child(b)
			rv.add_child(h)

	# Buttons: the next step first and bright, the rest quiet.
	var is_run: bool = MatchState.mode == "run"
	btn_new_draft.text = Loc.tr_pair("До мапи Походу", "To Run Map") if is_run else Loc.tr_pair("Новий драфт", "New Draft")
	btn_rematch.text = Loc.s("Реванш (ті ж армії)")
	btn_end_menu.text = Loc.s("Головне меню")
	btn_end_feedback.text = Loc.s("Залишити відгук")
	btn_copy_build.text = btn_copy_build.text.substr(2).strip_edges() if btn_copy_build.text.begins_with("📋") or btn_copy_build.text.begins_with("📅") else btn_copy_build.text
	MenuStyle.style_primary(btn_new_draft if btn_new_draft.visible else btn_end_menu, 22)
	(btn_new_draft if btn_new_draft.visible else btn_end_menu).alignment = HORIZONTAL_ALIGNMENT_CENTER
	for b in [btn_rematch, btn_end_feedback, btn_copy_build, btn_end_menu]:
		if b == btn_end_menu and not btn_new_draft.visible:
			continue
		MenuStyle.style_quiet(b, 16, true)
		b.custom_minimum_size.y = 40
	# Primary button goes right under the sheet; small extras share one row.
	var prim: Button = btn_new_draft if btn_new_draft.visible else btn_end_menu
	vbox.move_child(prim, sheet.get_index() + 1)
	var row: HBoxContainer = vbox.get_node_or_null("EndExtraRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "EndExtraRow"
		row.add_theme_constant_override("separation", 8)
		vbox.add_child(row)
		for b in [btn_end_feedback, btn_copy_build]:
			b.get_parent().remove_child(b)
			row.add_child(b)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.move_child(row, vbox.get_child_count() - 1)
	btn_end_feedback.add_theme_font_size_override("font_size", 14)
	btn_copy_build.add_theme_font_size_override("font_size", 14)
	btn_copy_build.text = Loc.s("Скопіювати результат") if _last_daily_share_text != "" else Loc.s("Код армії для друга")


func _make_end_xp_bar(from_pct: float, to_pct: float, leveled_up: bool, fill_col: Color, title_txt: String, bar_txt: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var tl := _end_label(title_txt, 14, Color(0.98, 0.92, 0.72))
	box.add_child(tl)
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, 18)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pb := ProgressBar.new()
	pb.set_anchors_preset(Control.PRESET_FULL_RECT)
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.show_percentage = false
	var start_val: float = clampf(from_pct * 100.0, 0.0, 100.0)
	var target_val: float = clampf(to_pct * 100.0, 0.0, 100.0)
	pb.value = start_val if UIFx.enabled(get_tree()) else target_val
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.045, 0.04, 0.95)
	bg.border_color = Color(0.45, 0.38, 0.24, 0.75)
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
	lbl.text = bar_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	wrap.add_child(lbl)
	box.add_child(wrap)
	_pending_end_xp_bars.append({ "pb": pb, "from": start_val, "to": target_val, "up": leveled_up })
	return box


## Plays smooth Hearthstone-style XP bar fills AFTER the EndOverlay pops in!
func _play_end_xp_bar_anims() -> void:
	if not UIFx.enabled(get_tree()):
		return
	for i in range(_pending_end_xp_bars.size()):
		var item: Dictionary = _pending_end_xp_bars[i] as Dictionary
		var pb: ProgressBar = item["pb"] as ProgressBar
		if pb == null or not is_instance_valid(pb):
			continue
		var from_v: float = float(item["from"])
		var to_v: float = float(item["to"])
		var up: bool = bool(item["up"])
		var delay_s: float = 0.35 + float(i) * 0.22
		pb.value = from_v
		var tw := create_tween()
		tw.tween_interval(delay_s)
		if up:
			tw.tween_property(pb, "value", 100.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void:
				SoundFX.play(self, "buff", -4.0)
				if is_instance_valid(pb) and to_v < 99.5:
					pb.value = 0.0
			)
			if to_v < 99.5:
				tw.tween_property(pb, "value", to_v, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(pb, "value", to_v, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _end_label(text: String, size: int, color: Color, f: Font = null) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var ff: Font = f if f != null else MenuStyle.body_font()
	if ff != null:
		l.add_theme_font_override("font", ff)
	return l
