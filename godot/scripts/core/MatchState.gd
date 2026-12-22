class_name MatchState
extends RefCounted

## Static match state shared between MainMenu -> DraftScene -> BattleScene,
## plus canonical Build Resolver (Hero + Artifact Set + Talents + Spellbook).

const DRAFT_SPELL_PICKS: int = 3 # + 1 hero signature spell = 4 spells total
const DRAFT_TALENT_PICKS: int = 2
const ARMY_SLOTS: int = 7           # one stack per tier T1..T7
const MAX_STACK_MULT: float = 1.18  # draft offers roll baseStack * [0.9, 1.18]

static var mode: String = "ai"             # "ai" | "hotseat" | "quick3v3" | "tutorial"
static var arena_scenario: String = "ruins" # "random" or one of ArenaScenarios.ALL_IDS
static var ai_difficulty: String = "tactician" # "novice" | "tactician" | "veteran"
static var forced_seed: int = 0             # 0 = random 6-digit seed, >0 = deterministic replay seed
static var first_boot_checked: bool = false
static var p1_build: Dictionary = {}
static var p2_build: Dictionary = {}
static var custom_enemy_build: Dictionary = {} # Optional friend build code for Async PvP!
static var run_weekly: Dictionary = {}         # Weekly challenge config for the next run draft ({} = ordinary run)
static var daily_challenge: Dictionary = {}    # Active Daily Challenge config (empty for normal matches)

const PROFILE_PATH: String = "user://profile.cfg"


static func is_automated_test_runner(tree: SceneTree) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if tree != null and tree.get_script() != null:
		return true
	var args: PackedStringArray = OS.get_cmdline_args()
	return args.has("-s") or args.has("--script")


static func is_tutorial_completed() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(PROFILE_PATH) != OK:
		return false
	return bool(cfg.get_value("progress", "tutorial_completed", false))


static func mark_tutorial_completed() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(PROFILE_PATH)
	cfg.set_value("progress", "tutorial_completed", true)
	cfg.save(PROFILE_PATH)


static func reset() -> void:
	mode = "ai"
	p1_build = {}
	p2_build = {}
	custom_enemy_build = {}
	daily_challenge = {}
	run_weekly = {}


static func encode_build_code(build: Dictionary) -> String:
	if build.is_empty():
		return ""
	var compact: Dictionary = {
		"h": str(build.get("heroId", "lyra")),
		"a": build.get("army", []),
		"s": build.get("spellIds", []),
		"r": str(build.get("artifactSetId", "")),
		"t": build.get("talentIds", [])
	}
	var raw_bytes: PackedByteArray = JSON.stringify(compact).to_utf8_buffer()
	return "FH1-" + Marshalls.raw_to_base64(raw_bytes)


static func decode_build_code(code: String) -> Dictionary:
	var cleaned: String = code.strip_edges()
	if not cleaned.begins_with("FH1-"):
		return {}
	var b64: String = cleaned.substr(4)
	if b64.is_empty():
		return {}
	var raw_bytes: PackedByteArray = Marshalls.base64_to_raw(b64)
	if raw_bytes.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw_bytes.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var c: Dictionary = parsed as Dictionary
	if typeof(c.get("h")) != TYPE_STRING or str(c.get("h", "")).is_empty():
		return {}
	if typeof(c.get("a")) != TYPE_ARRAY:
		return {}
	var raw_army: Array = c["a"] as Array
	var clean_army: Array = []
	if raw_army.size() > ARMY_SLOTS:
		return {}
	for item_v in raw_army:
		# Battle code expects { unitId, count } dictionaries: bare strings would crash at battle start.
		if typeof(item_v) != TYPE_DICTIONARY:
			return {}
		var item_d: Dictionary = item_v as Dictionary
		if typeof(item_d.get("unitId")) != TYPE_STRING or str(item_d.get("unitId", "")).strip_edges().is_empty():
			return {}
		var cnt_v: Variant = item_d.get("count")
		if typeof(cnt_v) != TYPE_INT and typeof(cnt_v) != TYPE_FLOAT:
			return {}
		var cnt_f: float = float(cnt_v)
		if cnt_f != floorf(cnt_f) or cnt_f < 1.0:
			return {}
		clean_army.append({ "unitId": str(item_d["unitId"]).strip_edges(), "count": int(cnt_f) })
	if clean_army.is_empty():
		return {}

	var clean_spells: Array = []
	if c.has("s"):
		if typeof(c.get("s")) != TYPE_ARRAY:
			return {}
		for sid_v in (c["s"] as Array):
			if typeof(sid_v) != TYPE_STRING:
				return {}
			clean_spells.append(str(sid_v))

	var clean_talents: Array = []
	if c.has("t"):
		if typeof(c.get("t")) != TYPE_ARRAY:
			return {}
		for tid_v in (c["t"] as Array):
			if typeof(tid_v) != TYPE_STRING:
				return {}
			clean_talents.append(str(tid_v))

	var art_val: Variant = c.get("r", "")
	if typeof(art_val) != TYPE_STRING:
		return {}

	return {
		"heroId": str(c["h"]),
		"army": clean_army,
		"spellIds": clean_spells,
		"artifactSetId": str(art_val),
		"talentIds": clean_talents
	}


## Checks a decoded friend build against the draft rules: known hero, 7 stacks with
## one per tier T1..T7, count <= baseStack * MAX_STACK_MULT, up to 4 unique known spells,
## up to 2 unique known talents, known artifact set. Returns "" when valid, otherwise
## a short reason in Ukrainian for the UI.
static func validate_build(build: Dictionary, loader: DataLoader) -> String:
	if build.is_empty() or loader == null:
		return Loc.s("порожній код")
	if loader.get_hero(str(build.get("heroId", ""))).is_empty():
		return Loc.s("невідомий герой")
	var army_v: Variant = build.get("army", [])
	if typeof(army_v) != TYPE_ARRAY:
		return Loc.s("армія пошкоджена")
	var army: Array = army_v as Array
	if army.size() != ARMY_SLOTS:
		return Loc.s("армія має містити 7 стеків")
	var seen_tiers: Dictionary = {}
	for slot_v in army:
		if typeof(slot_v) != TYPE_DICTIONARY:
			return Loc.s("армія пошкоджена")
		var slot: Dictionary = slot_v as Dictionary
		var u: Dictionary = loader.get_unit(str(slot.get("unitId", "")))
		if u.is_empty():
			return Loc.s("невідомий юніт")
		var tier: int = int(u.get("tier", 0))
		if tier < 1 or tier > ARMY_SLOTS or seen_tiers.has(tier):
			return Loc.s("по одному стеку на кожен рівень")
		seen_tiers[tier] = true
		var cnt: int = int(slot.get("count", 0))
		var max_cnt: int = max_stack_count(u)
		if cnt < 1 or cnt > max_cnt:
			return Loc.s("завелика кількість у стеку")
	var spells_v: Variant = build.get("spellIds", [])
	if typeof(spells_v) != TYPE_ARRAY:
		return Loc.s("закляття пошкоджені")
	var spells: Array = spells_v as Array
	if spells.size() > DRAFT_SPELL_PICKS + 1:
		return Loc.s("забагато заклять")
	var seen_spells: Dictionary = {}
	for sid_v in spells:
		var sid: String = str(sid_v)
		if loader.get_spell(sid).is_empty() or seen_spells.has(sid):
			return Loc.s("некоректні закляття")
		seen_spells[sid] = true
	var talents_v: Variant = build.get("talentIds", [])
	if typeof(talents_v) != TYPE_ARRAY:
		return Loc.s("таланти пошкоджені")
	var talents: Array = talents_v as Array
	if talents.size() > DRAFT_TALENT_PICKS:
		return Loc.s("забагато талантів")
	var seen_talents: Dictionary = {}
	for tid_v in talents:
		var tid: String = str(tid_v)
		if loader.get_talent(tid).is_empty() or seen_talents.has(tid):
			return Loc.s("некоректні таланти")
		seen_talents[tid] = true
	var art_id: String = str(build.get("artifactSetId", ""))
	if art_id != "" and loader.get_artifact_set(art_id).is_empty():
		return Loc.s("невідомий набір артефактів")
	return ""


static func max_stack_count(unit_def: Dictionary) -> int:
	var base_cnt: int = int(unit_def.get("baseStack", 5))
	return maxi(1, int(round(float(base_cnt) * MAX_STACK_MULT)))


static func pick_random(items: Array, count: int) -> Array:
	var copy: Array = items.duplicate()
	copy.shuffle()
	return copy.slice(0, mini(count, copy.size()))


static func create_auto_build(loader: DataLoader) -> Dictionary:
	var heroes: Array = loader.raw_data.get("heroes", [])
	var units: Array = loader.raw_data.get("units", [])
	var spells: Array = loader.raw_data.get("spells", [])
	var art_sets: Array = loader.raw_data.get("artifactSets", [])
	var talents: Array = loader.raw_data.get("talents", [])

	var hero: Dictionary = heroes[randi() % heroes.size()]
	var army: Array = []
	for tier in range(1, 8):
		var tier_units: Array = []
		for u in units:
			if int(u.get("tier", 0)) == tier:
				tier_units.append(u)
		if not tier_units.is_empty():
			var chosen: Dictionary = tier_units[randi() % tier_units.size()]
			var base_cnt: int = int(chosen.get("baseStack", 5))
			var cnt: int = maxi(1, int(round(float(base_cnt) * randf_range(0.9, 1.15))))
			army.append({ "unitId": str(chosen.get("id", "")), "count": cnt })

	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if sig != "":
		spell_ids.append(sig)
	for sp in pick_random(spells, DRAFT_SPELL_PICKS + 2):
		if spell_ids.size() >= DRAFT_SPELL_PICKS + 1:
			break
		var sid: String = str(sp.get("id", ""))
		if not spell_ids.has(sid):
			spell_ids.append(sid)

	var art_set: Dictionary = art_sets[randi() % art_sets.size()]
	var picked_talents: Array = []
	for t in pick_random(talents, DRAFT_TALENT_PICKS):
		picked_talents.append(str(t.get("id", "")))

	return {
		"heroId": str(hero.get("id", "")),
		"army": army,
		"spellIds": spell_ids,
		"artifactSetId": str(art_set.get("id", "")),
		"talentIds": picked_talents
	}


## Resolves Hero stats + Artifact Set bonuses + Talent bonuses + Spellbook into combat-ready stats.
static func resolve_build_stats(build: Dictionary, loader: DataLoader) -> Dictionary:
	var hero_id: String = str(build.get("heroId", "lyra"))
	var hero: Dictionary = loader.get_hero(hero_id)
	var h_stats: Dictionary = hero.get("stats", {})

	var total_atk: int = int(h_stats.get("attack", 3))
	var total_def: int = int(h_stats.get("defense", 3))
	var total_sp: int = int(h_stats.get("spellPower", 4))
	var total_kn: int = int(h_stats.get("knowledge", 4))
	var total_speed: int = 0
	var total_luck: int = 0
	var total_resist: int = 0
	var melee_dmg_pct: int = 0
	var ranged_dmg_pct: int = 0
	var dmg_taken_pct: int = 0
	var spell_dmg_pct: int = 0
	var heal_pct: int = 0
	var school_bonus_school: String = ""
	var school_bonus_pct: int = 0
	var bonus_mana: int = 0

	# Hero unique passive bonuses (default OR Mastery Lv.3+ Alternative Tactical Passive)
	var use_alt: bool = bool(build.get("useAltPassive", false))
	if use_alt:
		var ap: Dictionary = ProgressionSystem.get_hero_alt_passive(hero_id)
		total_atk += int(ap.get("attack", 0))
		total_def += int(ap.get("defense", 0))
		total_sp += int(ap.get("spell_power", 0))
		total_speed += int(ap.get("speed", 0))
		total_luck += int(ap.get("luck", 0))
		total_resist += int(ap.get("magic_resist", 0))
		melee_dmg_pct += int(ap.get("melee_dmg_pct", 0))
		ranged_dmg_pct += int(ap.get("ranged_dmg_pct", 0))
		dmg_taken_pct += int(ap.get("dmg_taken_pct", 0))
		heal_pct += int(ap.get("heal_pct", 0))
		bonus_mana += int(ap.get("bonus_mana", 0))
		if str(ap.get("school_bonus_school", "")) != "":
			school_bonus_school = str(ap["school_bonus_school"])
			school_bonus_pct = int(ap.get("school_bonus_pct", 0))
	else:
		match hero_id:
			"xavian", "brinn":
				total_def += 2
			"zarok":
				total_atk += 2
			"draken", "celesta":
				total_speed += 1
			"torgar", "flori":
				total_resist += 15
			"vira", "talorin":
				total_luck += 15
			"eldrin":
				ranged_dmg_pct += 20
			"ragnar", "virian":
				melee_dmg_pct += 10
			"krag":
				melee_dmg_pct += 12
			"zinda":
				dmg_taken_pct -= 10
			"celine", "liriel":
				heal_pct += 25
			"lyra":
				school_bonus_school = "air"
				school_bonus_pct = 20
			"asmodeus", "durgan":
				school_bonus_school = "fire"
				school_bonus_pct = 20
			"lilith":
				school_bonus_school = "water"
				school_bonus_pct = 20

	# Artifact Set bonuses
	var art_id: String = str(build.get("artifactSetId", ""))
	var art_name: String = ""
	var worn: Array = build.get("artifacts", []) as Array if typeof(build.get("artifacts", [])) == TYPE_ARRAY else []
	if not worn.is_empty():
		# A run build wears single pieces (ArtifactItems); complete sets add their set bonus.
		var wb: Dictionary = ArtifactItems.bonus_of(worn, loader)
		var names: Array[String] = []
		for sp_v in ArtifactItems.set_progress(worn, loader):
			names.append("%s %d/%d" % [str(sp_v["name"]), int(sp_v["have"]), int(sp_v["total"])])
		art_name = ", ".join(names)
		total_atk += int(wb.get("attack", 0))
		total_def += int(wb.get("defense", 0))
		total_sp += int(wb.get("spellPower", 0))
		total_kn += int(wb.get("knowledge", 0))
		total_speed += int(wb.get("speed", 0))
		total_luck += int(wb.get("luck", 0))
		total_resist += int(wb.get("magicResist", 0))
	if art_id != "":
		var art: Dictionary = loader.get_artifact_set(art_id)
		art_name = str(art.get("name", ""))
		var ab: Dictionary = art.get("bonuses", {})
		total_atk += int(ab.get("attack", 0))
		total_def += int(ab.get("defense", 0))
		total_sp += int(ab.get("spellPower", 0))
		total_kn += int(ab.get("knowledge", 0))
		total_speed += int(ab.get("speed", 0))
		total_luck += int(ab.get("luck", 0))
		total_resist += int(ab.get("magicResist", 0))

	# Talent bonuses
	var raw_talents_v: Variant = build.get("talentIds", [])
	var talent_ids: Array = (raw_talents_v as Array) if typeof(raw_talents_v) == TYPE_ARRAY else []
	var talent_names: Array = []
	var deploy_cols: int = 2 # columns of the deployment zone (talent «Тактика» widens it)
	for tid_v in talent_ids:
		if typeof(tid_v) != TYPE_STRING:
			continue
		var t: Dictionary = loader.get_talent(str(tid_v))
		if t.is_empty():
			continue
		talent_names.append(str(t.get("name", "")))
		var tb: Dictionary = t.get("bonus", {})
		melee_dmg_pct += int(tb.get("meleeDmgPct", 0))
		ranged_dmg_pct += int(tb.get("rangedDmgPct", 0))
		dmg_taken_pct += int(tb.get("dmgTakenPct", 0))
		total_speed += int(tb.get("speed", 0))
		deploy_cols = maxi(deploy_cols, int(tb.get("deployCols", 0)))
		total_luck += int(tb.get("luck", 0))
		total_resist += int(tb.get("magicResist", 0))
		spell_dmg_pct += int(tb.get("spellDmgPct", 0))
		bonus_mana += int(tb.get("bonusMana", 0))

	# Spellbook (guaranteed valid IDs from loader)
	var spell_ids: Array[String] = []
	var raw_spells_v: Variant = build.get("spellIds", [])
	var raw_spells: Array = (raw_spells_v as Array) if typeof(raw_spells_v) == TYPE_ARRAY else []
	for sid_v in raw_spells:
		if typeof(sid_v) != TYPE_STRING:
			continue
		var sid: String = str(sid_v)
		if not loader.get_spell(sid).is_empty() and not spell_ids.has(sid):
			spell_ids.append(sid)
	if spell_ids.is_empty():
		var sig: String = str(hero.get("signatureSpell", ""))
		if sig != "" and not loader.get_spell(sig).is_empty():
			spell_ids.append(sig)
		for fallback_id in ["fireball", "lightning_bolt", "haste", "cure"]:
			if not spell_ids.has(fallback_id) and not loader.get_spell(fallback_id).is_empty():
				spell_ids.append(fallback_id)

	var max_mana: int = 50 + total_kn * 10 + bonus_mana
	return {
		"hero_id": hero_id,
		"hero_name": str(hero.get("name", Loc.s("Герой"))),
		"attack": total_atk,
		"defense": total_def,
		"spell_power": maxi(2, total_sp),
		"knowledge": total_kn,
		"max_mana": max_mana,
		"speed": total_speed,
		"deploy_cols": deploy_cols,
		"luck": total_luck,
		"magic_resist": total_resist,
		"melee_dmg_pct": melee_dmg_pct,
		"ranged_dmg_pct": ranged_dmg_pct,
		"dmg_taken_pct": dmg_taken_pct,
		"spell_dmg_pct": spell_dmg_pct,
		"heal_pct": heal_pct,
		"school_bonus_school": school_bonus_school,
		"school_bonus_pct": school_bonus_pct,
		"spell_ids": spell_ids,
		"artifact_name": art_name,
		"talent_names": talent_names
	}


static func apply_daily_modifier(stats: Dictionary, mod_id: String) -> void:
	match mod_id:
		"arcane_surge":
			stats["spell_dmg_pct"] = int(stats.get("spell_dmg_pct", 0)) + 30
			stats["max_mana"] = int(stats.get("max_mana", 100)) + 20
		"swift_winds":
			stats["speed"] = int(stats.get("speed", 0)) + 1
		"blood_frenzy":
			stats["melee_dmg_pct"] = int(stats.get("melee_dmg_pct", 0)) + 15
		"iron_fortress":
			stats["defense"] = int(stats.get("defense", 0)) + 3
			stats["magic_resist"] = int(stats.get("magic_resist", 0)) + 15
		"lucky_stars":
			stats["luck"] = int(stats.get("luck", 0)) + 20
		_:
			pass
