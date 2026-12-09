# GdUnit4 tests for FH1 friend build codes (report bugs N1/N2).
extends GdUnitTestSuite

var loader: DataLoader


func before() -> void:
	loader = DataLoader.new()
	assert_bool(loader.load_all("res://data/game_data.json")).is_true()


func _code(payload: Dictionary) -> String:
	return "FH1-" + Marshalls.raw_to_base64(JSON.stringify(payload).to_utf8_buffer())


func _valid_build() -> Dictionary:
	seed(12345)
	return MatchState.create_auto_build(loader)


func test_round_trip_is_valid() -> void:
	var build: Dictionary = _valid_build()
	var decoded: Dictionary = MatchState.decode_build_code(MatchState.encode_build_code(build))
	assert_str(str(decoded.get("heroId"))).is_equal(str(build.get("heroId")))
	assert_int((decoded["army"] as Array).size()).is_equal(7)
	assert_str(MatchState.validate_build(decoded, loader)).is_empty()


func test_rejects_garbage() -> void:
	assert_dict(MatchState.decode_build_code("INVALID-CODE")).is_empty()
	assert_dict(MatchState.decode_build_code("FH1-")).is_empty()
	assert_dict(MatchState.decode_build_code(_code({"h": "lyra", "a": "not_an_array"}))).is_empty()


func test_rejects_string_army_entries() -> void:
	# Used to pass decoding and crash at battle start.
	assert_dict(MatchState.decode_build_code(_code({"h": "lyra", "a": ["pit_fiend"]}))).is_empty()


func test_rejects_fractional_or_zero_counts() -> void:
	assert_dict(MatchState.decode_build_code(_code({"h": "lyra", "a": [{"unitId": "pit_fiend", "count": 1.5}]}))).is_empty()
	assert_dict(MatchState.decode_build_code(_code({"h": "lyra", "a": [{"unitId": "pit_fiend", "count": 0}]}))).is_empty()


func test_rejects_huge_stack() -> void:
	var build: Dictionary = _valid_build()
	(build["army"] as Array)[6] = {"unitId": "pit_fiend", "count": 999}
	assert_str(MatchState.validate_build(build, loader)).is_not_empty()


func test_max_stack_count_is_allowed() -> void:
	var build: Dictionary = _valid_build()
	var pit: Dictionary = loader.get_unit("pit_fiend")
	(build["army"] as Array)[6] = {"unitId": "pit_fiend", "count": MatchState.max_stack_count(pit)}
	assert_str(MatchState.validate_build(build, loader)).is_empty()


func test_rejects_duplicate_tiers() -> void:
	var build: Dictionary = _valid_build()
	var army: Array = []
	for _i in range(7):
		army.append({"unitId": "pit_fiend", "count": 2})
	build["army"] = army
	assert_str(MatchState.validate_build(build, loader)).is_not_empty()


func test_rejects_unknown_hero_spells_talents() -> void:
	var b1: Dictionary = _valid_build()
	b1["heroId"] = "not_a_hero"
	assert_str(MatchState.validate_build(b1, loader)).is_not_empty()
	var b2: Dictionary = _valid_build()
	b2["spellIds"] = ["fireball", "fireball"]
	assert_str(MatchState.validate_build(b2, loader)).is_not_empty()
	var b3: Dictionary = _valid_build()
	b3["talentIds"] = ["nope"]
	assert_str(MatchState.validate_build(b3, loader)).is_not_empty()
