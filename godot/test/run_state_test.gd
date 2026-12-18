# GdUnit4 tests for «Похід Лабіринтом» (plan step 2: run skeleton).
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


func _player_build() -> Dictionary:
	seed(2024)
	return MatchState.create_auto_build(loader)


func _all_survive() -> Array:
	return RunState.army().duplicate(true)


## Answers rewards / riddles / the Camp and walks past event nodes without touching the army,
## until the next battle can be picked.
func _go_to_battle() -> void:
	for _guard in range(20):
		if RunState.has_pending_reward():
			var opts: Array = RunState.pending_reward()["options"]
			var pick: int = 0
			for i in range(opts.size()):
				if str(opts[i]["type"]) != "reinforce":
					pick = i
					break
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


func _win_current_step() -> Dictionary:
	_go_to_battle()
	var node: Dictionary = RunState.available_nodes()[0]
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	return RunState.finish_battle(true, _all_survive())


func test_map_has_three_floors_and_seven_battles() -> void:
	RunState.start_new_run(_player_build(), loader, 777)
	assert_int(RunState.floor_count()).is_equal(3)
	assert_int(RunState.total_battles()).is_equal(7)
	var kinds: Array = []
	for f in range(3):
		var steps: Array = RunState.steps_on_floor(f)
		var end_step: Array = steps[steps.size() - 1]
		assert_int(end_step.size()).is_equal(1)
		kinds.append(str((end_step[0] as Dictionary)["kind"]))
	assert_array(kinds).is_equal(["guard", "guard", "boss"])
	assert_int(RunState.available_nodes().size()).is_equal(3)


func test_same_seed_gives_same_map() -> void:
	var b: Dictionary = _player_build()
	var a_floors: Array = (RunState.start_new_run(b, loader, 4242)["floors"] as Array).duplicate(true)
	var b_floors: Array = (RunState.start_new_run(b, loader, 4242)["floors"] as Array).duplicate(true)
	assert_str(var_to_str(a_floors)).is_equal(var_to_str(b_floors))
	var c_floors: Array = (RunState.start_new_run(b, loader, 4243)["floors"] as Array).duplicate(true)
	assert_str(var_to_str(a_floors)).is_not_equal(var_to_str(c_floors))


func test_enemies_grow_with_floor() -> void:
	RunState.start_new_run(_player_build(), loader, 99)
	var first: Dictionary = RunState.steps_on_floor(0)[0][0]
	var f3: Array = RunState.steps_on_floor(2)
	var boss: Dictionary = f3[f3.size() - 1][0]
	assert_str(str(boss["kind"])).is_equal("boss")
	assert_int(RunState.army_size_of(boss["enemy_build"])).is_greater(RunState.army_size_of(first["enemy_build"]))
	assert_int((boss["enemy_build"]["army"] as Array).size()).is_equal(7)
	# Each enemy army is one faction with a hero of that faction.
	var fac: String = str(boss["faction"])
	assert_str(str(loader.get_hero(str(boss["enemy_build"]["heroId"])).get("faction"))).is_equal(fac)
	for slot in (boss["enemy_build"]["army"] as Array):
		assert_str(str(loader.get_unit(str(slot["unitId"])).get("faction"))).is_equal(fac)


func test_begin_node_sets_up_battle() -> void:
	RunState.start_new_run(_player_build(), loader, 5)
	var node: Dictionary = RunState.available_nodes()[1]
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	assert_str(MatchState.mode).is_equal("run")
	assert_str(str(MatchState.p2_build["heroId"])).is_equal(str(node["enemy_build"]["heroId"]))
	assert_str(MatchState.arena_scenario).is_equal(str(node["arena"]))
	assert_str(RunState.node_state(node)).is_equal("fighting")
	# A locked node of a later floor cannot be started.
	var later: Dictionary = RunState.steps_on_floor(1)[0][0]
	assert_bool(RunState.begin_node(str(later["id"]))).is_false()
	MatchState.reset()


func test_losses_carry_over_and_summons_are_dropped() -> void:
	RunState.start_new_run(_player_build(), loader, 6)
	var army0: Array = RunState.army().duplicate(true)
	var node: Dictionary = RunState.available_nodes()[0]
	RunState.begin_node(str(node["id"]))
	var survivors: Array = []
	# Stack 0 loses 1 unit, stack 1 dies, a summoned elemental must not join the army.
	survivors.append({ "unitId": army0[0]["unitId"], "count": int(army0[0]["count"]) - 1 })
	for i in range(2, army0.size()):
		survivors.append(army0[i].duplicate())
	survivors.append({ "unitId": "summoned_thing", "count": 9 })
	var res: Dictionary = RunState.finish_battle(true, survivors)
	assert_str(str(res["status"])).is_equal("active")
	assert_int(int(res["lost_units"])).is_equal(1 + int(army0[1]["count"]))
	var after: Array = RunState.army()
	assert_int(after.size()).is_equal(army0.size() - 1)
	assert_int(int(after[0]["count"])).is_equal(int(army0[0]["count"]) - 1)
	for slot in after:
		assert_str(str(slot["unitId"])).is_not_equal("summoned_thing")
	# The node is done, the other two of that step are skipped, the next step is open.
	assert_str(RunState.node_state(node)).is_equal("done")
	assert_int(int(RunState.data["step"])).is_equal(1)
	assert_str(RunState.node_state(RunState.steps_on_floor(0)[0][1])).is_equal("skipped")
	# Won battle: gold and a 1-of-3 reward that blocks the map until chosen.
	assert_int(RunState.gold()).is_equal(30)
	assert_bool(RunState.has_pending_reward()).is_true()
	assert_int((RunState.pending_reward()["options"] as Array).size()).is_equal(3)


func test_seven_wins_clear_the_labyrinth() -> void:
	RunState.start_new_run(_player_build(), loader, 7)
	var medals: Array = []
	for i in range(7):
		var res: Dictionary = _win_current_step()
		if str(res["floor_cleared"]) != "":
			medals.append(str(res["floor_cleared"]))
		if i < 6:
			assert_str(str(res["status"])).is_equal("active")
	assert_str(str(RunState.data["status"])).is_equal("won")
	assert_int(int(RunState.data["battles_won"])).is_equal(7)
	assert_array(medals).is_equal(["🥉", "🥈", "🥇"])
	assert_array(RunState.available_nodes()).is_empty()


func test_defeat_or_wiped_army_ends_run() -> void:
	RunState.start_new_run(_player_build(), loader, 8)
	_win_current_step()
	_go_to_battle()
	var node: Dictionary = RunState.available_nodes()[0]
	RunState.begin_node(str(node["id"]))
	var res: Dictionary = RunState.finish_battle(false, _all_survive())
	assert_str(str(res["status"])).is_equal("lost")
	assert_int(int(RunState.data["battles_won"])).is_equal(1)
	assert_bool(RunState.begin_node(str(RunState.steps_on_floor(0)[4][0]["id"]))).is_false()
	MatchState.reset()


func test_run_survives_save_and_load() -> void:
	RunState.start_new_run(_player_build(), loader, 31337)
	_win_current_step()
	var before: String = var_to_str(RunState.data)
	RunState.data = {}
	assert_bool(RunState.ensure_loaded()).is_true()
	assert_str(var_to_str(RunState.data)).is_equal(before)
	RunState.clear()
	assert_bool(RunState.has_save()).is_false()
	assert_bool(RunState.ensure_loaded()).is_false()


func _clear_floor_one(losses_first_stack: int, wipe_second: bool) -> Array:
	# Wins floor 1 (3 battles); the first battle kills some of stack 0 and maybe all of stack 1.
	var army0: Array = RunState.army().duplicate(true)
	var node: Dictionary = RunState.available_nodes()[0]
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	var surv: Array = army0.duplicate(true)
	surv[0]["count"] = int(surv[0]["count"]) - losses_first_stack
	if wipe_second:
		surv.remove_at(1)
	RunState.finish_battle(true, surv)
	_win_current_step()
	var res: Dictionary = _win_current_step()
	assert_str(str(res["floor_cleared"])).is_equal("🥉")
	# The Guardian's reward comes first; take one that leaves the army as it is.
	var opts: Array = RunState.pending_reward()["options"]
	for i in range(opts.size()):
		if str(opts[i]["type"]) != "reinforce":
			RunState.choose_reward(i)
			break
	return army0


func test_camp_waits_after_guardian_and_blocks_map() -> void:
	RunState.start_new_run(_player_build(), loader, 41)
	_clear_floor_one(0, false)
	assert_bool(RunState.has_pending_camp()).is_true()
	var node: Dictionary = RunState.available_nodes()[0]
	assert_bool(RunState.begin_node(str(node["id"]))).is_false()
	RunState.apply_camp("all")
	assert_bool(RunState.has_pending_camp()).is_true() # healing done, the Camp stays open
	RunState.leave_camp()
	assert_bool(RunState.has_pending_camp()).is_false()
	assert_bool(RunState.begin_node(str(node["id"]))).is_true()
	MatchState.reset()


func test_camp_heal_all_returns_half_of_fallen() -> void:
	RunState.start_new_run(_player_build(), loader, 42)
	var army0: Array = _clear_floor_one(5, true)
	var expect: int = int(ceil(5 * 0.5)) + int(ceil(int(army0[1]["count"]) * 0.5))
	assert_int(RunState.camp_heal_all_gain()).is_equal(expect)
	var before: int = RunState.army_unit_total()
	assert_int(RunState.apply_camp("all")).is_equal(expect)
	assert_int(RunState.army_unit_total()).is_equal(before + expect)
	# The wiped stack is back, in its draft place.
	assert_str(str(RunState.army()[1]["unitId"])).is_equal(str(army0[1]["unitId"]))
	assert_int(int(RunState.army()[0]["count"])).is_equal(int(army0[0]["count"]) - 5 + 3)


func test_camp_full_heal_of_one_stack() -> void:
	RunState.start_new_run(_player_build(), loader, 43)
	var army0: Array = _clear_floor_one(4, true)
	var uid: String = str(army0[1]["unitId"])
	assert_int(RunState.apply_camp("one", uid)).is_equal(int(army0[1]["count"]))
	assert_int(int(RunState.army()[1]["count"])).is_equal(int(army0[1]["count"]))
	# The other wounded stack stays as it was.
	assert_int(int(RunState.army()[0]["count"])).is_equal(int(army0[0]["count"]) - 4)
	assert_int(RunState.apply_camp("all")).is_equal(0) # only one Camp per floor


func test_map_has_event_steps_between_battles() -> void:
	RunState.start_new_run(_player_build(), loader, 50)
	# Floor 1: battle, event, battle, event, Guardian.
	var steps: Array = RunState.steps_on_floor(0)
	assert_int(steps.size()).is_equal(5)
	for e in [1, 3]:
		for n in (steps[e] as Array):
			assert_bool(RunState.EVENT_KINDS.has(str(n["kind"]))).is_true()
	# Battles still number 7 in total.
	var battles: int = 0
	for f in range(3):
		for st in RunState.steps_on_floor(f):
			if RunState.is_battle_kind(str(st[0]["kind"])):
				battles += 1
	assert_int(battles).is_equal(7)


func _run_to_event(kind: String) -> Dictionary:
	# Seeks a seed whose first event step offers `kind`, wins battle 1 and returns that node.
	for sd in range(100, 200):
		RunState.start_new_run(_player_build(), loader, sd)
		for n in RunState.steps_on_floor(0)[1]:
			if str(n["kind"]) == kind:
				_win_current_step()
				RunState.choose_reward(0)
				return n
	return {}


func test_treasury_gives_gold() -> void:
	var node: Dictionary = _run_to_event("treasury")
	var g0: int = RunState.gold()
	assert_str(RunState.visit_event(str(node["id"]))).contains("Скарбниця")
	assert_int(RunState.gold()).is_greater(g0 + 59)
	assert_str(RunState.node_state(node)).is_equal("done")
	assert_bool(RunState.is_battle_kind(str(RunState.available_nodes()[0]["kind"]))).is_true()


func test_altar_offers_spell_talent_artifact() -> void:
	var node: Dictionary = _run_to_event("altar")
	RunState.visit_event(str(node["id"]))
	var types: Array = []
	for o in RunState.pending_reward()["options"]:
		types.append(str(o["type"]))
	assert_array(types).contains(["talent", "artifact"])
	var talents0: int = (RunState.data["build"]["talentIds"] as Array).size()
	RunState.choose_reward(types.find("talent"))
	assert_int((RunState.data["build"]["talentIds"] as Array).size()).is_equal(talents0 + 1)


func test_riddle_risky_and_safe() -> void:
	var node: Dictionary = _run_to_event("riddle")
	RunState.visit_event(str(node["id"]))
	var r: Dictionary = RunState.pending_riddle()
	var total0: int = RunState.army_unit_total()
	var g0: int = RunState.gold()
	var arts0: int = RunState.worn_artifacts().size()
	var cost: int = int(r.get("gold_cost", 0))
	var rtype: String = str(r.get("reward_type", "gold"))
	var msg: String = RunState.answer_riddle(true)
	assert_str(msg).is_not_empty()
	assert_int(RunState.army().size()).is_equal((RunState.data["start_army"] as Array).size()) # never wipes a stack
	if int(r.get("kind", 0)) == 1: # Blood Well: guaranteed sacrifice
		assert_int(RunState.army_unit_total()).is_less(total0)
	elif bool(r["risky_win"]):
		if rtype == "gold" or rtype == "spell_and_gold":
			assert_int(RunState.gold()).is_equal(maxi(0, g0 - cost) + int(r["risky_gold"]))
		elif rtype == "reinforce":
			assert_int(RunState.army_unit_total()).is_greater(total0)
		elif rtype == "artifact":
			assert_bool(RunState.worn_artifacts().size() > arts0 or RunState.gold() > maxi(0, g0 - cost)).is_true()
	elif cost > 0:
		assert_int(RunState.gold()).is_equal(maxi(0, g0 - cost))
	else:
		assert_int(RunState.army_unit_total()).is_less(total0)
	assert_bool(RunState.has_pending_riddle()).is_false()


func test_reward_options_apply() -> void:
	RunState.start_new_run(_player_build(), loader, 60)
	var uid: String = str(RunState.army()[2]["unitId"])
	var before: int = int(RunState.army()[2]["count"])
	RunState.apply_option({ "type": "reinforce", "unitId": uid, "count": 3 })
	assert_int(int(RunState.army()[2]["count"])).is_equal(before + 3)
	RunState.apply_option({ "type": "gold", "amount": 25 })
	assert_int(RunState.gold()).is_equal(25)
	RunState.apply_option({ "type": "artifact", "pieceId": "titan_warlord_head" })
	assert_array(RunState.worn_artifacts()).contains(["titan_warlord_head"])


func test_camp_hire_and_hero_swap() -> void:
	RunState.start_new_run(_player_build(), loader, 44)
	_clear_floor_one(3, true)
	var uid: String = str(RunState.data["start_army"][1]["unitId"]) # this stack was wiped out
	RunState.data["gold"] = 1000
	var cost: int = RunState.hire_cost(uid)
	assert_bool(RunState.hire(uid)).is_true()
	assert_int(RunState.gold()).is_equal(1000 - cost)
	assert_str(str(RunState.army()[1]["unitId"])).is_equal(uid)
	assert_int(int(RunState.army()[1]["count"])).is_equal(RunState.hire_count(uid))
	RunState.data["gold"] = 0
	assert_bool(RunState.hire(uid)).is_false()
	var offers: Array = RunState.hero_swap_offers(loader)
	assert_int(offers.size()).is_equal(3)
	var new_hero: String = str(offers[0])
	assert_bool(RunState.swap_hero(new_hero, loader)).is_true()
	assert_str(str(RunState.data["build"]["heroId"])).is_equal(new_hero)
	var sig: String = str(loader.get_hero(new_hero)["signatureSpell"])
	assert_bool((RunState.data["build"]["spellIds"] as Array).has(sig)).is_true()
	assert_bool(RunState.swap_hero(str(offers[1]), loader)).is_false() # once per Camp
