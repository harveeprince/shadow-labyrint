extends Control

## «Похід Лабіринтом» map: 3 floors from bottom (floor 1) to top (floor 3), the army on the left.
## The UI is built in code so that floors and steps follow RunState.FLOOR_LAYOUT.

const NODE_MIN_SIZE: Vector2 = Vector2(210, 96)

var loader: DataLoader = DataLoader.new()
var _map_scroll: ScrollContainer
var _floors_box: VBoxContainer
var _army_label: Label
var _army_portrait: TextureRect
var _army_name: Label
var _title_label: Label
var _result_overlay: ColorRect
var _camp_overlay: ColorRect
var _hero_overlay: ColorRect
var _node_buttons: Dictionary = {} # node id -> Button
var _hero_token: Control = null
var _hero_sprite: TextureRect = null
var _hero_dust: CPUParticles2D = null
var _hero_running: bool = false
var _run_t: float = 0.0
var _hero_anchor_id: String = "" # node the hero stands at ("" = the entrance below floor 1)
## Screenshots and tests run as scripts; this lets a screenshot script see the run animation.
static var force_animations: bool = false


func _ready() -> void:
	UIFx.install(self)
	theme = MenuStyle.menu_theme()
	loader.load_all("res://data/game_data.json")
	SoundFX.ensure_ambient_music(self)
	if not RunState.ensure_loaded():
		get_tree().change_scene_to_file.call_deferred("res://scenes/menus/MainMenu.tscn")
		return
	# Quitting a run battle before its first turn leaves no battle save: the node is simply free again.
	if str(RunState.data.get("current_node", "")) != "" and not _has_run_battle_save():
		RunState.data["current_node"] = ""
		RunState.save()
	_build_ui()
	SoundFX.play_music_theme(self, "menu")
	_refresh()
	# The floors appear one by one, from the entrance up to the Boss.
	var floors: Array = _floors_box.get_children()
	floors.reverse()
	UIFx.stagger_in(floors, 0.07)


func _has_run_battle_save() -> bool:
	var bs: Dictionary = BattleSave.load_save()
	return not bs.is_empty() and str((bs.get("match", {}) as Dictionary).get("mode", "")) == "run"


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.035, 0.03, 0.028, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art_path: String = "res://assets/environments/forest_ruins_arena.png"
	if ResourceLoader.exists(art_path):
		var art: TextureRect = TextureRect.new()
		art.texture = load(art_path)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.30, 0.28, 0.30, 1.0)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	margin.add_child(root_v)

	# Top bar: title + home button
	var top: HBoxContainer = HBoxContainer.new()
	root_v.add_child(top)
	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_font_override("font", MenuStyle.display_font(2))
	_title_label.add_theme_color_override("font_color", Color(0.97, 0.82, 0.48))
	top.add_child(_title_label)
	var btn_home: Button = Button.new()
	btn_home.name = "BtnHome"
	btn_home.text = Loc.tr_pair("В меню  ·  похід збережено", "Menu  ·  run saved")
	MenuStyle.style_quiet(btn_home, 16, true)
	btn_home.custom_minimum_size = Vector2(240, 48)
	btn_home.pressed.connect(_go_menu)
	top.add_child(btn_home)

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_v.add_child(body)

	# Army panel
	var army_panel: PanelContainer = PanelContainer.new()
	army_panel.custom_minimum_size = Vector2(300, 0)
	army_panel.add_theme_stylebox_override("panel", _panel_style())
	body.add_child(army_panel)
	var army_scroll: ScrollContainer = ScrollContainer.new()
	army_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	army_panel.add_child(army_scroll)
	var army_v: VBoxContainer = VBoxContainer.new()
	army_v.add_theme_constant_override("separation", 6)
	army_scroll.add_child(army_v)
	_army_portrait = TextureRect.new()
	_army_portrait.custom_minimum_size = Vector2(0, 110)
	_army_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_army_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	army_v.add_child(_army_portrait)
	_army_name = Label.new()
	_army_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_army_name.add_theme_font_override("font", MenuStyle.display_font(1))
	_army_name.add_theme_font_size_override("font_size", 22)
	_army_name.add_theme_color_override("font_color", Color(0.97, 0.82, 0.48))
	army_v.add_child(_army_name)
	# Tap the portrait or this button: the hero card with stats, spells, talents and artifacts.
	_army_portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	_army_portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_army_portrait.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_show_hero_card()
	)
	var hero_btn: Button = Button.new()
	hero_btn.name = "BtnHeroCard"
	hero_btn.text = Loc.tr_pair("👑 Герой і артефакти", "👑 Hero & Artifacts")
	MenuStyle.style_quiet(hero_btn, 15, true)
	hero_btn.custom_minimum_size = Vector2(0, 36)
	hero_btn.pressed.connect(_show_hero_card)
	army_v.add_child(hero_btn)
	army_v.add_child(MenuStyle.fade_line(260.0, 0.6))
	_army_label = Label.new()
	_army_label.name = "ArmyLabel"
	_army_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_army_label.custom_minimum_size = Vector2(260, 0)
	_army_label.add_theme_font_size_override("font_size", 16)
	army_v.add_child(_army_label)

	# Map: floors stacked so that floor 1 is at the bottom and the Boss at the top.
	_map_scroll = ScrollContainer.new()
	_map_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_map_scroll)
	_floors_box = VBoxContainer.new()
	_floors_box.name = "FloorsBox"
	_floors_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floors_box.add_theme_constant_override("separation", 18)
	_map_scroll.add_child(_floors_box)

	_camp_overlay = ColorRect.new()
	_camp_overlay.name = "CampOverlay"
	_camp_overlay.color = Color(0, 0, 0, 0.72)
	_camp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camp_overlay.visible = false
	add_child(_camp_overlay)

	_hero_overlay = ColorRect.new()
	_hero_overlay.name = "HeroOverlay"
	_hero_overlay.color = Color(0, 0, 0, 0.72)
	_hero_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_overlay.visible = false
	_hero_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_hero_overlay.visible = false # a tap outside the card closes it
	)
	add_child(_hero_overlay)

	_result_overlay = ColorRect.new()
	_result_overlay.name = "ResultOverlay"
	_result_overlay.color = Color(0, 0, 0, 0.72)
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.visible = false
	add_child(_result_overlay)


func _refresh() -> void:
	var d: Dictionary = RunState.data
	var total: int = RunState.total_battles()
	var won: int = int(d.get("battles_won", 0))
	_title_label.text = Loc.tr_pair("🗺️ Похід Лабіринтом — пройдено боїв: %d / %d", "🗺️ Labyrinth Run — battles won: %d / %d") % [won, total]
	if RunState.difficulty() != "normal":
		_title_label.text = Loc.tr_pair("%s %s — пройдено боїв: %d / %d", "%s %s — battles won: %d / %d") % [str(RunState.diff()["icon"]), Loc.s(str(RunState.diff()["name"])), won, total]
	if RunState.is_weekly():
		var wk: Dictionary = d["weekly"] as Dictionary
		_title_label.text = Loc.tr_pair("🗓️ Тижневий виклик • %s %s — боїв: %d / %d", "🗓️ Weekly Challenge • %s %s — battles: %d / %d") % [str(wk.get("rule_icon", "")), str(wk.get("rule_name", "")), won, total]
	_refresh_army()
	_rebuild_floors()
	_place_hero.call_deferred()
	var was_open: bool = _camp_overlay.visible or _result_overlay.visible
	var prev_kind: String = _overlay_kind
	_overlay_kind = ""
	_camp_overlay.visible = false
	if not RunState.is_active():
		_show_result()
	elif RunState.has_pending_reward():
		_show_reward()
	elif RunState.has_pending_riddle():
		_show_riddle()
	elif RunState.has_pending_ambush():
		_show_ambush()
	elif RunState.has_pending_camp():
		_show_camp()
	else:
		# Show the current floor: the map scrolls bottom-up, so start near the bottom.
		_scroll_to_current.call_deferred()
	# A window that just opened (or changed to another one) pops in; a window that is only
	# redrawn after a click inside it (hiring, healing) stays still.
	if _overlay_kind != "" and (not was_open or _overlay_kind != prev_kind):
		UIFx.show_overlay(_result_overlay if _overlay_kind == "result" else _camp_overlay)


var _overlay_kind: String = ""


func _refresh_army() -> void:
	var build: Dictionary = RunState.data.get("build", {})
	var hero: Dictionary = loader.get_hero(str(build.get("heroId", "")))
	var lines: Array[String] = []
	var hp: String = "res://assets/heroes/%s.png" % str(build.get("heroId", ""))
	_army_portrait.texture = load(hp) if ResourceLoader.exists(hp) else null
	_army_name.text = str(hero.get("name", Loc.tr_pair("Герой", "Hero")))
	lines.append(Loc.tr_pair("💰 Золото походу: %d", "💰 Run Gold: %d") % RunState.gold())
	var art: Dictionary = loader.get_artifact_set(str(build.get("artifactSetId", "")))
	if not art.is_empty():
		lines.append("🗡️ %s" % str(art.get("name", "")))
	var worn: Array = build.get("artifacts", []) as Array if typeof(build.get("artifacts")) == TYPE_ARRAY else []
	if not worn.is_empty():
		var icons: Array[String] = []
		for pid_v in worn:
			icons.append(str(ArtifactItems.get_piece(str(pid_v), loader).get("icon", "🗡️")))
		lines.append(Loc.tr_pair("🧰 Артефакти: %s", "🧰 Artifacts: %s") % " ".join(icons))
	var sp_names: Array[String] = []
	for sid_v in (build.get("spellIds", []) as Array):
		sp_names.append(str(loader.get_spell(str(sid_v)).get("icon", "🔮")))
	lines.append(Loc.tr_pair("📜 Закляття: %s", "📜 Spells: %s") % " ".join(sp_names))
	var t_names: Array[String] = []
	for tid_v in (build.get("talentIds", []) as Array):
		t_names.append(str(loader.get_talent(str(tid_v)).get("name", "")))
	if not t_names.is_empty():
		lines.append("⭐ %s" % ", ".join(t_names))
	lines.append("")
	lines.append(Loc.tr_pair("⚔️ Армія (%d бійців):", "⚔️ Army (%d troops):") % RunState.army_unit_total())
	var now: Dictionary = {}
	for slot_v in RunState.army():
		now[str((slot_v as Dictionary).get("unitId", ""))] = int((slot_v as Dictionary).get("count", 0))
	for slot_v in (RunState.data.get("start_army", []) as Array):
		var slot: Dictionary = slot_v as Dictionary
		var uid: String = str(slot.get("unitId", ""))
		var u: Dictionary = loader.get_unit(uid)
		var start_cnt: int = int(slot.get("count", 0))
		var cur: int = int(now.get(uid, 0))
		var nm: String = "%s %s" % [str(u.get("icon", "")), str(u.get("name", uid))]
		if cur <= 0:
			lines.append(Loc.tr_pair("☠️ %s — загинули", "☠️ %s — fallen") % nm)
		elif cur < start_cnt:
			lines.append("%s ×%d / %d" % [nm, cur, start_cnt])
		else:
			lines.append("%s ×%d" % [nm, cur])
	var res_list: Array = RunState.reserve()
	if not res_list.is_empty():
		lines.append("")
		lines.append(Loc.tr_pair("⏳ Резерв (по одному після кожної перемоги):", "⏳ Reserves (1 joins after each victory):"))
		for r_v in res_list:
			var ru: Dictionary = loader.get_unit(str((r_v as Dictionary).get("unitId", "")))
			lines.append("   %s %s" % [str(ru.get("icon", "")), str(ru.get("name", ""))])
	lines.append("")
	lines.append(Loc.tr_pair("Загиблі не повертаються самі. Після кожного Стража чекає Табір.", "Fallen troops don't auto-revive. A Camp awaits after each Guardian."))
	_army_label.text = "\n".join(lines)


func _rebuild_floors() -> void:
	for c in _floors_box.get_children():
		_floors_box.remove_child(c)
		c.queue_free()
	_node_buttons.clear()
	for f in range(RunState.floor_count() - 1, -1, -1):
		var layout: Dictionary = RunState.FLOOR_LAYOUT[f]
		var panel: PanelContainer = PanelContainer.new()
		panel.name = "Floor%d" % (f + 1)
		panel.add_theme_stylebox_override("panel", _panel_style(f == int(RunState.data.get("floor", 0))))
		_floors_box.add_child(panel)
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		panel.add_child(v)
		var hdr: Label = Label.new()
		hdr.text = "%s %s · %s" % [str(layout["medal"]), Loc.s(str(layout["name"])), Loc.s(str(layout["difficulty"]))]
		hdr.add_theme_font_override("font", MenuStyle.item_font())
		hdr.add_theme_font_size_override("font_size", 20)
		hdr.add_theme_color_override("font_color", Color(0.96, 0.82, 0.42))
		v.add_child(hdr)
		var steps: Array = RunState.steps_on_floor(f)
		# Inside a floor too: the first step at the bottom, the floor's end fight at the top.
		for s in range(steps.size() - 1, -1, -1):
			var row: HBoxContainer = HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 12)
			v.add_child(row)
			for n_v in (steps[s] as Array):
				row.add_child(_make_node_button(n_v as Dictionary))


func _make_node_button(node: Dictionary) -> Button:
	var b: Button = Button.new()
	var nid: String = str(node.get("id", ""))
	b.name = "Node_" + nid
	b.custom_minimum_size = NODE_MIN_SIZE
	var st: String = RunState.node_state(node)
	var fac_name: String = _faction_short(str(node.get("faction", "")))
	var eb: Dictionary = node.get("enemy_build", {})
	var e_hero: Dictionary = loader.get_hero(str(eb.get("heroId", "")))
	var arena_lbl: String = ArenaScenarios.get_display_label(str(node.get("arena", "ruins")))
	var mark: String = ""
	match st:
		"done": mark = "✅ "
		"lost": mark = "💀 "
		"fighting": mark = "⏳ "
	if RunState.is_battle_kind(str(node.get("kind", "battle"))):
		b.text = Loc.s("%s%s\n%s • %s\n👥 %d ворогів • %s") % [
			mark, RunState.node_title(node), fac_name, str(e_hero.get("name", "?")),
			RunState.army_size_of(eb), arena_lbl
		]
	else:
		b.text = "%s%s" % [mark, RunState.node_title(node)]
	MenuStyle.style_card(b, _kind_color(str(node.get("kind", "battle"))), 15, NODE_MIN_SIZE.y)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.disabled = not (st == "available" or st == "fighting") or RunState.is_map_blocked()
	if st == "available" or st == "fighting":
		# The way on: a gold frame all round.
		var on: StyleBoxFlat = (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		on.set_border_width_all(2)
		on.border_width_left = 4
		on.border_color = Color(0.97, 0.80, 0.42)
		on.bg_color = Color(0.17, 0.13, 0.09, 0.95)
		b.add_theme_stylebox_override("normal", on)
		b.add_theme_stylebox_override("disabled", on)
	elif st == "done":
		b.modulate = Color(0.78, 0.76, 0.72, 0.85)
	elif st == "skipped" or st == "locked" or st == "lost":
		b.modulate = Color(0.62, 0.62, 0.66, 0.75 if st == "locked" else 0.45)
	b.pressed.connect(_on_node_pressed.bind(nid))
	_node_buttons[nid] = b
	return b


func _kind_color(kind: String) -> Color:
	match kind:
		"guard": return Color(0.90, 0.55, 0.20)
		"boss": return Color(0.86, 0.20, 0.18)
		"altar": return Color(0.62, 0.48, 0.90)
		"treasury": return Color(0.95, 0.78, 0.30)
		"riddle": return Color(0.35, 0.72, 0.72)
	return Color(0.72, 0.30, 0.24)


func _panel_style(highlight: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.042, 0.035, 0.86)
	sb.border_color = Color(0.80, 0.63, 0.30, 0.75) if highlight else Color(0.55, 0.45, 0.26, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 14)
	return sb


func _event_hint(_kind: String) -> String:
	return ""


func _faction_short(fid: String) -> String:
	for f_v in (loader.raw_data.get("factions", []) as Array):
		var f: Dictionary = f_v as Dictionary
		if str(f.get("id", "")) == fid:
			return str(f.get("shortName", fid))
	return fid


func _scroll_to_current() -> void:
	if _map_scroll == null or not is_inside_tree():
		return
	await get_tree().process_frame
	if _map_scroll == null or not is_inside_tree():
		return
	var avail: Array = RunState.available_nodes()
	if avail.is_empty():
		return
	var b: Button = _node_buttons.get(str((avail[0] as Dictionary).get("id", ""))) as Button
	if b == null or not is_instance_valid(b):
		return
	var content_y: float = b.global_position.y - _floors_box.global_position.y
	var center_y: int = int(round(content_y + b.size.y * 0.5 - _map_scroll.size.y * 0.5))
	_map_scroll.scroll_vertical = maxi(0, center_y)


func _on_node_pressed(node_id: String) -> void:
	SoundFX.play(self, "click")
	# A battle already under way on this node is continued, not started over.
	if str(RunState.data.get("current_node", "")) == node_id and _has_run_battle_save():
		MatchState.reset()
		BattleSave.pending_resume = BattleSave.load_save()
		UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
		return
	if _hero_running:
		return
	if _anim_enabled() and _hero_token != null and _node_buttons.has(node_id):
		await _run_hero_to(node_id)
	var node: Dictionary = RunState.find_node(node_id)
	if not RunState.is_battle_kind(str(node.get("kind", ""))):
		var msg: String = RunState.visit_event(node_id)
		if msg != "":
			_toast(msg)
		_refresh()
		return
	MatchState.reset()
	if RunState.begin_node(node_id):
		UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")


## Messages (event results, a chest, a new hero...) appear as a card in the middle of the
## screen and stay long enough to read; a tap on the card closes it earlier.
func _toast(msg: String) -> void:
	UIFx.toast(self, msg)


func _show_result() -> void:
	_overlay_kind = "result"
	for c in _result_overlay.get_children():
		c.queue_free()
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var won_run: bool = str(RunState.data.get("status", "")) == "won"
	var title: Label = Label.new()
	title.name = "ResultTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_font_override("font", MenuStyle.display_font(2))
	title.text = Loc.tr_pair("Лабіринт пройдено", "Labyrinth Conquered") if won_run else Loc.tr_pair("Похід завершено", "Run Ended")
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45) if won_run else Color(1.0, 0.5, 0.45))
	v.add_child(title)
	var medals: Array[String] = []
	var floors_done: int = int(RunState.data.get("floor", 0))
	for f in range(mini(floors_done, RunState.FLOOR_LAYOUT.size())):
		medals.append(str((RunState.FLOOR_LAYOUT[f] as Dictionary)["medal"]))
	var info: Label = Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = Loc.s("Пройдено боїв: %d з %d\nПоверхи: %s\nСлава за кожен бій уже зарахована.") % [
		int(RunState.data.get("battles_won", 0)), RunState.total_battles(),
		(" ".join(medals)) if not medals.is_empty() else Loc.s("жодного")
	]
	if int(RunState.data.get("gold_glory", 0)) > 0:
		info.text += Loc.s("\nЗалишок золота (%d) перетворився на +%d Слави.") % [RunState.gold(), int(RunState.data["gold_glory"])]
	v.add_child(info)
	if RunState.is_weekly():
		var wr: Dictionary = RunState.data.get("weekly_result", {}) as Dictionary
		var wl: Label = Label.new()
		wl.name = "WeeklyScore"
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.add_theme_font_size_override("font_size", 20)
		wl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))
		var wtxt: String = Loc.s("🗓️ Тижневий виклик: %d очок") % int(RunState.data.get("weekly_score", RunState.weekly_score()))
		wtxt += (Loc.s("  •  🆕 новий рекорд тижня!") if bool(wr.get("new_best", false)) else Loc.s("  •  рекорд тижня %d") % int(wr.get("best", 0)))
		if bool(wr.get("badge", false)):
			wtxt += Loc.s("\n🏵️ Знак тижня отримано: +%d Слави") % int(wr.get("glory", 0))
		wl.text = wtxt
		v.add_child(wl)
		var share: Button = Button.new()
		share.name = "BtnWeeklyShare"
		share.text = Loc.s("📋 Скопіювати результат для друзів")
		share.custom_minimum_size = Vector2(0, 46)
		share.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(RunState.weekly_share_text())
			share.text = Loc.s("✅ Скопійовано")
		)
		v.add_child(share)
	var btn: Button = Button.new()
	btn.name = "BtnFinishRun"
	btn.text = Loc.tr_pair("Завершити похід", "Finish Run")
	MenuStyle.style_primary(btn, 22)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.pressed.connect(func() -> void:
		RunState.clear()
		_go_menu()
	)
	v.add_child(btn)
	_result_overlay.visible = true


## A centered card on an overlay, returns the VBox to fill.
var _overlay_w: float = 600.0


## The hero card: stats with everything worn, spells, talents, artifacts by slot and set progress.
func _show_hero_card() -> void:
	var build: Dictionary = RunState.data.get("build", {}) as Dictionary
	if build.is_empty():
		return
	var hero: Dictionary = loader.get_hero(str(build.get("heroId", "")))
	var st: Dictionary = MatchState.resolve_build_stats(build, loader)
	var v: VBoxContainer = _overlay_card(_hero_overlay, 700)
	var spec: Dictionary = {
		"name": str(hero.get("name", Loc.tr_pair("Герой", "Hero"))),
		"subtitle": str(hero.get("title", "")),
		"stats": [
			[Loc.tr_pair("Атака", "Attack"), "+%d" % int(st.get("attack", 0))],
			[Loc.tr_pair("Захист", "Defense"), "+%d" % int(st.get("defense", 0))],
			[Loc.tr_pair("Сила магії", "Spell Power"), str(int(st.get("spell_power", 0)))],
			[Loc.tr_pair("Мана", "Mana"), str(int(st.get("max_mana", 0)))],
			[Loc.tr_pair("Швидкість", "Speed"), "+%d" % int(st.get("speed", 0))],
			[Loc.tr_pair("Удача", "Luck"), "+%d%%" % int(st.get("luck", 0))],
			[Loc.tr_pair("Опір магії", "Magic Resist"), "+%d%%" % int(st.get("magic_resist", 0))]
		],
		"ability_title": Loc.tr_pair("Пасивка", "Passive"),
		"ability": str(hero.get("passiveDesc", "")),
	}
	v.add_child(StatSheet.build(spec, 16, _overlay_w - 60.0))

	_section(v, Loc.tr_pair("🧰 Артефакти", "🧰 Artifacts"))
	var worn: Array = RunState.worn_artifacts()
	if worn.is_empty():
		_left_text(v, Loc.tr_pair(
			"Поки що жодного. Артефакти випадають у нагородах Стражів і на Вівтарях: по одній речі, а зібраний сет дає ще й бонус.",
			"None yet. Artifacts drop from Guardians and Altars — collect a full set for a bonus."
		))
	else:
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		v.add_child(grid)
		for pid_v in worn:
			var p: Dictionary = ArtifactItems.get_piece(str(pid_v), loader)
			var cell: Label = Label.new()
			cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cell.custom_minimum_size.x = (_overlay_w - 80.0) / 2.0
			cell.add_theme_font_override("font", MenuStyle.body_font())
			cell.text = "%s %s  ·  %s\n%s" % [str(p.get("icon", "")), str(p.get("name", "")), ArtifactItems.slot_name(str(p.get("slot", ""))),
				ArtifactItems.describe_bonus(p.get("bonus", {}) as Dictionary)]
			grid.add_child(cell)
		for sp_v in ArtifactItems.set_progress(worn, loader):
			var sb: Dictionary = loader.get_artifact_set(str(sp_v["set"])).get("setBonus", {}) as Dictionary
			var l: Label = _left_text(v, Loc.s("%s  %d/%d  —  повний сет: %s%s") % [str(sp_v["name"]), int(sp_v["have"]), int(sp_v["total"]),
				ArtifactItems.describe_bonus(sb), Loc.s("  ✅ діє") if bool(sp_v["complete"]) else ""])
			l.add_theme_color_override("font_color", MenuStyle.GOLD if bool(sp_v["complete"]) else MenuStyle.INK_MUTED)

	_section(v, Loc.tr_pair("📜 Закляття", "📜 Spells"))
	for sid_v in (build.get("spellIds", []) as Array):
		var sp: Dictionary = loader.get_spell(str(sid_v))
		_left_text(v, "%s %s — %s" % [str(sp.get("icon", "🔮")), str(sp.get("name", "")), str(sp.get("desc", ""))])
	_section(v, Loc.tr_pair("⭐ Таланти", "⭐ Talents"))
	var tal: Array = build.get("talentIds", []) as Array
	if tal.is_empty():
		_left_text(v, Loc.tr_pair("Поки що жодного: таланти дають Вівтарі та Стражі.", "None yet: earned at Altars and from Guardians."))
	for tid_v in tal:
		var t: Dictionary = loader.get_talent(str(tid_v))
		_left_text(v, "%s %s — %s" % [str(t.get("icon", "⭐")), str(t.get("name", "")), str(t.get("desc", ""))])
	_button(v, "BtnHeroClose", Loc.tr_pair("Закрити", "Close"), func() -> void: _hero_overlay.visible = false, 46)
	move_child(_hero_overlay, get_child_count() - 1)
	UIFx.show_overlay(_hero_overlay)


func _section(v: VBoxContainer, text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", MenuStyle.item_font())
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", MenuStyle.GOLD)
	v.add_child(l)


func _left_text(v: VBoxContainer, text: String) -> Label:
	var l: Label = _text(v, text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_override("font", MenuStyle.body_font())
	return l


func _overlay_card(overlay: ColorRect, width: float) -> VBoxContainer:
	_overlay_w = width
	for c in overlay.get_children():
		c.queue_free()
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE # taps beside the card reach the overlay
	overlay.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.custom_minimum_size = Vector2(width, 0)
	card.add_theme_stylebox_override("panel", _card_style())
	center.add_child(card)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width - 20, 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size.x = width - 56.0
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	overlay.visible = true
	_fit_overlay.call_deferred(scroll, v)
	return v


## The card is as tall as what it holds, up to the screen; only then it scrolls.
func _fit_overlay(scroll: ScrollContainer, v: VBoxContainer) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(v):
		return
	var max_h: float = get_viewport_rect().size.y - 90.0
	scroll.custom_minimum_size.y = minf(max_h, v.get_combined_minimum_size().y + 4.0)


func _card_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.042, 0.97)
	sb.border_color = Color(0.80, 0.63, 0.30, 0.9)
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 24
	sb.content_margin_right = 16
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	return sb


func _title(v: VBoxContainer, text: String, color: Color = Color(1.0, 0.82, 0.42)) -> void:
	var t: Label = Label.new()
	t.text = text
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = _overlay_w - 60.0
	t.add_theme_font_size_override("font_size", 26)
	t.add_theme_font_override("font", MenuStyle.display_font(1))
	t.add_theme_color_override("font_color", color)
	v.add_child(t)
	var line: TextureRect = MenuStyle.fade_line(400.0, 0.5)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(line)


func _text(v: VBoxContainer, text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _overlay_w - 60.0
	v.add_child(l)
	return l


func _button(v: VBoxContainer, name_s: String, text: String, cb: Callable, h: float = 52.0) -> Button:
	var b: Button = Button.new()
	b.name = name_s
	b.text = text
	b.custom_minimum_size = Vector2(0, h)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_card(b, Color(0.86, 0.66, 0.30), 17, h)
	b.custom_minimum_size.x = _overlay_w - 60.0
	b.pressed.connect(cb)
	v.add_child(b)
	return b


## 1-of-3 reward after a battle or at an Altar (uses the camp overlay layer).
func _show_reward() -> void:
	_overlay_kind = "reward"
	for o_v in (RunState.pending_reward().get("options", []) as Array):
		if str((o_v as Dictionary).get("type", "")) == "artifact":
			Hints.show_once.call_deferred(self, "artifact_sets")
			break
	var r: Dictionary = RunState.pending_reward()
	var v: VBoxContainer = _overlay_card(_camp_overlay, 640)
	_title(v, str(r.get("title", Loc.s("🎁 Нагорода"))))
	var opts: Array = r.get("options", []) as Array
	for i in range(opts.size()):
		var desc: String = RunState.describe_option(opts[i] as Dictionary, loader)
		_button(v, "BtnReward%d" % i, desc, func() -> void:
			SoundFX.play(self, "click")
			RunState.data["last_elite_glory"] = 0
			if RunState.choose_reward(i):
				_toast(Loc.s("🎁 Нагороду отримано:\n") + desc)
			_refresh()
			_toast_new_elite()
		, 64)


func _show_riddle() -> void:
	_overlay_kind = "riddle"
	var r: Dictionary = RunState.pending_riddle()
	var v: VBoxContainer = _overlay_card(_camp_overlay, 620)
	_title(v, str(r.get("title", Loc.s("❓ Загадка"))))
	_text(v, str(r.get("text", "")))
	var u: Dictionary = loader.get_unit(str(r.get("risky_loss_unit", "")))
	var risky_txt: String = str(r.get("risky_label", Loc.s("🗝️ Відкрити скриню: шанс на %d золота, або %s втратить до %d") % [
		int(r.get("risky_gold", 0)), str(u.get("name", Loc.s("стек"))), int(r.get("risky_loss", 0))
	]))
	var safe_txt: String = str(r.get("safe_label", Loc.s("🚶 Обійти обережно: +%d золота") % int(r.get("safe_gold", 0))))
	_button(v, "BtnRiddleRisky", risky_txt, _on_riddle.bind(true), 60)
	_button(v, "BtnRiddleSafe", safe_txt, _on_riddle.bind(false))


func _show_ambush() -> void:
	_overlay_kind = "ambush"
	var a: Dictionary = RunState.pending_ambush()
	var v: VBoxContainer = _overlay_card(_camp_overlay, 640)
	_title(v, str(a.get("title", Loc.tr_pair("🗿 ЗАСІДКА! Древній Колос (1000 HP)", "🗿 AMBUSH! Ancient Colossus (1000 HP)"))))
	_text(v, str(a.get("text", "")))
	SoundFX.play(self, "colossus_ambush", -2.0, 0.02)
	_button(v, "BtnAmbushFight", Loc.tr_pair("⚔️ Прийняти бій! (+180 золота, +80 Слави, легендарний трофей)", "⚔️ Fight! (+180 Gold, +80 Glory, legendary trophy)"), func() -> void:
		SoundFX.play(self, "click")
		MatchState.reset()
		if RunState.begin_ambush():
			UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
	, 64)
	var fee: int = mini(RunState.gold(), int(a.get("flee_fee", 0)))
	_button(v, "BtnAmbushFlee", Loc.tr_pair("🏃 Втекти без бою (-%d золота)", "🏃 Flee without fighting (-%d Gold)") % fee, func() -> void:
		SoundFX.play(self, "click")
		var msg: String = RunState.flee_ambush()
		if msg != "":
			_toast(msg)
		_refresh()
	, 52)


func _on_riddle(risky: bool) -> void:
	SoundFX.play(self, "click")
	var msg: String = RunState.answer_riddle(risky)
	if msg != "":
		_toast(msg)
	_refresh()


## Camp after a Guardian: one healing choice, hiring for run gold, one hero swap, then onward.
func _show_camp() -> void:
	_overlay_kind = "camp"
	# Three columns side by side, so the whole Camp fits one screen without scrolling.
	var v: VBoxContainer = _overlay_card(_camp_overlay, minf(1180.0, get_viewport_rect().size.x - 40.0))
	v.add_theme_constant_override("separation", 8)
	_title(v, Loc.tr_pair("🔥 Табір", "🔥 Camp"))
	_text(v, Loc.tr_pair("Відпочинок перед наступним поверхом. 💰 Золото походу: %d", "Rest before the next floor. 💰 Run Gold: %d") % RunState.gold())
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	v.add_child(cols)
	var col_w: float = (_overlay_w - 60.0 - 28.0) / 3.0

	# 1. Healing (one choice per Camp)
	var c1: VBoxContainer = _camp_column(cols, Loc.tr_pair("💚 Поповнення", "💚 Replenish"), col_w)
	var healed: bool = bool(RunState.data.get("camp_healed", false))
	if RunState.weekly_rule() == "no_heal":
		_col_text(c1, Loc.s("🩸 Тиждень без лікування: Табір не лікує."), col_w)
		healed = true
	elif healed:
		_col_text(c1, Loc.s("✅ Поповнення вже зроблено"), col_w)
	if not healed:
		var gain_all: int = RunState.camp_heal_all_gain()
		if gain_all > 0:
			_col_text(c1, Loc.s("Одне на Табір: всім потроху або одному повністю."), col_w)
			_col_button(c1, "BtnCampAll", Loc.s("Усім: половина нестачі (+%d)") % gain_all, _on_camp_choice.bind("all", ""), col_w, 44)
			for f_v in RunState.fallen_by_stack():
				var f: Dictionary = f_v as Dictionary
				if int(f["fallen"]) <= 0:
					continue
				var u: Dictionary = loader.get_unit(str(f["unitId"]))
				_col_button(c1, "BtnCampOne_" + str(f["unitId"]), "%s %s %d → %d" % [
					str(u.get("icon", "")), str(u.get("name", "")), int(f["now"]), int(f["start"])
				], _on_camp_choice.bind("one", str(f["unitId"])), col_w, 36)
		else:
			_col_text(c1, Loc.s("Усі загони повні."), col_w)

	# 2. Hiring and elites for gold
	var c2: VBoxContainer = _camp_column(cols, Loc.tr_pair("➕ Найм за золото", "➕ Hire for Gold"), col_w)
	for s_v in (RunState.data.get("start_army", []) as Array):
		var uid: String = str((s_v as Dictionary).get("unitId", ""))
		var u: Dictionary = loader.get_unit(uid)
		var cost: int = RunState.hire_cost(uid)
		var hb: Button = _col_button(c2, "BtnHire_" + uid, "%s %s +%d — 💰%d" % [str(u.get("icon", "")), str(u.get("name", "")), RunState.hire_count(uid), cost], func() -> void:
			if RunState.hire(uid):
				SoundFX.play(self, "click")
				_refresh()
		, col_w, 36)
		hb.disabled = RunState.gold() < cost
	for uid_v in RunState.elite_upgrade_offers():
		var euid: String = str(uid_v)
		var eu: Dictionary = loader.get_unit(euid)
		var ecost: int = RunState.elite_upgrade_cost(euid)
		var eb: Button = _col_button(c2, "BtnEliteUp_" + euid, Loc.s("⭐ %s → еліта — 💰%d") % [str(eu.get("name", "")), ecost], func() -> void:
			if RunState.buy_elite_upgrade(euid):
				SoundFX.play(self, "click")
				_toast(Loc.s("⭐ Стек став елітним"))
				_refresh()
		, col_w, 36)
		eb.disabled = RunState.gold() < ecost

	# 3. Hero swap (once per Camp)
	var c3: VBoxContainer = _camp_column(cols, Loc.tr_pair("👑 Змінити героя", "👑 Switch Hero"), col_w)
	if bool(RunState.data.get("camp_hero_swapped", false)):
		_col_text(c3, Loc.s("✅ Героя вже змінено"), col_w)
	else:
		_col_text(c3, Loc.s("Армія лишається з тобою."), col_w)
		for hid_v in RunState.hero_swap_offers(loader):
			var hid: String = str(hid_v)
			var h: Dictionary = loader.get_hero(hid)
			_col_button(c3, "BtnHero_" + hid, "%s\n%s" % [str(h.get("name", hid)), _faction_short(str(h.get("faction", "")))], func() -> void:
				if RunState.swap_hero(hid, loader):
					SoundFX.play(self, "click")
					_toast(Loc.s("👑 Новий герой: %s") % str(h.get("name", hid)))
					_refresh()
			, col_w, 52)

	var leave: Button = _button(v, "BtnCampLeave", Loc.tr_pair("🗺️ Вирушити на наступний поверх", "🗺️ Proceed to Next Floor"), func() -> void:
		SoundFX.play(self, "click")
		RunState.leave_camp()
		_refresh()
	, 50)
	MenuStyle.style_primary(leave, 20)


func _camp_column(parent: HBoxContainer, title: String, w: float) -> VBoxContainer:
	var c: VBoxContainer = VBoxContainer.new()
	c.custom_minimum_size.x = w
	c.add_theme_constant_override("separation", 6)
	parent.add_child(c)
	var t: Label = Label.new()
	t.text = title
	t.add_theme_font_override("font", MenuStyle.item_font())
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", MenuStyle.GOLD)
	c.add_child(t)
	return c


func _col_text(c: VBoxContainer, text: String, w: float) -> void:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", MenuStyle.INK_MUTED)
	c.add_child(l)


func _col_button(c: VBoxContainer, name_s: String, text: String, cb: Callable, w: float, h: float) -> Button:
	var b: Button = Button.new()
	b.name = name_s
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MenuStyle.style_card(b, Color(0.86, 0.66, 0.30), 14, h)
	b.custom_minimum_size = Vector2(w, h)
	b.pressed.connect(cb)
	c.add_child(b)
	return b


func _toast_new_elite() -> void:
	var g: int = int(RunState.data.get("last_elite_glory", 0))
	if g > 0:
		_toast(Loc.s("📚 Нова еліта в колекції! +%d Слави. Тепер її можна купити в Таборі.") % g)


func _on_camp_choice(choice: String, unit_id: String) -> void:
	SoundFX.play(self, "click")
	RunState.apply_camp(choice, unit_id)
	_refresh()


func _go_menu() -> void:
	UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			_go_menu()
			get_viewport().set_input_as_handled()


## Android Back: to the main menu, the run stays saved.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_go_menu()


# ───────────────────────── the hero on the map ─────────────────────────

func _anim_enabled() -> bool:
	return force_animations or not MatchState.is_automated_test_runner(get_tree())


## The node where the hero stands: the last node visited, "" before the first one.
func _current_anchor() -> String:
	var hist: Array = RunState.data.get("history", []) as Array
	for i in range(hist.size() - 1, -1, -1):
		var nid: String = str((hist[i] as Dictionary).get("node", ""))
		if _node_buttons.has(nid):
			return nid
	var cur: String = str(RunState.data.get("current_node", ""))
	return cur if _node_buttons.has(cur) else ""


func _ensure_hero_token() -> void:
	if _hero_token != null:
		return
	var build: Dictionary = RunState.data.get("build", {})
	var hero: Dictionary = loader.get_hero(str(build.get("heroId", "")))
	var tex_path: String = "res://assets/heroes/sprites/%s_idle.png" % str(hero.get("faction", "humans"))
	if not ResourceLoader.exists(tex_path):
		tex_path = "res://assets/heroes/%s.png" % str(build.get("heroId", ""))
	_hero_token = Control.new()
	_hero_token.name = "HeroToken"
	_hero_token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_token.size = Vector2(96, 104)
	add_child(_hero_token)
	var shadow: Panel = Panel.new()
	var ssb: StyleBoxFlat = StyleBoxFlat.new()
	ssb.bg_color = Color(0, 0, 0, 0.45)
	ssb.set_corner_radius_all(20)
	shadow.add_theme_stylebox_override("panel", ssb)
	shadow.position = Vector2(20, 92)
	shadow.size = Vector2(56, 12)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_token.add_child(shadow)
	_hero_sprite = TextureRect.new()
	if ResourceLoader.exists(tex_path):
		_hero_sprite.texture = load(tex_path)
	_hero_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hero_sprite.size = Vector2(96, 96)
	_hero_sprite.pivot_offset = Vector2(48, 96)
	_hero_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_token.add_child(_hero_sprite)
	_hero_dust = CPUParticles2D.new()
	_hero_dust.position = Vector2(48, 98)
	_hero_dust.emitting = false
	_hero_dust.amount = 14
	_hero_dust.lifetime = 0.5
	_hero_dust.direction = Vector2(0, -1)
	_hero_dust.spread = 70.0
	_hero_dust.gravity = Vector2(0, 30)
	_hero_dust.initial_velocity_min = 18.0
	_hero_dust.initial_velocity_max = 40.0
	_hero_dust.scale_amount_min = 2.0
	_hero_dust.scale_amount_max = 4.0
	_hero_dust.color = Color(0.75, 0.66, 0.50, 0.55)
	_hero_token.add_child(_hero_dust)


## Where the hero stands for a node: at the left edge of its card, feet on its bottom line.
func _stand_pos(node_id: String) -> Vector2:
	var b: Button = _node_buttons.get(node_id) as Button
	if b != null and is_instance_valid(b):
		var r: Rect2 = b.get_global_rect()
		return r.position + Vector2(-58.0, r.size.y - 100.0)
	# The entrance: under the bottom of the map.
	var mr: Rect2 = _map_scroll.get_global_rect()
	var first: Array = RunState.available_nodes()
	var fx: float = mr.position.x + mr.size.x * 0.5
	if not first.is_empty() and _node_buttons.has(str((first[0] as Dictionary).get("id", ""))):
		fx = (_node_buttons[str((first[0] as Dictionary)["id"])] as Button).get_global_rect().position.x - 58.0
	return Vector2(fx, mr.end.y - 104.0)


func _process(delta: float) -> void:
	if _hero_token == null or _map_scroll == null:
		return
	if _hero_running:
		_run_t += delta
		_hero_sprite.position.y = -absf(sin(_run_t * 16.0)) * 10.0
		_hero_sprite.rotation = sin(_run_t * 16.0) * 0.07
		return
	_run_t += delta
	_hero_sprite.position.y = sin(_run_t * 2.2) * 1.5
	_hero_sprite.rotation = 0.0
	_hero_token.global_position = _stand_pos(_hero_anchor_id)
	var mr: Rect2 = _map_scroll.get_global_rect().grow(20.0)
	_hero_token.visible = mr.has_point(_hero_token.global_position + Vector2(48, 96)) and not _camp_overlay.visible and not _result_overlay.visible and not _hero_overlay.visible


func _place_hero() -> void:
	_ensure_hero_token()
	_hero_anchor_id = _current_anchor()
	move_child(_hero_token, _camp_overlay.get_index())


## Runs the hero from where he stands to the chosen node, with bouncing steps and dust.
func _run_hero_to(node_id: String) -> void:
	_hero_running = true
	var b: Button = _node_buttons.get(node_id) as Button
	if b != null:
		_map_scroll.ensure_control_visible(b)
		await get_tree().process_frame
	var from: Vector2 = _hero_token.global_position
	var to: Vector2 = _stand_pos(node_id)
	_hero_sprite.flip_h = to.x < from.x - 4.0
	_hero_dust.emitting = true
	SoundFX.play(self, "step", -6.0)
	var dur: float = clampf(from.distance_to(to) / 420.0, 0.45, 1.3)
	var tw: Tween = create_tween()
	tw.tween_property(_hero_token, "global_position", to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_hero_dust.emitting = false
	_hero_anchor_id = node_id
	_hero_running = false
	_hero_sprite.flip_h = false
