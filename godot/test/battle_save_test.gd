# GdUnit4 tests for the Android battle save (plan step 1).
extends GdUnitTestSuite


func after_test() -> void:
	BattleSave.clear()
	BattleSave.pending_resume = {}


func _sample_snapshot() -> Dictionary:
	return {
		"match": { "mode": "ai", "ai_difficulty": "veteran", "p1_build": { "heroId": "lyra" }, "p2_build": {}, "custom_enemy_build": {}, "daily_challenge": {} },
		"seed": 424242,
		"scenario_id": "altar",
		"round_num": 3,
		"hero_names": ["Ліра Небесна", "Асмодей"],
		"units": [{ "unit_id": "iron_sentinel", "side": 0, "cell": Vector2i(2, 5), "count": 4 }],
	}


func test_write_and_load_keeps_types() -> void:
	assert_bool(BattleSave.write(_sample_snapshot())).is_true()
	var data: Dictionary = BattleSave.load_save()
	assert_bool(data.is_empty()).is_false()
	assert_int(int(data["round_num"])).is_equal(3)
	var u: Dictionary = (data["units"] as Array)[0]
	# Cells must come back as Vector2i, not as text or floats.
	assert_int(typeof(u["cell"])).is_equal(TYPE_VECTOR2I)
	assert_that(u["cell"]).is_equal(Vector2i(2, 5))
	assert_int(typeof(u["count"])).is_equal(TYPE_INT)
	assert_bool(BattleSave.has_save()).is_true()


func test_clear_removes_save() -> void:
	BattleSave.write(_sample_snapshot())
	BattleSave.clear()
	assert_bool(BattleSave.has_save()).is_false()
	assert_dict(BattleSave.load_save()).is_empty()


func test_rejects_broken_or_old_file() -> void:
	var f: FileAccess = FileAccess.open(BattleSave.SAVE_PATH, FileAccess.WRITE)
	f.store_string("not a save at all {")
	f.close()
	assert_dict(BattleSave.load_save()).is_empty()
	var old: Dictionary = _sample_snapshot()
	old["version"] = 0
	f = FileAccess.open(BattleSave.SAVE_PATH, FileAccess.WRITE)
	f.store_string(var_to_str(old))
	f.close()
	assert_dict(BattleSave.load_save()).is_empty()


func test_tutorial_is_never_resumed() -> void:
	var snap: Dictionary = _sample_snapshot()
	snap["match"]["mode"] = "tutorial"
	BattleSave.write(snap)
	assert_dict(BattleSave.load_save()).is_empty()
	assert_bool(BattleSave.is_resumable_mode("tutorial")).is_false()
	assert_bool(BattleSave.is_resumable_mode("ai")).is_true()


func test_apply_match_state_restores_builds() -> void:
	MatchState.reset()
	BattleSave.apply_match_state(_sample_snapshot())
	assert_str(MatchState.mode).is_equal("ai")
	assert_str(MatchState.ai_difficulty).is_equal("veteran")
	assert_str(str(MatchState.p1_build.get("heroId"))).is_equal("lyra")
	MatchState.reset()


func test_describe_for_menu() -> void:
	assert_str(BattleSave.describe(_sample_snapshot())).is_equal("Раунд 3 • Ліра Небесна")
