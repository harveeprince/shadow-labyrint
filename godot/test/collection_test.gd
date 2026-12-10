# GdUnit4 tests for the Collection (plan step 5): unlocks by Glory, elites kept between runs.
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	ProgressionSystem.save_path_override = "user://test_progression.json"
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func before_test() -> void:
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)


func after() -> void:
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
			assert_bool(ProgressionSystem.ARTIFACT_UNLOCKS.has(str(ar["artifactSetId"]))).is_false()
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
