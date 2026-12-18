class_name CombatTests
extends RefCounted

## Automated verification suite:
## Hex Geometry (centers + near-edges), Movement BFS/Flying, Ranged Distance,
## Melee Penalty & Retaliation Sequence, Hero/Artifact/Talent Damage Scaling,
## and Full Draft Build Resolution Integration.


static func run_all(hex_radius: float = 50.0, loader: DataLoader = null) -> bool:
	var passed: int = 0
	var total: int = 0

	# 1. Geometry round-trip, near-edge polygon hit-tests & neighbor symmetry (all 81 hexes)
	total += 1
	if HexMath.run_self_test(hex_radius):
		passed += 1
	else:
		return false

	# 2. Ground movement respects obstacles AND detours around a wall
	total += 1
	var blocked: Dictionary = { Vector2i(1, 0): true, Vector2i(0, 1): true }
	var reach_ground: Dictionary = HexMath.get_reachable_hexes(Vector2i(0, 0), 2, false, blocked)
	var wall: Dictionary = { Vector2i(1, 4): true }
	var detour: Dictionary = HexMath.get_reachable_hexes(Vector2i(0, 4), 3, false, wall)
	if reach_ground.is_empty() and not detour.has(Vector2i(1, 4)) and detour.has(Vector2i(2, 4)):
		passed += 1
	else:
		push_error("CombatTests FAILED: Ground BFS obstacle/detour check failed!")
		return false

	# 3. Flying movement jumps over blocked neighbors
	total += 1
	var reach_fly: Dictionary = HexMath.get_reachable_hexes(Vector2i(0, 0), 2, true, blocked)
	if reach_fly.has(Vector2i(2, 0)) and not reach_fly.has(Vector2i(1, 0)):
		passed += 1
	else:
		push_error("CombatTests FAILED: Flying unit failed to jump obstacle!")
		return false

	# 4. Ranged distance: <= 5 hexes = 100%, > 5 hexes = 50%, adjacent enemy blocks shooting
	total += 1
	var archer_def: Dictionary = { "attack": 10, "defense": 5, "minDmg": 10, "maxDmg": 10, "hp": 8, "isRanged": true, "noMeleePenalty": false }
	var target_def: Dictionary = { "attack": 10, "defense": 10, "minDmg": 5, "maxDmg": 5, "hp": 20, "isRanged": false }

	var a_state: Dictionary = { "def": archer_def, "side": 0, "cell": Vector2i(0, 4), "count": 10, "ammo": 8, "top_hp": 8 }
	var t_near: Dictionary = { "def": target_def, "side": 1, "cell": Vector2i(5, 4), "count": 10, "top_hp": 20, "retaliated": false }
	var t_far: Dictionary  = { "def": target_def, "side": 1, "cell": Vector2i(7, 4), "count": 10, "top_hp": 20, "retaliated": false }
	var t_adj: Dictionary  = { "def": target_def, "side": 1, "cell": Vector2i(1, 4), "count": 10, "top_hp": 20, "retaliated": false }

	var est_near: Dictionary = CombatRules.estimate_attack(a_state, t_near, true)
	var est_far: Dictionary  = CombatRules.estimate_attack(a_state, t_far, true)
	var blocked_shoot: bool = CombatRules.can_shoot(a_state, [a_state, t_adj])

	if int(est_near["min_dmg"]) == 100 and int(est_far["min_dmg"]) == 50 and not blocked_shoot:
		passed += 1
	else:
		push_error("CombatTests FAILED: Ranged rules mismatch (near=%s, far=%s, blocked=%s)" % [est_near["min_dmg"], est_far["min_dmg"], blocked_shoot])
		return false

	# 5. Archer melee penalty (0.5x) & Retaliation state sequence
	total += 1
	var est_melee: Dictionary = CombatRules.estimate_attack(a_state, t_adj, false)
	var ret_ranged: bool = CombatRules.will_retaliate(archer_def, t_near, true)
	var ret_first: bool  = CombatRules.will_retaliate(archer_def, t_adj, false)
	var t_after_ret: Dictionary = t_adj.duplicate()
	t_after_ret["retaliated"] = true
	var ret_second: bool = CombatRules.will_retaliate(archer_def, t_after_ret, false)
	var no_ret_def: Dictionary = { "noRetaliation": true }
	var ret_blocked: bool = CombatRules.will_retaliate(no_ret_def, t_adj, false)

	if int(est_melee["min_dmg"]) == 50 and not ret_ranged and ret_first and not ret_second and not ret_blocked:
		passed += 1
	else:
		push_error("CombatTests FAILED: Melee penalty or retaliation sequence failed!")
		return false

	# 6. Stack kill calculation
	total += 1
	var k_res: Dictionary = CombatRules.calculate_stack_kills(5, 10, 20, 35)
	if int(k_res["new_count"]) == 3 and int(k_res["new_top_hp"]) == 15 and int(k_res["killed"]) == 2:
		passed += 1
	else:
		push_error("CombatTests FAILED: Stack kill math wrong: %s" % [k_res])
		return false

	# 7. Hero ATK/DEF + Talent modifiers (Offense/Armorer/Archery) affect damage & preview
	total += 1
	var melee_def: Dictionary = { "attack": 10, "defense": 10, "minDmg": 10, "maxDmg": 10, "hp": 20, "isRanged": false }
	var base_atk: Dictionary = { "def": melee_def, "side": 0, "cell": Vector2i(0, 4), "count": 10, "top_hp": 20, "hero_atk": 0, "melee_dmg_pct": 0 }
	var hero_atk_s: Dictionary = { "def": melee_def, "side": 0, "cell": Vector2i(0, 4), "count": 10, "top_hp": 20, "hero_atk": 6, "melee_dmg_pct": 15 }
	var base_def: Dictionary = { "def": melee_def, "side": 1, "cell": Vector2i(1, 4), "count": 10, "top_hp": 20, "hero_def": 0, "dmg_taken_pct": 0 }
	var armored_def: Dictionary = { "def": melee_def, "side": 1, "cell": Vector2i(1, 4), "count": 10, "top_hp": 20, "hero_def": 4, "dmg_taken_pct": -12 }

	var d_base: int = int(CombatRules.estimate_attack(base_atk, base_def, false)["min_dmg"])
	var d_boosted: int = int(CombatRules.estimate_attack(hero_atk_s, base_def, false)["min_dmg"])
	var d_armored: int = int(CombatRules.estimate_attack(base_atk, armored_def, false)["min_dmg"])
	if d_base == 100 and d_boosted > 140 and d_armored < 85:
		passed += 1
	else:
		push_error("CombatTests FAILED: Hero/Talent scaling wrong (base=%d, boosted=%d, armored=%d)" % [d_base, d_boosted, d_armored])
		return false

	# 8. Draft & BuildResolver integration (Hero + Artifact Set + 2 Talents + 4-Spell Spellbook)
	if loader != null and not loader.raw_data.is_empty():
		total += 1
		var auto_build: Dictionary = MatchState.create_auto_build(loader)
		var custom_build: Dictionary = {
			"heroId": "lyra",
			"army": auto_build["army"],
			"spellIds": ["chain_lightning", "fireball", "haste", "cure"],
			"artifactSetId": "titan_warlord",
			"talentIds": ["offense", "intelligence"]
		}
		var resolved: Dictionary = MatchState.resolve_build_stats(custom_build, loader)
		# Lyra (ATK 2, DEF 2, KN 6) + Titan Warlord (+3 ATK, +4 DEF, +1 SPD) + Offense (+15% melee) + Intelligence (+60 mana)
		# Mana spec: 50 + KN*10 + bonusMana = 50 + 60 + 60 = 170
		var ok_atk: bool = int(resolved["attack"]) == 5
		var ok_def: bool = int(resolved["defense"]) == 6
		var ok_spd: bool = int(resolved["speed"]) == 1
		var ok_mana: bool = int(resolved["max_mana"]) == 170
		var ok_melee: bool = int(resolved["melee_dmg_pct"]) == 15
		var ok_spells: bool = (resolved["spell_ids"] as Array).size() == 4
		var ok_auto: bool = (auto_build["army"] as Array).size() == 7 and (auto_build["spellIds"] as Array).size() == 4 and (auto_build["talentIds"] as Array).size() == 2
		if ok_atk and ok_def and ok_spd and ok_mana and ok_melee and ok_spells and ok_auto:
			passed += 1
		else:
			push_error("CombatTests FAILED: BuildResolver integration mismatch: %s" % [resolved])
			return false

	# 9. Resurrection of a dead stack (count == 0 -> revived) & cap at initial_count
	total += 1
	var rev_dead: Dictionary = CombatRules.calculate_resurrection(0, 0, 5, 20, 55) # 55 HP -> 3 units (20, 20, 15)
	var rev_cap: Dictionary  = CombatRules.calculate_resurrection(0, 0, 3, 20, 999) # capped at 3 * 20 = 60 -> 3 units, top_hp 20
	if int(rev_dead["new_count"]) == 3 and int(rev_dead["new_top_hp"]) == 15 and int(rev_dead["revived_units"]) == 3 and int(rev_cap["new_count"]) == 3 and int(rev_cap["new_top_hp"]) == 20:
		passed += 1
	else:
		push_error("CombatTests FAILED: Resurrection math wrong: dead=%s cap=%s" % [rev_dead, rev_cap])
		return false

	# 10. 11x9 Arena dimensions & Smart AI tactical scoring (finish archer > suicide into tank)
	total += 1
	var ok_grid: bool = (HexMath.COLS == 11 and HexMath.ROWS == 9 and HexMath.in_bounds(Vector2i(10, 8)) and not HexMath.in_bounds(Vector2i(11, 0)))
	var ai_atk: Dictionary = { "def": { "tier": 4, "attack": 12, "defense": 10, "minDmg": 10, "maxDmg": 12, "hp": 35, "isRanged": false }, "side": 1, "cell": Vector2i(5, 4), "count": 5, "top_hp": 35 }
	var low_archer: Dictionary = { "def": { "tier": 3, "attack": 10, "defense": 6, "minDmg": 6, "maxDmg": 9, "hp": 15, "isRanged": true }, "side": 0, "cell": Vector2i(4, 4), "count": 3, "top_hp": 15, "retaliated": false }
	var heavy_tank: Dictionary = { "def": { "tier": 6, "attack": 22, "defense": 22, "minDmg": 35, "maxDmg": 45, "hp": 150, "isRanged": false }, "side": 0, "cell": Vector2i(6, 4), "count": 5, "top_hp": 150, "retaliated": false }
	var sc_archer: float = SimpleAI.score_attack(ai_atk, low_archer, false)
	var sc_tank: float = SimpleAI.score_attack(ai_atk, heavy_tank, false)
	if ok_grid and sc_archer > sc_tank:
		passed += 1
	else:
		push_error("CombatTests FAILED: 11x9 or AI scoring failed (grid=%s, sc_archer=%s, sc_tank=%s)" % [ok_grid, sc_archer, sc_tank])
		return false

	# 11. AI Tactical Spellcasting (casts Fireball on enemy cluster; skips when out of mana)
	if loader != null and not loader.raw_data.is_empty():
		total += 1
		var u_e1: UnitNode = UnitNode.new()
		u_e1.def = loader.get_unit("iron_sentinel")
		u_e1.side = 0
		u_e1.cell = Vector2i(2, 4)
		u_e1.count = 5
		u_e1.initial_count = 5
		u_e1.top_hp = 50
		var u_e2: UnitNode = UnitNode.new()
		u_e2.def = loader.get_unit("storm_archer")
		u_e2.side = 0
		u_e2.cell = Vector2i(3, 4)
		u_e2.count = 10
		u_e2.initial_count = 10
		u_e2.top_hp = 18
		var u_ai: UnitNode = UnitNode.new()
		u_ai.def = loader.get_unit("bearded_devil")
		u_ai.side = 1
		u_ai.cell = Vector2i(9, 4)
		u_ai.count = 8
		u_ai.initial_count = 8
		u_ai.top_hp = 35
		var mock_units: Array[UnitNode] = [u_e1, u_e2, u_ai]
		var ai_pick: Dictionary = SimpleAI.choose_spell(1, 50, ["fireball", "haste"], loader, mock_units, {}, 5, 0)
		var ai_oom: Dictionary = SimpleAI.choose_spell(1, 0, ["fireball", "haste"], loader, mock_units, {}, 5, 0)
		u_e1.free()
		u_e2.free()
		u_ai.free()
		if str(ai_pick.get("spell_id", "")) == "fireball" and ai_oom.is_empty():
			passed += 1
		else:
			push_error("CombatTests FAILED: AI spellcasting mismatch (pick=%s, oom=%s)" % [ai_pick, ai_oom])
			return false

	# 12. P0 Regression: Summon ID dwarf_earth_elem exists, Blind blocks retaliation, and ATK buffs/debuffs stack cleanly
	total += 1
	var ok_summon: bool = (loader == null) or (not loader.get_unit("dwarf_earth_elem").is_empty())
	var blinded_def_state: Dictionary = { "retaliated": false, "blind_turns": 2 }
	var ok_blind: bool = not CombatRules.will_retaliate({}, blinded_def_state, false)
	var stack_u: UnitNode = UnitNode.new()
	stack_u.buff_atk_val = 5
	stack_u.buff_atk_turns = 3
	stack_u.weakness_turns = 3
	stack_u.prayer_turns = 3
	var net_atk: int = stack_u.get_net_buff_atk() # +5 (Bloodlust) - 5 (Weakness) + 3 (Prayer) = +3
	stack_u.free()
	if ok_summon and ok_blind and net_atk == 3:
		passed += 1
	else:
		push_error("CombatTests FAILED: P0 regression check failed (summon=%s, blind=%s, net_atk=%d)" % [ok_summon, ok_blind, net_atk])
		return false

	# 13. Hero Passives & School Affinity integration (all 20 heroes wired in MatchState.resolve_build_stats)
	if loader != null and not loader.raw_data.is_empty():
		total += 1
		var r_lyra: Dictionary = MatchState.resolve_build_stats({ "heroId": "lyra" }, loader)
		var r_xavian: Dictionary = MatchState.resolve_build_stats({ "heroId": "xavian" }, loader)
		var r_eldrin: Dictionary = MatchState.resolve_build_stats({ "heroId": "eldrin" }, loader)
		var r_celine: Dictionary = MatchState.resolve_build_stats({ "heroId": "celine" }, loader)
		var ok_passives: bool = (
			str(r_lyra["school_bonus_school"]) == "air" and int(r_lyra["school_bonus_pct"]) == 20
			and int(r_xavian["defense"]) == 8 # base 6 + passive 2
			and int(r_eldrin["ranged_dmg_pct"]) == 20
			and int(r_celine["heal_pct"]) == 25
		)
		if ok_passives:
			passed += 1
		else:
			push_error("CombatTests FAILED: Hero passives mismatch!")
			return false

	# 14. Headless BattleEngine: Full Deterministic 7v7 Match Simulation + Morale & Seed Parity
	if loader != null and not loader.raw_data.is_empty():
		total += 1
		var b1: Dictionary = MatchState.create_auto_build(loader)
		var b2: Dictionary = MatchState.create_auto_build(loader)
		var sim_a: Dictionary = BattleEngine.simulate_ai_match(b1, b2, loader, 777)
		var sim_b: Dictionary = BattleEngine.simulate_ai_match(b1, b2, loader, 777)
		var ok_sim: bool = (
			int(sim_a["winner"]) in [0, 1, 2]
			and int(sim_a["winner"]) == int(sim_b["winner"])
			and int(sim_a["rounds"]) == int(sim_b["rounds"])
			and int(sim_a["turns"]) == int(sim_b["turns"])
			and int(sim_a["turns"]) > 0
			and BattleEngine.is_morale_immune({ "id": "iron_sentinel" })
			and not BattleEngine.is_morale_immune({ "id": "storm_archer" })
		)
		if ok_sim:
			passed += 1
		else:
			push_error("CombatTests FAILED: BattleEngine deterministic sim mismatch: A=%s B=%s" % [sim_a, sim_b])
			return false

	# 15. ArenaScenarios: all maps have valid bounds, clear deploy zones, and non-overlapping runes
	total += 1
	var ok_sc: bool = true
	for sc_id in ArenaScenarios.ALL_IDS:
		var sc: Dictionary = ArenaScenarios.get_scenario(sc_id)
		var obs_set: Dictionary = {}
		for ob_v in sc.get("obstacles", []):
			var ob: Vector2i = ob_v as Vector2i
			if not HexMath.in_bounds(ob) or ob.x <= 1 or ob.x >= HexMath.COLS - 2:
				ok_sc = false
			obs_set[ob] = true
		var runes: Dictionary = sc.get("runes", {})
		for r_cell_v in runes.keys():
			var rc: Vector2i = r_cell_v as Vector2i
			var rt: String = str(runes[r_cell_v])
			if not HexMath.in_bounds(rc) or obs_set.has(rc) or ArenaScenarios.get_rune_info(rt).is_empty():
				ok_sc = false
	if ok_sc:
		passed += 1
	else:
		push_error("CombatTests FAILED: ArenaScenarios validation failed")
		return false

	# 16. Friend Build Code round-trip encoding/decoding (FH1-...) + malformed code rejection
	total += 1
	var orig_b: Dictionary = MatchState.create_auto_build(loader)
	var b_code: String = MatchState.encode_build_code(orig_b)
	var dec_b: Dictionary = MatchState.decode_build_code(b_code)
	var bad_b: Dictionary = MatchState.decode_build_code("INVALID-CODE")
	var bad_army_code: String = "FH1-" + Marshalls.raw_to_base64(JSON.stringify({"h": "lyra", "a": "not_an_array"}).to_utf8_buffer())
	var bad_talent_code: String = "FH1-" + Marshalls.raw_to_base64(JSON.stringify({"h": "lyra", "a": ["human_militia"], "t": "not_an_array"}).to_utf8_buffer())
	var bad_spell_code: String = "FH1-" + Marshalls.raw_to_base64(JSON.stringify({"h": "lyra", "a": ["human_militia"], "s": 123}).to_utf8_buffer())
	var safe_stats: Dictionary = MatchState.resolve_build_stats({"heroId": "lyra", "talentIds": "bad", "spellIds": 42}, loader)
	# Suspicious-but-well-formed codes (report N1/N2): string army, huge counts, duplicate tiers.
	var string_army_code: String = "FH1-" + Marshalls.raw_to_base64(JSON.stringify({"h": "lyra", "a": ["pit_fiend"]}).to_utf8_buffer())
	var huge_build: Dictionary = orig_b.duplicate(true)
	(huge_build["army"] as Array)[6] = {"unitId": "pit_fiend", "count": 999}
	var dup_build: Dictionary = orig_b.duplicate(true)
	var dup_army: Array = []
	for _i in range(7):
		dup_army.append({"unitId": "pit_fiend", "count": 2})
	dup_build["army"] = dup_army
	var fake_hero_build: Dictionary = orig_b.duplicate(true)
	fake_hero_build["heroId"] = "not_a_hero"
	var extra_spells_build: Dictionary = orig_b.duplicate(true)
	var all_spell_ids: Array = []
	for sp in loader.raw_data.get("spells", []):
		all_spell_ids.append(str(sp.get("id", "")))
	extra_spells_build["spellIds"] = all_spell_ids
	var ok_validation: bool = (
		MatchState.decode_build_code(string_army_code).is_empty()
		and MatchState.validate_build(dec_b, loader) == ""
		and MatchState.validate_build(MatchState.decode_build_code(MatchState.encode_build_code(huge_build)), loader) != ""
		and MatchState.validate_build(MatchState.decode_build_code(MatchState.encode_build_code(dup_build)), loader) != ""
		and MatchState.validate_build(MatchState.decode_build_code(MatchState.encode_build_code(fake_hero_build)), loader) != ""
		and MatchState.validate_build(MatchState.decode_build_code(MatchState.encode_build_code(extra_spells_build)), loader) != ""
	)
	var ok_bc: bool = (
		b_code.begins_with("FH1-")
		and str(dec_b.get("heroId", "")) == str(orig_b.get("heroId", ""))
		and (dec_b.get("army", []) as Array).size() == (orig_b.get("army", []) as Array).size()
		and bad_b.is_empty()
		and MatchState.decode_build_code(bad_army_code).is_empty()
		and MatchState.decode_build_code(bad_talent_code).is_empty()
		and MatchState.decode_build_code(bad_spell_code).is_empty()
		and not safe_stats.is_empty()
		and ok_validation
	)
	if ok_bc:
		passed += 1
	else:
		push_error("CombatTests FAILED: Friend Build Code round-trip failed")
		return false

	# 17. Daily Challenge determinism + Daily Modifiers + Score
	total += 1
	var dc_a: Dictionary = ProgressionSystem.get_daily_challenge(loader, "2026-12-07")
	var dc_b: Dictionary = ProgressionSystem.get_daily_challenge(loader, "2026-12-07")
	var mod_stats: Dictionary = { "spell_dmg_pct": 0, "max_mana": 100, "speed": 0 }
	MatchState.apply_daily_modifier(mod_stats, "arcane_surge")
	MatchState.apply_daily_modifier(mod_stats, "swift_winds")
	var ok_dc: bool = (
		int(dc_a.get("seed", 0)) == 20261207
		and str(dc_a.get("arena", "")) == str(dc_b.get("arena", ""))
		and str((dc_a.get("modifier", {}) as Dictionary).get("id", "")) == str((dc_b.get("modifier", {}) as Dictionary).get("id", ""))
		and not (dc_a.get("enemy_build", {}) as Dictionary).is_empty()
		and int(mod_stats["spell_dmg_pct"]) == 30
		and int(mod_stats["max_mana"]) == 120
		and int(mod_stats["speed"]) == 1
		and ProgressionSystem.compute_daily_score(true, 6, 5) > ProgressionSystem.compute_daily_score(false, 6, 0)
	)
	if ok_dc:
		passed += 1
	else:
		push_error("CombatTests FAILED: Daily Challenge determinism or modifier failed")
		return false

	# 18. Path of Glory rewards (both win & defeat progress!) + 3 Daily Quests
	total += 1
	var rew_win: Dictionary = ProgressionSystem.record_battle_result(
		true, "lyra", 6, 5, { "spells_cast": 4, "melee_hits": 6, "ranged_hits": 4, "rune_rounds": 2 }, dc_a, "2026-12-07", false
	)
	var rew_loss: Dictionary = ProgressionSystem.record_battle_result(
		false, "lyra", 9, 0, { "spells_cast": 0, "melee_hits": 1, "ranged_hits": 0, "rune_rounds": 0 }, {}, "2026-12-07", false
	)
	var ok_glory: bool = (
		int(rew_win.get("glory_gain", 0)) >= 120
		and int(rew_loss.get("glory_gain", 0)) >= 25
		and int(rew_win.get("hero_xp_gain", 0)) == 70
		and int(rew_loss.get("hero_xp_gain", 0)) == 35
	)
	if ok_glory:
		passed += 1
	else:
		push_error("CombatTests FAILED: Path of Glory reward calculation failed")
		return false

	# 19. Hero Mastery alternative tactical passives (Lyra default vs alt passive)
	total += 1
	var lyra_def: Dictionary = MatchState.resolve_build_stats({ "heroId": "lyra", "useAltPassive": false }, loader)
	var lyra_alt: Dictionary = MatchState.resolve_build_stats({ "heroId": "lyra", "useAltPassive": true }, loader)
	var ok_alt: bool = (
		str(lyra_def.get("school_bonus_school", "")) == "air"
		and str(lyra_alt.get("school_bonus_school", "")) == ""
		and int(lyra_alt.get("speed", 0)) == 1
		and int(lyra_alt.get("luck", 0)) == 10
		and ProgressionSystem.ALT_PASSIVES.size() == 20
	)
	# Every hero in game data must have its own alt passive (report N3), and no stray ids.
	var hero_ids: Dictionary = {}
	for h in loader.raw_data.get("heroes", []):
		var hid: String = str(h.get("id", ""))
		hero_ids[hid] = true
		if not ProgressionSystem.ALT_PASSIVES.has(hid):
			push_error("CombatTests: hero '%s' has no alt passive" % hid)
			ok_alt = false
	for ap_id in ProgressionSystem.ALT_PASSIVES.keys():
		if not hero_ids.has(str(ap_id)):
			push_error("CombatTests: alt passive for unknown hero '%s'" % str(ap_id))
			ok_alt = false
	if ok_alt:
		passed += 1
	else:
		push_error("CombatTests FAILED: Hero Mastery alternative passive failed")
		return false

	# 20. Unit passives from data: Pit Fiend +15% melee, Militia -15% first hit/round,
	#     Bone Devil / Faerie Dragon luck, Celestial Lion morale.
	total += 1
	var pf_def: Dictionary = loader.get_unit("pit_fiend")
	var mil_def: Dictionary = loader.get_unit("human_militia")
	var dummy_def: Dictionary = loader.get_unit("stone_giant")
	var base_state := func(d: Dictionary, s: int, c: Vector2i) -> Dictionary:
		return { "def": d, "side": s, "cell": c, "count": 1, "hero_atk": 0, "hero_def": 0, "buff_atk": 0, "buff_def": 0 }
	var pf_melee: float = CombatRules.compute_damage_multiplier(base_state.call(pf_def, 0, Vector2i(2, 2)), base_state.call(dummy_def, 1, Vector2i(3, 2)), false)
	var pf_plain_def: Dictionary = pf_def.duplicate()
	pf_plain_def.erase("meleeDmgPct")
	var pf_plain: float = CombatRules.compute_damage_multiplier(base_state.call(pf_plain_def, 0, Vector2i(2, 2)), base_state.call(dummy_def, 1, Vector2i(3, 2)), false)
	var mil_fresh: Dictionary = base_state.call(mil_def, 1, Vector2i(3, 2))
	var mil_hit: Dictionary = mil_fresh.duplicate()
	mil_hit["hit_this_round"] = true
	var vs_fresh: float = CombatRules.compute_damage_multiplier(base_state.call(dummy_def, 0, Vector2i(2, 2)), mil_fresh, false)
	var vs_hit: float = CombatRules.compute_damage_multiplier(base_state.call(dummy_def, 0, Vector2i(2, 2)), mil_hit, false)
	var lion_army: Array = [{ "unitId": "celestial_lion", "count": 4 }, { "unitId": "imp_scout", "count": 30 }, { "unitId": "fey_stag", "count": 15 }]
	var no_lion_army: Array = [{ "unitId": "titan_remnant", "count": 2 }, { "unitId": "imp_scout", "count": 30 }, { "unitId": "fey_stag", "count": 15 }]
	var ok_up: bool = (
		absf(pf_melee / pf_plain - 1.15) < 0.001
		and absf(vs_fresh / vs_hit - 0.85) < 0.001
		and int(loader.get_unit("bone_devil").get("luckBonus", 0)) == 10
		and int(loader.get_unit("faerie_dragon").get("luckBonus", 0)) == 15
		and BattleEngine.compute_army_morale(lion_army, loader) == BattleEngine.compute_army_morale(no_lion_army, loader) + 5
	)
	if ok_up:
		passed += 1
	else:
		push_error("CombatTests FAILED: Unit passives (Pit Fiend / Militia / luck / morale) failed")
		return false

	# 21. New combat mechanics: Dragon Breath, Cleave arc, Knockback, Pit Fiend Aura, Terrain+Magic combo, Defend Overwatch
	total += 1
	var beyond: Vector2i = HexMath.step_beyond(Vector2i(4, 4), Vector2i(5, 4))
	var arc: Array[Vector2i] = CombatRules.cleave_arc_cells([Vector2i(4, 4)], [Vector2i(5, 4)])
	var kb_free: Vector2i = CombatRules.knockback_head_cell([Vector2i(4, 4)], Vector2i(5, 4), 1, 1, {})
	var kb_wall: Vector2i = CombatRules.knockback_head_cell([Vector2i(4, 4)], Vector2i(5, 4), 1, 1, { Vector2i(6, 4): true })
	var pf_u: Dictionary = base_state.call(pf_def, 0, Vector2i(3, 4))
	var ally_u: Dictionary = base_state.call(mil_def, 0, Vector2i(4, 4))
	var foe_u: Dictionary = base_state.call(dummy_def, 1, Vector2i(3, 3))
	var aura_list: Array = [pf_u, ally_u, foe_u]
	var ok_new: bool = (
		beyond == Vector2i(6, 4)
		and arc.size() == 2
		and kb_free == Vector2i(6, 4)
		and kb_wall == Vector2i(-1, -1)
		and CombatRules.infernal_aura_melee_pct(ally_u, aura_list) == 15
		and CombatRules.infernal_aura_melee_pct(pf_u, aura_list) == 0
		and CombatRules.infernal_aura_taken_pct(foe_u, aura_list) == 0
		and absf(CombatRules.terrain_spell_multiplier("air", ["ford"]) - 1.25) < 0.001
		and absf(CombatRules.terrain_spell_multiplier("fire", ["forest"]) - 1.25) < 0.001
		and absf(CombatRules.terrain_spell_multiplier("water", ["forest"]) - 1.0) < 0.001
		and CombatRules.can_overwatch_defend(mil_def)
		and not CombatRules.can_overwatch_defend(loader.get_unit("storm_archer"))
		and not CombatRules.can_overwatch_defend(pf_def)
	)
	if ok_new:
		passed += 1
	else:
		push_error("CombatTests FAILED: New combat mechanics (Breath/Cleave/Knockback/Aura/Terrain/Overwatch) failed")
		return false

	print("✅ FATEHEX Automated Tests: %d/%d PASSED" % [passed, total])
	return passed == total
