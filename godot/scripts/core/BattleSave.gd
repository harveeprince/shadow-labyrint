class_name BattleSave
extends RefCounted

## Battle save for Android: the phone can kill the app at any moment (a call, low memory,
## the player swiping it away). The battle writes a snapshot at the start of every turn, and
## the main menu offers "Продовжити бій" while a snapshot exists.
##
## The file uses var_to_str / str_to_var so Vector2i cells and int numbers survive as they are.

const SAVE_PATH: String = "user://battle_save.dat"
const VERSION: int = 1
## Modes that can be resumed. The tutorial is short and scripted, so it is never saved.
const RESUMABLE_MODES: Array[String] = ["ai", "hotseat", "quick3v3", "run"]

## Snapshot that the next BattleScene should resume from (set by the main menu).
static var pending_resume: Dictionary = {}


static func is_resumable_mode(mode: String) -> bool:
	return RESUMABLE_MODES.has(mode)


static func has_save() -> bool:
	return not load_save().is_empty()


static func write(snapshot: Dictionary) -> bool:
	var data: Dictionary = snapshot.duplicate(true)
	data["version"] = VERSION
	data["saved_unix"] = int(Time.get_unix_time_from_system())
	var tmp_path: String = SAVE_PATH + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(data))
	f.close()
	# Write to a temp file first, then swap it in: a crash mid-write never leaves a broken save.
	var dir: DirAccess = DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(SAVE_PATH.get_file()):
		dir.remove(SAVE_PATH.get_file())
	return dir.rename(tmp_path.get_file(), SAVE_PATH.get_file()) == OK


## Returns the saved snapshot, or {} when there is none or it is broken / from an old version.
static func load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = str_to_var(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed as Dictionary
	if int(data.get("version", 0)) != VERSION:
		return {}
	if typeof(data.get("units")) != TYPE_ARRAY or (data["units"] as Array).is_empty():
		return {}
	if typeof(data.get("match")) != TYPE_DICTIONARY:
		return {}
	if not is_resumable_mode(str((data["match"] as Dictionary).get("mode", ""))):
		return {}
	return data


static func clear() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


## Short line for the menu button, e.g. "Раунд 3 • Ліра Небесна".
static func describe(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var names_v: Variant = data.get("hero_names", [])
	var hero: String = str((names_v as Array)[0]) if typeof(names_v) == TYPE_ARRAY and not (names_v as Array).is_empty() else ""
	var txt: String = Loc.tr_pair("Раунд %d", "Round %d") % int(data.get("round_num", 1))
	if hero != "":
		txt += " • " + hero
	return txt


## Copies the saved match settings back into MatchState before the battle scene builds itself.
static func apply_match_state(data: Dictionary) -> void:
	var m: Dictionary = data.get("match", {})
	MatchState.mode = str(m.get("mode", "ai"))
	MatchState.ai_difficulty = str(m.get("ai_difficulty", MatchState.ai_difficulty))
	MatchState.p1_build = (m.get("p1_build", {}) as Dictionary).duplicate(true)
	MatchState.p2_build = (m.get("p2_build", {}) as Dictionary).duplicate(true)
	MatchState.custom_enemy_build = (m.get("custom_enemy_build", {}) as Dictionary).duplicate(true)
	MatchState.daily_challenge = (m.get("daily_challenge", {}) as Dictionary).duplicate(true)
