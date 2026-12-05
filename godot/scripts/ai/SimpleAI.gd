class_name SimpleAI
extends RefCounted

## Tactical AI for the 11x9 FATEHEX battlefield.
## Evaluates attack value (expected kills * tier value - retaliation risk) using CombatRules.


static func score_attack(attacker_state: Dictionary, defender_state: Dictionary, is_ranged: bool) -> float:
	var est: Dictionary = CombatRules.estimate_attack(attacker_state, defender_state, is_ranged)
	var avg_kills: float = (float(est["min_kills"]) + float(est["max_kills"])) * 0.5
	var def_def: Dictionary = defender_state["def"]
	var def_tier: float = float(def_def.get("tier", 1))
	var score: float = avg_kills * (10.0 + def_tier * 4.5) + float(est["min_dmg"]) * 0.08
	if bool(def_def.get("isRanged", false)):
		score *= 1.22
	if int(est["min_kills"]) >= int(defender_state["count"]):
		score += 45.0 # Finishing off a stack avoids retaliation & removes an actor
	if bool(est["retaliates"]):
		var ret_est: Dictionary = CombatRules.estimate_attack(defender_state, attacker_state, false)
		var atk_def: Dictionary = attacker_state["def"]
		var atk_tier: float = float(atk_def.get("tier", 1))
		var ret_kills: float = (float(ret_est["min_kills"]) + float(ret_est["max_kills"])) * 0.5
		score -= ret_kills * (8.0 + atk_tier * 3.5)
	return score


static func choose_action(active: UnitNode, units: Array[UnitNode], obstacles: Dictionary) -> Dictionary:
	var enemies: Array[UnitNode] = []
	for u in units:
		if u.count > 0 and u.side != active.side:
			enemies.append(u)
	if enemies.is_empty():
		return { "type": "defend" }

	var blocked: Dictionary = obstacles.duplicate()
	for u in units:
		if u.count > 0 and u != active:
			blocked[u.cell] = true

	var speed: int = active.get_effective_speed()
	var is_flying: bool = bool(active.def.get("isFlying", false))
	var is_ranged: bool = bool(active.def.get("isRanged", false))
	var atk_state: Dictionary = active.to_rule_state()

	var adj_enemies: Array[UnitNode] = []
	for n in HexMath.get_neighbors(active.cell):
		for e in enemies:
			if e.cell == n:
				adj_enemies.append(e)

	# 1. Ranged unit with ammo and not blocked in melee -> pick highest-value shot
	if is_ranged and active.ammo > 0 and adj_enemies.is_empty():
		var best_target: UnitNode = enemies[0]
		var best_score: float = -1e9
		for e in enemies:
			var sc: float = score_attack(atk_state, e.to_rule_state(), true)
			if sc > best_score:
				best_score = sc
				best_target = e
		return { "type": "attack", "target": best_target, "move_cell": active.cell, "ranged": true }

	# 2. Adjacent melee attack -> pick best value/risk target
	if not adj_enemies.is_empty():
		var best_adj: UnitNode = adj_enemies[0]
		var best_sc: float = -1e9
		for e in adj_enemies:
			var sc: float = score_attack(atk_state, e.to_rule_state(), false)
			if sc > best_sc:
				best_sc = sc
				best_adj = e
		return { "type": "attack", "target": best_adj, "move_cell": active.cell, "ranged": false }

	var reachable: Dictionary = HexMath.get_reachable_hexes(active.cell, speed, is_flying, blocked)

	# 3. Move and melee attack -> evaluate all reachable melee attacks by tactical score
	var best_melee_target: UnitNode = null
	var best_melee_cell: Vector2i = active.cell
	var best_melee_score: float = -1e9
	for e in enemies:
		var e_state: Dictionary = e.to_rule_state()
		for n in HexMath.get_neighbors(e.cell):
			if reachable.has(n):
				var sc: float = score_attack(atk_state, e_state, false)
				if sc > best_melee_score:
					best_melee_score = sc
					best_melee_target = e
					best_melee_cell = n
				break
	if best_melee_target != null:
		return { "type": "attack", "target": best_melee_target, "move_cell": best_melee_cell, "ranged": false }

	# 4. Otherwise advance toward highest-priority nearest enemy
	var nearest: UnitNode = enemies[0]
	var best_d: int = HexMath.distance(active.cell, nearest.cell)
	for e in enemies:
		var d: int = HexMath.distance(active.cell, e.cell)
		if d < best_d:
			best_d = d
			nearest = e

	var best_move: Vector2i = active.cell
	var best_move_d: int = best_d
	for cell in reachable.keys():
		var c: Vector2i = cell as Vector2i
		var d: int = HexMath.distance(c, nearest.cell)
		if d < best_move_d:
			best_move_d = d
			best_move = c

	if best_move != active.cell:
		return { "type": "move", "cell": best_move }

	return { "type": "defend" }
