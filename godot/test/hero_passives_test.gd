# GdUnit4 tests for hero passives (report bugs N3/N4).
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func test_every_hero_has_own_alt_passive() -> void:
	var ids: Array = []
	for h in loader.raw_data.get("heroes", []):
		var hid: String = str(h.get("id", ""))
		ids.append(hid)
		assert_bool(ProgressionSystem.ALT_PASSIVES.has(hid)).override_failure_message("no alt passive for %s" % hid).is_true()
	for key in ProgressionSystem.ALT_PASSIVES.keys():
		assert_array(ids).contains([str(key)])


func test_every_hero_has_passive_desc() -> void:
	for h in loader.raw_data.get("heroes", []):
		assert_str(str(h.get("passiveDesc", ""))).override_failure_message("empty passiveDesc for %s" % str(h.get("id"))).is_not_empty()


func test_alt_passive_changes_stats() -> void:
	for h in loader.raw_data.get("heroes", []):
		var hid: String = str(h.get("id", ""))
		var def_s: Dictionary = MatchState.resolve_build_stats({"heroId": hid, "useAltPassive": false}, loader)
		var alt_s: Dictionary = MatchState.resolve_build_stats({"heroId": hid, "useAltPassive": true}, loader)
		assert_bool(def_s.hash() != alt_s.hash()).override_failure_message("alt passive has no effect for %s" % hid).is_true()
