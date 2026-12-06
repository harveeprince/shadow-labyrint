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
@onready var picked_label: Label = $Margin/VBox/PickedStrip
@onready var btn_next: Button = $Margin/VBox/BottomBar/BtnNext
@onready var btn_reroll: Button = $Margin/VBox/BottomBar/BtnReroll

var loader := DataLoader.new()
var current_player: int = 0 # 0 = P1, 1 = P2 (hotseat)
var step: int = 0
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
	theme = ThemeBuilder.get_theme()
	loader.load_all("res://data/game_data.json")
	$Margin/VBox/TopBar/BtnHome.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/menus/MainMenu.tscn")
	)
	$Margin/VBox/TopBar/BtnAuto.pressed.connect(_on_auto_draft)
	btn_reroll.pressed.connect(_on_reroll_hero)
	btn_next.pressed.connect(_on_next_pressed)

	_init_player_draft(0)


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
	for tier in range(1, 8):
		var tier_pool: Array = []
		for u in all_units:
			if int(u.get("tier", 0)) == tier:
				tier_pool.append(u)
		var pair: Array = MatchState.pick_random(tier_pool, 2)
		var offer_pair: Array = []
		for u in pair:
			var base_cnt: int = int(u.get("baseStack", 5))
			var cnt: int = maxi(1, int(round(float(base_cnt) * randf_range(0.9, 1.18))))
			offer_pair.append({ "unit": u, "count": cnt })
		army_offers.append(offer_pair)

	_roll_spell_options()
	art_options = MatchState.pick_random(loader.raw_data.get("artifactSets", []), 3)
	talent_options = MatchState.pick_random(loader.raw_data.get("talents", []), 4)

	_render_step()


func _roll_spell_options() -> void:
	var sig: String = str(selected_hero.get("signatureSpell", ""))
	var pool: Array = []
	for sp in loader.raw_data.get("spells", []):
		if str(sp.get("id", "")) != sig:
			pool.append(sp)
	spell_options = MatchState.pick_random(pool, 6)
	picked_spells.clear()


func _roll_heroes() -> void:
	hero_options = MatchState.pick_random(loader.raw_data.get("heroes", []), 3)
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
	var p_tag: String = "Гравець 1" if current_player == 0 else "Гравець 2"
	btn_reroll.visible = (step == 0)
	btn_reroll.text = "🎲 Переролити (%d)" % rerolls_left
	btn_reroll.disabled = (rerolls_left <= 0)

	# Update bottom picked summary
	var summary_parts: Array = []
	if not selected_hero.is_empty():
		summary_parts.append("👑 " + str(selected_hero.get("name", "")))
	for i in range(picked_army.size()):
		var slot: Dictionary = picked_army[i]
		var u_def: Dictionary = loader.get_unit(str(slot.get("unitId", "")))
		summary_parts.append("T%d %s ×%d" % [i + 1, str(u_def.get("name", "")), int(slot.get("count", 1))])
	picked_label.text = " | ".join(summary_parts) if not summary_parts.is_empty() else "Оберіть героя..."

	if step == 0:
		title_label.text = "%s — Крок 1: Обери Героя" % p_tag
		hint_label.text = "Обери 1 із 3 героїв (кожний дає стартові стати та фірмове закляття)"
		btn_next.visible = true
		btn_next.text = "⚔️ Пік Армії T1–T7 →"
		btn_next.disabled = selected_hero.is_empty()

		for h in hero_options:
			var h_id: String = str(h.get("id", ""))
			var is_sel: bool = (h_id == str(selected_hero.get("id", "")))
			var st: Dictionary = h.get("stats", {})
			var sig_sp: Dictionary = loader.get_spell(str(h.get("signatureSpell", "")))
			var txt: String = "%s (%s)\nATK %d | DEF %d | SP %d | KN %d\n🔮 %s\n%s" % [
				str(h.get("name", "")),
				str(h.get("title", "")),
				int(st.get("attack", 0)), int(st.get("defense", 0)),
				int(st.get("spellPower", 0)), int(st.get("knowledge", 0)),
				str(sig_sp.get("name", "—")),
				str(h.get("passiveDesc", ""))
			]
			var card := _make_card_button(txt, "res://assets/heroes/%s.png" % h_id, is_sel, 320, 290)
			card.pressed.connect(func() -> void:
				selected_hero = h
				_roll_spell_options()
				_render_step()
			)
			content_box.add_child(card)

	elif step >= 1 and step <= 7:
		var tier_idx: int = step - 1
		title_label.text = "%s — Пік Монстра Tier %d (1 з 2)" % [p_tag, step]
		hint_label.text = "Клікни по картці монстра — миттєвий перехід на наступний тір!"
		btn_next.visible = false

		var pair: Array = army_offers[tier_idx]
		for opt in pair:
			var u: Dictionary = opt["unit"]
			var cnt: int = int(opt["count"])
			var u_id: String = str(u.get("id", ""))
			var min_d: int = int(u.get("minDmg", 1))
			var max_d: int = int(u.get("maxDmg", 2))
			var role_s: String = ("🏹 Стрілець (%d стріл)" % int(u.get("ammo", 8))) if bool(u.get("isRanged", false)) else "⚔️ Ближній бій"
			var move_s: String = "🦅 Літає" if bool(u.get("isFlying", false)) else "🥾 Наземний"
			var txt: String = "%s (×%d)  •  Tier %d\n%s  •  %s\n❤️ HP %d  •  💥 Урон %d–%d (стек: %d–%d)\n⚔️ ATK %d | 🛡️ DEF %d | 👟 SPD %d | ✨ Опір %d%%\n📜 %s" % [
				str(u.get("name", "")), cnt, int(u.get("tier", 1)),
				role_s, move_s,
				int(u.get("hp", 10)), min_d, max_d, min_d * cnt, max_d * cnt,
				int(u.get("attack", 5)), int(u.get("defense", 5)),
				int(u.get("speed", 4)), int(u.get("magicResist", 0)),
				str(u.get("ability", ""))
			]
			var card := _make_card_button(txt, "res://assets/units/%s.png" % u_id, false, 440, 340)
			card.pressed.connect(func() -> void:
				picked_army.append({ "unitId": u_id, "count": cnt })
				step += 1
				_render_step()
			)
			content_box.add_child(card)

	elif step == 8:
		title_label.text = "%s — Гільдія Магів (обери 3 закляття)" % p_tag
		hint_label.text = "Обрано %d / 3 (+ фірмове закляття героя вже в книзі)" % picked_spells.size()
		btn_next.visible = true
		btn_next.text = "Далі: Артефакти →"
		btn_next.disabled = (picked_spells.size() < 3)

		var grid: GridContainer = GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 12)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content_box.add_child(grid)

		for sp in spell_options:
			var sid: String = str(sp.get("id", ""))
			var is_sel: bool = picked_spells.has(sid)
			var txt: String = "%s %s\nРівень %d • 💧 %d мани\n%s" % [
				str(sp.get("icon", "🔮")), str(sp.get("name", "")),
				int(sp.get("level", 1)), int(sp.get("mana", 10)),
				str(sp.get("desc", ""))
			]
			var card: Button = _make_card_button(txt, "res://assets/spells/%s.png" % sid, is_sel, 340, 195, CardArt.get_spell_emblem(str(sp.get("school", "fire")), sid))
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.pressed.connect(func() -> void:
				SoundFX.play(self, "click")
				if is_sel:
					picked_spells.erase(sid)
				elif picked_spells.size() < 3:
					picked_spells.append(sid)
				_render_step()
			)
			grid.add_child(card)

	elif step == 9:
		title_label.text = "%s — Артефакти (обери 1 сет)" % p_tag
		hint_label.text = "Кожен сет дає 3 артефакти на всю армію"
		btn_next.visible = true
		btn_next.text = "Далі: Таланти →"
		btn_next.disabled = (selected_art_id == "")

		for aset in art_options:
			var aid: String = str(aset.get("id", ""))
			var is_sel: bool = (aid == selected_art_id)
			var items: Array = aset.get("items", [])
			var txt: String = "%s %s\n\n• %s" % [str(aset.get("icon", "🧰")), str(aset.get("name", "")), "\n• ".join(items)]
			var card: Button = _make_card_button(txt, "", is_sel, 340, 290, CardArt.get_artifact_emblem(aid))
			card.pressed.connect(func() -> void:
				SoundFX.play(self, "click")
				selected_art_id = aid
				_render_step()
			)
			content_box.add_child(card)

	elif step == 10:
		title_label.text = "%s — Таланти (обери 2 з 4)" % p_tag
		hint_label.text = "Обрано %d / 2 бойових талантів" % picked_talents.size()
		btn_next.visible = true
		btn_next.text = "⚔️ У БІЙ!" if (MatchState.mode != "hotseat" or current_player == 1) else "✅ Готово → Гравець 2"
		btn_next.disabled = (picked_talents.size() < 2)

		for t in talent_options:
			var tid: String = str(t.get("id", ""))
			var is_sel: bool = picked_talents.has(tid)
			var txt: String = "%s %s\n\n%s" % [str(t.get("icon", "⭐")), str(t.get("name", "")), str(t.get("desc", ""))]
			var card: Button = _make_card_button(txt, "", is_sel, 260, 260, CardArt.get_talent_emblem(tid))
			card.pressed.connect(func() -> void:
				SoundFX.play(self, "click")
				if is_sel:
					picked_talents.erase(tid)
				elif picked_talents.size() < 2:
					picked_talents.append(tid)
				_render_step()
			)
			content_box.add_child(card)


func _make_card_button(label_text: String, tex_path: String, is_selected: bool, min_w: int, min_h: int, fallback_tex: Texture2D = null) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.text = ("✅ " if is_selected else "") + label_text
	var final_tex: Texture2D = fallback_tex
	if tex_path != "" and ResourceLoader.exists(tex_path):
		var loaded: Texture2D = load(tex_path)
		if loaded:
			final_tex = loaded
	if final_tex != null:
		btn.icon = final_tex
		btn.expand_icon = (tex_path != "" and ResourceLoader.exists(tex_path))
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		if min_h <= 220:
			btn.add_theme_constant_override("icon_max_width", 64)
	if is_selected:
		btn.modulate = Color(1.0, 0.94, 0.62, 1.0)
	return btn


func _on_next_pressed() -> void:
	if step < 10:
		step += 1
		_render_step()
	else:
		_finalize_player_build()


func _on_auto_draft() -> void:
	if MatchState.mode != "hotseat":
		MatchState.mode = "ai"
	var build := MatchState.create_auto_build(loader)
	if current_player == 0:
		MatchState.p1_build = build
		if MatchState.mode == "hotseat":
			_init_player_draft(1)
		else:
			MatchState.p2_build = MatchState.create_auto_build(loader)
			get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	else:
		MatchState.p2_build = build
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _finalize_player_build() -> void:
	if MatchState.mode != "hotseat":
		MatchState.mode = "ai"
	var all_spells: Array = []
	var sig: String = str(selected_hero.get("signatureSpell", ""))
	if sig != "":
		all_spells.append(sig)
	for sid in picked_spells:
		if not all_spells.has(sid):
			all_spells.append(sid)

	var build := {
		"heroId": str(selected_hero.get("id", "")),
		"army": picked_army.duplicate(true),
		"spellIds": all_spells,
		"artifactSetId": selected_art_id,
		"talentIds": picked_talents.duplicate()
	}

	if current_player == 0:
		MatchState.p1_build = build
		if MatchState.mode == "hotseat":
			_init_player_draft(1)
		else:
			MatchState.p2_build = MatchState.create_auto_build(loader)
			get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	else:
		MatchState.p2_build = build
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
