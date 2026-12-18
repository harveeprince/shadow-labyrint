class_name BattleEngine
extends RefCounted

## Pure, headless, deterministic FATEHEX Battle Engine (decoupled from Godot SceneTree/UI/Animations).
## Designed for automated full-match E2E simulations, balance testing, and future deterministic PvP!

const MAX_ROUNDS: int = 50

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var round_num: int = 1
var winner: int = -1 # -1 = ongoing, 0 = P1, 1 = P2, 2 = draw
var obstacles: Dictionary = {}
var units: Array[Dictionary] = []
var side_stats: Array[Dictionary] = [{}, {}]
var side_morale: Array[int] = [10, 10]


func setup_match(p1_build: Dictionary, p2_build: Dictionary, loader: DataLoader, seed_val: int = 12345) -> void:
	rng.seed = seed_val
	round_num = 1
	winner = -1
	units.clear()
	obstacles = {
		Vector2i(5, 2): true,
		Vector2i(5, 6): true,
		Vector2i(4, 4): true,
		Vector2i(6, 4): true
	}
	side_stats[0] = MatchState.resolve_build_stats(p1_build, loader)
	side_stats[1] = MatchState.resolve_build_stats(p2_build, loader)
	side_morale[0] = compute_army_morale(p1_build.get("army", []), loader)
	side_morale[1] = compute_army_morale(p2_build.get("army", []), loader)

	var a1: Array = p1_build.get("army", [])
	var a2: Array = p2_build.get("army", [])
	var rows: Array[int] = HexMath.spread_rows(a1.size())
	for i in range(mini(a1.size(), rows.size())):
		var s: Dictionary = a1[i]
		_add_unit(str(s.get("unitId", "")), 0, Vector2i(0, rows[i]), int(s.get("count", 1)), loader)
	rows = HexMath.spread_rows(a2.size())
	for i in range(mini(a2.size(), rows.size())):
		var s: Dictionary = a2[i]
		_add_unit(str(s.get("unitId", "")), 1, Vector2i(10, rows[i]), int(s.get("count", 1)), loader)


static func compute_army_morale(army: Array, loader: DataLoader) -> int:
	if army.is_empty():
		return 10
	var counts: Dictionary = {}
	for slot_v in army:
		var slot: Dictionary = slot_v as Dictionary
		var u_def: Dictionary = loader.get_unit(str(slot.get("unitId", "")))
		var fac: String = str(u_def.get("faction", ""))
		if fac != "":
			counts[fac] = int(counts.get(fac, 0)) + 1
	var max_same: int = 0
	for v in counts.values():
		max_same = maxi(max_same, int(v))
	var base: int = 8
	if max_same >= 6:
		base = 18
	elif max_same >= 4:
		base = 12
	# Unit passives like Celestial Lion add flat morale chance for the whole army
	var bonus: int = 0
	for slot_v in army:
		bonus += int(loader.get_unit(str((slot_v as Dictionary).get("unitId", ""))).get("moraleBonus", 0))
	return base + bonus


static func is_morale_immune(unit_def: Dictionary) -> bool:
	var uid: String = str(unit_def.get("id", ""))
	return uid == "iron_sentinel" or uid == "dwarf_earth_elem" or uid == "fire_elemental" or uid == "time_elemental"


func _add_unit(unit_id: String, side: int, cell: Vector2i, cnt: int, loader: DataLoader) -> void:
	var d: Dictionary = loader.get_unit(unit_id)
	if d.is_empty():
		return
	var st: Dictionary = side_stats[side]
	cell = HexMath.fit_head(cell, HexMath.unit_size(d), side)
	units.append({
		"id": unit_id,
		"def": d,
		"side": side,
		"cell": cell,
		"count": cnt,
		"initial_count": cnt,
		"top_hp": int(d.get("hp", 10)),
		"ammo": int(d.get("ammo", 0)),
		"acted": false,
		"waited": false,
		"defending": false,
		"overwatch_ready": false,
		"retaliated": false,
		"hit_this_round": false,
		"morale_used": false,
		"hero_atk": int(st.get("attack", 0)),
		"hero_def": int(st.get("defense", 0)),
		"bonus_speed": int(st.get("speed", 0)),
		"melee_dmg_pct": int(st.get("melee_dmg_pct", 0)),
		"ranged_dmg_pct": int(st.get("ranged_dmg_pct", 0)),
		"dmg_taken_pct": int(st.get("dmg_taken_pct", 0)),
		"luck": int(st.get("luck", 0)) + int(d.get("luckBonus", 0)),
		"blind_turns": 0,
		"curse_turns": 0
	})


func check_winner() -> int:
	var p1: int = 0
	var p2: int = 0
	for u in units:
		if int(u["count"]) > 0:
			if int(u["side"]) == 0:
				p1 += 1
			else:
				p2 += 1
	if p2 == 0:
		winner = 0
	elif p1 == 0:
		winner = 1
	return winner


func get_next_actor() -> Dictionary:
	if check_winner() != -1:
		return {}
	var unacted: Array[Dictionary] = []
	for u in units:
		if int(u["count"]) > 0 and not bool(u["acted"]):
			unacted.append(u)
	if unacted.is_empty():
		round_num += 1
		if round_num > MAX_ROUNDS:
			winner = 2
			return {}
		for u in units:
			if int(u["count"]) > 0:
				u["acted"] = false
				u["waited"] = false
				u["defending"] = false
				u["overwatch_ready"] = false
				u["retaliated"] = false
				u["hit_this_round"] = false
				u["morale_used"] = false
				unacted.append(u)

	unacted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int((a["def"] as Dictionary).get("speed", 4)) + int(a["bonus_speed"])
		var sb: int = int((b["def"] as Dictionary).get("speed", 4)) + int(b["bonus_speed"])
		if sa != sb:
			return sa > sb
		var ta: int = int((a["def"] as Dictionary).get("tier", 1))
		var tb: int = int((b["def"] as Dictionary).get("tier", 1))
		if ta != tb:
			return ta > tb
		return int(a["side"]) < int(b["side"])
	)
	return unacted[0]


func _blocked_for(actor: Dictionary) -> Dictionary:
	var b: Dictionary = obstacles.duplicate()
	for u in units:
		if int(u["count"]) > 0 and u != actor:
			for oc in CombatRules.cells_of(u):
				b[oc] = true
	return b


func _unit_at_cell(cell: Vector2i) -> Dictionary:
	for u in units:
		if int(u["count"]) > 0 and CombatRules.cells_of(u).has(cell):
			return u
	return {}


func _trigger_overwatch(mover: Dictionary) -> void:
	if int(mover["count"]) <= 0:
		return
	var m_side: int = int(mover["side"])
	for guard in units:
		if int(guard["count"]) <= 0 or int(guard["side"]) == m_side or not bool(guard.get("overwatch_ready", false)):
			continue
		if int(guard["blind_turns"]) > 0 or CombatRules.unit_distance(guard, mover) != 1:
			continue
		guard["overwatch_ready"] = false
		var ow_dmg: int = maxi(1, int(round(float(_roll_damage(guard, mover, false, true)) * CombatRules.OVERWATCH_DMG_MULT)))
		mover["hit_this_round"] = true
		var m_hp: int = int((mover["def"] as Dictionary).get("hp", 10))
		var r: Dictionary = CombatRules.calculate_stack_kills(int(mover["count"]), int(mover["top_hp"]), m_hp, ow_dmg)
		mover["count"] = int(r["new_count"])
		mover["top_hp"] = int(r["new_top_hp"])
		if int(mover["count"]) <= 0:
			return


func _roll_damage(attacker: Dictionary, defender: Dictionary, is_ranged: bool, is_retaliation: bool) -> int:
	var d: Dictionary = attacker["def"]
	var min_d: int = int(d.get("minDmg", 3))
	var max_d: int = min_d if int(attacker["curse_turns"]) > 0 else int(d.get("maxDmg", 6))
	var base: float = 0.0
	for _i in range(int(attacker["count"])):
		base += float(rng.randi_range(min_d, max_d))
	attacker["aura_melee_pct"] = CombatRules.infernal_aura_melee_pct(attacker, units)
	defender["aura_taken_pct"] = CombatRules.infernal_aura_taken_pct(defender, units)
	var mod: float = CombatRules.compute_damage_multiplier(attacker, defender, is_ranged)
	if (not is_retaliation) and (rng.randf() * 100.0 < float(int(attacker["luck"]))):
		mod *= 1.75
	return maxi(1, int(round(base * mod)))


func _apply_hit(attacker: Dictionary, defender: Dictionary, is_ranged: bool) -> void:
	var atk_def: Dictionary = attacker["def"] as Dictionary
	var can_ret: bool = CombatRules.will_retaliate(atk_def, defender, is_ranged)
	var dmg: int = _roll_damage(attacker, defender, is_ranged, false)
	defender["blind_turns"] = 0
	defender["hit_this_round"] = true
	var max_hp: int = int((defender["def"] as Dictionary).get("hp", 10))
	var res: Dictionary = CombatRules.calculate_stack_kills(int(defender["count"]), int(defender["top_hp"]), max_hp, dmg)
	defender["count"] = int(res["new_count"])
	defender["top_hp"] = int(res["new_top_hp"])

	# Dragon Breath (2-hex line)
	if not is_ranged and bool(atk_def.get("dragonBreath", false)):
		var beyond: Vector2i = CombatRules.step_beyond_unit(CombatRules.cells_of(attacker), CombatRules.cells_of(defender))
		if beyond != Vector2i(-1, -1):
			var sec: Dictionary = _unit_at_cell(beyond)
			if not sec.is_empty() and sec != defender and sec != attacker:
				var br_dmg: int = _roll_damage(attacker, sec, false, true)
				sec["blind_turns"] = 0
				sec["hit_this_round"] = true
				var s_hp: int = int((sec["def"] as Dictionary).get("hp", 10))
				var s_res: Dictionary = CombatRules.calculate_stack_kills(int(sec["count"]), int(sec["top_hp"]), s_hp, br_dmg)
				sec["count"] = int(s_res["new_count"])
				sec["top_hp"] = int(s_res["new_top_hp"])

	# Mountain Titan Cleave
	var cleave_pct: int = int(atk_def.get("cleavePct", 0))
	if not is_ranged and cleave_pct > 0:
		var arc: Array[Vector2i] = CombatRules.cleave_arc_cells(CombatRules.cells_of(attacker), CombatRules.cells_of(defender))
		var hit_cl: Array[Dictionary] = []
		for ac in arc:
			var cu: Dictionary = _unit_at_cell(ac)
			if not cu.is_empty() and cu != defender and int(cu["side"]) != int(attacker["side"]) and not hit_cl.has(cu):
				hit_cl.append(cu)
		for cu in hit_cl:
			var cl_dmg: int = maxi(1, int(round(float(_roll_damage(attacker, cu, false, true)) * float(cleave_pct) / 100.0)))
			cu["blind_turns"] = 0
			cu["hit_this_round"] = true
			var c_hp: int = int((cu["def"] as Dictionary).get("hp", 10))
			var c_res: Dictionary = CombatRules.calculate_stack_kills(int(cu["count"]), int(cu["top_hp"]), c_hp, cl_dmg)
			cu["count"] = int(c_res["new_count"])
			cu["top_hp"] = int(c_res["new_top_hp"])

	# Knockback (+20% collision bonus if blocked)
	if not is_ranged and int(defender["count"]) > 0 and bool(atk_def.get("knockback", false)):
		var d_def: Dictionary = defender["def"] as Dictionary
		var kb_head: Vector2i = CombatRules.knockback_head_cell(
			CombatRules.cells_of(attacker), defender["cell"] as Vector2i,
			HexMath.unit_size(d_def), int(defender["side"]), _blocked_for(defender)
		)
		if kb_head != Vector2i(-1, -1):
			defender["cell"] = kb_head
		else:
			var slam_dmg: int = maxi(1, int(round(float(dmg) * CombatRules.KNOCKBACK_COLLISION_BONUS)))
			var sl_res: Dictionary = CombatRules.calculate_stack_kills(int(defender["count"]), int(defender["top_hp"]), max_hp, slam_dmg)
			defender["count"] = int(sl_res["new_count"])
			defender["top_hp"] = int(sl_res["new_top_hp"])

	if int(defender["count"]) > 0 and int(attacker["count"]) > 0 and can_ret:
		defender["retaliated"] = true
		var ret_dmg: int = _roll_damage(defender, attacker, false, true)
		attacker["hit_this_round"] = true
		var atk_hp: int = int((attacker["def"] as Dictionary).get("hp", 10))
		var r_res: Dictionary = CombatRules.calculate_stack_kills(int(attacker["count"]), int(attacker["top_hp"]), atk_hp, ret_dmg)
		attacker["count"] = int(r_res["new_count"])
		attacker["top_hp"] = int(r_res["new_top_hp"])


## Runs one deterministic AI turn in the headless engine (returns action summary).
func step_ai_turn() -> String:
	var actor: Dictionary = get_next_actor()
	if actor.is_empty():
		return "end"

	var side: int = int(actor["side"])
	var enemies: Array[Dictionary] = []
	for u in units:
		if int(u["count"]) > 0 and int(u["side"]) != side:
			enemies.append(u)
	if enemies.is_empty():
		check_winner()
		return "end"

	var act_cell: Vector2i = actor["cell"] as Vector2i
	var def: Dictionary = actor["def"]
	var speed: int = int(def.get("speed", 4)) + int(actor["bonus_speed"])
	var is_flying: bool = bool(def.get("isFlying", false))

	var acted_action: String = "defend"
	if CombatRules.can_shoot(actor, units):
		var best_e: Dictionary = enemies[0]
		var best_sc: float = -1e9
		for e in enemies:
			var sc: float = SimpleAI.score_attack(actor, e, true)
			if sc > best_sc:
				best_sc = sc
				best_e = e
		actor["ammo"] = maxi(0, int(actor["ammo"]) - 1)
		_apply_hit(actor, best_e, true)
		acted_action = "ranged"
	else:
		var a_size: int = HexMath.unit_size(def)
		var reach: Dictionary = HexMath.get_reachable_hexes(act_cell, speed, is_flying, _blocked_for(actor), HexMath.tail_offset(a_size, side))
		var best_e: Dictionary = {}
		var best_cell: Vector2i = act_cell
		var best_sc: float = -1e9
		for e in enemies:
			var e_cells: Array[Vector2i] = CombatRules.cells_of(e)
			if CombatRules.unit_distance(actor, e) == 1:
				var sc: float = SimpleAI.score_attack(actor, e, false)
				if sc > best_sc:
					best_sc = sc
					best_e = e
					best_cell = act_cell
			else:
				var slots: Array[Vector2i] = HexMath.melee_slots(act_cell, a_size, side, e_cells, reach)
				if not slots.is_empty():
					var sc: float = SimpleAI.score_attack(actor, e, false)
					if sc > best_sc:
						best_sc = sc
						best_e = e
						best_cell = slots[0]
		if not best_e.is_empty():
			var moved_to_hit: bool = (best_cell != act_cell)
			actor["cell"] = best_cell
			if moved_to_hit:
				_trigger_overwatch(actor)
			if int(actor["count"]) > 0:
				_apply_hit(actor, best_e, false)
			acted_action = "melee"
		else:
			var nearest: Dictionary = enemies[0]
			var best_d: int = CombatRules.unit_distance(actor, nearest)
			for e in enemies:
				var d: int = CombatRules.unit_distance(actor, e)
				if d < best_d:
					best_d = d
					nearest = e
			var nearest_cells: Array[Vector2i] = CombatRules.cells_of(nearest)
			var move_to: Vector2i = act_cell
			var best_md: int = best_d
			for c_v in reach.keys():
				var c: Vector2i = c_v as Vector2i
				var d: int = HexMath.cells_distance(HexMath.footprint(c, a_size, side), nearest_cells)
				if d < best_md:
					best_md = d
					move_to = c
			if move_to != act_cell:
				actor["cell"] = move_to
				_trigger_overwatch(actor)
				acted_action = "move"
			else:
				actor["defending"] = true
				actor["overwatch_ready"] = CombatRules.can_overwatch_defend(def)

	# Morale check (extra turn once per round if not immune!)
	if int(actor["count"]) > 0 and not bool(actor["morale_used"]) and not is_morale_immune(def):
		if rng.randf() * 100.0 < float(side_morale[side]):
			actor["morale_used"] = true
			actor["acted"] = false
			check_winner()
			return acted_action + "+morale"

	actor["acted"] = true
	check_winner()
	return acted_action


## Simulates a full deterministic headless match from Round 1 until Victory/Defeat/Draw.
static func simulate_ai_match(p1_build: Dictionary, p2_build: Dictionary, loader: DataLoader, seed_val: int = 42) -> Dictionary:
	var eng: BattleEngine = BattleEngine.new()
	eng.setup_match(p1_build, p2_build, loader, seed_val)
	var turns: int = 0
	var morale_procs: int = 0
	while eng.winner == -1 and turns < 2000:
		var res: String = eng.step_ai_turn()
		if res.ends_with("+morale"):
			morale_procs += 1
		turns += 1
	return {
		"winner": eng.winner,
		"rounds": eng.round_num,
		"turns": turns,
		"morale_procs": morale_procs
	}
