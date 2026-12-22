extends GdUnitTestSuite

## English version: every Ukrainian text in the code must have an English one, and the menus
## and the battle must show no Ukrainian letters when the language is English.

const SCRIPT_DIRS: Array[String] = ["res://scripts/core", "res://scripts/combat", "res://scripts/grid"]

var _cyr: RegEx = RegEx.create_from_string("[А-Яа-яІіЇїЄєҐґ]")
var _fmt: RegEx = RegEx.create_from_string("%%|%[+0-9.]*[sdf]")
var _old_mode: String = ""


func before_test() -> void:
	Loc.ensure_loaded()
	_old_mode = Loc.mode


func after_test() -> void:
	Loc.mode = _old_mode
	Loc._resolve_lang()


func _use_english() -> void:
	Loc.mode = "en"
	Loc.current_lang = "en"


func _formats(text: String) -> Array[String]:
	var out: Array[String] = []
	for m in _fmt.search_all(text):
		out.append(m.get_string())
	return out


func test_english_texts_keep_placeholders() -> void:
	for uk in LocStrings.EN.keys():
		var en: String = str(LocStrings.EN[uk])
		assert_object(_cyr.search(en)).override_failure_message("Cyrillic in the English of: %s" % uk).is_null()
		assert_array(_formats(en)).override_failure_message("placeholders differ: %s" % uk).is_equal(_formats(str(uk)))


func test_every_text_in_code_has_english() -> void:
	var call_re: RegEx = RegEx.create_from_string("Loc\\.s\\((\"(?:\\\\.|[^\"\\\\])*\")\\)")
	var found: int = 0
	for dir in SCRIPT_DIRS:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			for m in call_re.search_all(FileAccess.get_file_as_string(dir.path_join(file))):
				found += 1
				var uk: String = m.get_string(1).trim_prefix("\"").trim_suffix("\"").c_unescape()
				assert_bool(LocStrings.EN.has(uk)).override_failure_message("%s: no English for %s" % [file, uk]).is_true()
	assert_int(found).is_greater(300)


func test_data_tables_have_english() -> void:
	var texts: Array = Hints.TEXTS.values() + ArtifactItems.SLOT_NAMES.values()
	for row in ArtifactItems.STAT_NAMES:
		texts.append(row[1])
	for spec in EliteUnits.ELITES.values():
		texts.append(spec["text"])
	for list in [RunState.DIFFICULTIES.values(), RunState.WEEKLY_RULES, ProgressionSystem.DAILY_MODIFIERS, ProgressionSystem.ALT_PASSIVES.values()]:
		for row in list:
			texts.append(row["name"])
			texts.append(row["desc"])
	for row in RunState.FLOOR_LAYOUT:
		texts.append(row["name"])
		texts.append(row["difficulty"])
	for t in texts:
		assert_bool(LocStrings.EN.has(t)).override_failure_message("no English for %s" % t).is_true()


func test_language_switch() -> void:
	_use_english()
	assert_str(Loc.s("Атака")).is_equal("Attack")
	assert_str(str(ProgressionSystem.get_hero_alt_passive("lyra")["name"])).is_equal("Storm Charge")
	Loc.current_lang = "uk"
	assert_str(Loc.s("Атака")).is_equal("Атака")
