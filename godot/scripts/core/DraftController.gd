extends Control

## Full Luck Test Draft Controller in Godot 4:
## Step 0: Hero (1 of 3 + Reroll)
## Steps 1..7: Split-Screen Monster Pick (T1..T7, 1 of 2 random from 4 factions)
## Step 8: Spells (Pick 3 from 6 random spells + 1 hero signature spell = 4 total)
## Step 9: Artifact Set (Pick 1 of 3)
## Step 10: Talents (Pick 2 of 4) -> Launch BattleScene!

@onready var title_label: Label = $Margin/VBox/TopBar/TitleLabel
@onready var hint_label: Label = $Margin/VBox/HintLabel
@onready var content_box: HBoxContainer = $Margin/VBox/Scroll/ContentBox
@onready var army_strip: HBoxContainer = $Margin/VBox/ArmyStripPanel/ArmyStrip
@onready var btn_next: Button = $Margin/VBox/BottomBar/BtnNext
@onready var btn_reroll: Button = $Margin/VBox/BottomBar/BtnReroll

var loader := DataLoader.new()
var current_player: int = 0 # 0 = P1, 1 = P2 (hotseat)
var step: int = 0
var run_difficulty: String = "normal"
var _diff_row: HBoxContainer = null
var rerolls_left: int = 1

var hero_options: Array = []
var army_offers: Array = []      # 7 arrays of { unit, count }
var spell_options: Array = []
var art_options: Array = []
var talent_options: Array = []

var selected_hero: Dictionary = {}
var picked_army: Array = []
var picked_spells: Array = []
var selected_art_id: String = ""
var picked_talents: Array = []


func _ready() -> void:
	UIFx.install(self)
	Loc.localize_scene(self)
	theme = ThemeBuilder.get_theme()
	loader.load_all("res://data/game_data.json")
	$Margin/VBox/TopBar/BtnHome.pressed.connect(func() -> void:
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")
	)
	$Margin/VBox/TopBar/BtnAuto.pressed.connect(_on_auto_draft)
	if MatchState.mode == "run":
		$Margin/VBox/TopBar/BtnAuto.text = Loc.s("🎲 Випадковий герой")
	btn_reroll.pressed.connect(_on_reroll_hero)
	btn_next.pressed.connect(_on_next_pressed)

	if MatchState.mode == "run" and MatchState.run_weekly.is_empty():
		_build_difficulty_row()
	# Weekly challenge: the same draft offers for everyone this week.
	if MatchState.mode == "run" and not MatchState.run_weekly.is_empty():
		seed(int(MatchState.run_weekly.get("seed", 1)))
	_init_player_draft(0)


## Android Back button: leave the draft for the main menu, like the 🏠 button.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		UIFx.change_scene(get_tree(), "res://scenes/menus/MainMenu.tscn")


func _init_player_draft(player_idx: int) -> void:
	current_player = player_idx
	step = 0
	rerolls_left = 1
	picked_army.clear()
	picked_spells.clear()
	selected_art_id = ""
	picked_talents.clear()

	_roll_heroes()

	army_offers.clear()
	var all_units: Array = loader.raw_data.get("units", [])
	var gated: bool = _progressive_gate()
	for tier in range(1, 8):
		var tier_pool: Array = []
		for u in all_units:
			if int(u.get("tier", 0)) == tier:
				tier_pool.append(u)
		if gated:
			tier_pool = ProgressionSystem.filter_unlocked("unit", tier_pool, 2)
		var pair: Array = MatchState.pick_random(tier_pool, 2)
		var offer_pair: Array = []
		for u in pair:
			var base_cnt: int = int(u.get("baseStack", 5))
			var cnt: int = maxi(1, int(round(float(base_cnt) * randf_range(0.9, MatchState.MAX_STACK_MULT))))
			offer_pair.append({ "unit": u, "count": cnt })
		army_offers.append(offer_pair)

	_roll_spell_options()
	var art_pool: Array = loader.raw_data.get("artifactSets", [])
	var tal_pool: Array = loader.raw_data.get("talents", [])
	if gated:
		art_pool = ProgressionSystem.filter_unlocked("artifact", art_pool, 3)
		tal_pool = ProgressionSystem.filter_unlocked("talent", tal_pool, 4)
	art_options = MatchState.pick_random(art_pool, 3)
	if MatchState.mode == "run":
		tal_pool = RunState.filter_run_talents(tal_pool) # «Тактика» is only won during a run
	talent_options = MatchState.pick_random(tal_pool, 4)

	_render_step()


## «Поступове відкриття» limits only the human player's draft, like the hero pool.
func _progressive_gate() -> bool:
	return current_player == 0 and ProgressionSystem.is_progressive_unlock_mode() and not MatchState.is_automated_test_runner(get_tree())


func _roll_spell_options() -> void:
	# Fair Spell Guild: pick exactly 2 random spells from EACH of the 4 schools (8 spells total), excluding hero's signature spell!
	var sig: String = str(selected_hero.get("signatureSpell", ""))
	spell_options.clear()
	var all_spells: Array = loader.raw_data.get("spells", [])
	for school_id in ["fire", "water", "air", "earth"]:
		var sc_pool: Array = []
		for sp in all_spells:
			if str(sp.get("school", "")) == school_id and str(sp.get("id", "")) != sig:
				sc_pool.append(sp)
		if _progressive_gate():
			sc_pool = ProgressionSystem.filter_unlocked("spell", sc_pool, 2)
		for picked_sp in MatchState.pick_random(sc_pool, 2):
			spell_options.append(picked_sp)
	picked_spells.clear()


func _roll_heroes() -> void:
	var all_h: Array = loader.raw_data.get("heroes", [])
	var pool: Array = all_h
	if current_player == 0 and ProgressionSystem.is_progressive_unlock_mode() and not MatchState.is_automated_test_runner(get_tree()):
		var prof: Dictionary = ProgressionSystem.load_profile()
		var unlocked: Array = []
		for h in all_h:
			if ProgressionSystem.is_hero_unlocked(str((h as Dictionary).get("id", "")), prof):
				unlocked.append(h)
		if unlocked.size() >= 3:
			pool = unlocked
	hero_options = MatchState.pick_random(pool, 3)
	selected_hero = hero_options[0]
	_roll_spell_options()


func _on_reroll_hero() -> void:
	if rerolls_left > 0 and step == 0:
		rerolls_left -= 1
		_roll_heroes()
		_render_step()


func _clear_content() -> void:
	for c in content_box.get_children():
		content_box.remove_child(c)
		c.queue_free()


func _render_step() -> void:
	_clear_content()
	var p_tag: String = Loc.tr_pair("Гравець 1", "Player 1") if current_player == 0 else Loc.tr_pair("Гравець 2", "Player 2")
	btn_reroll.visible = (step == 0)
	btn_reroll.text = Loc.t("draft_reroll", [rerolls_left])
	btn_reroll.disabled = (rerolls_left <= 0)
	var btn_menu_top: Button = get_node_or_null("Margin/VBox/TopBar/BtnMenu") as Button
	if btn_menu_top != null:
		btn_menu_top.text = Loc.t("draft_menu")
	var btn_auto_top: Button = get_node_or_null("Margin/VBox/TopBar/BtnAuto") as Button
	if btn_auto_top != null:
		btn_auto_top.text = Loc.tr_pair("🎲 Випадковий герой", "🎲 Random Hero") if MatchState.mode == "run" else Loc.t("draft_auto")

	var strip_panel: Control = army_strip.get_parent() as Control if army_strip != null else null
	if MatchState.mode == "run":
		if strip_panel != null:
			strip_panel.visible = false
	else:
		if strip_panel != null:
			strip_panel.visible = true
		# Update visual bottom army strip (Hero square + 7 T1-T7 unit squares + spell squares!)
		_rebuild_army_strip()

	if step == 0:
		var prof: Dictionary = ProgressionSystem.load_profile()
		if not MatchState.daily_challenge.is_empty():
			var md: Dictionary = MatchState.daily_challenge.get("modifier", {})
			title_label.text = Loc.tr_pair("📅 ДЕННИЙ ВИКЛИК — Обери Героя", "📅 DAILY CHALLENGE — Choose Hero")
			hint_label.text = Loc.tr_pair("%s %s: %s  •  Ворог: %s", "%s %s: %s  •  Enemy: %s") % [
				str(md.get("icon", "📅")), str(md.get("name", "")), str(md.get("desc", "")),
				str(MatchState.daily_challenge.get("enemy_hero_name", "AI"))
			]
		elif MatchState.mode == "run":
			title_label.text = Loc.tr_pair("🗺️ Похід Лабіринтом — обери героя", "🗺️ Labyrinth Run — Choose Hero")
			hint_label.text = Loc.tr_pair(
				"Армія — загони замку героя: вирушаєш з двома, решта приєднуються після перемог. Закляття, таланти й артефакти здобуваєш у дорозі.",
				"Your army comes from your hero's faction: start with 2 stacks, recruit the rest after victories. Find spells, talents & artifacts along the way."
			)
			if MatchState.run_weekly.is_empty():
				hint_label.text += "\n%s %s: %s" % [str(RunState.DIFFICULTIES[run_difficulty]["icon"]), Loc.s(str(RunState.DIFFICULTIES[run_difficulty]["name"])), Loc.s(str(RunState.DIFFICULTIES[run_difficulty]["desc"]))]
		else:
			title_label.text = Loc.tr_pair("%s — Крок 1: Обери Героя", "%s — Step 1: Choose Hero") % p_tag
			hint_label.text = Loc.tr_pair(
				"Обери 1 із 3 героїв (кожний дає стартові стати та фірмове закляття)",
				"Choose 1 of 3 heroes (each grants starting stats and a signature spell)"
			)
		btn_next.visible = true
		btn_next.text = Loc.tr_pair("🗺️ У ПОХІД!", "🗺️ START RUN!") if MatchState.mode == "run" else Loc.tr_pair("⚔️ Пік Армії T1–T7 →", "⚔️ Draft Army T1–T7 →")
		btn_next.disabled = selected_hero.is_empty()

		for h in hero_options:
			var h_id: String = str(h.get("id", ""))
			var is_sel: bool = (h_id == str(selected_hero.get("id", "")))
			var st: Dictionary = h.get("stats", {})
			var sig_sp: Dictionary = loader.get_spell(str(h.get("signatureSpell", "")))
			var h_atk: int = int(st.get("attack", 0))
			var h_def: int = int(st.get("defense", 0))
			var h_sp: int = int(st.get("spellPower", 0))
			var h_kn: int = int(st.get("knowledge", 0))
			var m_lvl: int = ProgressionSystem.get_hero_mastery_level(h_id, prof)
			var m_badge: String = ProgressionSystem.get_hero_mastery_badge(m_lvl)
			var use_alt: bool = (current_player == 0) and ProgressionSystem.get_hero_prefers_alt_passive(h_id, prof)
			var passive_line: String = str(h.get("passiveDesc", ""))
			if use_alt:
				var ap: Dictionary = ProgressionSystem.get_hero_alt_passive(h_id)
				passive_line = Loc.s("🔄 [Альт] %s: %s") % [str(ap.get("name", "")), str(ap.get("desc", ""))]
			var txt: String = Loc.s("%s (%s)  [%s]\n⚔️ Атака +%d  •  🛡️ Захист +%d\n🔮 Сила магії %d  •  📘 Знання %d\n✨ Фірмове: %s\n%s") % [
				str(h.get("name", "")),
				str(h.get("title", "")),
				m_badge,
				h_atk, h_def, h_sp, h_kn,
				str(sig_sp.get("name", "—")),
				passive_line
			]
			var card_wrap: VBoxContainer = VBoxContainer.new()
			card_wrap.add_theme_constant_override("separation", 6)
			var passive_title: String = Loc.tr_pair("Пасивка", "Passive")
			if use_alt:
				passive_title = Loc.tr_pair("Альт. пасивка: %s", "Alt Passive: %s") % str(ProgressionSystem.get_hero_alt_passive(h_id).get("name", ""))
			var hero_spec: Dictionary = {
				"name": str(h.get("name", "")),
				"count": "✓" if is_sel else "",
				"subtitle": Loc.tr_pair("%s · Майстерність %d/5", "%s · Mastery %d/5") % [str(h.get("title", "")), m_lvl],
				"stats": [
					[Loc.tr_pair("Атака", "Attack"), "+%d" % h_atk],
					[Loc.tr_pair("Захист", "Defense"), "+%d" % h_def],
					[Loc.tr_pair("Сила магії", "Spell Power"), str(h_sp)],
					[Loc.tr_pair("Знання", "Knowledge"), str(h_kn)]
				],
				"note": Loc.tr_pair("Фірмове закляття: %s", "Signature spell: %s") % str(sig_sp.get("name", "—")),
				"ability_title": passive_title,
				"ability": str(ProgressionSystem.get_hero_alt_passive(h_id).get("desc", "")) if use_alt else str(h.get("passiveDesc", "")),
			}
			var card := _make_card_button(txt, "res://assets/heroes/%s.png" % h_id, is_sel, 330, 360, null, hero_spec)
			card.pressed.connect(func() -> void:
				selected_hero = h
				_roll_spell_options()
				_render_step()
			)
			card_wrap.add_child(card)
			if current_player == 0 and m_lvl >= 3:
				var btn_alt: Button = Button.new()
				btn_alt.custom_minimum_size = Vector2(330, 32)
				btn_alt.add_theme_font_size_override("font_size", 12)
				btn_alt.text = Loc.tr_pair("🔄 Пасивка: Альтернативна (Майстер)", "🔄 Passive: Alternate (Master)") if use_alt else Loc.tr_pair("🔄 Пасивка: Базова (перемкнути)", "🔄 Passive: Base (switch)")
				btn_alt.pressed.connect(func() -> void:
					SoundFX.play(self, "click", -5.0)
					ProgressionSystem.set_hero_prefers_alt_passive(h_id, not use_alt)
					selected_hero = h
					_render_step()
				)
				card_wrap.add_child(btn_alt)
			content_box.add_child(card_wrap)

	elif step >= 1 and step <= 7:
		var tier_idx: int = step - 1
		title_label.text = Loc.tr_pair("%s — Вибір істоти: Рівень %d (1 з 2)", "%s — Pick Unit: Tier %d (1 of 2)") % [p_tag, step]
		hint_label.text = Loc.tr_pair("Клікни по картці монстра — миттєвий перехід на наступний тір!", "Tap a unit card to pick it and move to the next tier!")
		btn_next.visible = false

		var pair: Array = army_offers[tier_idx]
		for opt in pair:
			var u: Dictionary = opt["unit"]
			var cnt: int = int(opt["count"])
			var u_id: String = str(u.get("id", ""))
			var min_d: int = int(u.get("minDmg", 1))
			var max_d: int = int(u.get("maxDmg", 2))
			var role_s: String = (Loc.s("🏹 Стрілець (%d стріл)") % int(u.get("ammo", 8))) if bool(u.get("isRanged", false)) else Loc.s("⚔️ Ближній бій")
			var move_s: String = Loc.s("🦅 Літає") if bool(u.get("isFlying", false)) else Loc.s("🥾 Наземний")
			var ability_s: String = str(u.get("ability", ""))
			var mr: int = int(u.get("magicResist", 0))
			# Don't repeat magic resist when the ability text already states it ("Опір магії 25%").
			var mr_s: String = (Loc.s(" | ✨ Опір магії %d%%") % mr) if (mr > 0 and not ability_s.to_lower().contains(Loc.s("опір"))) else ""
			var txt: String = Loc.s("%s (×%d)  •  Рівень %d\n%s  •  %s\n❤️ HP %d  •  💥 Урон %d–%d (стек: %d–%d)\n⚔️ Атака %d | 🛡️ Захист %d | 👟 Швидкість %d%s\n📜 %s") % [
				str(u.get("name", "")), cnt, int(u.get("tier", 1)),
				role_s, move_s,
				int(u.get("hp", 10)), min_d, max_d, min_d * cnt, max_d * cnt,
				int(u.get("attack", 5)), int(u.get("defense", 5)),
				int(u.get("speed", 4)), mr_s,
				ability_s
			]
			var card := _make_card_button(txt, "res://assets/units/%s.png" % u_id, false, 440, 340, null, StatSheet.unit_spec(u, cnt))
			card.pressed.connect(func() -> void:
				picked_army.append({ "unitId": u_id, "count": cnt })
				step += 1
				_render_step()
			)
			content_box.add_child(card)

	elif step == 8:
		title_label.text = Loc.tr_pair("%s — Гільдія Магів (обери 3 закляття з 4 шкіл)", "%s — Mage Guild (pick 3 spells from 4 schools)") % p_tag
		hint_label.text = Loc.tr_pair("Обрано %d / 3  •  Чесний набір: по 2 випадкові закляття з кожної школи (+ фірмове героя)", "Selected %d / 3  •  2 random spells per school (+ hero signature spell)") % picked_spells.size()
		btn_next.visible = true
		btn_next.text = Loc.tr_pair("Далі: Артефакти →", "Next: Artifacts →")
		btn_next.disabled = (picked_spells.size() < 3)

		var schools_meta: Dictionary = {
			"fire":  { "title": Loc.tr_pair("🔥 ВОГОНЬ", "🔥 FIRE"),  "col": Color(1.0, 0.56, 0.24), "bg": Color(0.20, 0.08, 0.05, 0.96), "bdr": Color(0.92, 0.44, 0.16, 0.95) },
			"water": { "title": Loc.tr_pair("❄️ ВОДА", "❄️ WATER"),    "col": Color(0.45, 0.88, 1.0), "bg": Color(0.06, 0.13, 0.22, 0.96), "bdr": Color(0.28, 0.72, 0.96, 0.95) },
			"air":   { "title": Loc.tr_pair("⚡ ПОВІТРЯ", "⚡ AIR"), "col": Color(0.76, 0.78, 1.0), "bg": Color(0.11, 0.10, 0.24, 0.96), "bdr": Color(0.56, 0.54, 0.96, 0.95) },
			"earth": { "title": Loc.tr_pair("🪨 ЗЕМЛЯ", "🪨 EARTH"),   "col": Color(0.68, 0.92, 0.52), "bg": Color(0.09, 0.16, 0.08, 0.96), "bdr": Color(0.48, 0.78, 0.34, 0.95) }
		}

		var cols_box: HBoxContainer = HBoxContainer.new()
		cols_box.add_theme_constant_override("separation", 12)
		cols_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content_box.add_child(cols_box)

		for sc_id in ["fire", "water", "air", "earth"]:
			var sm: Dictionary = schools_meta[sc_id]
			var col_v: VBoxContainer = VBoxContainer.new()
			col_v.add_theme_constant_override("separation", 10)
			col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cols_box.add_child(col_v)

			var hdr: Label = Label.new()
			hdr.text = str(sm["title"])
			hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hdr.add_theme_font_size_override("font_size", 15)
			hdr.add_theme_color_override("font_color", sm["col"] as Color)
			hdr.add_theme_color_override("font_outline_color", Color.BLACK)
			hdr.add_theme_constant_override("outline_size", 3)
			col_v.add_child(hdr)

			for sp in spell_options:
				if str(sp.get("school", "")) != sc_id:
					continue
				var sid: String = str(sp.get("id", ""))
				var is_sel: bool = picked_spells.has(sid)
				var txt: String = Loc.tr_pair("%s\n%s • Рів.%d • 🔷 %d мани\n%s", "%s\n%s • Lv.%d • 🔷 %d mana\n%s") % [
					str(sp.get("name", "")),
					str(sm["title"]),
					int(sp.get("level", 1)), int(sp.get("mana", 10)),
					str(sp.get("desc", ""))
				]
				var card: Button = _make_card_button(txt, "res://assets/spells/%s.png" % sid, is_sel, 240, 196, CardArt.get_spell_emblem(sc_id, sid))
				card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card.size_flags_vertical = Control.SIZE_EXPAND_FILL
				var c_bg: Color = (sm["bg"] as Color).lightened(0.14) if is_sel else (sm["bg"] as Color)
				var c_bdr: Color = Color(1.0, 0.90, 0.36, 1.0) if is_sel else (sm["bdr"] as Color)
				ThemeBuilder.apply_button_variant(card, c_bg, c_bg.lightened(0.10), c_bdr, Color(1.0, 0.92, 0.45, 1.0))
				card.pressed.connect(func() -> void:
					SoundFX.play(self, "click")
					if is_sel:
						picked_spells.erase(sid)
					elif picked_spells.size() < 3:
						picked_spells.append(sid)
					_render_step()
				)
				col_v.add_child(card)

	elif step == 9:
		title_label.text = Loc.tr_pair("%s — Артефакти (обери 1 сет)", "%s — Artifacts (pick 1 set)") % p_tag
		hint_label.text = Loc.tr_pair("Кожен сет дає 3 артефакти на всю армію", "Each set grants 3 army-wide artifacts")
		btn_next.visible = true
		btn_next.text = Loc.tr_pair("Далі: Таланти →", "Next: Talents →")
		btn_next.disabled = (selected_art_id == "")

		for aset in art_options:
			var aid: String = str(aset.get("id", ""))
			var is_sel: bool = (aid == selected_art_id)
			var items: Array = aset.get("items", [])
			var txt: String = "%s %s\n\n• %s" % [str(aset.get("icon", "🧰")), str(aset.get("name", "")), "\n• ".join(items)]
			var card: Button = _make_card_button(txt, "res://assets/artifacts/%s.png" % aid, is_sel, 340, 290, CardArt.get_artifact_emblem(aid))
			card.pressed.connect(func() -> void:
				SoundFX.play(self, "click")
				selected_art_id = aid
				_render_step()
			)
			content_box.add_child(card)

	elif step == 10:
		title_label.text = Loc.tr_pair("%s — Таланти (обери 2 з 4)", "%s — Talents (pick 2 of 4)") % p_tag
		hint_label.text = Loc.tr_pair("Обрано %d / 2 бойових талантів", "Selected %d / 2 combat talents") % picked_talents.size()
		btn_next.visible = true
		btn_next.text = Loc.tr_pair("🗺️ У ПОХІД!", "🗺️ START RUN!") if MatchState.mode == "run" else (Loc.tr_pair("⚔️ У БІЙ!", "⚔️ TO BATTLE!") if (MatchState.mode != "hotseat" or current_player == 1) else Loc.tr_pair("✅ Готово → Гравець 2", "✅ Ready → Player 2"))
		btn_next.disabled = (picked_talents.size() < 2)

		for t in talent_options:
			var tid: String = str(t.get("id", ""))
			var is_sel: bool = picked_talents.has(tid)
			var txt: String = "%s %s\n\n%s" % [str(t.get("icon", "⭐")), str(t.get("name", "")), str(t.get("desc", ""))]
			var card: Button = _make_card_button(txt, "res://assets/talents/%s.png" % tid, is_sel, 260, 260, CardArt.get_talent_emblem(tid))
			card.pressed.connect(func() -> void:
				SoundFX.play(self, "click")
				if is_sel:
					picked_talents.erase(tid)
				elif picked_talents.size() < 2:
					picked_talents.append(tid)
				_render_step()
			)
			content_box.add_child(card)


func _make_card_button(label_text: String, tex_path: String, is_selected: bool, min_w: int, min_h: int, fallback_tex: Texture2D = null, sheet_spec: Dictionary = {}) -> Button:
	# Card = Button frame + fixed-size picture on top + text below.
	# (The old Button icon with expand_icon made the picture size depend on how many
	# lines the text wrapped to: pictures differed per card, shrank on hover and flickered.)
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.clip_contents = true
	btn.set_meta("card_text", ("✅ " if is_selected else "") + label_text)
	btn.tooltip_text = ""
	var final_tex: Texture2D = fallback_tex
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var loaded: Texture2D = load(tex_path)
		if loaded:
			final_tex = loaded

	var icon_px: int = 150
	if min_h <= 220:
		icon_px = 60
	elif tex_path.contains("/artifacts/") or tex_path.contains("/talents/"):
		icon_px = 116
	elif tex_path.contains("/units/"):
		icon_px = 200
	elif tex_path.contains("/heroes/"):
		icon_px = 140

	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_top = 8
	box.offset_right = -8
	box.offset_bottom = -8
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(box)

	if final_tex != null:
		var pic: TextureRect = TextureRect.new()
		pic.texture = final_tex
		pic.custom_minimum_size = Vector2(icon_px, icon_px)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pic)

	if not sheet_spec.is_empty():
		# «Таблиця»: name, type line, stats in two columns, ability block.
		var sheet_wrap: MarginContainer = MarginContainer.new()
		sheet_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet_wrap.add_theme_constant_override("margin_left", 10)
		sheet_wrap.add_theme_constant_override("margin_right", 10)
		sheet_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sheet: VBoxContainer = StatSheet.build(sheet_spec, 16, float(min_w) - 36.0)
		sheet_wrap.add_child(sheet)
		box.add_child(sheet_wrap)
		var sheet_h: float = 16.0 + (float(icon_px) + 6.0 if final_tex != null else 0.0) + sheet_wrap.get_combined_minimum_size().y + 8.0
		btn.custom_minimum_size.y = maxf(float(min_h), sheet_h)
		if is_selected:
			btn.modulate = Color(1.0, 0.94, 0.62, 1.0)
		return btn

	var lbl: Label = Label.new()
	lbl.text = str(btn.get_meta("card_text"))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_size: int = btn.get_theme_font_size("font_size")
	if font_size > 0:
		lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", btn.get_theme_color("font_color"))
	box.add_child(lbl)

	# Card grows to fit its content once, so all cards of a step share one size.
	var need_h: float = 16.0 + (float(icon_px) + 6.0 if final_tex != null else 0.0) + lbl.get_minimum_size().y
	btn.custom_minimum_size.y = maxf(float(min_h), need_h)
	if is_selected:
		btn.modulate = Color(1.0, 0.94, 0.62, 1.0)
	return btn


func _make_strip_slot(tex: Texture2D, badge_text: String, _tip: String, border_col: Color, sz: int = 50, empty_label: String = "") -> PanelContainer:
	var slot: PanelContainer = PanelContainer.new()
	slot.custom_minimum_size = Vector2(sz, sz)
	slot.clip_contents = true
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.065, 0.95) if tex != null else Color(0.05, 0.05, 0.06, 0.72)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(2)
	slot.add_theme_stylebox_override("panel", sb)

	var inner: Control = Control.new()
	inner.custom_minimum_size = Vector2(sz - 6, sz - 6)
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(inner)

	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.texture = tex
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(tr)
	elif empty_label != "":
		var el: Label = Label.new()
		el.text = empty_label
		el.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		el.add_theme_font_size_override("font_size", 12)
		el.add_theme_color_override("font_color", Color(0.45, 0.44, 0.42, 0.72))
		el.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(el)

	if badge_text != "":
		var bl: Label = Label.new()
		bl.text = badge_text
		bl.position = Vector2(2, sz - 24)
		bl.size = Vector2(sz - 10, 18)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bl.add_theme_font_size_override("font_size", 11)
		bl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
		bl.add_theme_color_override("font_outline_color", Color.BLACK)
		bl.add_theme_constant_override("outline_size", 3)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(bl)
	return slot


func _rebuild_army_strip() -> void:
	if army_strip == null:
		return
	for c in army_strip.get_children():
		army_strip.remove_child(c)
		c.queue_free()

	# 1. Hero square
	var h_id: String = str(selected_hero.get("id", ""))
	var h_tex: Texture2D = null
	if h_id != "" and ResourceLoader.exists("res://assets/heroes/%s.png" % h_id):
		h_tex = load("res://assets/heroes/%s.png" % h_id) as Texture2D
	var h_tip: String = Loc.s("👑 Герой: %s") % str(selected_hero.get("name", "—")) if not selected_hero.is_empty() else Loc.s("Оберіть героя")
	army_strip.add_child(_make_strip_slot(h_tex, "👑", h_tip, Color(0.96, 0.78, 0.28, 1.0), 52, "👑"))

	# 2. 7 Army unit squares (T1..T7)
	for i in range(7):
		if i < picked_army.size():
			var slot_d: Dictionary = picked_army[i]
			var uid: String = str(slot_d.get("unitId", ""))
			var cnt: int = int(slot_d.get("count", 1))
			var u_def: Dictionary = loader.get_unit(uid)
			var u_path: String = "res://assets/units/%s_idle.png" % uid
			if not ResourceLoader.exists(u_path):
				u_path = "res://assets/units/%s.png" % uid
			var u_tex: Texture2D = (load(u_path) as Texture2D) if ResourceLoader.exists(u_path) else null
			var u_tip: String = "T%d %s (×%d)" % [i + 1, str(u_def.get("name", uid)), cnt]
			army_strip.add_child(_make_strip_slot(u_tex, "×%d" % cnt, u_tip, Color(0.76, 0.60, 0.28, 0.92), 50))
		else:
			army_strip.add_child(_make_strip_slot(null, "", Loc.s("Слот армії: Рівень %d") % (i + 1), Color(0.32, 0.28, 0.22, 0.65), 50, "T%d" % (i + 1)))

	# 3. Picked spells mini-squares (signature + chosen)
	var sp_ids: Array[String] = []
	var sig: String = str(selected_hero.get("signatureSpell", ""))
	if sig != "":
		sp_ids.append(sig)
	for sid_v in picked_spells:
		var s_str: String = str(sid_v)
		if not sp_ids.has(s_str):
			sp_ids.append(s_str)
	if not sp_ids.is_empty():
		var sep: ColorRect = ColorRect.new()
		sep.custom_minimum_size = Vector2(2, 36)
		sep.color = Color(0.55, 0.44, 0.22, 0.55)
		army_strip.add_child(sep)
		for sid in sp_ids:
			var sp_d: Dictionary = loader.get_spell(sid)
			var sp_p: String = "res://assets/spells/%s.png" % sid
			var sp_tex: Texture2D = (load(sp_p) as Texture2D) if ResourceLoader.exists(sp_p) else CardArt.get_spell_emblem(str(sp_d.get("school", "fire")), sid)
			var sp_tip: String = Loc.s("📖 %s (%d мани)") % [str(sp_d.get("name", sid)), int(sp_d.get("mana", 10))]
			army_strip.add_child(_make_strip_slot(sp_tex, "", sp_tip, Color(0.45, 0.68, 0.95, 0.90), 46))


func _on_next_pressed() -> void:
	if MatchState.mode == "run" and step == 0:
		_start_run(_run_build_for(selected_hero)) # no draft in a run: hero only
		return
	if step < 10:
		step += 1
		_render_step()
	else:
		_finalize_player_build()


func _on_auto_draft() -> void:
	if MatchState.mode == "run":
		_start_run(_run_build_for(selected_hero if not selected_hero.is_empty() else hero_options[randi() % hero_options.size()]))
		return
	var build := MatchState.create_auto_build(loader)
	if MatchState.mode != "hotseat":
		MatchState.mode = "ai"
	if current_player == 0:
		MatchState.p1_build = build
		if MatchState.mode == "hotseat":
			_init_player_draft(1)
		else:
			MatchState.p2_build = MatchState.custom_enemy_build.duplicate(true) if not MatchState.custom_enemy_build.is_empty() else MatchState.create_auto_build(loader)
			UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
	else:
		MatchState.p2_build = build
		UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")


func _finalize_player_build() -> void:
	if MatchState.mode != "hotseat" and MatchState.mode != "run":
		MatchState.mode = "ai"
	var all_spells: Array = []
	var sig: String = str(selected_hero.get("signatureSpell", ""))
	if sig != "":
		all_spells.append(sig)
	for sid in picked_spells:
		if not all_spells.has(sid):
			all_spells.append(sid)

	var h_id_final: String = str(selected_hero.get("id", ""))
	var build := {
		"heroId": h_id_final,
		"army": picked_army.duplicate(true),
		"spellIds": all_spells,
		"artifactSetId": selected_art_id,
		"talentIds": picked_talents.duplicate(),
		"useAltPassive": (current_player == 0) and ProgressionSystem.get_hero_prefers_alt_passive(h_id_final)
	}

	if MatchState.mode == "run":
		_start_run(build)
		return
	if current_player == 0:
		MatchState.p1_build = build
		if MatchState.mode == "hotseat":
			_init_player_draft(1)
		else:
			MatchState.p2_build = MatchState.custom_enemy_build.duplicate(true) if not MatchState.custom_enemy_build.is_empty() else MatchState.create_auto_build(loader)
			UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")
	else:
		MatchState.p2_build = build
		UIFx.change_scene(get_tree(), "res://scenes/battle/BattleScene.tscn")


## Run difficulty buttons under the hint (Normal / Nightmare / Heroic; locked ones show why).
func _build_difficulty_row() -> void:
	_diff_row = HBoxContainer.new()
	_diff_row.name = "DifficultyRow"
	_diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_diff_row.add_theme_constant_override("separation", 10)
	hint_label.get_parent().add_child(_diff_row)
	hint_label.get_parent().move_child(_diff_row, hint_label.get_index() + 1)
	_refresh_difficulty_row()


func _refresh_difficulty_row() -> void:
	if _diff_row == null:
		return
	for c in _diff_row.get_children():
		_diff_row.remove_child(c)
		c.queue_free()
	var prof: Dictionary = ProgressionSystem.load_profile()
	for i in range(RunState.DIFFICULTY_ORDER.size()):
		var key: String = RunState.DIFFICULTY_ORDER[i]
		var d: Dictionary = RunState.DIFFICULTIES[key]
		var open: bool = RunState.is_difficulty_unlocked(key, prof)
		var b: Button = Button.new()
		b.name = "BtnDiff_" + key
		b.custom_minimum_size = Vector2(250, 58)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if open:
			b.text = "%s %s" % [str(d["icon"]), Loc.s(str(d["name"]))]
		else:
			var prev: Dictionary = RunState.DIFFICULTIES[RunState.DIFFICULTY_ORDER[i - 1]]
			b.text = Loc.s("🔒 %s\nпройди «%s»") % [Loc.s(str(d["name"])), Loc.s(str(prev["name"]))]
			b.disabled = true
		MenuStyle.style_card(b, Color(0.95, 0.80, 0.40) if key == run_difficulty else Color(0.55, 0.47, 0.34), 16, 58)
		b.pressed.connect(func() -> void:
			SoundFX.play(self, "click")
			run_difficulty = key
			_refresh_difficulty_row()
			_render_step()
		)
		_diff_row.add_child(b)


## The run build of a hero; a weekly challenge gives everyone the same one.
func _run_build_for(hero: Dictionary) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if not MatchState.run_weekly.is_empty():
		rng.seed = int(MatchState.run_weekly.get("seed", 1)) + hash(str(hero.get("id", "")))
	else:
		rng.randomize()
	return RunState.make_run_build(hero, loader, rng)


## «Похід Лабіринтом»: the hero's army starts a new run instead of a single battle.
func _start_run(build: Dictionary) -> void:
	RunState.clear()
	if str((BattleSave.load_save().get("match", {}) as Dictionary).get("mode", "")) == "run":
		BattleSave.clear() # an unfinished battle of the old run must not come back
	MatchState.p1_build = build
	RunState.start_new_run(build, loader, 0, MatchState.run_weekly, run_difficulty)
	MatchState.run_weekly = {}
	UIFx.change_scene(get_tree(), "res://scenes/run/RunMapScene.tscn")
