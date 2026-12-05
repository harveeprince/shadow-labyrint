class_name CombatTests
extends RefCounted

## Automated verification suite for Priority 1 (Hex Geometry, Movement BFS/Flying, Ranged Distance, Attack & Retaliation).


static func run_all(hex_radius: float = 50.0) -> bool:
	var passed := 0
	var total := 0

	# 1. Geometry round-trip & neighbor symmetry (all 81 hexes)
	total += 1
	if HexMath.run_self_test(hex_radius):
		passed += 1
	else:
		return false

	# 2. Ground movement respects obstacles (BFS detours around wall)
	total += 1
	var blocked := { Vector2i(1, 0): true, Vector2i(0, 1): true }
	var reach_ground := HexMath.get_reachable_hexes(Vector2i(0, 0), 2, false, blocked)
	if reach_ground.is_empty():
		passed += 1
	else:
		push_error("CombatTests FAILED: Ground unit walked through blocked neighbors!")
		return false

	# 3. Flying movement jumps over blocked neighbors
	total += 1
	var reach_fly := HexMath.get_reachable_hexes(Vector2i(0, 0), 2, true, blocked)
	if reach_fly.has(Vector2i(2, 0)) and not reach_fly.has(Vector2i(1, 0)):
		passed += 1
	else:
		push_error("CombatTests FAILED: Flying unit failed to jump obstacle!")
		return false

	# 4. Ranged distance: <= 5 hexes = 100%, > 5 hexes = 50%, adjacent enemy blocks shooting
	total += 1
	var archer_def := { "attack": 10, "defense": 5, "minDmg": 10, "maxDmg": 10, "hp": 8, "isRanged": true, "noMeleePenalty": false }
	var target_def := { "attack": 10, "defense": 10, "minDmg": 5, "maxDmg": 5, "hp": 20, "isRanged": false }

	var a_state := { "def": archer_def, "side": 0, "cell": Vector2i(0, 4), "count": 10, "ammo": 8, "top_hp": 8 }
	var t_near := { "def": target_def, "side": 1, "cell": Vector2i(5, 4), "count": 10, "top_hp": 20, "retaliated": false }
	var t_far  := { "def": target_def, "side": 1, "cell": Vector2i(7, 4), "count": 10, "top_hp": 20, "retaliated": false }
	var t_adj  := { "def": target_def, "side": 1, "cell": Vector2i(1, 4), "count": 10, "top_hp": 20, "retaliated": false }

	var est_near := CombatRules.estimate_attack(a_state, t_near, true)
	var est_far  := CombatRules.estimate_attack(a_state, t_far, true)
	var blocked_shoot := CombatRules.can_shoot(a_state, [a_state, t_adj])

	if est_near["min_dmg"] == 100 and est_far["min_dmg"] == 50 and not blocked_shoot:
		passed += 1
	else:
		push_error("CombatTests FAILED: Ranged rules mismatch (near=%s, far=%s, blocked=%s)" % [est_near["min_dmg"], est_far["min_dmg"], blocked_shoot])
		return false

	# 5. Archer melee penalty (0.5x) & Retaliation check
	total += 1
	var est_melee := CombatRules.estimate_attack(a_state, t_adj, false)
	var ret_ranged := CombatRules.will_retaliate(archer_def, t_near, true)
	var ret_melee  := CombatRules.will_retaliate(archer_def, t_adj, false)
	var no_ret_def := { "noRetaliation": true }
	var ret_blocked := CombatRules.will_retaliate(no_ret_def, t_adj, false)

	if est_melee["min_dmg"] == 50 and not ret_ranged and ret_melee and not ret_blocked:
		passed += 1
	else:
		push_error("CombatTests FAILED: Melee penalty or retaliation check failed!")
		return false

	# 6. Stack kill calculation
	total += 1
	var k_res := CombatRules.calculate_stack_kills(5, 10, 20, 35) # Total HP = 90 -> 55 -> 3 alive, top_hp=15, killed=2
	if k_res["new_count"] == 3 and k_res["new_top_hp"] == 15 and k_res["killed"] == 2:
		passed += 1
	else:
		push_error("CombatTests FAILED: Stack kill math wrong: %s" % [k_res])
		return false

	print("✅ FATEHEX Automated Tests: %d/%d PASSED" % [passed, total])
	return passed == total
