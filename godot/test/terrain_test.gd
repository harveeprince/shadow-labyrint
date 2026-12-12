# GdUnit4 tests for big multi-hex terrain: rivers with fords, chasms, rock ridges, forest cover.
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func _crosses(blocked: Dictionary, flying: bool) -> bool:
	var reach: Dictionary = HexMath.get_reachable_hexes(Vector2i(0, 4), 40, flying, blocked)
	for k in reach.keys():
		if (k as Vector2i).x == HexMath.COLS - 1:
			return true
	return false


func test_river_is_crossed_on_foot_only_at_fords() -> void:
	var sc: Dictionary = ArenaScenarios.get_scenario("river")
	var solid: Dictionary = ArenaScenarios.solid_cells(sc)
	var terr: Dictionary = sc["terrain"]
	var fords: Array[Vector2i] = []
	for c in terr.keys():
		if str(terr[c]) == "ford":
			fords.append(c as Vector2i)
			assert_bool(solid.has(c)).is_false()
		elif str(terr[c]) == "river":
			assert_bool(solid.has(c)).is_true()
	assert_int(fords.size()).is_equal(2)
	assert_bool(_crosses(solid, false)).is_true()
	# With the fords closed the river is a wall for ground units ...
	var closed: Dictionary = solid.duplicate()
	for f in fords:
		closed[f] = true
	assert_bool(_crosses(closed, false)).is_false()
	# ... but flyers still get over it (they only can't land on the water)
	var fly: Dictionary = HexMath.get_reachable_hexes(Vector2i(4, 4), 3, true, closed)
	assert_bool(fly.has(Vector2i(6, 4))).is_true()
	assert_bool(fly.has(Vector2i(5, 4))).is_false()


func test_terrain_maps_are_crossable_and_keep_deploy_columns_clear() -> void:
	for sc_id in ["river", "chasm", "forest"]:
		var sc: Dictionary = ArenaScenarios.get_scenario(sc_id)
		var solid: Dictionary = ArenaScenarios.solid_cells(sc)
		assert_bool(_crosses(solid, false)).override_failure_message(sc_id).is_true()
		for c in solid.keys():
			var cc: Vector2i = c as Vector2i
			assert_bool(cc.x >= 2 and cc.x <= HexMath.COLS - 3).override_failure_message("%s %s" % [sc_id, cc]).is_true()
		var terr: Dictionary = sc["terrain"]
		for c in terr.keys():
			assert_bool(ArenaScenarios.get_terrain_info(str(terr[c])).is_empty()).is_false()


func test_forest_is_walkable_cover() -> void:
	var sc: Dictionary = ArenaScenarios.get_scenario("forest")
	var hz: Dictionary = ArenaScenarios.hazard_cells(sc)
	var solid: Dictionary = ArenaScenarios.solid_cells(sc)
	var n: int = 0
	for c in hz.keys():
		if str(hz[c]) == "forest":
			n += 1
			assert_bool(solid.has(c)).is_false()
			assert_bool(ArenaScenarios.stop_cells(hz).has(c)).is_false()
	assert_int(n).is_greater(0)


func test_forest_cover_cuts_shots_not_melee() -> void:
	var a: Dictionary = loader.get_unit("storm_archer")
	var d: Dictionary = loader.get_unit("human_militia")
	var atk: Dictionary = { "def": a, "side": 0, "cell": Vector2i(1, 4), "count": 5 }
	var open_def: Dictionary = { "def": d, "side": 1, "cell": Vector2i(4, 4), "count": 5 }
	var cov_def: Dictionary = open_def.duplicate()
	cov_def["in_cover"] = true
	var shot_open: float = CombatRules.compute_damage_multiplier(atk, open_def, true)
	var shot_cov: float = CombatRules.compute_damage_multiplier(atk, cov_def, true)
	assert_float(shot_cov).is_equal_approx(shot_open * (1.0 - ArenaScenarios.FOREST_COVER_PCT), 0.0001)
	var hit_open: float = CombatRules.compute_damage_multiplier(atk, open_def, false)
	var hit_cov: float = CombatRules.compute_damage_multiplier(atk, cov_def, false)
	assert_float(hit_cov).is_equal_approx(hit_open, 0.0001)


func test_swamp_has_few_bogs() -> void:
	var hz: Dictionary = ArenaScenarios.hazard_cells(ArenaScenarios.get_scenario("swamp"))
	assert_int(ArenaScenarios.stop_cells(hz).size()).is_less_equal(4)
