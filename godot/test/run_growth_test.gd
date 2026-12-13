# GdUnit4 tests: the run army sets out small and grows (2 stacks → all 7), enemies follow it,
# and the gold left at the end turns into Glory.
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	RunState.start_stacks = RunState.START_STACKS
	ProgressionSystem.save_path_override = "user://test_growth_progression.json"
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func after() -> void:
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	ProgressionSystem.save_path_override = ""


func after_test() -> void:
	RunState.clear()


func _build() -> Dictionary:
	seed(31)
	return MatchState.create_auto_build(loader)


func _tier(uid: String) -> int:
	return int(loader.get_unit(uid).get("tier", 0))


func _go_to_battle() -> void:
	for _guard in range(20):
		if RunState.has_pending_reward():
			var opts: Array = RunState.pending_reward()["options"]
			var pick: int = 0
			for i in range(opts.size()):
				if str(opts[i]["type"]) == "gold":
					pick = i
			RunState.choose_reward(pick)
		elif RunState.has_pending_riddle():
			RunState.answer_riddle(false)
		elif RunState.has_pending_camp():
			RunState.leave_camp()
		else:
			var avail: Array = RunState.available_nodes()
			if avail.is_empty() or RunState.is_battle_kind(str(avail[0]["kind"])):
				return
			RunState.visit_event(str(avail[0]["id"]))


func test_run_sets_out_with_two_lowest_stacks() -> void:
	RunState.start_new_run(_build(), loader, 501)
	assert_int(RunState.army().size()).is_equal(2)
	assert_int(_tier(str(RunState.army()[0]["unitId"]))).is_equal(1)
	assert_int(_tier(str(RunState.army()[1]["unitId"]))).is_equal(2)
	assert_int(RunState.reserve().size()).is_equal(5)
	assert_int(_tier(str(RunState.reserve()[0]["unitId"]))).is_equal(3)


func test_a_stack_joins_after_each_win_until_all_seven() -> void:
	RunState.start_new_run(_build(), loader, 502)
	var sizes: Array = []
	for b in range(6):
		_go_to_battle()
		sizes.append(RunState.army().size())
		var node: Dictionary = RunState.available_nodes()[0]
		assert_bool(RunState.begin_node(str(node["id"]))).is_true()
		var res: Dictionary = RunState.finish_battle(true, RunState.army().duplicate(true))
		if b < 5:
			var j: Dictionary = res["joined"]
			assert_int(int(j["count"])).is_equal(int(ceil(float(int(j["full"])) * RunState.JOIN_SHARE)))
	assert_array(sizes).is_equal([2, 3, 4, 5, 6, 7])
	assert_int(RunState.reserve().size()).is_equal(0)
	# A fresh stack is short of full: the Camp and rewards can fill it up.
	var short: int = 0
	for f_v in RunState.fallen_by_stack():
		short += int((f_v as Dictionary)["fallen"])
	assert_int(short).is_greater(0)


func test_enemy_tiers_follow_the_player() -> void:
	RunState.start_new_run(_build(), loader, 503)
	for fl_v in (RunState.data["floors"] as Array):
		for step_v in ((fl_v as Dictionary)["steps"] as Array):
			for n_v in (step_v as Array):
				var n: Dictionary = n_v as Dictionary
				if not RunState.is_battle_kind(str(n["kind"])):
					continue
				var bi: int = int(n["battle_index"])
				var army: Array = (n["enemy_build"] as Dictionary)["army"]
				assert_int(army.size()).is_equal(RunState.ENEMY_TIERS[bi])


func test_gold_left_turns_into_glory_once() -> void:
	RunState.start_new_run(_build(), loader, 504)
	var before: int = int(ProgressionSystem.load_profile().get("glory_xp", 0))
	RunState.data["gold"] = 123
	var node: Dictionary = RunState.available_nodes()[0]
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	var res: Dictionary = RunState.finish_battle(false, [])
	assert_int(int(res["gold_glory"])).is_equal(24)
	assert_int(RunState.convert_gold_to_glory()).is_equal(24)
	var after_g: int = int(ProgressionSystem.load_profile().get("glory_xp", 0))
	assert_int(after_g - before).is_equal(24)


func test_tactics_talent_widens_deployment_only() -> void:
	var b: Dictionary = _build()
	b["talentIds"] = []
	var plain: Dictionary = MatchState.resolve_build_stats(b, loader)
	b["talentIds"] = ["tactics"]
	var tac: Dictionary = MatchState.resolve_build_stats(b, loader)
	assert_int(int(plain["deploy_cols"])).is_equal(2)
	assert_int(int(tac["deploy_cols"])).is_equal(4)
	assert_int(int(tac["speed"])).is_equal(int(plain["speed"])) # no hidden speed bonus any more


func test_tactics_is_never_taken_into_a_run_but_can_be_won() -> void:
	var b: Dictionary = _build()
	b["talentIds"] = ["tactics", "luck"]
	RunState.start_new_run(b, loader, 505)
	assert_array((RunState.data["build"] as Dictionary)["talentIds"]).is_equal(["luck"])
	assert_bool(RunState.filter_run_talents(loader.raw_data["talents"]).any(func(t): return str(t["id"]) == "tactics")).is_false()
	RunState.apply_option({ "type": "talent", "talentId": "tactics" })
	assert_array((RunState.data["build"] as Dictionary)["talentIds"]).contains(["tactics"])


func test_run_build_is_the_heros_own_faction_without_draft() -> void:
	var hero: Dictionary = loader.raw_data["heroes"][0]
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	var b: Dictionary = RunState.make_run_build(hero, loader, rng)
	assert_int((b["army"] as Array).size()).is_equal(7)
	for s_v in (b["army"] as Array):
		var u: Dictionary = loader.get_unit(str(s_v["unitId"]))
		assert_str(str(u["faction"])).is_equal(str(hero["faction"]))
		assert_int(int(s_v["count"])).is_equal(int(u["baseStack"]))
	assert_str(str(b["spellIds"][0])).is_equal(str(hero["signatureSpell"]))
	assert_int((b["spellIds"] as Array).size()).is_equal(1 + RunState.RUN_START_SPELLS)
	assert_array(b["talentIds"]).is_empty()
	assert_str(str(b["artifactSetId"])).is_equal("")


func test_no_summoned_golems_from_enemies_on_early_floors() -> void:
	for sd in [701, 702, 703, 704, 705]:
		RunState.start_new_run(_build(), loader, sd)
		for fl_v in (RunState.data["floors"] as Array):
			for step_v in ((fl_v as Dictionary)["steps"] as Array):
				for n_v in (step_v as Array):
					var n: Dictionary = n_v as Dictionary
					if RunState.is_battle_kind(str(n["kind"])) and int(n["floor"]) < RunState.SUMMON_FROM_FLOOR:
						assert_bool(((n["enemy_build"] as Dictionary)["spellIds"] as Array).has("summon_earth")).is_false()


func test_difficulties_scale_enemies_and_unlock_in_order() -> void:
	var b: Dictionary = _build()
	RunState.start_new_run(b, loader, 710, {}, "normal")
	var normal_n: int = 0
	for s_v in (RunState.find_node(str(RunState.available_nodes()[0]["id"]))["enemy_build"]["army"] as Array):
		normal_n += int(s_v["count"])
	RunState.start_new_run(b, loader, 710, {}, "heroic")
	assert_str(RunState.difficulty()).is_equal("heroic")
	var heroic_n: int = 0
	for s_v in (RunState.find_node(str(RunState.available_nodes()[0]["id"]))["enemy_build"]["army"] as Array):
		heroic_n += int(s_v["count"])
	assert_int(heroic_n).is_greater(normal_n)
	assert_float(RunState.heal_share()).is_less(RunState.CAMP_HEAL_SHARE)
	# The weekly challenge is always Normal.
	RunState.start_new_run(b, loader, 710, { "week": 1, "seed": 5, "rule": "double_gold" }, "heroic")
	assert_str(RunState.difficulty()).is_equal("normal")
	# Unlock order: Nightmare needs a won Normal run.
	var p: Dictionary = ProgressionSystem.load_profile()
	p["collection"] = {}
	ProgressionSystem.save_profile(p)
	assert_bool(RunState.is_difficulty_unlocked("normal")).is_true()
	assert_bool(RunState.is_difficulty_unlocked("nightmare")).is_false()
	ProgressionSystem.record_run_end(true, 7, "normal")
	assert_bool(RunState.is_difficulty_unlocked("nightmare")).is_true()
	assert_bool(RunState.is_difficulty_unlocked("heroic")).is_false()
