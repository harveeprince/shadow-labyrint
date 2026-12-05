class_name SimpleAI
extends RefCounted

## Tactical AI for the 9x9 Godot test battlefield.
## Keeps ranged units at safe 4-5 hex distance and moves melee units to strike.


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

	var speed: int = int(active.def.get("speed", 4))
	var is_flying: bool = bool(active.def.get("isFlying", false))
	var is_ranged: bool = bool(active.def.get("isRanged", false))

	# Check adjacent enemies
	var adj_enemies: Array[UnitNode] = []
	for n in HexMath.get_neighbors(active.cell):
		for e in enemies:
			if e.cell == n:
				adj_enemies.append(e)

	# 1. Ranged unit with ammo and not blocked in melee -> shoot highest tier enemy!
	if is_ranged and active.ammo > 0 and adj_enemies.is_empty():
		enemies.sort_custom(func(a: UnitNode, b: UnitNode) -> bool: return int(a.def.get("tier", 1)) > int(b.def.get("tier", 1)))
		return { "type": "attack", "target": enemies[0], "move_cell": active.cell, "ranged": true }

	# 2. Adjacent melee attack
	if not adj_enemies.is_empty():
		adj_enemies.sort_custom(func(a: UnitNode, b: UnitNode) -> bool: return int(a.def.get("tier", 1)) > int(b.def.get("tier", 1)))
		return { "type": "attack", "target": adj_enemies[0], "move_cell": active.cell, "ranged": false }

	var reachable: Dictionary = HexMath.get_reachable_hexes(active.cell, speed, is_flying, blocked)

	# 3. Move and melee attack
	for e in enemies:
		for n in HexMath.get_neighbors(e.cell):
			if reachable.has(n):
				return { "type": "attack", "target": e, "move_cell": n, "ranged": false }

	# 4. Otherwise advance toward nearest enemy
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
