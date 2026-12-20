class_name ProgressionSystem
extends RefCounted

## FATEHEX — «Шлях слави» (Path of Glory)
## Persistent progression: Glory Track, 3 Daily Quests, Deterministic Daily Challenge,
## and 5-level Hero Mastery with tactical Alternative Passives for all 20 heroes.
## Stored in user://progression.json.

const SAVE_PATH: String = "user://progression.json"
## Tests point this to a separate file so they never touch the player's profile.
static var save_path_override: String = ""

const GLORY_PER_LEVEL: int = 100
const MAX_GLORY_LEVEL: int = 20
const MASTERY_THRESHOLDS: Array[int] = [0, 60, 140, 240, 360] # Lv 1..5 (~1-2 matches per level)

## 4 starter heroes (1 per faction) when Progressive Unlock Mode is enabled in Settings.
const STARTER_HEROES: Array[String] = ["lyra", "asmodeus", "sylvara", "durgan"]

## Deterministic unlock order for remaining 16 heroes across Glory Levels 2..17.
const UNLOCK_ORDER: Array[String] = [
	"xavian", "malakor", "eldrin", "torgar",
	"celine", "vespera", "liriel", "brynja",
	"draken", "zarok", "feyra", "krag",
	"aria", "lilith", "celesta", "zinda"
]

## 6 Daily Challenge special tactical modifiers.
const DAILY_MODIFIERS: Array[Dictionary] = [
	{
		"id": "arcane_surge",
		"icon": "🔮",
		"name": "Приплив Мани",
		"desc": "+30% сили бойових заклять і +20 максимальної мани обом арміям."
	},
	{
		"id": "swift_winds",
		"icon": "💨",
		"name": "Вітер Швидкості",
		"desc": "+1 до швидкості всіх стеків на полі бою."
	},
	{
		"id": "blood_frenzy",
		"icon": "🩸",
		"name": "Кривава Лють",
		"desc": "+15% урону в ближньому бою для обох армій."
	},
	{
		"id": "iron_fortress",
		"icon": "🛡️",
		"name": "Залізна Фортеця",
		"desc": "+3 до Захисту і +15% до Опору магії всім військам."
	},
	{
		"id": "lucky_stars",
		"icon": "🍀",
		"name": "Зорі Удачі",
		"desc": "+20% шансу критичного удару (×1.75 без відповіді)."
	},
	{
		"id": "no_retal_r1",
		"icon": "⚡",
		"name": "Блискавичний Штурм",
		"desc": "У 1-му раунді стеки не відповідають контратакою на удари."
	}
]

## Pool of short tactical Daily Quests (3 picked deterministically each day).
const QUEST_POOL: Array[Dictionary] = [
	{ "id": "play_match", "icon": "⚔️", "title": "Завершити 1 тактичний бій", "target": 1, "reward": 40 },
	{ "id": "cast_spells", "icon": "🔮", "title": "Застосувати 3 закляття в боях", "target": 3, "reward": 50 },
	{ "id": "melee_hits", "icon": "🗡️", "title": "Нанести 5 ударів у ближньому бою", "target": 5, "reward": 50 },
	{ "id": "ranged_hits", "icon": "🏹", "title": "Зробити 4 постріли стрільцями", "target": 4, "reward": 50 },
	{ "id": "fast_win", "icon": "⚡", "title": "Перемогти до 8-го раунду", "target": 1, "reward": 65 },
	{ "id": "hold_rune", "icon": "🏛️", "title": "Утримати руну арени 2 раунди", "target": 2, "reward": 65 },
	{ "id": "daily_win", "icon": "📅", "title": "Перемогти у Денному виклику", "target": 1, "reward": 75 }
]

## Tactical Alternative Passives unlocked at Hero Mastery Level 3 (trade-off choice, not flat power creep).
const ALT_PASSIVES: Dictionary = {
	# Humans
	"lyra": { "name": "Штормовий Натиск", "desc": "+1 Швидкість і +10% Удача замість бонусу повітряної магії", "speed": 1, "luck": 10 },
	"xavian": { "name": "Залізна Стіна", "desc": "+20% Опір магії і +1 Захист замість чистої броні", "magic_resist": 20, "defense": 1 },
	"celine": { "name": "Вогняна Покара", "desc": "+20% сили заклять Вогню і +2 Сила магії замість бонусу зцілення", "school_bonus_school": "fire", "school_bonus_pct": 20, "spell_power": 2 },
	"draken": { "name": "Вогняний Клинок", "desc": "+15% урон у ближньому бою і +2 Атака замість бонусу магії Вогню", "melee_dmg_pct": 15, "attack": 2 },
	"ragnar": { "name": "Лють Падшого", "desc": "+18% урон у ближньому бою і +2 Атака замість звичайного ближнього бонусу", "melee_dmg_pct": 18, "attack": 2 },
	# Tieflings
	"asmodeus": { "name": "Пекельний Натиск", "desc": "+1 Швидкість і +15% урон у ближньому бою замість бонусу Вогню", "speed": 1, "melee_dmg_pct": 15 },
	"vira": { "name": "Тіньовий Удар", "desc": "+20% Удача і +2 Атака замість магічного фокусу", "luck": 20, "attack": 2 },
	"zarok": { "name": "Око Безодні", "desc": "+20% урон стрільців і +10% Удача замість ближнього натиску", "ranged_dmg_pct": 20, "luck": 10 },
	"lilith": { "name": "Льодовий Щит", "desc": "+25% Опір магії і +2 Захист замість проклять", "magic_resist": 25, "defense": 2 },
	# Elves
	"talorin": { "name": "Місячний Залп", "desc": "+20% урон стрільців і +10% Удача", "ranged_dmg_pct": 20, "luck": 10 },
	"eldrin": { "name": "Швидкий Клинок", "desc": "+1 Швидкість і +15% урон у ближньому бою замість стрільби", "speed": 1, "melee_dmg_pct": 15 },
	"liriel": { "name": "Заклинателька Фей", "desc": "+20% сили заклять Повітря і +30 мани", "school_bonus_school": "air", "school_bonus_pct": 20, "bonus_mana": 30 },
	"virian": { "name": "Тіньовий Стрибок", "desc": "+15% Удача і +10% урон у ближньому бою", "luck": 15, "melee_dmg_pct": 10 },
	"celesta": { "name": "Прискорення Часу", "desc": "+1 Швидкість і +20% сили заклять Води", "speed": 1, "school_bonus_school": "water", "school_bonus_pct": 20 },
	# Dwarves
	"durgan": { "name": "Коваль Грому", "desc": "+20% сили заклять Землі і +2 Сила магії", "school_bonus_school": "earth", "school_bonus_pct": 20, "spell_power": 2 },
	"torgar": { "name": "Рунний Захист", "desc": "+25% Опір магії і -10% вхідного фізичного урону", "magic_resist": 25, "dmg_taken_pct": -10 },
	"brinn": { "name": "Жива Броня", "desc": "-10% вхідного фізичного урону і +15% Опір магії замість Захисту", "dmg_taken_pct": -10, "magic_resist": 15 },
	"flori": { "name": "Самоцвітний Арканіст", "desc": "+40 мани і +20% сили заклять Землі замість опору магії", "bonus_mana": 40, "school_bonus_school": "earth", "school_bonus_pct": 20 },
	"krag": { "name": "Стрілець Гір", "desc": "+20% урон стрільців і +2 Захист замість ближнього бою", "ranged_dmg_pct": 20, "defense": 2 },
	"zinda": { "name": "Гімн Відновлення", "desc": "+30% ефективності зцілення і +30 мани", "heal_pct": 30, "bonus_mana": 30 }
}


static func get_today_str() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]


static func get_date_seed(date_str: String) -> int:
	var digits: String = date_str.replace("-", "")
	if digits.is_valid_int():
		return int(digits)
	return 20261207


static func load_profile() -> Dictionary:
	var def_data: Dictionary = {
		"glory_xp": 0,
		"progressive_unlock_mode": true,
		"hero_mastery": {},
		"daily_date": "",
		"daily_quests": [],
		"daily_records": {},
		"weekly_records": {},
		"collection": {}
	}
	if not FileAccess.file_exists(_path()):
		return def_data
	var f: FileAccess = FileAccess.open(_path(), FileAccess.READ)
	if f == null:
		return def_data
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return def_data
	var d: Dictionary = parsed as Dictionary
	for k in def_data.keys():
		if not d.has(k):
			d[k] = def_data[k]
	return d


static func _path() -> String:
	return save_path_override if save_path_override != "" else SAVE_PATH


static func save_profile(data: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()


static func is_progressive_unlock_mode() -> bool:
	return bool(load_profile().get("progressive_unlock_mode", true))


static func set_progressive_unlock_mode(enabled: bool) -> void:
	var p: Dictionary = load_profile()
	p["progressive_unlock_mode"] = enabled
	save_profile(p)


static func get_glory_level(glory_xp: int) -> int:
	@warning_ignore("integer_division") # intended: whole levels only
	return clampi(1 + int(glory_xp / GLORY_PER_LEVEL), 1, MAX_GLORY_LEVEL)


static func get_glory_title(glory_lvl: int) -> String:
	if glory_lvl >= 18:
		return Loc.tr_pair("👑 Легенда Арени", "👑 Arena Legend")
	elif glory_lvl >= 14:
		return Loc.tr_pair("⚜️ Верховний Полководець", "⚜️ Grand Warlord")
	elif glory_lvl >= 10:
		return Loc.tr_pair("⚔️ Воєвода Гексів", "⚔️ Hex Commander")
	elif glory_lvl >= 6:
		return Loc.tr_pair("🛡️ Ветеран Дуелей", "🛡️ Duel Veteran")
	elif glory_lvl >= 3:
		return Loc.tr_pair("🗡️ Тактик Арени", "🗡️ Arena Tactician")
	return Loc.tr_pair("🌱 Новобранець", "🌱 Recruit")


static func get_hero_unlock_level(hero_id: String) -> int:
	if STARTER_HEROES.has(hero_id):
		return 1
	var idx: int = UNLOCK_ORDER.find(hero_id)
	if idx < 0:
		return 1
	return 2 + idx


static func is_hero_unlocked(hero_id: String, profile: Dictionary = {}) -> bool:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	if not bool(p.get("progressive_unlock_mode", true)):
		return true
	var glvl: int = get_glory_level(int(p.get("glory_xp", 0)))
	return glvl >= get_hero_unlock_level(hero_id)


static func get_hero_mastery_xp(hero_id: String, profile: Dictionary = {}) -> int:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	var hm: Dictionary = p.get("hero_mastery", {})
	if not hm.has(hero_id) or typeof(hm[hero_id]) != TYPE_DICTIONARY:
		return 0
	return int((hm[hero_id] as Dictionary).get("xp", 0))


static func get_hero_mastery_level(hero_id: String, profile: Dictionary = {}) -> int:
	var xp: int = get_hero_mastery_xp(hero_id, profile)
	var lvl: int = 1
	for i in range(MASTERY_THRESHOLDS.size()):
		if xp >= MASTERY_THRESHOLDS[i]:
			lvl = i + 1
	return lvl


static func get_hero_mastery_badge(lvl: int) -> String:
	match lvl:
		5: return Loc.tr_pair("👑 Майстер", "👑 Master")
		4: return Loc.tr_pair("🥈 Рв.4", "🥈 Lv.4")
		3: return Loc.tr_pair("⚔️ Рв.3", "⚔️ Lv.3")
		2: return Loc.tr_pair("🥉 Рв.2", "🥉 Lv.2")
		_: return Loc.tr_pair("Рв.1", "Lv.1")


## Hearthstone-style XP bar helper for a hero (level 1..5).
static func get_hero_mastery_progress(hero_id: String, profile: Dictionary = {}) -> Dictionary:
	var xp: int = get_hero_mastery_xp(hero_id, profile)
	var lvl: int = get_hero_mastery_level(hero_id, profile)
	if lvl >= MASTERY_THRESHOLDS.size():
		return { "lvl": lvl, "xp": xp, "cur": 1, "need": 1, "pct": 1.0, "is_max": true }
	var floor_xp: int = MASTERY_THRESHOLDS[lvl - 1]
	var next_xp: int = MASTERY_THRESHOLDS[lvl]
	var span: int = maxi(1, next_xp - floor_xp)
	var cur: int = clampi(xp - floor_xp, 0, span)
	return { "lvl": lvl, "xp": xp, "cur": cur, "need": span, "pct": float(cur) / float(span), "is_max": false }


static func get_hero_alt_passive(hero_id: String) -> Dictionary:
	if ALT_PASSIVES.has(hero_id):
		return ALT_PASSIVES[hero_id] as Dictionary
	return { "name": "Тактичний Резерв", "desc": "+1 Швидкість і +10% Удача", "speed": 1, "luck": 10 }


static func get_hero_prefers_alt_passive(hero_id: String, profile: Dictionary = {}) -> bool:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	if get_hero_mastery_level(hero_id, p) < 3:
		return false
	var hm: Dictionary = p.get("hero_mastery", {})
	if not hm.has(hero_id) or typeof(hm[hero_id]) != TYPE_DICTIONARY:
		return false
	return bool((hm[hero_id] as Dictionary).get("alt_passive", false))


static func set_hero_prefers_alt_passive(hero_id: String, use_alt: bool) -> void:
	var p: Dictionary = load_profile()
	var hm: Dictionary = p.get("hero_mastery", {})
	var rec: Dictionary = (hm[hero_id] as Dictionary) if (hm.has(hero_id) and typeof(hm[hero_id]) == TYPE_DICTIONARY) else { "xp": 0, "alt_passive": false }
	rec["alt_passive"] = use_alt
	hm[hero_id] = rec
	p["hero_mastery"] = hm
	save_profile(p)


static func _localize_quests(quests: Array) -> void:
	var en_map: Dictionary = {
		"play_match": "Complete 1 tactical battle",
		"cast_spells": "Cast 3 spells in battles",
		"melee_hits": "Land 5 melee strikes",
		"ranged_hits": "Fire 4 ranged shots",
		"fast_win": "Win before Round 8",
		"hold_rune": "Hold an arena rune for 2 rounds",
		"daily_win": "Win today's Daily Challenge"
	}
	var uk_map: Dictionary = {
		"play_match": "Завершити 1 тактичний бій",
		"cast_spells": "Застосувати 3 закляття в боях",
		"melee_hits": "Нанести 5 ударів у ближньому бою",
		"ranged_hits": "Зробити 4 постріли стрільцями",
		"fast_win": "Перемогти до 8-го раунду",
		"hold_rune": "Утримати руну арени 2 раунди",
		"daily_win": "Перемогти у Денному виклику"
	}
	for q_v in quests:
		if typeof(q_v) == TYPE_DICTIONARY:
			var q: Dictionary = q_v as Dictionary
			var qid: String = str(q.get("id", ""))
			if Loc.is_en() and en_map.has(qid):
				q["title"] = str(en_map[qid])
			elif uk_map.has(qid):
				q["title"] = str(uk_map[qid])


static func ensure_daily_quests(profile: Dictionary, date_str: String = "") -> Array:
	var ds: String = date_str if date_str != "" else get_today_str()
	if str(profile.get("daily_date", "")) == ds and typeof(profile.get("daily_quests")) == TYPE_ARRAY and (profile["daily_quests"] as Array).size() == 3:
		var existing: Array = profile["daily_quests"] as Array
		_localize_quests(existing)
		return existing

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = get_date_seed(ds) * 31 + 7
	var pool: Array = QUEST_POOL.duplicate(true)
	var picked: Array = []
	for _i in range(3):
		if pool.is_empty():
			break
		var idx: int = rng.randi() % pool.size()
		var q: Dictionary = pool[idx] as Dictionary
		pool.remove_at(idx)
		q["progress"] = 0
		q["completed"] = false
		picked.append(q)
	_localize_quests(picked)
	profile["daily_date"] = ds
	profile["daily_quests"] = picked
	return picked


static func get_daily_challenge(loader: DataLoader, date_str: String = "") -> Dictionary:
	var ds: String = date_str if date_str != "" else get_today_str()
	var seed_val: int = get_date_seed(ds)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var arenas: Array[String] = ArenaScenarios.ALL_IDS
	var arena_id: String = arenas[rng.randi() % arenas.size()]
	var mod_dict: Dictionary = DAILY_MODIFIERS[rng.randi() % DAILY_MODIFIERS.size()].duplicate(true)
	if Loc.is_en():
		var mod_en: Dictionary = {
			"mana_surge": ["Mana Surge", "+30% combat spell power and +20 max mana for both armies."],
			"swift_winds": ["Swift Winds", "+1 Speed to all stacks on the battlefield."],
			"blood_fury": ["Blood Fury", "+15% melee damage for both armies."],
			"iron_wall": ["Iron Fortress", "+3 Defense and +15% Magic Resistance to all troops."],
			"lucky_stars": ["Lucky Stars", "+20% critical strike chance (×1.75, no retaliation)."],
			"blitzkrieg": ["Blitz Assault", "Stacks cannot retaliate during Round 1."]
		}
		var mid: String = str(mod_dict.get("id", ""))
		if mod_en.has(mid):
			mod_dict["name"] = str((mod_en[mid] as Array)[0])
			mod_dict["desc"] = str((mod_en[mid] as Array)[1])

	var enemy_build: Dictionary = _create_deterministic_build(loader, rng)
	var enemy_hero_name: String = str(enemy_build.get("heroId", "lyra"))
	if loader != null:
		var hd: Dictionary = loader.get_hero(enemy_hero_name)
		if not hd.is_empty():
			enemy_hero_name = str(hd.get("name", enemy_hero_name))

	return {
		"date": ds,
		"seed": seed_val,
		"arena": arena_id,
		"modifier": mod_dict,
		"enemy_build": enemy_build,
		"enemy_hero_name": enemy_hero_name
	}


static func _create_deterministic_build(loader: DataLoader, rng: RandomNumberGenerator) -> Dictionary:
	if loader == null or loader.raw_data.is_empty():
		return {}
	var heroes: Array = loader.raw_data.get("heroes", [])
	var units: Array = loader.raw_data.get("units", [])
	var spells: Array = loader.raw_data.get("spells", [])
	var art_sets: Array = loader.raw_data.get("artifactSets", [])
	var talents: Array = loader.raw_data.get("talents", [])

	var hero: Dictionary = heroes[rng.randi() % heroes.size()]
	var army: Array = []
	for tier in range(1, 8):
		var tier_units: Array = []
		for u in units:
			if int(u.get("tier", 0)) == tier:
				tier_units.append(u)
		if not tier_units.is_empty():
			var pick: Dictionary = tier_units[rng.randi() % tier_units.size()]
			army.append({ "unitId": str(pick["id"]), "count": int(pick["baseStack"]) })

	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if sig != "":
		spell_ids.append(sig)
	var spell_pool: Array = spells.duplicate()
	while spell_ids.size() < 4 and not spell_pool.is_empty():
		var si: int = rng.randi() % spell_pool.size()
		var sid: String = str((spell_pool[si] as Dictionary).get("id", ""))
		spell_pool.remove_at(si)
		if sid != "" and not spell_ids.has(sid):
			spell_ids.append(sid)

	var art_id: String = str((art_sets[rng.randi() % art_sets.size()] as Dictionary).get("id", "")) if not art_sets.is_empty() else ""
	var talent_ids: Array = []
	var tal_pool: Array = talents.duplicate()
	while talent_ids.size() < 2 and not tal_pool.is_empty():
		var ti: int = rng.randi() % tal_pool.size()
		talent_ids.append(str((tal_pool[ti] as Dictionary).get("id", "")))
		tal_pool.remove_at(ti)

	return {
		"heroId": str(hero["id"]),
		"army": army,
		"spellIds": spell_ids,
		"artifactSetId": art_id,
		"talentIds": talent_ids
	}


static func compute_daily_score(won: bool, rounds: int, surviving_stacks: int) -> int:
	if won:
		return 1000 + surviving_stacks * 120 + maxi(0, 12 - rounds) * 80
	return 200 + surviving_stacks * 40


static func format_daily_share_text(daily_cfg: Dictionary, won: bool, score: int, rounds: int, surviving_stacks: int) -> String:
	var ds: String = str(daily_cfg.get("date", get_today_str()))
	var mod_d: Dictionary = daily_cfg.get("modifier", {})
	var mod_name: String = "%s %s" % [str(mod_d.get("icon", "📅")), str(mod_d.get("name", ""))]
	var res_s: String = Loc.tr_pair("🏆 Перемога", "🏆 Victory") if won else Loc.tr_pair("💀 Поразка", "💀 Defeat")
	return Loc.tr_pair(
		"FATEHEX Денний виклик [%s] | %s | %s | Очки: %d (Раундів: %d, Вціліло стеків: %d)",
		"FATEHEX Daily Challenge [%s] | %s | %s | Score: %d (Rounds: %d, Stacks left: %d)"
	) % [
		ds, mod_name, res_s, score, rounds, surviving_stacks
	]


## Records battle results into Path of Glory, Hero Mastery, Daily Quests, and Daily Challenge record.
## Returns a rich summary dictionary for the post-battle EndOverlay reward panel.
static func record_battle_result(
	won: bool,
	hero_id: String,
	rounds: int,
	surviving_stacks: int,
	telemetry: Dictionary,
	daily_cfg: Dictionary = {},
	date_str: String = "",
	persist: bool = true
) -> Dictionary:
	var ds: String = date_str if date_str != "" else get_today_str()
	var p: Dictionary = load_profile()
	var quests: Array = ensure_daily_quests(p, ds)

	var prev_glory: int = int(p.get("glory_xp", 0))
	var prev_glvl: int = get_glory_level(prev_glory)

	# Base Glory (defeats still progress so one loss never discourages the player)
	var glory_gain: int = 60 if won else 25
	var is_daily: bool = not daily_cfg.is_empty()
	var daily_score: int = 0
	if is_daily:
		daily_score = compute_daily_score(won, rounds, surviving_stacks)
		var recs: Dictionary = p.get("daily_records", {})
		var prev_rec: Dictionary = (recs[ds] as Dictionary) if (recs.has(ds) and typeof(recs[ds]) == TYPE_DICTIONARY) else {}
		var already_won_today: bool = bool(prev_rec.get("won", false))
		# Daily win bonus only once per day, otherwise replaying the Daily farms Glory.
		if won and not already_won_today:
			glory_gain += 60
		if prev_rec.is_empty() or daily_score > int(prev_rec.get("score", 0)) or (won and not already_won_today):
			recs[ds] = {
				"won": won or already_won_today,
				"score": maxi(daily_score, int(prev_rec.get("score", 0))),
				"rounds": rounds,
				"survivors": surviving_stacks
			}
			p["daily_records"] = recs

	# Update Daily Quests progress
	var newly_completed_quests: Array[String] = []
	for q_v in quests:
		if typeof(q_v) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = q_v as Dictionary
		if bool(q.get("completed", false)):
			continue
		var qid: String = str(q.get("id", ""))
		var delta: int = 0
		match qid:
			"play_match": delta = 1
			"cast_spells": delta = int(telemetry.get("spells_cast", 0))
			"melee_hits": delta = int(telemetry.get("melee_hits", 0))
			"ranged_hits": delta = int(telemetry.get("ranged_hits", 0))
			"fast_win": delta = 1 if (won and rounds <= 8) else 0
			"hold_rune": delta = int(telemetry.get("rune_rounds", 0))
			"daily_win": delta = 1 if (is_daily and won) else 0
		if delta > 0:
			var target: int = maxi(1, int(q.get("target", 1)))
			q["progress"] = mini(target, int(q.get("progress", 0)) + delta)
			if int(q["progress"]) >= target:
				q["completed"] = true
				var q_rew: int = int(q.get("reward", 50))
				glory_gain += q_rew
				newly_completed_quests.append("%s %s (+%d Слави)" % [str(q.get("icon", "✅")), str(q.get("title", "")), q_rew])

	var new_glory: int = prev_glory + glory_gain
	var new_glvl: int = get_glory_level(new_glory)
	p["glory_xp"] = new_glory

	# Hero Mastery XP
	var hero_xp_gain: int = (70 if won else 35) if hero_id != "" else 0
	var prev_mlvl: int = 1
	var new_mlvl: int = 1
	if hero_id != "":
		var hm: Dictionary = p.get("hero_mastery", {})
		var hrec: Dictionary = (hm[hero_id] as Dictionary) if (hm.has(hero_id) and typeof(hm[hero_id]) == TYPE_DICTIONARY) else { "xp": 0, "alt_passive": false }
		prev_mlvl = get_hero_mastery_level(hero_id, p)
		hrec["xp"] = int(hrec.get("xp", 0)) + hero_xp_gain
		hm[hero_id] = hrec
		p["hero_mastery"] = hm
		new_mlvl = get_hero_mastery_level(hero_id, p)

	if persist:
		save_profile(p)

	return {
		"glory_gain": glory_gain,
		"glory_xp": new_glory,
		"prev_glory_lvl": prev_glvl,
		"new_glory_lvl": new_glvl,
		"hero_xp_gain": hero_xp_gain,
		"prev_mastery_lvl": prev_mlvl,
		"new_mastery_lvl": new_mlvl,
		"completed_quests": newly_completed_quests,
		"is_daily": is_daily,
		"daily_score": daily_score
	}


# ───────────────────────── Колекція («Похід Лабіринтом») ─────────────────────────
## Spells, artifact sets and talents that run rewards offer open up with the Glory level.
## Anything not listed is open from the start. The draft itself is never limited.

const SPELL_UNLOCKS: Dictionary = {
	"frost_ring": 2, "prayer": 2,
	"mass_slow": 3, "fire_shield": 3,
	"fortune": 4, "mass_haste": 4,
	"weakness": 5, "precision": 5,
	"meteor_shower": 6, "thunder_storm": 6,
	"death_ripple": 7, "implosion": 7, "summon_earth": 7,
	"inferno": 8, "slayer": 8,
	"armageddon": 9, "mass_cure": 9
}
## Units: one per tier is closed at the start (only when «Поступове відкриття» is on, like heroes).
const UNIT_UNLOCKS: Dictionary = {
	"deep_gnome_miner": 2, "fey_stag": 3, "bearded_devil": 4, "iron_sentinel": 5,
	"dwarf_earth_elem": 6, "time_elemental": 7, "pit_fiend": 8
}
const ARTIFACT_UNLOCKS: Dictionary = { "archmage_conclave": 3, "hellfire_pact": 5, "gods_balance": 7 }
const TALENT_UNLOCKS: Dictionary = { "luck": 2, "resistance": 4, "sorcery": 6, "intelligence": 8 }

## Glory for each floor of a run, by its medal, and for each elite seen for the first time.
const FLOOR_GLORY: Dictionary = { "bronze": 40, "silver": 70, "gold": 120 }
const NEW_ELITE_GLORY: int = 20


static func unlock_level(kind: String, id: String) -> int:
	match kind:
		"spell": return int(SPELL_UNLOCKS.get(id, 1))
		"artifact": return int(ARTIFACT_UNLOCKS.get(id, 1))
		"talent": return int(TALENT_UNLOCKS.get(id, 1))
		"unit": return int(UNIT_UNLOCKS.get(id, 1))
	return 1


static func is_unlocked(kind: String, id: String, profile: Dictionary = {}) -> bool:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	if kind == "artifact" and (get_collection(p)["artifacts"] as Array).has(id):
		return true
	return get_glory_level(int(p.get("glory_xp", 0))) >= unlock_level(kind, id)


## Draft filter for «Поступове відкриття»: keeps only open entries of `kind`,
## unless fewer than `min_left` would stay (then the full list, so the draft never breaks).
static func filter_unlocked(kind: String, entries: Array, min_left: int, profile: Dictionary = {}) -> Array:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	var out: Array = []
	for e_v in entries:
		if is_unlocked(kind, str((e_v as Dictionary).get("id", "")), p):
			out.append(e_v)
	return out if out.size() >= min_left else entries


## The profile's collection with every field present.
static func get_collection(profile: Dictionary = {}) -> Dictionary:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	var c: Dictionary = (p.get("collection", {}) as Dictionary) if typeof(p.get("collection", {})) == TYPE_DICTIONARY else {}
	var defaults: Dictionary = {
		"elites": [],
		"artifacts": [],
		"medals": { "bronze": 0, "silver": 0, "gold": 0 },
		"runs_started": 0,
		"runs_won": 0,
		"best_battles": 0,
		"difficulties_won": []
	}
	for k in defaults.keys():
		if not c.has(k):
			c[k] = defaults[k]
	return c


## Plain Glory (e.g. the gold left after a run). Returns { prev_lvl, new_lvl }.
static func add_glory(amount: int) -> Dictionary:
	var p: Dictionary = load_profile()
	var prev: int = get_glory_level(int(p.get("glory_xp", 0)))
	p["glory_xp"] = int(p.get("glory_xp", 0)) + maxi(0, amount)
	save_profile(p)
	return { "prev_lvl": prev, "new_lvl": get_glory_level(int(p["glory_xp"])) }


static func _store_collection(p: Dictionary, c: Dictionary) -> void:
	p["collection"] = c
	save_profile(p)


## A run on this difficulty was won at least once (opens the next difficulty).
static func has_won_run_difficulty(difficulty: String, profile: Dictionary = {}) -> bool:
	var c: Dictionary = get_collection(profile)
	if difficulty == "normal" and int(c.get("runs_won", 0)) > 0:
		return true # runs won before difficulties existed were Normal ones
	return (c.get("difficulties_won", []) as Array).has(difficulty)


static func has_elite(elite_id: String, profile: Dictionary = {}) -> bool:
	return (get_collection(profile)["elites"] as Array).has(elite_id)


## First time an elite joins the army in a run it goes into the collection for good.
## Returns the Glory gained (0 if it was already there).
static func record_elite_found(elite_id: String) -> int:
	var p: Dictionary = load_profile()
	var c: Dictionary = get_collection(p)
	var el: Array = c["elites"] as Array
	if elite_id == "" or el.has(elite_id):
		return 0
	el.append(elite_id)
	c["elites"] = el
	p["glory_xp"] = int(p.get("glory_xp", 0)) + NEW_ELITE_GLORY
	_store_collection(p, c)
	return NEW_ELITE_GLORY


## An artifact set taken in a run: from now on it is open in the draft too.
static func record_artifact_found(set_id: String) -> void:
	var p: Dictionary = load_profile()
	var c: Dictionary = get_collection(p)
	var arts: Array = c["artifacts"] as Array
	if set_id == "" or arts.has(set_id):
		return
	arts.append(set_id)
	c["artifacts"] = arts
	_store_collection(p, c)


static func record_run_started() -> void:
	var p: Dictionary = load_profile()
	var c: Dictionary = get_collection(p)
	c["runs_started"] = int(c["runs_started"]) + 1
	_store_collection(p, c)


## A cleared floor: counts the medal and gives its Glory. Returns { glory, prev_lvl, new_lvl }.
static func record_run_floor(medal: String, glory_mult: float = 1.0) -> Dictionary:
	var p: Dictionary = load_profile()
	var c: Dictionary = get_collection(p)
	var medals: Dictionary = c["medals"] as Dictionary
	medals[medal] = int(medals.get(medal, 0)) + 1
	c["medals"] = medals
	var prev: int = int(p.get("glory_xp", 0))
	var gain: int = int(round(float(FLOOR_GLORY.get(medal, 0)) * glory_mult))
	p["glory_xp"] = prev + gain
	_store_collection(p, c)
	return { "glory": gain, "prev_lvl": get_glory_level(prev), "new_lvl": get_glory_level(prev + gain) }


static func record_run_end(won: bool, battles_won: int, difficulty: String = "normal") -> void:
	var p: Dictionary = load_profile()
	var c: Dictionary = get_collection(p)
	if won:
		c["runs_won"] = int(c["runs_won"]) + 1
		var dw: Array = c.get("difficulties_won", []) as Array
		if not dw.has(difficulty):
			dw.append(difficulty)
		c["difficulties_won"] = dw
	c["best_battles"] = maxi(int(c["best_battles"]), battles_won)
	_store_collection(p, c)


## Everything that opens at this exact Glory level, as short text lines (for level-up messages).
static func unlocks_at_level(lvl: int, loader: DataLoader) -> Array:
	var out: Array = []
	var hero_idx: int = lvl - 2
	if hero_idx >= 0 and hero_idx < UNLOCK_ORDER.size():
		var hid: String = UNLOCK_ORDER[hero_idx]
		out.append(Loc.tr_pair("👑 Герой: ", "👑 Hero: ") + str(loader.get_hero(hid).get("name", hid)))
	for uid in UNIT_UNLOCKS.keys():
		if int(UNIT_UNLOCKS[uid]) == lvl:
			out.append("⚔️ " + str(loader.get_unit(str(uid)).get("name", uid)))
	for sid in SPELL_UNLOCKS.keys():
		if int(SPELL_UNLOCKS[sid]) == lvl:
			out.append("✨ " + str(loader.get_spell(str(sid)).get("name", sid)))
	for aid in ARTIFACT_UNLOCKS.keys():
		if int(ARTIFACT_UNLOCKS[aid]) == lvl:
			out.append("💎 " + _name_in(loader, "artifactSets", str(aid)))
	for tid in TALENT_UNLOCKS.keys():
		if int(TALENT_UNLOCKS[tid]) == lvl:
			out.append("📜 " + _name_in(loader, "talents", str(tid)))
	return out


static func _name_in(loader: DataLoader, list_key: String, id: String) -> String:
	for e_v in (loader.raw_data.get(list_key, []) as Array):
		if str((e_v as Dictionary).get("id", "")) == id:
			return str((e_v as Dictionary).get("name", id))
	return id


# ───────────────────────── Weekly challenge records ─────────────────────────
const WEEKLY_BADGE_GLORY: int = 100


static func get_weekly_record(week: int, profile: Dictionary = {}) -> Dictionary:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	var recs: Dictionary = p.get("weekly_records", {}) as Dictionary
	return (recs[str(week)] as Dictionary) if recs.has(str(week)) else {}


## Keeps the best score of the week. The week's badge (+100 Glory) is given once,
## for clearing at least the first floor. Returns { best, new_best, badge, glory }.
static func record_weekly_result(week: int, score: int, battles: int, won: bool, floors: int) -> Dictionary:
	var p: Dictionary = load_profile()
	var recs: Dictionary = p.get("weekly_records", {}) as Dictionary
	var rec: Dictionary = (recs[str(week)] as Dictionary) if recs.has(str(week)) else {}
	var new_best: bool = score > int(rec.get("score", -1))
	if new_best:
		rec["score"] = score
		rec["battles"] = battles
	rec["won"] = bool(rec.get("won", false)) or won
	rec["attempts"] = int(rec.get("attempts", 0)) + 1
	var badge: bool = floors >= 1 and not bool(rec.get("badge", false))
	if badge:
		rec["badge"] = true
		p["glory_xp"] = int(p.get("glory_xp", 0)) + WEEKLY_BADGE_GLORY
	recs[str(week)] = rec
	p["weekly_records"] = recs
	save_profile(p)
	return { "best": int(rec["score"]), "new_best": new_best, "badge": badge, "glory": WEEKLY_BADGE_GLORY if badge else 0 }


static func weekly_badge_count(profile: Dictionary = {}) -> int:
	var p: Dictionary = profile if not profile.is_empty() else load_profile()
	var n: int = 0
	for r_v in (p.get("weekly_records", {}) as Dictionary).values():
		if typeof(r_v) == TYPE_DICTIONARY and bool((r_v as Dictionary).get("badge", false)):
			n += 1
	return n
