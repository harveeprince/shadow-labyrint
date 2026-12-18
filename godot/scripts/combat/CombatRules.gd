class_name CombatRules
extends RefCounted

## Pure, scene-independent combat rules implementing docs/FATEHEX_Combat_Rules.md.
## Identical formulas to JS CombatEngine so Web, Godot, and future PvP server stay 100% aligned.

const FULL_RANGED_DIST: int = 5  # <= 5 hexes: 100% damage; > 5 hexes: 50% damage
const OVERWATCH_DMG_MULT: float = 0.75
const KNOCKBACK_COLLISION_BONUS: float = 0.20
const TERRAIN_SPELL_COMBO_BONUS: float = 0.25
const INFERNAL_AURA_ALLY_MELEE_PCT: int = 15
const INFERNAL_AURA_ENEMY_TAKEN_PCT: int = 0


## Ground melee infantry/tanks enter Overwatch when using Defend (free intercept on first enemy that walks adjacent).
static func can_overwatch_defend(unit_def: Dictionary) -> bool:
	return not bool(unit_def.get("isRanged", false)) and not bool(unit_def.get("isFlying", false))


## Hex directly behind the struck hex of `defender_cells` along the melee direction from `attacker_cells`.
static func step_beyond_unit(attacker_cells: Array, defender_cells: Array) -> Vector2i:
	for ac_v in attacker_cells:
		var ac: Vector2i = ac_v as Vector2i
		for dc_v in defender_cells:
			var dc: Vector2i = dc_v as Vector2i
			if HexMath.distance(ac, dc) != 1:
				continue
			var beyond: Vector2i = HexMath.step_beyond(ac, dc)
			if beyond != Vector2i(-1, -1) and not defender_cells.has(beyond):
				return beyond
	return Vector2i(-1, -1)


## Returns the destination head cell if `defender` is pushed 1 hex away from `attacker`,
## or Vector2i(-1, -1) if blocked (triggers collision bonus!).
static func knockback_head_cell(attacker_cells: Array, defender_head: Vector2i, defender_size: int, defender_side: int, blocked: Dictionary) -> Vector2i:
	var def_cells: Array[Vector2i] = HexMath.footprint(defender_head, defender_size, defender_side)
	for ac_v in attacker_cells:
		var ac: Vector2i = ac_v as Vector2i
		for dc in def_cells:
			if HexMath.distance(ac, dc) != 1:
				continue
			var beyond: Vector2i = HexMath.step_beyond(ac, dc)
			if beyond == Vector2i(-1, -1):
				continue
			var delta: Vector2i = beyond - dc
			var new_head: Vector2i = defender_head + delta
			# Ensure exact step-1 cube displacement for 2-hex units on odd/even row transitions
			if defender_size >= 2 and HexMath.distance(defender_head, new_head) != 1:
				var c_step := HexMath.offset_to_cube(beyond) - HexMath.offset_to_cube(dc)
				new_head = HexMath.cube_to_offset(HexMath.offset_to_cube(defender_head) + c_step)
			if HexMath.footprint_fits(new_head, defender_size, defender_side, blocked):
				return new_head
	return Vector2i(-1, -1)


## Hexes adjacent to both attacker and defender footprints (for Mountain Titan Cleave arc).
static func cleave_arc_cells(attacker_cells: Array, defender_cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	for dc_v in defender_cells:
		for n in HexMath.get_neighbors(dc_v as Vector2i):
			if seen.has(n) or attacker_cells.has(n) or defender_cells.has(n):
				continue
			if HexMath.cells_distance(attacker_cells, [n]) == 1:
				seen[n] = true
				out.append(n)
	return out


## Pit Fiend Infernal Aura: +15% melee dmg to adjacent allies (Pit Fiend itself already gets meleeDmgPct).
static func infernal_aura_melee_pct(attacker: Dictionary, alive_units: Array) -> int:
	var atk_def: Dictionary = attacker.get("def", {})
	if bool(atk_def.get("infernalAura", false)):
		return 0 # already applied via meleeDmgPct on itself
	var side: int = int(attacker.get("side", 0))
	var mine: Array[Vector2i] = cells_of(attacker)
	for u in alive_units:
		if int(u.get("count", 0)) <= 0 or int(u.get("side", -1)) != side:
			continue
		if bool((u.get("def", {}) as Dictionary).get("infernalAura", false)):
			if HexMath.cells_distance(mine, cells_of(u)) == 1:
				return INFERNAL_AURA_ALLY_MELEE_PCT
	return 0


## Pit Fiend Infernal Aura: adjacent enemies take +10% incoming damage from hellfire heat.
static func infernal_aura_taken_pct(defender: Dictionary, alive_units: Array) -> int:
	var side: int = int(defender.get("side", 0))
	var mine: Array[Vector2i] = cells_of(defender)
	for u in alive_units:
		if int(u.get("count", 0)) <= 0 or int(u.get("side", -1)) == side:
			continue
		if bool((u.get("def", {}) as Dictionary).get("infernalAura", false)):
			if HexMath.cells_distance(mine, cells_of(u)) == 1:
				return INFERNAL_AURA_ENEMY_TAKEN_PCT
	return 0


## Terrain + Magic combos: Air/Lightning +25% on water/ford, Fire +25% in forest.
static func terrain_spell_multiplier(spell_school: String, cell_terrains: Array) -> float:
	if spell_school == "air":
		for t in cell_terrains:
			var ts: String = str(t)
			if ts == "ford" or ts == "river":
				return 1.0 + TERRAIN_SPELL_COMBO_BONUS
	elif spell_school == "fire":
		for t in cell_terrains:
			if str(t) == "forest":
				return 1.0 + TERRAIN_SPELL_COMBO_BONUS
	return 1.0


## Hexes a rule-state unit stands on (2 for big units, see HexMath.footprint).
static func cells_of(unit_state: Dictionary) -> Array[Vector2i]:
	var def: Dictionary = unit_state.get("def", {})
	return HexMath.footprint(unit_state["cell"] as Vector2i, HexMath.unit_size(def), int(unit_state.get("side", 0)))


## Hex distance between two units (closest hexes of their footprints).
static func unit_distance(a: Dictionary, b: Dictionary) -> int:
	return HexMath.cells_distance(cells_of(a), cells_of(b))


static func is_enemy_adjacent(unit_state: Dictionary, alive_units: Array) -> bool:
	var side: int = int(unit_state["side"])
	var mine: Array[Vector2i] = cells_of(unit_state)
	for u in alive_units:
		if int(u["count"]) > 0 and int(u["side"]) != side and HexMath.cells_distance(mine, cells_of(u)) == 1:
			return true
	return false


static func can_shoot(unit_state: Dictionary, alive_units: Array) -> bool:
	var def: Dictionary = unit_state["def"]
	if not bool(def.get("isRanged", false)):
		return false
	if int(unit_state.get("ammo", 0)) <= 0:
		return false
	return not is_enemy_adjacent(unit_state, alive_units)


static func can_shoot_target(attacker: Dictionary, defender: Dictionary, alive_units: Array) -> bool:
	if not can_shoot(attacker, alive_units):
		return false
	return unit_distance(attacker, defender) > 1


static func will_retaliate(attacker_def: Dictionary, defender_state: Dictionary, is_ranged: bool) -> bool:
	if is_ranged:
		return false
	if bool(defender_state.get("retaliated", false)):
		return false
	if bool(attacker_def.get("noRetaliation", false)):
		return false
	if int(defender_state.get("blind_turns", 0)) > 0:
		return false
	return true


static func compute_damage_multiplier(
	attacker: Dictionary,
	defender: Dictionary,
	is_ranged: bool
) -> float:
	var atk_def: Dictionary = attacker["def"]
	var def_def: Dictionary = defender["def"]

	var atk: int = int(atk_def.get("attack", 8)) + int(attacker.get("hero_atk", 0)) + int(attacker.get("buff_atk", 0))
	var def_val: int = int(def_def.get("defense", 8)) + int(defender.get("hero_def", 0)) + int(defender.get("buff_def", 0))
	if bool(defender.get("defending", false)):
		def_val += maxi(2, int(round(float(def_val) * 0.25)))

	var mod: float = 1.0
	if atk >= def_val:
		mod += minf(3.0, float(atk - def_val) * 0.05)
	else:
		mod -= minf(0.7, float(def_val - atk) * 0.025)

	# Talent / buff damage percentages (Offense, Archery, Precision, Armorer, Shield)
	if is_ranged:
		var r_pct: int = int(attacker.get("ranged_dmg_pct", 0))
		if r_pct != 0:
			mod *= maxf(0.25, 1.0 + float(r_pct) / 100.0)
	else:
		var m_pct: int = int(attacker.get("melee_dmg_pct", 0))
		if m_pct != 0:
			mod *= maxf(0.25, 1.0 + float(m_pct) / 100.0)

	# Unit passives from game_data.json (Pit Fiend: +15% melee + aura; Militia Shield Wall: -15% from first hit per round)
	if not is_ranged:
		var unit_melee_pct: int = int(atk_def.get("meleeDmgPct", 0)) + int(attacker.get("aura_melee_pct", 0))
		if unit_melee_pct != 0:
			mod *= 1.0 + float(unit_melee_pct) / 100.0
	var first_hit_pct: int = int(def_def.get("firstHitReductionPct", 0))
	if first_hit_pct > 0 and not bool(defender.get("hit_this_round", false)):
		mod *= maxf(0.0, 1.0 - float(first_hit_pct) / 100.0)

	var taken_pct: int = int(defender.get("dmg_taken_pct", 0)) + int(defender.get("aura_taken_pct", 0))
	if taken_pct != 0:
		mod *= maxf(0.25, 1.0 + float(taken_pct) / 100.0)

	# Forest cover: shots at a stack standing in the forest do less damage
	if is_ranged and bool(defender.get("in_cover", false)):
		mod *= 1.0 - ArenaScenarios.FOREST_COVER_PCT

	# Ranged > 5 hexes -> 50% broken arrow penalty
	if is_ranged and unit_distance(attacker, defender) > FULL_RANGED_DIST:
		mod *= 0.5

	# Ranged unit fighting in melee -> 50% penalty unless noMeleePenalty
	if not is_ranged and bool(atk_def.get("isRanged", false)) and not bool(atk_def.get("noMeleePenalty", false)):
		mod *= 0.5

	return mod


static func calculate_stack_kills(count: int, top_hp: int, max_hp: int, dmg: int) -> Dictionary:
	var total_before: int = (count - 1) * max_hp + top_hp
	var total_after: int = maxi(0, total_before - dmg)
	var new_count: int = 0 if total_after == 0 else int(ceil(float(total_after) / float(max_hp)))
	var killed: int = count - new_count
	var new_top_hp: int = 0
	if new_count > 0:
		var rem: int = total_after % max_hp
		new_top_hp = max_hp if rem == 0 else rem
	return {
		"new_count": new_count,
		"new_top_hp": new_top_hp,
		"killed": killed,
		"destroyed": new_count == 0
	}


static func calculate_resurrection(count: int, top_hp: int, initial_count: int, max_hp: int, heal_power: int) -> Dictionary:
	var safe_max_hp: int = maxi(1, max_hp)
	var cur_total: int = 0 if count <= 0 else (count - 1) * safe_max_hp + top_hp
	var cap_total: int = maxi(1, initial_count) * safe_max_hp
	var new_total: int = mini(cap_total, cur_total + maxi(0, heal_power))
	var new_count: int = 0 if new_total <= 0 else int(ceil(float(new_total) / float(safe_max_hp)))
	var new_top_hp: int = 0
	if new_count > 0:
		var rem: int = new_total % safe_max_hp
		new_top_hp = safe_max_hp if rem == 0 else rem
	return {
		"new_count": new_count,
		"new_top_hp": new_top_hp,
		"revived_units": maxi(0, new_count - maxi(0, count))
	}


static func estimate_attack(attacker: Dictionary, defender: Dictionary, is_ranged: bool) -> Dictionary:
	var atk_def: Dictionary = attacker["def"]
	var def_def: Dictionary = defender["def"]
	var mod: float = compute_damage_multiplier(attacker, defender, is_ranged)
	var cnt: int = int(attacker["count"])
	var min_base: int = int(atk_def.get("minDmg", 3))
	var max_base: int = min_base if int(attacker.get("curse_turns", 0)) > 0 else int(atk_def.get("maxDmg", 6))
	var min_dmg: int = maxi(1, int(round(float(cnt * min_base) * mod)))
	var max_dmg: int = maxi(1, int(round(float(cnt * max_base) * mod)))

	var max_hp: int = int(def_def.get("hp", 10))
	var k_min: int = int(calculate_stack_kills(int(defender["count"]), int(defender["top_hp"]), max_hp, min_dmg)["killed"])
	var k_max: int = int(calculate_stack_kills(int(defender["count"]), int(defender["top_hp"]), max_hp, max_dmg)["killed"])

	return {
		"min_dmg": min_dmg,
		"max_dmg": max_dmg,
		"min_kills": k_min,
		"max_kills": k_max,
		"is_half_range": is_ranged and unit_distance(attacker, defender) > FULL_RANGED_DIST,
		"retaliates": will_retaliate(atk_def, defender, is_ranged) and k_min < int(defender["count"])
	}
