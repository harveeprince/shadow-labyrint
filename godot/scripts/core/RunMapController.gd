extends Control

## «Похід Лабіринтом» map: 3 floors from bottom (floor 1) to top (floor 3), the army on the left.
## The UI is built in code so that floors and steps follow RunState.FLOOR_LAYOUT.

const NODE_MIN_SIZE: Vector2 = Vector2(210, 96)

var loader: DataLoader = DataLoader.new()
var _map_scroll: ScrollContainer
var _floors_box: VBoxContainer
var _army_label: Label
var _title_label: Label
var _result_overlay: ColorRect
var _camp_overlay: ColorRect
var _node_buttons: Dictionary = {} # node id -> Button


func _ready() -> void:
	theme = ThemeBuilder.get_theme()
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
	_refresh()


func _has_run_battle_save() -> bool:
	var bs: Dictionary = BattleSave.load_save()
	return not bs.is_empty() and str((bs.get("match", {}) as Dictionary).get("mode", "")) == "run"


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.045, 0.04, 0.05, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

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
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	top.add_child(_title_label)
	var btn_home: Button = Button.new()
	btn_home.name = "BtnHome"
	btn_home.text = "🏠 В меню (похід збережено)"
	btn_home.custom_minimum_size = Vector2(0, 52)
	btn_home.pressed.connect(_go_menu)
	top.add_child(btn_home)

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_v.add_child(body)

	# Army panel
	var army_panel: PanelContainer = PanelContainer.new()
	army_panel.custom_minimum_size = Vector2(300, 0)
	body.add_child(army_panel)
	var army_scroll: ScrollContainer = ScrollContainer.new()
	army_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	army_panel.add_child(army_scroll)
	_army_label = Label.new()
	_army_label.name = "ArmyLabel"
	_army_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_army_label.custom_minimum_size = Vector2(260, 0)
	_army_label.add_theme_font_size_override("font_size", 16)
	army_scroll.add_child(_army_label)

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
	_title_label.text = "🗺️ Похід Лабіринтом — пройдено боїв: %d / %d" % [won, total]
	_refresh_army()
	_rebuild_floors()
	_camp_overlay.visible = false
	if not RunState.is_active():
		_show_result()
	elif RunState.has_pending_camp():
		_show_camp()
	else:
		# Show the current floor: the map scrolls bottom-up, so start near the bottom.
		_scroll_to_current.call_deferred()


func _refresh_army() -> void:
	var build: Dictionary = RunState.data.get("build", {})
	var hero: Dictionary = loader.get_hero(str(build.get("heroId", "")))
	var lines: Array[String] = []
	lines.append("👑 %s" % str(hero.get("name", "Герой")))
	lines.append("")
	lines.append("⚔️ Армія (%d бійців):" % RunState.army_unit_total())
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
			lines.append("☠️ %s — загинули" % nm)
		elif cur < start_cnt:
			lines.append("%s ×%d  (було %d)" % [nm, cur, start_cnt])
		else:
			lines.append("%s ×%d" % [nm, cur])
	lines.append("")
	lines.append("Загиблі не повертаються самі. Після кожного Стража чекає Табір, де можна вилікувати армію.")
	_army_label.text = "\n".join(lines)


func _rebuild_floors() -> void:
	for c in _floors_box.get_children():
		c.queue_free()
	_node_buttons.clear()
	for f in range(RunState.floor_count() - 1, -1, -1):
		var layout: Dictionary = RunState.FLOOR_LAYOUT[f]
		var panel: PanelContainer = PanelContainer.new()
		panel.name = "Floor%d" % (f + 1)
		_floors_box.add_child(panel)
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		panel.add_child(v)
		var hdr: Label = Label.new()
		hdr.text = "%s %s — %s" % [str(layout["medal"]), str(layout["name"]), str(layout["difficulty"])]
		hdr.add_theme_font_size_override("font_size", 18)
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
	b.text = "%s%s\n%s • %s\n👥 %d ворогів • %s" % [
		mark, RunState.node_title(node), fac_name, str(e_hero.get("name", "?")),
		RunState.army_size_of(eb), arena_lbl
	]
	b.add_theme_font_size_override("font_size", 14)
	b.disabled = not (st == "available" or st == "fighting") or RunState.has_pending_camp()
	if st == "skipped" or st == "locked":
		b.modulate = Color(0.62, 0.62, 0.66, 0.75 if st == "locked" else 0.45)
	elif st == "available" or st == "fighting":
		b.modulate = Color(1.1, 1.05, 0.9)
	b.pressed.connect(_on_node_pressed.bind(nid))
	_node_buttons[nid] = b
	return b


func _faction_short(fid: String) -> String:
	for f_v in (loader.raw_data.get("factions", []) as Array):
		var f: Dictionary = f_v as Dictionary
		if str(f.get("id", "")) == fid:
			return str(f.get("shortName", fid))
	return fid


func _scroll_to_current() -> void:
	if _map_scroll == null:
		return
	var avail: Array = RunState.available_nodes()
	if avail.is_empty():
		return
	var b: Button = _node_buttons.get(str((avail[0] as Dictionary).get("id", ""))) as Button
	if b != null:
		_map_scroll.ensure_control_visible(b)


func _on_node_pressed(node_id: String) -> void:
	SoundFX.play(self, "click")
	# A battle already under way on this node is continued, not started over.
	if str(RunState.data.get("current_node", "")) == node_id and _has_run_battle_save():
		MatchState.reset()
		BattleSave.pending_resume = BattleSave.load_save()
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
		return
	MatchState.reset()
	if RunState.begin_node(node_id):
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _show_result() -> void:
	for c in _result_overlay.get_children():
		c.queue_free()
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var won_run: bool = str(RunState.data.get("status", "")) == "won"
	var title: Label = Label.new()
	title.name = "ResultTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.text = "🏆 ЛАБІРИНТ ПРОЙДЕНО!" if won_run else "💀 ПОХІД ЗАВЕРШЕНО"
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45) if won_run else Color(1.0, 0.5, 0.45))
	v.add_child(title)
	var medals: Array[String] = []
	var floors_done: int = int(RunState.data.get("floor", 0))
	for f in range(mini(floors_done, RunState.FLOOR_LAYOUT.size())):
		medals.append(str((RunState.FLOOR_LAYOUT[f] as Dictionary)["medal"]))
	var info: Label = Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "Пройдено боїв: %d з %d\nПоверхи: %s\nСлава за кожен бій уже зарахована." % [
		int(RunState.data.get("battles_won", 0)), RunState.total_battles(),
		(" ".join(medals)) if not medals.is_empty() else "жодного"
	]
	v.add_child(info)
	var btn: Button = Button.new()
	btn.name = "BtnFinishRun"
	btn.text = "✅ Завершити похід"
	btn.custom_minimum_size = Vector2(0, 56)
	btn.pressed.connect(func() -> void:
		RunState.clear()
		_go_menu()
	)
	v.add_child(btn)
	_result_overlay.visible = true


## Camp after a Guardian: one free choice before the next floor.
func _show_camp() -> void:
	for c in _camp_overlay.get_children():
		c.queue_free()
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camp_overlay.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, mini(560, int(get_viewport_rect().size.y) - 80))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	scroll.add_child(v)
	var title: Label = Label.new()
	title.text = "🔥 ТАБІР — відпочинок перед наступним поверхом"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42))
	v.add_child(title)
	var hint: Label = Label.new()
	hint.text = "Обери одне:"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	var gain_all: int = RunState.camp_heal_all_gain()
	var b_all: Button = Button.new()
	b_all.name = "BtnCampAll"
	b_all.text = "💚 Перев'язати всіх: повернути половину загиблих у кожному стеку (+%d)" % gain_all
	b_all.custom_minimum_size = Vector2(0, 58)
	b_all.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_all.disabled = gain_all <= 0
	b_all.pressed.connect(_on_camp_choice.bind("all", ""))
	v.add_child(b_all)

	var or_lbl: Label = Label.new()
	or_lbl.text = "або повністю вилікувати один стек:"
	or_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(or_lbl)
	for f_v in RunState.fallen_by_stack():
		var f: Dictionary = f_v as Dictionary
		if int(f["fallen"]) <= 0:
			continue
		var u: Dictionary = loader.get_unit(str(f["unitId"]))
		var b: Button = Button.new()
		b.name = "BtnCampOne_" + str(f["unitId"])
		b.text = "✨ %s %s: %d → %d (+%d)" % [str(u.get("icon", "")), str(u.get("name", "")), int(f["now"]), int(f["start"]), int(f["fallen"])]
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(_on_camp_choice.bind("one", str(f["unitId"])))
		v.add_child(b)
	if gain_all <= 0:
		var b_go: Button = Button.new()
		b_go.name = "BtnCampAll"
		b_go.text = "Ніхто не загинув — далі!"
		b_go.custom_minimum_size = Vector2(0, 52)
		b_go.pressed.connect(_on_camp_choice.bind("all", ""))
		v.add_child(b_go)
		b_all.visible = false
	_camp_overlay.visible = true


func _on_camp_choice(choice: String, unit_id: String) -> void:
	SoundFX.play(self, "click")
	if RunState.apply_camp(choice, unit_id) == 0 and RunState.has_pending_camp():
		# Nothing to heal: just leave the Camp.
		RunState.data["pending_camp"] = false
		RunState.save()
	_refresh()


func _go_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menus/MainMenu.tscn")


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
