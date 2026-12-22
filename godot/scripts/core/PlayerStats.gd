class_name PlayerStats
extends RefCounted

## Persistent local duel statistics stored in user://stats.json.

const STATS_PATH: String = "user://stats.json"


static func load_stats() -> Dictionary:
	var def_stats: Dictionary = {
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"streak": 0,
		"best_streak": 0,
		"hero_picks": {}
	}
	if not FileAccess.file_exists(STATS_PATH):
		return def_stats
	var f: FileAccess = FileAccess.open(STATS_PATH, FileAccess.READ)
	if f == null:
		return def_stats
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return def_stats
	var d: Dictionary = parsed as Dictionary
	for k in def_stats.keys():
		if not d.has(k):
			d[k] = def_stats[k]
	return d


static func record_match(won: bool, hero_id: String, is_draw: bool = false) -> Dictionary:
	var st: Dictionary = load_stats()
	if is_draw:
		st["draws"] = int(st.get("draws", 0)) + 1
		st["streak"] = 0
	elif won:
		st["wins"] = int(st["wins"]) + 1
		st["streak"] = int(st["streak"]) + 1
		st["best_streak"] = maxi(int(st["best_streak"]), int(st["streak"]))
	else:
		st["losses"] = int(st["losses"]) + 1
		st["streak"] = 0
	if hero_id != "":
		var hp: Dictionary = st.get("hero_picks", {})
		hp[hero_id] = int(hp.get(hero_id, 0)) + 1
		st["hero_picks"] = hp
	var f: FileAccess = FileAccess.open(STATS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(st, "\t"))
		f.close()
	return st


static func get_summary_line(loader: DataLoader = null) -> String:
	var st: Dictionary = load_stats()
	var w: int = int(st["wins"])
	var l: int = int(st["losses"])
	var s: int = int(st["streak"])
	var bs: int = int(st["best_streak"])
	var top_h: String = "—"
	var top_cnt: int = 0
	var hp: Dictionary = st.get("hero_picks", {})
	for hid_v in hp.keys():
		var c: int = int(hp[hid_v])
		if c > top_cnt:
			top_cnt = c
			top_h = str(hid_v)
	if top_h != "—" and loader != null:
		var hd: Dictionary = loader.get_hero(top_h)
		if not hd.is_empty():
			top_h = str(hd.get("name", top_h))
	return Loc.s("🏆 Перемог: %d  •  💀 Поразок: %d  •  🔥 Серія: %d (рек. %d)  •  👑 Топ: %s") % [w, l, s, bs, top_h]
