# GdUnit4 tests: artifact sets split into single pieces; a whole set adds its set bonus.
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	RunState.start_stacks = RunState.START_STACKS
	ProgressionSystem.save_path_override = "user://test_artifacts_progression.json"
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func after() -> void:
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	ProgressionSystem.save_path_override = ""


func after_test() -> void:
	RunState.clear()


func test_every_set_is_its_pieces_plus_set_bonus() -> void:
	for s_v in (loader.raw_data["artifactSets"] as Array):
		var s: Dictionary = s_v as Dictionary
		var ids: Array = ArtifactItems.set_piece_ids(str(s["id"]), loader)
		assert_int(ids.size()).is_equal(3)
		var b: Dictionary = ArtifactItems.bonus_of(ids, loader)
		for k in (s["bonuses"] as Dictionary).keys():
			assert_int(int(b.get(k, 0))).is_equal(int(s["bonuses"][k]))


func test_set_bonus_only_when_complete() -> void:
	var ids: Array = ArtifactItems.set_piece_ids("titan_warlord", loader)
	var two: Dictionary = ArtifactItems.bonus_of(ids.slice(0, 2), loader)
	assert_int(int(two.get("attack", 0))).is_equal(2)
	assert_int(int(two.get("defense", 0))).is_equal(3)
	var all: Dictionary = ArtifactItems.bonus_of(ids, loader)
	assert_int(int(all.get("attack", 0))).is_equal(3)


func test_same_slot_is_swapped() -> void:
	var worn: Array = []
	ArtifactItems.equip(worn, "titan_warlord_head", loader)
	var removed: String = ArtifactItems.equip(worn, "archmage_conclave_head", loader)
	assert_str(removed).is_equal("titan_warlord_head")
	assert_array(worn).is_equal(["archmage_conclave_head"])


func test_run_artifact_reward_is_one_piece_and_counts_in_stats() -> void:
	seed(3)
	var hero: Dictionary = loader.raw_data["heroes"][0]
	RunState.start_new_run(RunState.make_run_build(hero, loader), loader, 601)
	var before: Dictionary = MatchState.resolve_build_stats(RunState.data["build"], loader)
	RunState.apply_option({ "type": "artifact", "pieceId": "titan_warlord_head" })
	assert_array(RunState.worn_artifacts()).is_equal(["titan_warlord_head"])
	var after_st: Dictionary = MatchState.resolve_build_stats(RunState.data["build"], loader)
	assert_int(int(after_st["attack"]) - int(before["attack"])).is_equal(2)
	var opt: Dictionary = RunState._artifact_option(loader, RandomNumberGenerator.new())
	assert_str(str(opt["type"])).is_equal("artifact")
	assert_bool(RunState.worn_artifacts().has(str(opt["pieceId"]))).is_false()
	assert_str(RunState.describe_option(opt, loader)).is_not_equal("?")


func test_old_run_with_whole_set_becomes_pieces() -> void:
	seed(4)
	RunState.start_new_run(RunState.make_run_build(loader.raw_data["heroes"][1], loader), loader, 602)
	(RunState.data["build"] as Dictionary)["artifactSetId"] = "iron_bastion"
	(RunState.data["build"] as Dictionary).erase("artifacts")
	assert_int(RunState.worn_artifacts().size()).is_equal(3)
	assert_str(str(RunState.data["build"]["artifactSetId"])).is_equal("")


func test_start_rows_spread_evenly() -> void:
	assert_array(HexMath.spread_rows(7)).is_equal([1, 2, 3, 4, 5, 6, 7])
	assert_array(HexMath.spread_rows(2)).is_equal([2, 6])
	assert_array(HexMath.spread_rows(3)).is_equal([2, 4, 6])
	assert_array(HexMath.spread_rows(1)).is_equal([4])
	for n in range(1, 8):
		var r: Array[int] = HexMath.spread_rows(n)
		assert_int(r.size()).is_equal(n)
		for i in range(1, n):
			assert_bool(r[i] > r[i - 1]).is_true()
		assert_bool(r[0] >= 1 and r[n - 1] <= 7).is_true()


func test_run_resumes_mid_way_after_closing_the_game() -> void:
	seed(6)
	RunState.start_new_run(RunState.make_run_build(loader.raw_data["heroes"][2], loader), loader, 603)
	var node: Dictionary = RunState.available_nodes()[0]
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	RunState.finish_battle(true, RunState.army().duplicate(true))
	RunState.apply_option({ "type": "artifact", "pieceId": "iron_bastion_shield" })
	RunState.save() # choose_reward saves right after apply_option
	var gold_before: int = RunState.gold()
	var army_before: String = var_to_str(RunState.army())
	RunState.data = {} # the game was closed
	assert_bool(RunState.ensure_loaded()).is_true()
	assert_bool(RunState.has_pending_reward()).is_true()
	assert_int(RunState.gold()).is_equal(gold_before)
	assert_str(var_to_str(RunState.army())).is_equal(army_before)
	assert_int(RunState.reserve().size()).is_equal(4)
	assert_array(RunState.worn_artifacts()).contains(["iron_bastion_shield"])
	MatchState.reset()


func test_hints_show_once() -> void:
	var p: Dictionary = ProgressionSystem.load_profile()
	p.erase("hints_seen")
	ProgressionSystem.save_profile(p)
	assert_bool(Hints.seen("bog")).is_false()
	Hints.mark("bog")
	assert_bool(Hints.seen("bog")).is_true()
	for id in ["tactics", "artifact_sets", "bog", "thorns"]:
		assert_bool(Hints.TEXTS.has(id)).is_true()
