class_name Loc
extends RefCounted

## Lightweight localization system for FATEHEX (UA + EN, ready for PL/DE/FR/ES/PT/IT/TR).
## Auto-detects phone/OS language via OS.get_locale_language() when mode == "auto",
## and persists manual overrides to user://settings.cfg.

const SETTINGS_PATH: String = "user://settings.cfg"
const CSV_PATH: String = "res://data/translations.csv"
const SUPPORTED_LANGS: PackedStringArray = ["uk", "en"]

static var _loaded: bool = false
static var _table: Dictionary = {} # key -> Dictionary(lang -> String)
static var _res_translations: Dictionary = {} # lang -> Translation (Android APK fallback)
static var mode: String = "auto"   # "auto" | "uk" | "en"
static var current_lang: String = "uk"


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_load_csv()
	if _table.is_empty():
		_load_compiled_translations()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		mode = str(cfg.get_value("loc", "mode", "auto"))
	else:
		mode = "auto"
	_resolve_lang()


static func _resolve_lang() -> void:
	if mode == "uk" or mode == "en":
		current_lang = mode
		return
	# Keep headless unit tests deterministic in Ukrainian unless explicitly switched.
	if DisplayServer.get_name() == "headless":
		current_lang = "uk"
		return
	var sys_lang: String = OS.get_locale_language().to_lower()
	if sys_lang == "uk" or sys_lang.begins_with("uk"):
		current_lang = "uk"
	else:
		current_lang = "en"


static func get_lang() -> String:
	ensure_loaded()
	return current_lang


static func get_mode() -> String:
	ensure_loaded()
	return mode


static func is_en() -> bool:
	ensure_loaded()
	return current_lang != "uk"


static func set_mode(new_mode: String) -> void:
	ensure_loaded()
	if new_mode != "auto" and new_mode != "uk" and new_mode != "en":
		new_mode = "auto"
	mode = new_mode
	_resolve_lang()
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("loc", "mode", mode)
	cfg.save(SETTINGS_PATH)


static func cycle_mode() -> String:
	ensure_loaded()
	match mode:
		"auto":
			set_mode("uk")
		"uk":
			set_mode("en")
		_:
			set_mode("auto")
	return mode


static func mode_label() -> String:
	ensure_loaded()
	match mode:
		"uk":
			return "🌐 Мова: Українська"
		"en":
			return "🌐 Language: English"
		_:
			var detected: String = "Українська" if current_lang == "uk" else "English"
			return tr_pair("🌐 Мова: Авто (%s)" % detected, "🌐 Language: Auto (%s)" % detected)


static func t(key: String, args: Array = []) -> String:
	ensure_loaded()
	var text: String = key
	if _table.has(key):
		var row: Dictionary = _table[key] as Dictionary
		if row.has(current_lang) and str(row[current_lang]) != "":
			text = str(row[current_lang])
		elif row.has("en") and str(row["en"]) != "":
			text = str(row["en"])
		elif row.has("uk") and str(row["uk"]) != "":
			text = str(row["uk"])
	elif not _res_translations.is_empty():
		for try_lang in [current_lang, "en", "uk"]:
			if _res_translations.has(try_lang):
				var tr_res: Translation = _res_translations[try_lang] as Translation
				if tr_res != null:
					var msg: String = str(tr_res.get_message(StringName(key)))
					if msg != "":
						text = msg.replace("\\n", "\n")
						break
	if not args.is_empty():
		return text % args
	return text


static func _load_compiled_translations() -> void:
	_res_translations.clear()
	for lang in SUPPORTED_LANGS:
		var path: String = "res://data/translations.%s.translation" % lang
		if ResourceLoader.exists(path):
			var tr_res: Translation = ResourceLoader.load(path) as Translation
			if tr_res != null:
				_res_translations[lang] = tr_res


static func tr_pair(uk_text: String, en_text: String) -> String:
	ensure_loaded()
	return en_text if current_lang != "uk" else uk_text


## A Ukrainian text written in the code: returned as is, or its English from LocStrings.
static func s(uk_text: String) -> String:
	ensure_loaded()
	if current_lang == "uk":
		return uk_text
	return str(LocStrings.EN.get(uk_text, uk_text))


## Translates the texts saved in a .tscn. Call it first in _ready, before code sets its own texts.
static func localize_scene(node: Node) -> void:
	if get_lang() == "uk":
		return
	for prop in ["text", "tooltip_text", "placeholder_text"]:
		var v: Variant = node.get(prop)
		if typeof(v) == TYPE_STRING and v != "":
			node.set(prop, s(str(v)))
	for child in node.get_children():
		localize_scene(child)


static func _load_csv() -> void:
	_table.clear()
	if not FileAccess.file_exists(CSV_PATH):
		return
	var f: FileAccess = FileAccess.open(CSV_PATH, FileAccess.READ)
	if f == null:
		return
	var headers: PackedStringArray = PackedStringArray()
	var line_idx: int = 0
	while not f.eof_reached():
		var cols: PackedStringArray = f.get_csv_line(",")
		if cols.size() == 0 or (cols.size() == 1 and cols[0].strip_edges() == ""):
			continue
		if line_idx == 0:
			headers = cols
			line_idx += 1
			continue
		var key: String = cols[0].strip_edges()
		if key == "" or key.begins_with("#"):
			line_idx += 1
			continue
		var row: Dictionary = {}
		for i in range(1, mini(headers.size(), cols.size())):
			var lang_col: String = headers[i].strip_edges().to_lower()
			row[lang_col] = cols[i].replace("\\n", "\n")
		_table[key] = row
		line_idx += 1


static func apply_to_game_data(raw_data: Dictionary) -> void:
	ensure_loaded()
	var use_en: bool = is_en()
	for list_key in ["factions", "units", "heroes", "spells", "artifactSets", "talents"]:
		var arr: Variant = raw_data.get(list_key, [])
		if typeof(arr) != TYPE_ARRAY:
			continue
		for item_v in arr:
			if typeof(item_v) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = item_v as Dictionary
			_swap_field(item, "name", "nameEn", use_en)
			_swap_field(item, "shortName", "shortNameEn", use_en)
			_swap_field(item, "description", "descriptionEn", use_en)
			_swap_field(item, "ability", "abilityEn", use_en)
			_swap_field(item, "title", "titleEn", use_en)
			_swap_field(item, "passiveDesc", "passiveDescEn", use_en)
			_swap_field(item, "desc", "descEn", use_en)
			_swap_array_field(item, "items", "itemsEn", use_en)
			if item.has("pieces") and typeof(item["pieces"]) == TYPE_ARRAY:
				for p_v in item["pieces"]:
					if typeof(p_v) == TYPE_DICTIONARY:
						_swap_field(p_v as Dictionary, "name", "nameEn", use_en)


static func _swap_field(d: Dictionary, base_key: String, en_key: String, use_en: bool) -> void:
	if not d.has(base_key):
		return
	var uk_backup: String = "_uk_" + base_key
	if not d.has(uk_backup):
		d[uk_backup] = d[base_key]
	if use_en and d.has(en_key) and str(d[en_key]) != "":
		d[base_key] = d[en_key]
	else:
		d[base_key] = d[uk_backup]


static func _swap_array_field(d: Dictionary, base_key: String, en_key: String, use_en: bool) -> void:
	if not d.has(base_key):
		return
	var uk_backup: String = "_uk_" + base_key
	if not d.has(uk_backup):
		d[uk_backup] = d[base_key]
	if use_en and d.has(en_key) and typeof(d[en_key]) == TYPE_ARRAY and not (d[en_key] as Array).is_empty():
		d[base_key] = d[en_key]
	else:
		d[base_key] = d[uk_backup]
