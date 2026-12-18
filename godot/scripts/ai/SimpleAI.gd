class_name SimpleAI
extends RefCounted

## Tactical AI for the 11x9 FATEHEX battlefield.
## Evaluates attack value (expected kills * tier value - retaliation risk) using CombatRules.


static func get_difficulty_label(diff: String) -> String:
	match diff:
		"novice":    return Loc.tr_pair("🌱 Новачок", "🌱 Novice")
		"veteran":   return Loc.tr_pair("🔥 Ветеран", "🔥 Veteran")
		_:           return Loc.tr_pair("⚔️ Тактик", "⚔️ Tactician")


static func score_attack(attacker_state: Dictionary, defender_state: Dictionary, is_ranged: bool, difficulty: String = "tactician") -> float:
	var est: Dictionary = CombatRules.estimate_attack(attacker_state, defender_state, is_ranged)
	var avg_kills: float = (float(est["min_kills"]) + float(est["max_kills"])) * 0.5
	var def_def: Dictionary = defender_state["def"]
	var def_tier: float = float(def_def.get("tier", 1))
	var score: float = avg_kills * (10.0 + def_tier * 4.5) + float(est["min_dmg"]) * 0.08
	if bool(def_def.get("isRanged", false)):
		score *= (1.40 if difficulty == "veteran" else (1.05 if difficulty == "novice" else 1.22))
	if int(est["min_kills"]) >= int(defender_state["count"]):
		score += (55.0 if difficulty == "veteran" else 45.0)
	if bool(est["retaliates"]):
		var ret_est: Dictionary = CombatRules.estimate_attack(defender_state, attacker_state, false)
		var atk_def: Dictionary = attacker_state["def"]
		var atk_tier: float = float(atk_def.get("tier", 1))
		var ret_kills: float = (float(ret_est["min_kills"]) + float(ret_est["max_kills"])) * 0.5
		var ret_mult: float = 11.0 if difficulty == "veteran" else (5.0 if difficulty == "novice" else 8.0)
		score -= ret_kills * (ret_mult + atk_tier * 3.5)
	elif difficulty == "veteran" and not is_ranged:
		score += 30.0 # Veteran exploits targets that already spent retaliation!
	if difficulty == "novice":
		score += randf_range(-26.0, 26.0)
	return score


## Extra "distance" the AI pays for ending its move with a hex on thorns.
static func _thorns_cost(head: Vector2i, size: int, side: int, hazards: Dictionary) -> int:
	for c in HexMath.footprint(head, size, side):
		if str(hazards.get(c, "")) == "thorns":
			return 2
	return 0


static func choose_action(active: UnitNode, units: Array[UnitNode], obstacles: Dictionary, difficulty: String = "tactician", hazards: Dictionary = {}) -> Dictionary:
	var enemies: Array[UnitNode] = []
	for u in units:
		if u.count > 0 and u.side != active.side:
			enemies.append(u)
	if enemies.is_empty():
		return { "type": "defend" }

	var blocked: Dictionary = obstacles.duplicate()
	for u in units:
		if u.count > 0 and u != active:
			for oc in u.occupied_cells():
				blocked[oc] = true

	var speed: int = active.get_effective_speed()
	var is_flying: bool = bool(active.def.get("isFlying", false))
	var is_ranged: bool = bool(active.def.get("isRanged", false))
	var atk_state: Dictionary = active.to_rule_state()

	var my_cells: Array[Vector2i] = active.occupied_cells()
	var adj_enemies: Array[UnitNode] = []
	for e in enemies:
		if HexMath.cells_distance(my_cells, e.occupied_cells()) == 1:
			adj_enemies.append(e)

	# 1. Ranged unit with ammo and not blocked in melee -> pick highest-value shot
	if is_ranged and active.ammo > 0 and adj_enemies.is_empty():
		var best_target: UnitNode = enemies[0]
		var best_score: float = -1e9
		for e in enemies:
			var e_cov: Dictionary = e.to_rule_state()
			for ec in e.occupied_cells():
				if str(hazards.get(ec, "")) == "forest":
					e_cov["in_cover"] = true
			var sc: float = score_attack(atk_state, e_cov, true, difficulty)
			if sc > best_score:
				best_score = sc
				best_target = e
		return { "type": "attack", "target": best_target, "move_cell": active.cell, "ranged": true }

	# 2. Adjacent melee attack -> pick best value/risk target
	if not adj_enemies.is_empty():
		var best_adj: UnitNode = adj_enemies[0]
		var best_sc: float = -1e9
		for e in adj_enemies:
			var sc: float = score_attack(atk_state, e.to_rule_state(), false, difficulty)
			if sc > best_sc:
				best_sc = sc
				best_adj = e
		return { "type": "attack", "target": best_adj, "move_cell": active.cell, "ranged": false }

	var reachable: Dictionary = HexMath.get_reachable_hexes(active.cell, speed, is_flying, blocked, HexMath.tail_offset(active.size, active.side), ArenaScenarios.stop_cells(hazards))

	# 3. Move and melee attack -> evaluate all reachable melee attacks by tactical score
	var best_melee_target: UnitNode = null
	var best_melee_cell: Vector2i = active.cell
	var best_melee_score: float = -1e9
	for e in enemies:
		var e_state: Dictionary = e.to_rule_state()
		var slots: Array[Vector2i] = HexMath.melee_slots(active.cell, active.size, active.side, e.occupied_cells(), reachable)
		if not slots.is_empty():
			# Closest attack spot (fewest steps), avoiding thorns when there is a choice
			var n: Vector2i = slots[0]
			var n_cost: int = 999
			for sl in slots:
				var cost: int = int((reachable.get(sl, {"dist": 0}) as Dictionary)["dist"]) + _thorns_cost(sl, active.size, active.side, hazards) * 4
				if cost < n_cost:
					n_cost = cost
					n = sl
			var sc: float = score_attack(atk_state, e_state, false, difficulty)
			if sc > best_melee_score:
				best_melee_score = sc
				best_melee_target = e
				best_melee_cell = n
	if best_melee_target != null:
		return { "type": "attack", "target": best_melee_target, "move_cell": best_melee_cell, "ranged": false }

	# 4. Otherwise advance toward highest-priority nearest enemy
	var nearest: UnitNode = enemies[0]
	var best_d: int = HexMath.cells_distance(my_cells, nearest.occupied_cells())
	for e in enemies:
		var d: int = HexMath.cells_distance(my_cells, e.occupied_cells())
		if d < best_d:
			best_d = d
			nearest = e

	var nearest_cells: Array[Vector2i] = nearest.occupied_cells()
	var best_move: Vector2i = active.cell
	var best_move_d: int = best_d
	for cell in reachable.keys():
		var c: Vector2i = cell as Vector2i
		var d: int = HexMath.cells_distance(HexMath.footprint(c, active.size, active.side), nearest_cells) + _thorns_cost(c, active.size, active.side, hazards)
		if d < best_move_d:
			best_move_d = d
			best_move = c

	if best_move != active.cell:
		return { "type": "move", "cell": best_move }

	return { "type": "defend" }


## Evaluates the AI's drafted spellbook and returns { "spell_id": String, "cell": Vector2i } or {} if no good cast.
static func choose_spell(
	ai_side: int,
	mana: int,
	spell_ids: Array,
	loader: DataLoader,
	units: Array[UnitNode],
	obstacles: Dictionary,
	spell_power: int,
	spell_dmg_pct: int,
	difficulty: String = "tactician"
) -> Dictionary:
	if difficulty == "novice" and randf() < 0.35:
		return {}
	var allies: Array[UnitNode] = []
	var dead_allies: Array[UnitNode] = []
	var enemies: Array[UnitNode] = []
	for u in units:
		if u.side == ai_side:
			if u.count > 0:
				allies.append(u)
			else:
				dead_allies.append(u)
		elif u.count > 0:
			enemies.append(u)

	if enemies.is_empty():
		return {}

	var best_choice: Dictionary = {}
	var best_score: float = 18.0 # Minimum threshold so AI doesn't waste mana on trivial casts

	for sid_v in spell_ids:
		var sid: String = str(sid_v)
		var sp: Dictionary = loader.get_spell(sid)
		if sp.is_empty():
			continue
		var cost: int = int(sp.get("mana", 10))
		if mana < cost:
			continue

		var sp_type: String = str(sp.get("type", "damage"))
		var target_mode: String = str(sp.get("target", "enemy"))
		var raw_power: float = (float(sp.get("basePower", 40)) + float(spell_power) * float(sp.get("spMult", 18))) * (1.0 + float(spell_dmg_pct) / 100.0)

		if sp_type == "aoe_damage":
			for e in enemies:
				var center: Vector2i = e.cell
				var e_hits: int = 0
				var a_hits: int = 0
				var area: Array[Vector2i] = [center]
				for n in HexMath.get_neighbors(center):
					area.append(n)
				for u in units:
					if u.count <= 0:
						continue
					var in_area: bool = false
					for h in area:
						if u.occupies(h):
							in_area = true
							break
					if in_area:
						if u.side != ai_side:
							e_hits += 1
						else:
							a_hits += 1
				var sc: float = float(e_hits) * 32.0 - float(a_hits) * 40.0
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": center }

		elif sp_type == "enemy_global_damage":
			var sc: float = float(enemies.size()) * 22.0
			if sc > best_score:
				best_score = sc
				best_choice = { "spell_id": sid, "cell": enemies[0].cell }

		elif sp_type == "global_damage":
			var sc: float = float(enemies.size()) * 24.0 - float(allies.size()) * 26.0
			if sc > best_score:
				best_score = sc
				best_choice = { "spell_id": sid, "cell": enemies[0].cell }

		elif sp_type == "damage" or sp_type == "chain_damage":
			for e in enemies:
				var resist: float = float(e.get_effective_magic_resist()) / 100.0
				var eff_dmg: float = raw_power * (1.0 - resist)
				var tier: float = float(e.def.get("tier", 1))
				var sc: float = eff_dmg * 0.28 + tier * 4.0 + (22.0 if sp_type == "chain_damage" else 0.0)
				if bool(e.def.get("isRanged", false)):
					sc *= 1.2
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": e.cell }

		elif sp_type == "resurrect":
			for da in dead_allies:
				var sc: float = 55.0 + float(da.def.get("tier", 1)) * 8.0
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": da.cell }
			for al in allies:
				if al.count < al.initial_count:
					var sc: float = 36.0 + float(al.initial_count - al.count) * 8.0
					if sc > best_score:
						best_score = sc
						best_choice = { "spell_id": sid, "cell": al.cell }

		elif sp_type == "heal":
			if target_mode == "all_allies":
				var hurt: int = 0
				for al in allies:
					if al.top_hp < int(al.def.get("hp", 10)) * 0.7:
						hurt += 1
				var sc: float = float(hurt) * 26.0
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": allies[0].cell }
			else:
				for al in allies:
					var max_hp: int = maxi(1, int(al.def.get("hp", 10)))
					if al.top_hp < int(float(max_hp) * 0.65):
						var sc: float = 30.0 + float(al.def.get("tier", 1)) * 4.0
						if sc > best_score:
							best_score = sc
							best_choice = { "spell_id": sid, "cell": al.cell }

		elif sp_type == "buff":
			var eff: String = str(sp.get("effect", ""))
			if target_mode == "all_allies" and not allies.is_empty():
				var unbuffed: int = 0
				for al in allies:
					if not _unit_has_buff(al, eff):
						unbuffed += 1
				if unbuffed > 0:
					var sc: float = float(unbuffed) * 14.0
					if sc > best_score:
						best_score = sc
						best_choice = { "spell_id": sid, "cell": allies[0].cell }
			elif not allies.is_empty():
				var best_al: UnitNode = null
				var best_al_sc: float = -1.0
				for al in allies:
					if _unit_has_buff(al, eff):
						continue
					var is_r: bool = bool(al.def.get("isRanged", false))
					if eff == "precision" and not is_r:
						continue
					if (eff == "bloodlust" or eff == "fire_shield") and is_r:
						continue
					var al_sc: float = 24.0 + float(al.def.get("tier", 1)) * 3.5
					if al_sc > best_al_sc:
						best_al_sc = al_sc
						best_al = al
				if best_al != null and best_al_sc > best_score:
					best_score = best_al_sc
					best_choice = { "spell_id": sid, "cell": best_al.cell }

		elif sp_type == "debuff":
			var eff: String = str(sp.get("effect", ""))
			if target_mode == "all_enemies":
				var sc: float = float(enemies.size()) * 15.0
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": enemies[0].cell }
			else:
				var top_e: UnitNode = enemies[0]
				for e in enemies:
					if int(e.def.get("tier", 1)) > int(top_e.def.get("tier", 1)):
						top_e = e
				var already_debuffed: bool = (eff == "blind" and top_e.blind_turns > 0) or (eff == "curse" and top_e.curse_turns > 0)
				if not already_debuffed:
					var sc: float = 26.0 + float(top_e.def.get("tier", 1)) * 4.5 + (14.0 if eff == "blind" else 0.0)
					if sc > best_score:
						best_score = sc
						best_choice = { "spell_id": sid, "cell": top_e.cell }

		elif sp_type == "summon":
			var spawn_cell: Vector2i = Vector2i(-1, -1)
			for c in [6, 5, 7, 4]:
				for r in [4, 3, 5, 2, 6]:
					var cand: Vector2i = Vector2i(c, r)
					if obstacles.has(cand):
						continue
					var occupied: bool = false
					for u in units:
						if u.count > 0 and u.occupies(cand):
							occupied = true
							break
					if not occupied:
						spawn_cell = cand
						break
				if spawn_cell != Vector2i(-1, -1):
					break
			if spawn_cell != Vector2i(-1, -1):
				var sc: float = 42.0
				if sc > best_score:
					best_score = sc
					best_choice = { "spell_id": sid, "cell": spawn_cell }

	return best_choice


static func _unit_has_buff(u: UnitNode, eff: String) -> bool:
	match eff:
		"haste": return u.haste_turns > 0
		"bloodlust", "slayer": return u.buff_atk_turns > 0
		"stone_skin": return u.buff_def_turns > 0
		"prayer": return u.prayer_turns > 0
		"shield": return u.shield_turns > 0
		"fire_shield": return u.fire_shield_turns > 0
		"fortune": return u.fortune_turns > 0
		"precision": return u.precision_turns > 0
		_: return false
