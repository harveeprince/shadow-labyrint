# GdUnit4 tests for the Collection (plan step 5): unlocks by Glory, elites kept between runs.
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	RunState.start_stacks = 7 # these tests check the rules with the whole drafted army
	ProgressionSystem.save_path_override = "user://test_progression.json"
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func before_test() -> void:
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)


func after() -> void:
	RunState.start_stacks = RunState.START_STACKS
	RunState.clear()
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	ProgressionSystem.save_path_override = ""


func _set_glory_level(lvl: int) -> void:
	var p: Dictionary = ProgressionSystem.load_profile()
	p["glory_xp"] = (lvl - 1) * ProgressionSystem.GLORY_PER_LEVEL
	ProgressionSystem.save_profile(p)


func _start_run() -> void:
	var h: Dictionary = loader.raw_data["heroes"][0] as Dictionary
	var army: Array = []
	for u_v in (loader.raw_data["units"] as Array):
		var u: Dictionary = u_v as Dictionary
		if str(u.get("faction", "")) == str(h.get("faction", "")) and army.size() < 4:
			army.append({ "unitId": str(u["id"]), "count": 10 })
	RunState.start_new_run({ "heroId": str(h["id"]), "army": army, "spellIds": [], "talentIds": [], "artifactSetId": "" }, loader, 4242)


func test_unlock_ids_exist_in_data() -> void:
	for pair in [["spells", ProgressionSystem.SPELL_UNLOCKS], ["artifactSets", ProgressionSystem.ARTIFACT_UNLOCKS], ["talents", ProgressionSystem.TALENT_UNLOCKS]]:
		var ids: Array = []
		for e_v in (loader.raw_data[str(pair[0])] as Array):
			ids.append(str((e_v as Dictionary)["id"]))
		for id in (pair[1] as Dictionary).keys():
			assert_bool(ids.has(str(id))).override_failure_message("unknown id " + str(id)).is_true()


func test_locked_rewards_are_not_offered_on_level_one() -> void:
	_set_glory_level(1)
	_start_run()
	for i in range(60):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 1000 + i
		var sp: Dictionary = RunState._spell_option(loader, rng)
		if not sp.is_empty():
			assert_bool(ProgressionSystem.SPELL_UNLOCKS.has(str(sp["spellId"]))).is_false()
		var ar: Dictionary = RunState._artifact_option(loader, rng)
		if not ar.is_empty():
			assert_bool(ProgressionSystem.ARTIFACT_UNLOCKS.has(str(ArtifactItems.get_piece(str(ar["pieceId"]), loader)["set"]))).is_false()
		var tl: Dictionary = RunState._talent_option(loader, rng)
		if not tl.is_empty():
			assert_bool(ProgressionSystem.TALENT_UNLOCKS.has(str(tl["talentId"]))).is_false()


func test_high_glory_opens_everything() -> void:
	_set_glory_level(ProgressionSystem.MAX_GLORY_LEVEL)
	for id in ProgressionSystem.SPELL_UNLOCKS.keys():
		assert_bool(ProgressionSystem.is_unlocked("spell", str(id))).is_true()
	assert_bool(ProgressionSystem.is_unlocked("artifact", "gods_balance")).is_true()


func test_elite_stays_in_collection_and_gives_glory_once() -> void:
	_start_run()
	var base: String = ""
	for s_v in (RunState.data["start_army"] as Array):
		if EliteUnits.has_elite(str((s_v as Dictionary)["unitId"])):
			base = str((s_v as Dictionary)["unitId"])
			break
	assert_str(base).is_not_empty()
	RunState.make_elite(base)
	var eid: String = EliteUnits.elite_id(base)
	assert_bool(ProgressionSystem.has_elite(eid)).is_true()
	assert_int(int(ProgressionSystem.load_profile()["glory_xp"])).is_equal(ProgressionSystem.NEW_ELITE_GLORY)
	assert_int(ProgressionSystem.record_elite_found(eid)).is_equal(0)


func test_camp_sells_collected_elite() -> void:
	_start_run()
	var base: String = ""
	for s_v in (RunState.data["start_army"] as Array):
		if EliteUnits.has_elite(str((s_v as Dictionary)["unitId"])):
			base = str((s_v as Dictionary)["unitId"])
			break
	assert_bool(RunState.elite_upgrade_offers().has(base)).is_false()
	ProgressionSystem.record_elite_found(EliteUnits.elite_id(base))
	assert_bool(RunState.elite_upgrade_offers().has(base)).is_true()
	RunState.data["pending_camp"] = true
	RunState.data["gold"] = 0
	assert_bool(RunState.buy_elite_upgrade(base)).is_false()
	RunState.data["gold"] = 1000
	assert_bool(RunState.buy_elite_upgrade(base)).is_true()
	assert_int(RunState.gold()).is_equal(1000 - RunState.elite_upgrade_cost(base))
	var ids: Array = []
	for s_v in RunState.army():
		ids.append(str((s_v as Dictionary)["unitId"]))
	assert_bool(ids.has(EliteUnits.elite_id(base))).is_true()


func test_floor_medal_gives_glory_and_run_records() -> void:
	ProgressionSystem.record_run_started()
	var r: Dictionary = ProgressionSystem.record_run_floor("bronze")
	assert_int(int(r["glory"])).is_equal(40)
	ProgressionSystem.record_run_end(true, 7)
	var c: Dictionary = ProgressionSystem.get_collection()
	assert_int(int(c["runs_started"])).is_equal(1)
	assert_int(int(c["runs_won"])).is_equal(1)
	assert_int(int(c["best_battles"])).is_equal(7)
	assert_int(int((c["medals"] as Dictionary)["bronze"])).is_equal(1)


func test_one_unit_per_tier_is_closed_at_start() -> void:
	_set_glory_level(1)
	var per_tier: Dictionary = {}
	for uid in ProgressionSystem.UNIT_UNLOCKS.keys():
		var t: int = int(loader.get_unit(str(uid)).get("tier", 0))
		per_tier[t] = int(per_tier.get(t, 0)) + 1
		assert_bool(ProgressionSystem.is_unlocked("unit", str(uid))).is_false()
	for t in range(1, 8):
		assert_int(int(per_tier.get(t, 0))).is_equal(1)


func test_found_artifact_opens_in_draft() -> void:
	_set_glory_level(1)
	assert_bool(ProgressionSystem.is_unlocked("artifact", "gods_balance")).is_false()
	ProgressionSystem.record_artifact_found("gods_balance")
	assert_bool(ProgressionSystem.is_unlocked("artifact", "gods_balance")).is_true()
	var all_sets: Array = loader.raw_data["artifactSets"] as Array
	var open_sets: Array = ProgressionSystem.filter_unlocked("artifact", all_sets, 3)
	assert_int(open_sets.size()).is_equal(4)


func test_filter_never_leaves_too_few() -> void:
	_set_glory_level(1)
	var locked_only: Array = [{ "id": "pit_fiend" }, { "id": "fey_stag" }]
	assert_int(ProgressionSystem.filter_unlocked("unit", locked_only, 2).size()).is_equal(2)


func test_weekly_config_is_stable_and_rotates_rules() -> void:
	var a: Dictionary = RunState.weekly_config(2900)
	var b: Dictionary = RunState.weekly_config(2900)
	assert_int(int(a["seed"])).is_equal(int(b["seed"]))
	assert_str(str(a["rule"])).is_equal(str(b["rule"]))
	assert_str(str(RunState.weekly_config(2901)["rule"])).is_not_equal(str(a["rule"]))
	# 2026-12-10 (Thursday) and 2026-12-07 (Monday) are the same week; 2026-12-06 (Sunday) is the week before.
	var thu: int = RunState.week_index(Time.get_unix_time_from_datetime_string("2026-12-10T12:00:00"))
	var mon: int = RunState.week_index(Time.get_unix_time_from_datetime_string("2026-12-07T00:00:01"))
	var sun: int = RunState.week_index(Time.get_unix_time_from_datetime_string("2026-12-06T23:59:00"))
	assert_int(thu).is_equal(mon)
	assert_int(sun).is_equal(mon - 1)
	assert_str(str(RunState.weekly_config(mon)["from"])).is_equal("2026-12-07")


func test_weekly_run_same_map_and_rules_apply() -> void:
	var cfg: Dictionary = RunState.weekly_config(2903) # double_gold
	_start_weekly(cfg)
	var map1: String = var_to_str(RunState.data["floors"])
	assert_bool(RunState.is_weekly()).is_true()
	_start_weekly(cfg)
	assert_str(var_to_str(RunState.data["floors"])).is_equal(map1)
	var node: Dictionary = { "battle_index": 0, "kind": "battle" }
	var cfg_rule: String = str(cfg["rule"])
	if cfg_rule == "double_gold":
		assert_int(RunState.battle_gold(node)).is_equal(60)


func test_no_heal_week_blocks_camp_heal() -> void:
	var cfg: Dictionary = {}
	for w in range(2900, 2910):
		if str(RunState.weekly_config(w)["rule"]) == "no_heal":
			cfg = RunState.weekly_config(w)
			break
	_start_weekly(cfg)
	RunState.data["pending_camp"] = true
	assert_int(RunState.apply_camp("all")).is_equal(0)
	assert_bool(bool(RunState.data.get("camp_healed", false))).is_false()


func test_weekly_record_keeps_best_and_badge_once() -> void:
	var r1: Dictionary = ProgressionSystem.record_weekly_result(2900, 1500, 3, false, 1)
	assert_bool(bool(r1["badge"])).is_true()
	assert_int(int(r1["glory"])).is_equal(ProgressionSystem.WEEKLY_BADGE_GLORY)
	var r2: Dictionary = ProgressionSystem.record_weekly_result(2900, 900, 2, false, 1)
	assert_bool(bool(r2["badge"])).is_false()
	assert_bool(bool(r2["new_best"])).is_false()
	assert_int(int(r2["best"])).is_equal(1500)
	assert_int(ProgressionSystem.weekly_badge_count()).is_equal(1)


func test_weekly_run_end_records_score() -> void:
	_start_weekly(RunState.weekly_config(2902))
	RunState.data["current_node"] = (RunState.available_nodes()[0] as Dictionary)["id"]
	RunState.finish_battle(false, [], 5)
	assert_int(int(RunState.data.get("weekly_score", -1))).is_greater_equal(0)
	assert_bool(ProgressionSystem.get_weekly_record(2902).is_empty()).is_false()


func _start_weekly(cfg: Dictionary) -> void:
	var h: Dictionary = loader.raw_data["heroes"][0] as Dictionary
	var army: Array = []
	for u_v in (loader.raw_data["units"] as Array):
		var u: Dictionary = u_v as Dictionary
		if str(u.get("faction", "")) == str(h.get("faction", "")) and army.size() < 4:
			army.append({ "unitId": str(u["id"]), "count": 10 })
	RunState.start_new_run({ "heroId": str(h["id"]), "army": army, "spellIds": [], "talentIds": [], "artifactSetId": "" }, loader, 0, cfg)
