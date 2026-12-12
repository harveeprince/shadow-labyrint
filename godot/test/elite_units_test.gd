# GdUnit4 tests for elite unit versions (plan step 4).
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	RunState.start_stacks = 7 # these tests check the rules with the whole drafted army
	ProgressionSystem.save_path_override = "user://test_progression.json"
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func after() -> void:
	RunState.start_stacks = RunState.START_STACKS
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	ProgressionSystem.save_path_override = ""


func after_test() -> void:
	RunState.clear()


func test_eight_elites_two_per_faction() -> void:
	var per_faction: Dictionary = {}
	for base_id in EliteUnits.ELITES.keys():
		var e: Dictionary = loader.get_unit(EliteUnits.elite_id(str(base_id)))
		assert_bool(e.is_empty()).is_false()
		per_faction[str(e["faction"])] = int(per_faction.get(str(e["faction"]), 0)) + 1
	assert_int(EliteUnits.ELITES.size()).is_equal(8)
	for f in ["humans", "tieflings", "elves", "dwarves"]:
		assert_int(int(per_faction.get(f, 0))).is_equal(2)


func test_elite_is_stronger_and_uses_own_art() -> void:
	var base: Dictionary = loader.get_unit("storm_archer")
	var e: Dictionary = loader.get_unit("storm_archer_elite")
	assert_int(int(e["attack"])).is_equal(int(base["attack"]) + 1)
	assert_int(int(e["defense"])).is_equal(int(base["defense"]) + 1)
	assert_int(int(e["hp"])).is_greater_equal(int(base["hp"]) + 1)
	assert_bool(bool(e["noMeleePenalty"])).is_true()
	assert_str(str(e["artId"])).is_equal("storm_archer_elite")
	assert_str(str(e["name"])).ends_with("★")
	assert_int(int(e["tier"])).is_equal(int(base["tier"]))
	# The base unit itself is untouched.
	assert_bool(bool(base.get("noMeleePenalty", false))).is_false()


func test_elite_with_own_art_uses_it() -> void:
	for base_id in ["bearded_devil", "drow_shadowblade"]:
		var e: Dictionary = loader.get_unit(EliteUnits.elite_id(base_id))
		assert_str(str(e["artId"])).is_equal(base_id + "_elite")
		for fr in ["", "_idle", "_attack", "_hit", "_death"]:
			assert_bool(ResourceLoader.exists("res://assets/units/%s_elite%s.png" % [base_id, fr])).is_true()
		# The base unit keeps its own pictures.
		assert_str(str(loader.get_unit(base_id).get("artId", base_id))).is_equal(base_id)
	# Elites with only some frames still use their own art (missing frames come from the base unit).
	for base_id in ["rune_guard", "rock_gnome_tinker", "storm_archer", "moon_elf_archer", "hell_hound"]:
		assert_str(str(loader.get_unit(EliteUnits.elite_id(base_id))["artId"])).is_equal(base_id + "_elite")
	# The one without art yet keeps the base pictures.
	assert_str(str(loader.get_unit("duergar_guard_elite")["artId"])).is_equal("duergar_guard")


func test_elites_never_in_draft_pool() -> void:
	for u in (loader.raw_data["units"] as Array):
		assert_bool(EliteUnits.is_elite(str(u["id"]))).is_false()
	assert_str(EliteUnits.base_of("hell_hound_elite")).is_equal("hell_hound")


func _build_with(unit_id: String) -> Dictionary:
	seed(9)
	var b: Dictionary = MatchState.create_auto_build(loader)
	var tier: int = int(loader.get_unit(unit_id)["tier"])
	for slot in b["army"]:
		if int(loader.get_unit(str(slot["unitId"]))["tier"]) == tier:
			slot["unitId"] = unit_id
	return b


func test_make_elite_keeps_count_and_healing() -> void:
	RunState.start_new_run(_build_with("duergar_guard"), loader, 77)
	var idx: int = -1
	for i in range(RunState.army().size()):
		if str(RunState.army()[i]["unitId"]) == "duergar_guard":
			idx = i
	var cnt: int = int(RunState.army()[idx]["count"])
	RunState.apply_option({ "type": "elite", "unitId": "duergar_guard" })
	assert_str(str(RunState.army()[idx]["unitId"])).is_equal("duergar_guard_elite")
	assert_int(int(RunState.army()[idx]["count"])).is_equal(cnt)
	assert_str(str(RunState.data["start_army"][idx]["unitId"])).is_equal("duergar_guard_elite")
	assert_array(RunState.data["elites_found"]).contains(["duergar_guard_elite"])
	# Losses on the elite stack are tracked against its start size.
	RunState.add_units("duergar_guard_elite", 2)
	assert_int(int(RunState.army()[idx]["count"])).is_equal(cnt + 2)


func test_guardian_reward_offers_elite() -> void:
	RunState.start_new_run(_build_with("hell_hound"), loader, 78)
	var guard: Dictionary = RunState.steps_on_floor(0)[4][0]
	assert_str(str(guard["kind"])).is_equal("guard")
	var r: Dictionary = RunState.make_battle_reward(guard, loader)
	var types: Array = []
	for o in r["options"]:
		types.append(str(o["type"]))
	assert_array(types).contains(["elite"])
	assert_str(RunState.describe_option(r["options"][types.find("elite")], loader)).contains("★")


func test_boss_brings_elite_troops() -> void:
	RunState.start_new_run(_build_with("hell_hound"), loader, 79)
	var f3: Array = RunState.steps_on_floor(2)
	var boss: Dictionary = f3[f3.size() - 1][0]
	var elites: int = 0
	for slot in boss["enemy_build"]["army"]:
		if EliteUnits.is_elite(str(slot["unitId"])):
			elites += 1
	assert_int(elites).is_equal(2)
