# GdUnit4 tests for big (2-hex) tier-7 units and map hazards (bog, thorns).
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	ProgressionSystem.save_path_override = "user://test_progression.json"
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func after() -> void:
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	ProgressionSystem.save_path_override = ""


func _state(unit_id: String, side: int, cell: Vector2i, count: int = 5) -> Dictionary:
	var d: Dictionary = loader.get_unit(unit_id)
	return { "def": d, "side": side, "cell": HexMath.fit_head(cell, HexMath.unit_size(d), side), "count": count,
		"top_hp": int(d.get("hp", 10)), "ammo": int(d.get("ammo", 0)), "retaliated": false }


func test_only_tier_seven_units_are_big() -> void:
	for u_v in loader.raw_data.get("units", []):
		var u: Dictionary = u_v
		var expected: int = 2 if int(u.get("tier", 0)) == 7 else 1
		assert_int(HexMath.unit_size(u)).override_failure_message("%s size" % u["id"]).is_equal(expected)


func test_footprint_faces_the_enemy_and_fits_deploy_zone() -> void:
	# Side 0 put in column 0 -> head in column 1, tail in column 0
	assert_that(HexMath.fit_head(Vector2i(0, 4), 2, 0)).is_equal(Vector2i(1, 4))
	assert_array(HexMath.footprint(Vector2i(1, 4), 2, 0)).contains_exactly([Vector2i(1, 4), Vector2i(0, 4)])
	# Side 1 put in column 10 -> head in column 9, tail in column 10
	assert_that(HexMath.fit_head(Vector2i(10, 3), 2, 1)).is_equal(Vector2i(9, 3))
	assert_array(HexMath.footprint(Vector2i(9, 3), 2, 1)).contains_exactly([Vector2i(9, 3), Vector2i(10, 3)])
	# Normal units keep one hex
	assert_array(HexMath.footprint(Vector2i(0, 4), 1, 0)).contains_exactly([Vector2i(0, 4)])
	assert_that(HexMath.fit_head(Vector2i(0, 4), 1, 0)).is_equal(Vector2i(0, 4))


func test_big_unit_needs_room_for_its_tail() -> void:
	var tail: Vector2i = HexMath.tail_offset(2, 0)
	var blocked: Dictionary = { Vector2i(3, 4): true }
	var reach: Dictionary = HexMath.get_reachable_hexes(Vector2i(1, 4), 5, false, blocked, tail)
	assert_bool(reach.has(Vector2i(3, 4))).is_false() # head on the rock
	assert_bool(reach.has(Vector2i(4, 4))).is_false() # tail would be on the rock
	for k in reach.keys():
		assert_bool(HexMath.footprint_fits(k as Vector2i, 2, 0, blocked)).is_true()
	# A normal unit can stand right behind the rock
	var small: Dictionary = HexMath.get_reachable_hexes(Vector2i(1, 4), 5, false, blocked)
	assert_bool(small.has(Vector2i(4, 4))).is_true()


func test_big_flyer_needs_both_hexes_free() -> void:
	var tail: Vector2i = HexMath.tail_offset(2, 0)
	var blocked: Dictionary = { Vector2i(4, 2): true }
	var reach: Dictionary = HexMath.get_reachable_hexes(Vector2i(1, 2), 8, true, blocked, tail)
	assert_bool(reach.has(Vector2i(5, 2))).is_false()
	assert_bool(reach.has(Vector2i(6, 2))).is_true()


func test_adjacency_and_distance_use_both_hexes() -> void:
	var titan: Dictionary = _state("mountain_titan", 1, Vector2i(6, 4)) # head (6,4), tail (7,4)
	var archer: Dictionary = _state("storm_archer", 0, Vector2i(8, 4), 10) # next to the tail only
	assert_int(CombatRules.unit_distance(archer, titan)).is_equal(1)
	assert_bool(CombatRules.is_enemy_adjacent(archer, [archer, titan])).is_true()
	assert_bool(CombatRules.can_shoot(archer, [archer, titan])).is_false()
	var far: Dictionary = _state("storm_archer", 0, Vector2i(0, 4), 10)
	assert_int(CombatRules.unit_distance(far, titan)).is_equal(6)


func test_melee_slots_touch_the_target() -> void:
	var tail: Vector2i = HexMath.tail_offset(2, 0)
	var reach: Dictionary = HexMath.get_reachable_hexes(Vector2i(1, 4), 5, false, {}, tail)
	var target: Array[Vector2i] = [Vector2i(6, 4)]
	var slots: Array[Vector2i] = HexMath.melee_slots(Vector2i(1, 4), 2, 0, target, reach)
	assert_bool(slots.is_empty()).is_false()
	for h in slots:
		assert_int(HexMath.cells_distance(HexMath.footprint(h, 2, 0), target)).is_equal(1)
		assert_bool(target.has(h)).is_false()


func test_bog_stops_ground_units_but_not_flyers() -> void:
	var stop: Dictionary = { Vector2i(3, 4): true }
	var reach: Dictionary = HexMath.get_reachable_hexes(Vector2i(2, 4), 4, false, {}, Vector2i.ZERO, stop)
	assert_bool(reach.has(Vector2i(3, 4))).is_true() # can step in
	for k in reach.keys():
		assert_that(reach[k]["parent"]).is_not_equal(Vector2i(3, 4)) # but never go on from it
	# Big unit: the tail stepping into the bog also stops it
	var big: Dictionary = HexMath.get_reachable_hexes(Vector2i(2, 4), 4, false, {}, HexMath.tail_offset(2, 0), stop)
	assert_bool(big.has(Vector2i(4, 4))).is_true() # tail on the bog
	for k in big.keys():
		assert_that(big[k]["parent"]).is_not_equal(Vector2i(4, 4))
	var fly: Dictionary = HexMath.get_reachable_hexes(Vector2i(2, 4), 4, true, {}, Vector2i.ZERO, stop)
	assert_bool(fly.has(Vector2i(6, 4))).is_true()


func test_every_map_is_valid_and_crossable_by_big_units() -> void:
	assert_int(ArenaScenarios.ALL_IDS.size()).is_equal(7)
	for sc_id in ArenaScenarios.ALL_IDS:
		var sc: Dictionary = ArenaScenarios.get_scenario(sc_id)
		assert_str(str(sc["id"])).is_equal(sc_id)
		var obs: Dictionary = {}
		for o_v in sc.get("obstacles", []):
			obs[o_v as Vector2i] = true
		var hz: Dictionary = sc.get("hazards", {})
		for c_v in hz.keys():
			var c: Vector2i = c_v as Vector2i
			assert_bool(HexMath.in_bounds(c) and c.x >= 2 and c.x <= HexMath.COLS - 3).override_failure_message("%s hazard %s" % [sc_id, c]).is_true()
			assert_bool(obs.has(c)).override_failure_message("%s hazard on rock %s" % [sc_id, c]).is_false()
			assert_bool(ArenaScenarios.get_hazard_info(str(hz[c_v])).is_empty()).is_false()
		# A big ground unit from each side can get across the map (bog only slows it down)
		for side in [0, 1]:
			var start: Vector2i = HexMath.fit_head(Vector2i(0 if side == 0 else HexMath.COLS - 1, 4), 2, side)
			var reach: Dictionary = HexMath.get_reachable_hexes(start, 30, false, obs, HexMath.tail_offset(2, side))
			var crossed: bool = false
			for k in reach.keys():
				var kc: Vector2i = k as Vector2i
				if (side == 0 and kc.x >= HexMath.COLS - 3) or (side == 1 and kc.x <= 2):
					crossed = true
			assert_bool(crossed).override_failure_message("%s side %d cannot cross" % [sc_id, side]).is_true()
	assert_str(ArenaScenarios.resolve_id("bramble")).is_equal("bramble")
	assert_str(ArenaScenarios.resolve_id("nonsense")).is_equal("ruins")
	assert_bool(ArenaScenarios.ALL_IDS.has(ArenaScenarios.resolve_id("random"))).is_true()


func test_stop_cells_are_only_bog() -> void:
	var hz: Dictionary = { Vector2i(3, 3): "bog", Vector2i(4, 4): "thorns" }
	var st: Dictionary = ArenaScenarios.stop_cells(hz)
	assert_bool(st.has(Vector2i(3, 3))).is_true()
	assert_bool(st.has(Vector2i(4, 4))).is_false()


func test_headless_battles_with_big_units_never_overlap() -> void:
	var big_ids: Array[String] = ["mountain_titan", "pit_fiend", "ancient_fey_drake", "titan_remnant"]
	for seed_val in [3, 17, 42, 99]:
		seed(seed_val)
		var b1: Dictionary = MatchState.create_auto_build(loader)
		var b2: Dictionary = MatchState.create_auto_build(loader)
		# Two big units per army so they have to squeeze past each other
		(b1["army"] as Array)[0] = { "unitId": big_ids[seed_val % 4], "count": 2 }
		(b2["army"] as Array)[0] = { "unitId": big_ids[(seed_val + 1) % 4], "count": 2 }
		var eng: BattleEngine = BattleEngine.new()
		eng.setup_match(b1, b2, loader, seed_val)
		var turns: int = 0
		while eng.winner == -1 and turns < 2000:
			eng.step_ai_turn()
			turns += 1
			var taken: Dictionary = {}
			for u in eng.units:
				if int(u["count"]) <= 0:
					continue
				for c in CombatRules.cells_of(u):
					assert_bool(HexMath.in_bounds(c)).is_true()
					assert_bool(eng.obstacles.has(c)).is_false()
					assert_bool(taken.has(c)).override_failure_message("overlap at %s (seed %d turn %d)" % [c, seed_val, turns]).is_false()
					taken[c] = true
		assert_int(eng.winner).is_not_equal(-1)


func test_stat_sheet_says_big() -> void:
	var spec: Dictionary = StatSheet.unit_spec(loader.get_unit("mountain_titan"), 2)
	assert_str(str(spec["subtitle"])).contains("2 клітинки")
	var small: Dictionary = StatSheet.unit_spec(loader.get_unit("iron_sentinel"), 2)
	assert_str(str(small["subtitle"])).not_contains("2 клітинки")
