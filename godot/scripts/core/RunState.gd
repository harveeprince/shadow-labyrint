class_name RunState
extends RefCounted

## «Похід Лабіринтом» (run mode): 3 floors of the Labyrinth, 7 battles in a row with one army.
## Losses carry over from battle to battle; a floor ends with its Guardian, the last floor with the Boss.
##
## The whole map (every node, enemy army and arena) is generated once from the run seed when the
## run starts, so a saved run comes back exactly the same and a weekly challenge can later reuse a seed.
## The run is written to disk after every change (start, battle begun, battle finished).

const SAVE_PATH: String = "user://run_save.dat"
const VERSION: int = 1

## One entry per floor: how many choice steps come before the floor's end fight, how many nodes
## each step offers, and the end fight. 3 + 2 + 2 = 7 battles, one per unit tier.
const FLOOR_LAYOUT: Array = [
	{ "name": "Поверх 1", "difficulty": "легкий", "medal": "🥉", "reward_tier": "bronze", "steps": 2, "choices": 3, "end": "guard" },
	{ "name": "Поверх 2", "difficulty": "середній", "medal": "🥈", "reward_tier": "silver", "steps": 1, "choices": 3, "end": "guard" },
	{ "name": "Поверх 3", "difficulty": "важкий", "medal": "🥇", "reward_tier": "gold", "steps": 1, "choices": 2, "end": "boss" },
]

## The army grows during the run. It sets out with the first START_STACKS drafted stacks (tiers 1-2);
## after every won battle the next drafted stack joins at JOIN_SHARE of its full size, so the
## player fills it up with rewards, hiring and Camp healing. 2 + 5 joins = all 7 stacks for battle 6.
const START_STACKS: int = 2
const JOIN_SHARE: float = 0.6
## Enemy armies follow the player's growth: ENEMY_TIERS[b] stacks (tiers 1..n), each at
## ENEMY_POWER[b] of its baseStack. Every stack is worth about the same at full size (≈1/7 of a
## draft army), so enemy worth ≈ tiers × power. Tuned with scripts/tools/RunBalanceSim.gd
## (AI plays both sides, 80 runs): AI-player wins ~80% of runs, ~25% losses in early fights,
## ~40% at the Guardians, ~50% at the Boss. A human beats the AI, so this is the "fair" line.
## The real balance pass comes at the end, as agreed.
const ENEMY_TIERS: Array[int] = [2, 3, 4, 5, 6, 7, 7]
const ENEMY_POWER: Array[float] = [0.48, 0.42, 0.40, 0.46, 0.50, 0.50, 0.58]
## Talents nobody takes into a run: they can only be won on the way (fair for everyone).
const RUN_REWARD_ONLY_TALENTS: Array[String] = ["tactics"]
## Enemy heroes on the first floors never bring these spells (key -> replacement signature).
## Summoned Earth Elementals early on are an unbeatable wall for a 2-stack army.
const NO_EARLY_SPELLS: Dictionary = { "summon_earth": "mass_stone_skin" }
const SUMMON_FROM_FLOOR: int = 2
## Gold left when the run ends turns into Glory: 1 Glory for every GOLD_PER_GLORY gold.
const GOLD_PER_GLORY: int = 5
## Camp after a floor's Guardian: share of the fallen that comes back with "heal all".
const CAMP_HEAL_SHARE: float = 0.5
## Run difficulty. Nightmare opens after a won Normal run, Heroic after a won Nightmare run.
##   enemy: every enemy army ×; elite_from_floor: from this floor (0-based) enemy stacks are elite;
##   heal: Camp "heal all" share; glory: × Glory for floors and leftover gold.
## Tuned with RunBalanceSim (DIFF=...): AI player wins ~82% / ~46% / ~25% of runs (2026-12-13 unit pass).
const DIFFICULTIES: Dictionary = {
	"normal":    { "name": "Звичайний", "icon": "🗺️", "enemy": 1.0,  "elite_from_floor": 99, "heal": 0.5,  "glory": 1.0,
		"desc": "Перший похід: вороги ростуть разом з тобою." },
	"nightmare": { "name": "Нічний жах", "icon": "🌑", "enemy": 1.08, "elite_from_floor": 2,  "heal": 0.35, "glory": 1.5,
		"desc": "Вороги сильніші, на 3-му поверсі еліта, Табір лікує менше. Слава ×1,5." },
	"heroic":    { "name": "Героїчний", "icon": "🔥", "enemy": 1.12, "elite_from_floor": 1,  "heal": 0.25, "glory": 2.0,
		"desc": "Еліта вже з 2-го поверху, вороги ще сильніші, Табір лікує чверть. Слава ×2." },
}
const DIFFICULTY_ORDER: Array[String] = ["normal", "nightmare", "heroic"]
## Non-combat nodes offered on the event step after every ordinary battle step.
const EVENT_KINDS: Array[String] = ["altar", "treasury", "riddle"]
## Reward strength by floor medal: bronze, silver, gold.
const TIER_MULT: Dictionary = { "bronze": 1.0, "silver": 1.5, "gold": 2.0 }
const MAX_SPELLS: int = 6
const AMBUSH_CHANCE: float = 0.12 # ~12% rare ambush chance on floors 2-3 (once per run)


## Progressive spell levels by floor: Floor 1 = lvl 1-2 only, Floor 2 = lvl 1-4, Floor 3 = lvl 1-5.
static func max_spell_level_for_floor(floor_i: int) -> int:
	if floor_i <= 0:
		return 2
	if floor_i == 1:
		return 4
	return 5
const MAX_TALENTS: int = 4
## Camp hiring: one hire adds this share of the stack's start size, for 10 + 15 * tier gold.
const HIRE_SHARE: float = 0.25
const ARENAS: Array[String] = ArenaScenarios.ALL_IDS

## Stacks the army sets out with (tests of the full-army rules set it to 7).
static var start_stacks: int = START_STACKS
## Scales every enemy army (balance simulations); 1.0 in the game.
static var enemy_scale: float = 1.0

## The active run ({} when there is none). Loaded lazily from disk by ensure_loaded().
static var data: Dictionary = {}


# ───────────────────────── lifecycle ─────────────────────────

static func total_battles() -> int:
	var n: int = 0
	for f in FLOOR_LAYOUT:
		n += int(f["steps"]) + 1
	return n


## Starts a new run with the player's drafted build and saves it. run_seed 0 = random seed.
static func start_new_run(player_build: Dictionary, loader: DataLoader, run_seed: int = 0, weekly: Dictionary = {}, difficulty: String = "normal") -> Dictionary:
	if not DIFFICULTIES.has(difficulty) or not weekly.is_empty():
		difficulty = "normal" # the weekly challenge is the same for everyone
	if not weekly.is_empty():
		run_seed = int(weekly.get("seed", run_seed))
	if run_seed <= 0:
		run_seed = randi_range(100000, 999999)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed
	var planned: Array = []
	for slot_v in (player_build.get("army", []) as Array):
		var slot: Dictionary = slot_v as Dictionary
		planned.append({ "unitId": str(slot.get("unitId", "")), "count": int(slot.get("count", 1)) })
	# Lowest tiers set out first; the rest wait in the reserve and join one by one.
	var ld: DataLoader = loader
	planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(ld.get_unit(str(a["unitId"])).get("tier", 0)) < int(ld.get_unit(str(b["unitId"])).get("tier", 0)))
	var army: Array = planned.slice(0, start_stacks)
	var reserve: Array = planned.slice(start_stacks)
	var build: Dictionary = player_build.duplicate(true)
	build["army"] = army
	var start_talents: Array = []
	for tid_v in (build.get("talentIds", []) as Array):
		if not RUN_REWARD_ONLY_TALENTS.has(str(tid_v)):
			start_talents.append(str(tid_v))
	build["talentIds"] = start_talents
	data = {
		"version": VERSION,
		"seed": run_seed,
		"status": "active",          # "active" | "won" | "lost"
		"build": build,              # current player build; build.army shrinks with losses
		"start_army": army.duplicate(true), # full size of every stack that has joined
		"reserve": reserve,          # drafted stacks still to join, lowest tier first (full sizes)
		"floors": [],                # filled below, once the weekly rule is known
		"weekly": weekly.duplicate(true), # {} = ordinary run; else { week, seed, rule, ... }
		"difficulty": difficulty,    # key of DIFFICULTIES
		"rounds_total": 0,           # battle rounds over the whole run (weekly score)
		"floor": 0,                  # current floor index
		"step": 0,                   # current step index on that floor (the end fight is the last step)
		"current_node": "",          # node id of the battle being fought, "" on the map
		"pending_camp": false,       # true after a Guardian falls: the Camp waits on the map
		"camp_healed": false,        # the Camp's one healing choice is used
		"camp_hero_swapped": false,  # the Camp's one hero swap is used
		"pending_reward": {},        # { title, options: [...] }: a 1-of-3 choice waiting on the map
		"pending_riddle": {},        # { node, ... }: a Riddle waiting for the player's answer
		"pending_ambush": {},        # { title, text, ... }: rare 1000 HP Ancient Colossus encounter
		"ambush_seen": false,
		"gold": 0,                   # run gold: from battles and Treasuries, spent in the Camp
		"battles_won": 0,
		"history": [],               # [{ node, won, lost_units }]
	}
	data["floors"] = generate_floors(loader, rng, str(loader.get_hero(str(build.get("heroId", ""))).get("faction", "")))
	save()
	ProgressionSystem.record_run_started()
	return data


## «Похід» has no draft: the player only picks a hero. The army is the hero's own faction,
## one stack per tier at full baseStack (only the first start_stacks set out, the rest join
## later); the spellbook is the hero's signature spell plus RUN_START_SPELLS unlocked spells.
## Talents and artifact sets are won on the way.
const RUN_START_SPELLS: int = 2

static func make_run_build(hero: Dictionary, loader: DataLoader, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var faction: String = str(hero.get("faction", ""))
	var army: Array = []
	for tier in range(1, 8):
		var options: Array = []
		for u_v in (loader.raw_data.get("units", []) as Array):
			var u: Dictionary = u_v as Dictionary
			if int(u.get("tier", 0)) == tier and str(u.get("faction", "")) == faction:
				options.append(u)
		if options.is_empty():
			continue
		var chosen: Dictionary = options[rng.randi() % options.size()]
		army.append({ "unitId": str(chosen.get("id", "")), "count": maxi(1, int(chosen.get("baseStack", 5))) })
	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if sig != "":
		spell_ids.append(sig)
	var prof: Dictionary = ProgressionSystem.load_profile()
	var pool: Array = []
	for sp_v in (loader.raw_data.get("spells", []) as Array):
		var sp: Dictionary = sp_v as Dictionary
		var sid: String = str(sp.get("id", ""))
		var lvl: int = int(sp.get("level", 1))
		if sid != sig and lvl <= max_spell_level_for_floor(0) and ProgressionSystem.is_unlocked("spell", sid, prof):
			pool.append(sid)
	_shuffle(pool, rng)
	for sid in pool.slice(0, RUN_START_SPELLS):
		spell_ids.append(sid)
	var hid: String = str(hero.get("id", ""))
	return {
		"heroId": hid,
		"army": army,
		"spellIds": spell_ids,
		"artifactSetId": "",
		"artifacts": [],                # single artifact pieces won on the way (ArtifactItems)
		"talentIds": [],
		"useAltPassive": ProgressionSystem.get_hero_prefers_alt_passive(hid),
	}


static func difficulty() -> String:
	var d: String = str(data.get("difficulty", "normal"))
	return d if DIFFICULTIES.has(d) else "normal"


static func diff() -> Dictionary:
	return DIFFICULTIES[difficulty()] as Dictionary


static func heal_share() -> float:
	return float(diff().get("heal", CAMP_HEAL_SHARE))


## A difficulty is open when the one before it was won at least once.
static func is_difficulty_unlocked(key: String, profile: Dictionary = {}) -> bool:
	var i: int = DIFFICULTY_ORDER.find(key)
	if i <= 0:
		return i == 0
	return ProgressionSystem.has_won_run_difficulty(DIFFICULTY_ORDER[i - 1], profile)


static func is_active() -> bool:
	return not data.is_empty() and str(data.get("status", "")) == "active"


static func has_save() -> bool:
	return not load_save().is_empty()


## Loads the saved run into `data` if no run is in memory. Returns true when a run is available.
static func ensure_loaded() -> bool:
	if not data.is_empty():
		return true
	data = load_save()
	return not data.is_empty()


static func save() -> bool:
	if data.is_empty():
		return false
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(data))
	f.close()
	return true


static func load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = str_to_var(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed as Dictionary
	if int(d.get("version", 0)) != VERSION or typeof(d.get("floors")) != TYPE_ARRAY or typeof(d.get("build")) != TYPE_DICTIONARY:
		return {}
	return d


## Ends the run for good (after the result screen) and removes its save.
static func clear() -> void:
	data = {}
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


# ───────────────────────── map generation ─────────────────────────

## floors[f]["steps"][s] = Array of nodes; the last step of every floor holds the single end node.
static func generate_floors(loader: DataLoader, rng: RandomNumberGenerator, player_faction: String) -> Array:
	var factions: Array[String] = []
	for fac_v in (loader.raw_data.get("factions", []) as Array):
		factions.append(str((fac_v as Dictionary).get("id", "")))
	var floors: Array = []
	var battle_idx: int = 0
	for f in range(FLOOR_LAYOUT.size()):
		var layout: Dictionary = FLOOR_LAYOUT[f]
		var steps: Array = []
		for s in range(int(layout["steps"])):
			var nodes: Array = []
			# Different factions on one step, so the choice of path means something.
			var pool: Array[String] = factions.duplicate()
			_shuffle(pool, rng)
			var st_i: int = steps.size()
			for c in range(int(layout["choices"])):
				var fac: String = pool[c % pool.size()]
				nodes.append(_make_node("f%ds%dn%d" % [f, st_i, c], "battle", f, st_i, battle_idx, fac, loader, rng))
			steps.append(nodes)
			battle_idx += 1
			# Between battles: a step of non-combat nodes (two different kinds to pick from).
			var kinds: Array[String] = EVENT_KINDS.duplicate()
			_shuffle(kinds, rng)
			var ev_i: int = steps.size()
			var ev_nodes: Array = []
			for c in range(2):
				ev_nodes.append({ "id": "f%ds%de%d" % [f, ev_i, c], "kind": kinds[c], "floor": f, "step": ev_i, "battle_index": -1 })
			steps.append(ev_nodes)
		# The end fight: a faction other than the player's, for a clear "enemy of this floor".
		var end_pool: Array[String] = []
		for fac in factions:
			if fac != player_faction:
				end_pool.append(fac)
		if end_pool.is_empty():
			end_pool = factions.duplicate()
		var end_fac: String = end_pool[rng.randi() % end_pool.size()]
		var end_kind: String = str(layout["end"])
		steps.append([_make_node("f%ds%dend" % [f, steps.size()], end_kind, f, steps.size(), battle_idx, end_fac, loader, rng)])
		battle_idx += 1
		floors.append({ "steps": steps })
	return floors


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _make_node(id: String, kind: String, floor_i: int, step_i: int, battle_idx: int, faction: String, loader: DataLoader, rng: RandomNumberGenerator) -> Dictionary:
	var power: float = ENEMY_POWER[mini(battle_idx, ENEMY_POWER.size() - 1)] * enemy_scale * float(diff().get("enemy", 1.0))
	var tiers: int = ENEMY_TIERS[mini(battle_idx, ENEMY_TIERS.size() - 1)]
	return {
		"id": id,
		"kind": kind,                 # "battle" | "guard" | "boss"
		"floor": floor_i,
		"step": step_i,
		"battle_index": battle_idx,   # 0..6
		"faction": faction,
		"arena": ARENAS[rng.randi() % ARENAS.size()],
		"enemy_build": make_enemy_build(loader, rng, faction, power, kind, tiers, floor_i >= int(diff().get("elite_from_floor", 99)), floor_i >= SUMMON_FROM_FLOOR, max_spell_level_for_floor(floor_i)),
	}


## An AI army of one faction: its hero, one stack for each tier 1..max_tier, sizes = baseStack * power.
## max_tier follows the player's growing army (ENEMY_TIERS).
static func make_enemy_build(loader: DataLoader, rng: RandomNumberGenerator, faction: String, power: float, kind: String, max_tier: int = 7, elite_all: bool = false, allow_summon: bool = true, max_spell_lvl: int = 5) -> Dictionary:
	var heroes: Array = []
	for h_v in (loader.raw_data.get("heroes", []) as Array):
		if str((h_v as Dictionary).get("faction", "")) == faction:
			heroes.append(h_v)
	if heroes.is_empty():
		heroes = (loader.raw_data.get("heroes", []) as Array).duplicate()
	var hero: Dictionary = heroes[rng.randi() % heroes.size()]

	var army: Array = []
	for tier in range(1, max_tier + 1):
		var options: Array = []
		for u_v in (loader.raw_data.get("units", []) as Array):
			var u: Dictionary = u_v as Dictionary
			if int(u.get("tier", 0)) == tier and str(u.get("faction", "")) == faction:
				options.append(u)
		if options.is_empty():
			continue
		var chosen: Dictionary = options[rng.randi() % options.size()]
		var cnt: int = maxi(1, int(round(float(int(chosen.get("baseStack", 5))) * power * rng.randf_range(0.9, 1.1))))
		var uid: String = str(chosen.get("id", ""))
		# The Boss leads elite troops wherever an elite version exists.
		if (kind == "boss" or elite_all or weekly_rule() == "elite_enemies") and EliteUnits.has_elite(uid):
			uid = EliteUnits.elite_id(uid)
		army.append({ "unitId": uid, "count": cnt })

	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if not allow_summon and NO_EARLY_SPELLS.has(sig):
		sig = str(NO_EARLY_SPELLS[sig]) # early floors: no summoned golems
	var sig_def: Dictionary = loader.get_spell(sig)
	if not sig_def.is_empty() and int(sig_def.get("level", 1)) > max_spell_lvl:
		sig = "magic_arrow" # early floors: no Meteor Shower / Chain Lightning / Resurrection
	if sig != "":
		spell_ids.append(sig)
	var spells: Array = (loader.raw_data.get("spells", []) as Array).duplicate()
	_shuffle(spells, rng)
	for sp_v in spells:
		if spell_ids.size() >= MatchState.DRAFT_SPELL_PICKS + 1:
			break
		var sp_d: Dictionary = sp_v as Dictionary
		var sid: String = str(sp_d.get("id", ""))
		if int(sp_d.get("level", 1)) > max_spell_lvl:
			continue
		if not allow_summon and NO_EARLY_SPELLS.has(sid):
			continue
		if not spell_ids.has(sid):
			spell_ids.append(sid)
	var art_sets: Array = loader.raw_data.get("artifactSets", []) as Array
	var talents: Array = (loader.raw_data.get("talents", []) as Array).duplicate()
	_shuffle(talents, rng)
	var talent_ids: Array = []
	for t_v in talents.slice(0, MatchState.DRAFT_TALENT_PICKS):
		talent_ids.append(str((t_v as Dictionary).get("id", "")))
	return {
		"heroId": str(hero.get("id", "")),
		"army": army,
		"spellIds": spell_ids,
		"artifactSetId": str((art_sets[rng.randi() % art_sets.size()] as Dictionary).get("id", "")) if not art_sets.is_empty() else "",
		"talentIds": talent_ids,
	}


# ───────────────────────── map queries ─────────────────────────

static func floor_count() -> int:
	return (data.get("floors", []) as Array).size()


static func steps_on_floor(floor_i: int) -> Array:
	return ((data["floors"] as Array)[floor_i] as Dictionary)["steps"] as Array


## Nodes the player may pick now (empty when the run is over or a battle is in progress).
static func available_nodes() -> Array:
	if not is_active():
		return []
	var f: int = int(data.get("floor", 0))
	var s: int = int(data.get("step", 0))
	if f >= floor_count():
		return []
	var steps: Array = steps_on_floor(f)
	if s >= steps.size():
		return []
	return (steps[s] as Array).duplicate()


static func find_node(node_id: String) -> Dictionary:
	for fl_v in (data.get("floors", []) as Array):
		for step_v in ((fl_v as Dictionary)["steps"] as Array):
			for n_v in (step_v as Array):
				if str((n_v as Dictionary).get("id", "")) == node_id:
					return n_v as Dictionary
	return {}


## "done" | "available" | "skipped" (a path not taken) | "locked" (still ahead) | "fighting"
static func node_state(node: Dictionary) -> String:
	var nid: String = str(node.get("id", ""))
	for h_v in (data.get("history", []) as Array):
		if str((h_v as Dictionary).get("node", "")) == nid:
			return "done" if bool((h_v as Dictionary).get("won", false)) else "lost"
	if str(data.get("current_node", "")) == nid:
		return "fighting"
	var f: int = int(node.get("floor", 0))
	var s: int = int(node.get("step", 0))
	var cur_f: int = int(data.get("floor", 0))
	var cur_s: int = int(data.get("step", 0))
	if f < cur_f or (f == cur_f and s < cur_s):
		return "skipped"
	if f == cur_f and s == cur_s and is_active():
		return "available"
	return "locked"


static func army() -> Array:
	return (data.get("build", {}) as Dictionary).get("army", []) as Array


static func army_unit_total() -> int:
	var n: int = 0
	for slot_v in army():
		n += int((slot_v as Dictionary).get("count", 0))
	return n


static func army_size_of(build: Dictionary) -> int:
	var n: int = 0
	for slot_v in (build.get("army", []) as Array):
		n += int((slot_v as Dictionary).get("count", 0))
	return n


# ───────────────────────── battles ─────────────────────────

## Prepares MatchState for the node's battle. Returns false when the node cannot be fought now.
static func begin_node(node_id: String) -> bool:
	var node: Dictionary = {}
	for n_v in available_nodes():
		if str((n_v as Dictionary).get("id", "")) == node_id:
			node = n_v as Dictionary
	if node.is_empty() or army().is_empty() or is_map_blocked():
		return false
	if not is_battle_kind(str(node.get("kind", ""))):
		return false
	data["current_node"] = node_id
	save()
	MatchState.mode = "run"
	MatchState.p1_build = (data["build"] as Dictionary).duplicate(true)
	MatchState.p2_build = (node["enemy_build"] as Dictionary).duplicate(true)
	MatchState.custom_enemy_build = {}
	MatchState.daily_challenge = {}
	MatchState.arena_scenario = str(node.get("arena", "ruins"))
	return true


## Applies a finished battle to the run. survivors = [{unitId, count}] of the player's side.
## A draw counts as a defeat: the run cannot go on without clearing the node.
## Returns { status, node, lost_units, floor_cleared (medal or "") }.
static func finish_battle(won: bool, survivors: Array, rounds: int = 0) -> Dictionary:
	var node_id: String = str(data.get("current_node", ""))
	var result: Dictionary = { "status": str(data.get("status", "")), "node": node_id, "lost_units": 0, "floor_cleared": "" }
	if not is_active() or node_id == "":
		return result
	var node: Dictionary = find_node(node_id)

	# Keep only stacks the army had before the battle (no summoned elementals), in the same order.
	var alive: Dictionary = {}
	for s_v in survivors:
		var s: Dictionary = s_v as Dictionary
		var uid: String = str(s.get("unitId", ""))
		alive[uid] = int(alive.get(uid, 0)) + maxi(0, int(s.get("count", 0)))
	var before: int = army_unit_total()
	var new_army: Array = []
	for slot_v in army():
		var slot: Dictionary = slot_v as Dictionary
		var uid: String = str(slot.get("unitId", ""))
		var left: int = mini(int(slot.get("count", 0)), int(alive.get(uid, 0)))
		if left > 0:
			new_army.append({ "unitId": uid, "count": left })
			alive[uid] = int(alive[uid]) - left
	(data["build"] as Dictionary)["army"] = new_army
	result["lost_units"] = before - army_unit_total()

	(data["history"] as Array).append({ "node": node_id, "won": won, "lost_units": result["lost_units"] })
	data["rounds_total"] = int(data.get("rounds_total", 0)) + maxi(0, rounds)
	data["current_node"] = ""
	if node_id == "ambush_colossus":
		if not won or new_army.is_empty():
			data["status"] = "lost"
		else:
			var bonus_g: int = 180
			data["gold"] = int(data.get("gold", 0)) + bonus_g
			ProgressionSystem.add_glory(80)
			result["gold"] = bonus_g
			var arng: RandomNumberGenerator = _node_rng("ambush_colossus", 9)
			var aopts: Array = [
				_elite_option(arng),
				_artifact_option(loader_ref(), arng),
				_spell_option(loader_ref(), arng, 2)
			]
			data["pending_reward"] = {
				"title": Loc.s("🗿 Трофей Древнього Колоса (+180 золота, +80 Слави!)"),
				"tier": "gold",
				"options": _fill_options(aopts, arng, 1.5)
			}
	elif not won or new_army.is_empty():
		data["status"] = "lost"
	else:
		data["battles_won"] = int(data.get("battles_won", 0)) + 1
		var gold_gain: int = battle_gold(node)
		data["gold"] = int(data.get("gold", 0)) + gold_gain
		result["gold"] = gold_gain
		if str(node.get("kind", "")) != "boss":
			data["pending_reward"] = make_battle_reward(node, loader_ref())
			result["joined"] = join_next_stack()
		var steps: Array = steps_on_floor(int(node.get("floor", 0)))
		if int(node.get("step", 0)) >= steps.size() - 1:
			result["floor_cleared"] = str((FLOOR_LAYOUT[int(node.get("floor", 0))] as Dictionary)["medal"])
			var fr: Dictionary = ProgressionSystem.record_run_floor(floor_tier(int(node.get("floor", 0))), float(diff().get("glory", 1.0)))
			result["floor_glory"] = int(fr["glory"])
			result["floor_lvl_up"] = int(fr["new_lvl"]) if int(fr["new_lvl"]) > int(fr["prev_lvl"]) else 0
			data["floor"] = int(data.get("floor", 0)) + 1
			data["step"] = 0
			if int(data["floor"]) >= floor_count():
				data["status"] = "won"
			else:
				data["pending_camp"] = true
				data["camp_healed"] = false
				data["camp_hero_swapped"] = false
		else:
			data["step"] = int(data.get("step", 0)) + 1
			_maybe_roll_ambush(node_id)
	result["status"] = str(data["status"])
	if result["status"] != "active":
		ProgressionSystem.record_run_end(result["status"] == "won", int(data.get("battles_won", 0)), difficulty())
		result["gold_glory"] = convert_gold_to_glory()
		if is_weekly():
			data["weekly_score"] = weekly_score()
			data["weekly_result"] = ProgressionSystem.record_weekly_result(
				int((data["weekly"] as Dictionary).get("week", 0)), int(data["weekly_score"]),
				int(data.get("battles_won", 0)), result["status"] == "won", int(data.get("floor", 0)))
	save()
	return result


static func node_title(node: Dictionary) -> String:
	match str(node.get("kind", "battle")):
		"altar":
			return Loc.tr_pair("🕯️ Вівтар", "🕯️ Altar")
		"treasury":
			return Loc.tr_pair("💰 Скарбниця", "💰 Treasury")
		"riddle":
			return Loc.tr_pair("❓ Загадка", "❓ Riddle")
		"guard":
			return Loc.tr_pair("🛡️ Страж поверху", "🛡️ Floor Guardian")
		"boss":
			return Loc.tr_pair("👹 Бос Лабіринту", "👹 Labyrinth Boss")
		_:
			return Loc.tr_pair("⚔️ Бій", "⚔️ Battle")


# ───────────────────────── Camp (rest after a Guardian) ─────────────────────────

static func has_pending_camp() -> bool:
	return is_active() and bool(data.get("pending_camp", false))


## The player must answer a reward, a Riddle, an Ambush or the Camp before the next node opens.
static func is_map_blocked() -> bool:
	return has_pending_camp() or has_pending_reward() or has_pending_riddle() or has_pending_ambush()


static func is_battle_kind(kind: String) -> bool:
	return kind == "battle" or kind == "guard" or kind == "boss"


## Leaves the Camp for the next floor.
static func leave_camp() -> void:
	if not has_pending_camp():
		return
	data["pending_camp"] = false
	save()


## How many of each start stack fell: [{unitId, start, now, fallen}], in draft order.
## A stack that was wiped out completely is listed too (now = 0), so the Camp can bring it back.
static func fallen_by_stack() -> Array:
	var now: Dictionary = {}
	for slot_v in army():
		now[str((slot_v as Dictionary).get("unitId", ""))] = int((slot_v as Dictionary).get("count", 0))
	var out: Array = []
	for slot_v in (data.get("start_army", []) as Array):
		var slot: Dictionary = slot_v as Dictionary
		var uid: String = str(slot.get("unitId", ""))
		var start: int = int(slot.get("count", 0))
		var cur: int = int(now.get(uid, 0))
		out.append({ "unitId": uid, "start": start, "now": cur, "fallen": maxi(0, start - cur) })
	return out


## Units that "heal all" would bring back: half of the fallen in every stack, rounded up.
static func camp_heal_all_gain() -> int:
	var n: int = 0
	for f_v in fallen_by_stack():
		n += int(ceil(float(int((f_v as Dictionary)["fallen"])) * heal_share()))
	return n


## Applies the Camp choice. choice "all" = half of the fallen back in every stack;
## "one" = the stack unit_id fully restored. Returns the number of units brought back.
static func apply_camp(choice: String, unit_id: String = "") -> int:
	if not has_pending_camp() or bool(data.get("camp_healed", false)) or weekly_rule() == "no_heal":
		return 0
	var gained: int = 0
	var new_army: Array = []
	for f_v in fallen_by_stack():
		var f: Dictionary = f_v as Dictionary
		var back: int = 0
		if choice == "all":
			back = int(ceil(float(int(f["fallen"])) * heal_share()))
		elif choice == "one" and str(f["unitId"]) == unit_id:
			back = int(f["fallen"])
		var cnt: int = int(f["now"]) + back
		gained += back
		if cnt > 0:
			new_army.append({ "unitId": str(f["unitId"]), "count": cnt })
	if choice != "all" and choice != "one":
		return 0
	(data["build"] as Dictionary)["army"] = new_army
	data["camp_healed"] = true
	(data["history"] as Array).append({ "node": "camp_f%d" % int(data.get("floor", 0)), "won": true, "camp": choice, "gained": gained })
	save()
	return gained


# ───────────────────────── gold ─────────────────────────

static var _loader: DataLoader = null


static func loader_ref() -> DataLoader:
	if _loader == null:
		_loader = DataLoader.new()
		_loader.load_all("res://data/game_data.json")
	return _loader


static func gold() -> int:
	return int(data.get("gold", 0))


## Gold for a won battle: more for later battles, a bonus for a Guardian.
static func battle_gold(node: Dictionary) -> int:
	var g: int = 30 + 10 * maxi(0, int(node.get("battle_index", 0)))
	if str(node.get("kind", "")) == "guard":
		g += 60
	if weekly_rule() == "double_gold":
		g *= 2
	return g


static func floor_tier(floor_i: int) -> String:
	return str((FLOOR_LAYOUT[clampi(floor_i, 0, FLOOR_LAYOUT.size() - 1)] as Dictionary)["reward_tier"])


## A deterministic generator for a node: the same run seed gives the same rewards and riddles.
static func _node_rng(node_id: String, salt: int = 0) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(data.get("seed", 1)) * 31 + hash(node_id) + salt * 7919
	return rng


# ───────────────────────── rewards (1 of 3) ─────────────────────────

static func has_pending_reward() -> bool:
	return is_active() and not (data.get("pending_reward", {}) as Dictionary).is_empty()


static func pending_reward() -> Dictionary:
	return data.get("pending_reward", {}) as Dictionary


## After a won battle: 3 options. Ordinary battle: gold, reinforcements, a spell.
## Guardian: richer, with the floor's medal (🥉/🥈): big reinforcements, a talent, an artifact set.
static func make_battle_reward(node: Dictionary, loader: DataLoader) -> Dictionary:
	var f: int = int(node.get("floor", 0))
	var tier: String = floor_tier(f)
	var mult: float = float(TIER_MULT.get(tier, 1.0))
	var rng: RandomNumberGenerator = _node_rng(str(node.get("id", "")), 1)
	var opts: Array = []
	if str(node.get("kind", "")) == "guard":
		opts.append(_elite_option(rng))
		opts.append(_reinforce_option(rng, 0.35 * mult))
		opts.append(_talent_option(loader, rng) if rng.randf() < 0.5 else _artifact_option(loader, rng))
		var medal: String = str((FLOOR_LAYOUT[f] as Dictionary)["medal"])
		return { "title": Loc.tr_pair("%s Нагорода за Стража (%s)", "%s Guardian Reward (%s)") % [medal, _tier_label(tier)], "tier": tier, "options": _fill_options(opts, rng, mult) }
	opts.append({ "type": "gold", "amount": int(round(40.0 * mult)) })
	opts.append(_reinforce_option(rng, 0.2 * mult))
	opts.append(_spell_option(loader, rng, f))
	return { "title": Loc.tr_pair("🎁 Нагорода за бій: обери одне", "🎁 Battle Reward: Choose One"), "tier": tier, "options": _fill_options(opts, rng, mult) }


## Altar: a free spell, talent or artifact set.
static func make_altar_reward(node: Dictionary, loader: DataLoader) -> Dictionary:
	var f: int = int(node.get("floor", 0))
	var rng: RandomNumberGenerator = _node_rng(str(node.get("id", "")), 2)
	var mult: float = float(TIER_MULT.get(floor_tier(f), 1.0))
	var opts: Array = [_spell_option(loader, rng, f), _talent_option(loader, rng), _artifact_option(loader, rng)]
	return { "title": Loc.tr_pair("🕯️ Вівтар: дар на вибір", "🕯️ Altar: Choose a Gift"), "tier": floor_tier(f), "options": _fill_options(opts, rng, mult) }


static func _tier_label(tier: String) -> String:
	match tier:
		"silver": return Loc.tr_pair("срібна", "silver")
		"gold": return Loc.tr_pair("золота", "gold")
		_: return Loc.tr_pair("бронзова", "bronze")


## Options that could not be made (the spellbook is full, ...) become gold, so there are always 3.
static func _fill_options(opts: Array, rng: RandomNumberGenerator, mult: float) -> Array:
	var out: Array = []
	for o in opts:
		if typeof(o) == TYPE_DICTIONARY and not (o as Dictionary).is_empty():
			out.append(o)
		else:
			out.append({ "type": "gold", "amount": int(round(float(rng.randi_range(45, 65)) * mult)) })
	return out


static func _reinforce_option(rng: RandomNumberGenerator, share: float) -> Dictionary:
	var stacks: Array = army()
	if stacks.is_empty():
		return {}
	var slot: Dictionary = stacks[rng.randi() % stacks.size()]
	var start: int = _start_count(str(slot.get("unitId", "")))
	return { "type": "reinforce", "unitId": str(slot.get("unitId", "")), "count": maxi(1, int(ceil(float(maxi(start, 1)) * share))) }


## Guardian reward: turn one stack of the army into its elite version (same count).
static func _elite_option(rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for slot_v in army():
		var uid: String = str((slot_v as Dictionary).get("unitId", ""))
		if EliteUnits.has_elite(uid):
			pool.append(uid)
	if pool.is_empty():
		return {}
	return { "type": "elite", "unitId": str(pool[rng.randi() % pool.size()]) }


static func _start_count(unit_id: String) -> int:
	for s_v in (data.get("start_army", []) as Array):
		if str((s_v as Dictionary).get("unitId", "")) == unit_id:
			return int((s_v as Dictionary).get("count", 1))
	return 1


static func _spell_option(loader: DataLoader, rng: RandomNumberGenerator, floor_i: int = -1) -> Dictionary:
	var owned: Array = (data["build"] as Dictionary).get("spellIds", []) as Array
	if owned.size() >= MAX_SPELLS:
		return {}
	var f: int = floor_i if floor_i >= 0 else int(data.get("floor", 0))
	var max_lvl: int = max_spell_level_for_floor(f)
	var min_pref: int = 1 if f <= 0 else (2 if f == 1 else 3)
	var prof: Dictionary = ProgressionSystem.load_profile()
	var pref_pool: Array = []
	var tier_pool: Array = []
	var any_pool: Array = []
	for sp_v in (loader.raw_data.get("spells", []) as Array):
		var sp: Dictionary = sp_v as Dictionary
		var sid: String = str(sp.get("id", ""))
		var lvl: int = int(sp.get("level", 1))
		if not owned.has(sid) and ProgressionSystem.is_unlocked("spell", sid, prof):
			any_pool.append(sid)
			if lvl <= max_lvl:
				tier_pool.append(sid)
				if lvl >= min_pref:
					pref_pool.append(sid)
	var pick_from: Array = pref_pool if not pref_pool.is_empty() else (tier_pool if not tier_pool.is_empty() else any_pool)
	if pick_from.is_empty():
		return {}
	return { "type": "spell", "spellId": str(pick_from[rng.randi() % pick_from.size()]) }


static func _talent_option(loader: DataLoader, rng: RandomNumberGenerator) -> Dictionary:
	var owned: Array = (data["build"] as Dictionary).get("talentIds", []) as Array
	if owned.size() >= MAX_TALENTS:
		return {}
	var prof: Dictionary = ProgressionSystem.load_profile()
	var pool: Array = []
	for t_v in (loader.raw_data.get("talents", []) as Array):
		var tid: String = str((t_v as Dictionary).get("id", ""))
		if not owned.has(tid) and ProgressionSystem.is_unlocked("talent", tid, prof):
			pool.append(tid)
	if pool.is_empty():
		return {}
	return { "type": "talent", "talentId": str(pool[rng.randi() % pool.size()]) }


## One artifact piece the hero does not wear yet, from the unlocked sets. Half the time it
## continues a set the hero has started, so sets can be completed during a run.
static func _artifact_option(loader: DataLoader, rng: RandomNumberGenerator) -> Dictionary:
	var worn: Array = worn_artifacts()
	var prof: Dictionary = ProgressionSystem.load_profile()
	var started: Dictionary = {}
	for sp_v in ArtifactItems.set_progress(worn, loader):
		started[str(sp_v["set"])] = true
	var pool: Array = []
	var pool_started: Array = []
	for a_v in (loader.raw_data.get("artifactSets", []) as Array):
		var aid: String = str((a_v as Dictionary).get("id", ""))
		if not ProgressionSystem.is_unlocked("artifact", aid, prof):
			continue
		for pid in ArtifactItems.set_piece_ids(aid, loader):
			if worn.has(pid):
				continue
			pool.append(pid)
			if started.has(aid):
				pool_started.append(pid)
	if pool.is_empty():
		return {}
	var from: Array = pool_started if (not pool_started.is_empty() and rng.randf() < 0.5) else pool
	return { "type": "artifact", "pieceId": str(from[rng.randi() % from.size()]) }


## The pieces the hero wears. An older run that holds a whole set gets it as its 3 pieces.
static func worn_artifacts() -> Array:
	var build: Dictionary = data.get("build", {}) as Dictionary
	if typeof(build.get("artifacts")) != TYPE_ARRAY:
		build["artifacts"] = []
	var worn: Array = build["artifacts"] as Array
	var old_set: String = str(build.get("artifactSetId", ""))
	if old_set != "":
		for pid in ArtifactItems.set_piece_ids(old_set, loader_ref()):
			if not worn.has(pid):
				worn.append(pid)
		build["artifactSetId"] = ""
	return worn


## Text for a reward button.
static func describe_option(opt: Dictionary, loader: DataLoader) -> String:
	match str(opt.get("type", "")):
		"gold":
			return Loc.s("💰 Золото походу +%d") % int(opt.get("amount", 0))
		"reinforce":
			var u: Dictionary = loader.get_unit(str(opt.get("unitId", "")))
			return Loc.s("➕ Підкріплення: %s %s +%d") % [str(u.get("icon", "")), str(u.get("name", "")), int(opt.get("count", 0))]
		"spell":
			var sp: Dictionary = loader.get_spell(str(opt.get("spellId", "")))
			return Loc.s("📜 Нове закляття: %s %s\n%s") % [str(sp.get("icon", "🔮")), str(sp.get("name", "")), str(sp.get("desc", ""))]
		"talent":
			var t: Dictionary = loader.get_talent(str(opt.get("talentId", "")))
			return Loc.s("⭐ Талант: %s %s\n%s") % [str(t.get("icon", "")), str(t.get("name", "")), str(t.get("desc", ""))]
		"elite":
			var base_u: Dictionary = loader.get_unit(str(opt.get("unitId", "")))
			var el: Dictionary = loader.get_unit(EliteUnits.elite_id(str(opt.get("unitId", ""))))
			var spec: Dictionary = EliteUnits.ELITES.get(str(opt.get("unitId", "")), {}) as Dictionary
			return Loc.s("★ Елітний загін: %s %s стає «%s»\n+1 атака, +1 захист, +10%% здоров'я. %s") % [
				str(base_u.get("icon", "")), str(base_u.get("name", "")), str(el.get("name", "")), Loc.s(str(spec.get("text", "")))
			]
		"artifact":
			var p: Dictionary = ArtifactItems.get_piece(str(opt.get("pieceId", "")), loader)
			if p.is_empty():
				return "?"
			var worn: Array = worn_artifacts()
			var swap: String = ""
			for pid_v in worn:
				var o: Dictionary = ArtifactItems.get_piece(str(pid_v), loader)
				if str(o.get("slot", "")) == str(p["slot"]):
					swap = Loc.s(" (замість «%s»)") % str(o.get("name", ""))
			var after: Array = worn.duplicate()
			ArtifactItems.equip(after, str(p["id"]), loader)
			var set_line: String = ""
			for sp_v in ArtifactItems.set_progress(after, loader):
				if str(sp_v["set"]) == str(p["set"]):
					var sb: Dictionary = loader.get_artifact_set(str(p["set"])).get("setBonus", {}) as Dictionary
					set_line = "%s: %d/%d%s" % [str(sp_v["name"]), int(sp_v["have"]), int(sp_v["total"]),
						(Loc.s(" — повний сет! ") + ArtifactItems.describe_bonus(sb)) if bool(sp_v["complete"]) else (Loc.s(" (повний сет: ") + ArtifactItems.describe_bonus(sb) + ")")]
			return "%s %s · %s%s\n%s\n%s" % [str(p.get("icon", "🗡️")), str(p.get("name", "")), ArtifactItems.slot_name(str(p["slot"])), swap,
				ArtifactItems.describe_bonus(p.get("bonus", {}) as Dictionary), set_line]
	return "?"


## Takes option `index` of the pending reward. Returns false when there is none.
static func choose_reward(index: int) -> bool:
	if not has_pending_reward():
		return false
	var opts: Array = pending_reward().get("options", []) as Array
	if index < 0 or index >= opts.size():
		return false
	apply_option(opts[index] as Dictionary)
	data["pending_reward"] = {}
	save()
	return true


static func apply_option(opt: Dictionary) -> void:
	var build: Dictionary = data["build"] as Dictionary
	match str(opt.get("type", "")):
		"gold":
			data["gold"] = gold() + int(opt.get("amount", 0))
		"reinforce":
			add_units(str(opt.get("unitId", "")), int(opt.get("count", 0)))
		"elite":
			make_elite(str(opt.get("unitId", "")))
		"spell":
			var sp: Array = build.get("spellIds", []) as Array
			var sid: String = str(opt.get("spellId", ""))
			if sid != "" and not sp.has(sid) and sp.size() < MAX_SPELLS:
				sp.append(sid)
			build["spellIds"] = sp
		"talent":
			var tl: Array = build.get("talentIds", []) as Array
			var tid: String = str(opt.get("talentId", ""))
			if tid != "" and not tl.has(tid) and tl.size() < MAX_TALENTS:
				tl.append(tid)
			build["talentIds"] = tl
		"artifact":
			var worn: Array = worn_artifacts()
			var pid: String = str(opt.get("pieceId", ""))
			ArtifactItems.equip(worn, pid, loader_ref())
			var piece: Dictionary = ArtifactItems.get_piece(pid, loader_ref())
			for sp_v in ArtifactItems.set_progress(worn, loader_ref()):
				if str(sp_v["set"]) == str(piece.get("set", "")) and bool(sp_v["complete"]):
					ProgressionSystem.record_artifact_found(str(sp_v["set"])) # a whole set opens it in the draft


## Replaces a stack with its elite version everywhere in the run (army and start counts),
## so healing and hiring keep working for that stack.
static func make_elite(unit_id: String) -> void:
	if not EliteUnits.has_elite(unit_id):
		return
	var eid: String = EliteUnits.elite_id(unit_id)
	for key in ["start_army", "reserve"]:
		for s_v in (data.get(key, []) as Array):
			if str((s_v as Dictionary).get("unitId", "")) == unit_id:
				(s_v as Dictionary)["unitId"] = eid
	for slot_v in army():
		if str((slot_v as Dictionary).get("unitId", "")) == unit_id:
			(slot_v as Dictionary)["unitId"] = eid
	var found: Array = data.get("elites_found", []) as Array
	if not found.has(eid):
		found.append(eid)
	data["elites_found"] = found
	data["last_elite_glory"] = ProgressionSystem.record_elite_found(eid)


## Adds units to a stack; a stack that fell comes back in its draft place.
## After a won battle the next reserve stack joins the army at JOIN_SHARE of its full size.
## Returns { unitId, count, full } or {} when the reserve is empty.
static func join_next_stack() -> Dictionary:
	var reserve: Array = data.get("reserve", []) as Array
	if reserve.is_empty():
		return {}
	var slot: Dictionary = (reserve.pop_front() as Dictionary).duplicate()
	data["reserve"] = reserve
	var full: int = maxi(1, int(slot.get("count", 1)))
	var n: int = maxi(1, int(ceil(float(full) * JOIN_SHARE)))
	(data["start_army"] as Array).append({ "unitId": str(slot["unitId"]), "count": full })
	add_units(str(slot["unitId"]), n)
	return { "unitId": str(slot["unitId"]), "count": n, "full": full }


## The draft of a run leaves out RUN_REWARD_ONLY_TALENTS.
static func filter_run_talents(pool: Array) -> Array:
	var out: Array = []
	for t_v in pool:
		if not RUN_REWARD_ONLY_TALENTS.has(str((t_v as Dictionary).get("id", ""))):
			out.append(t_v)
	return out


static func reserve() -> Array:
	return data.get("reserve", []) as Array


## When the run ends, the gold left turns into Glory (once). Returns the Glory given.
static func convert_gold_to_glory() -> int:
	if bool(data.get("gold_converted", false)):
		return int(data.get("gold_glory", 0))
	var g: int = int(round(float(gold() / GOLD_PER_GLORY) * float(diff().get("glory", 1.0))))
	data["gold_converted"] = true
	data["gold_glory"] = g
	if g > 0:
		ProgressionSystem.add_glory(g)
	return g


static func add_units(unit_id: String, n: int) -> void:
	if unit_id == "" or n <= 0:
		return
	var cur: Dictionary = {}
	for slot_v in army():
		cur[str((slot_v as Dictionary).get("unitId", ""))] = int((slot_v as Dictionary).get("count", 0))
	cur[unit_id] = int(cur.get(unit_id, 0)) + n
	var new_army: Array = []
	for s_v in (data.get("start_army", []) as Array):
		var uid: String = str((s_v as Dictionary).get("unitId", ""))
		if int(cur.get(uid, 0)) > 0:
			new_army.append({ "unitId": uid, "count": int(cur[uid]) })
	(data["build"] as Dictionary)["army"] = new_army


# ───────────────────────── event nodes ─────────────────────────

static func has_pending_riddle() -> bool:
	return is_active() and not (data.get("pending_riddle", {}) as Dictionary).is_empty()


static func pending_riddle() -> Dictionary:
	return data.get("pending_riddle", {}) as Dictionary


static func _advance_step() -> void:
	data["step"] = int(data.get("step", 0)) + 1


## Visits a non-combat node (Altar, Treasury, Riddle). Returns a short result line for the map.
static func visit_event(node_id: String) -> String:
	if is_map_blocked():
		return ""
	var node: Dictionary = {}
	for n_v in available_nodes():
		if str((n_v as Dictionary).get("id", "")) == node_id:
			node = n_v as Dictionary
	if node.is_empty() or is_battle_kind(str(node.get("kind", ""))):
		return ""
	var mult: float = float(TIER_MULT.get(floor_tier(int(node.get("floor", 0))), 1.0))
	var msg: String = ""
	match str(node.get("kind", "")):
		"treasury":
			var rng: RandomNumberGenerator = _node_rng(node_id, 3)
			var g: int = int(round(float(rng.randi_range(60, 90)) * mult))
			data["gold"] = gold() + g
			msg = Loc.s("💰 Скарбниця: +%d золота походу") % g
		"altar":
			data["pending_reward"] = make_altar_reward(node, loader_ref())
			msg = Loc.s("🕯️ Вівтар: обери дар")
		"riddle":
			data["pending_riddle"] = make_riddle(node)
			msg = Loc.s("❓ Загадка")
	(data["history"] as Array).append({ "node": node_id, "won": true })
	_advance_step()
	_maybe_roll_ambush(node_id)
	save()
	return msg


# ───────────────────────── Rare Ambush: Ancient Colossus (1000 HP) ─────────────────────────

static func has_pending_ambush() -> bool:
	return is_active() and not (data.get("pending_ambush", {}) as Dictionary).is_empty()


static func pending_ambush() -> Dictionary:
	return data.get("pending_ambush", {}) as Dictionary


static func _maybe_roll_ambush(node_id: String) -> void:
	if bool(data.get("ambush_seen", false)) or int(data.get("floor", 0)) < 1:
		return
	var rng: RandomNumberGenerator = _node_rng(node_id, 77)
	if rng.randf() < AMBUSH_CHANCE:
		data["ambush_seen"] = true
		var flee_fee: int = int(round(float(gold()) * 0.25))
		data["pending_ambush"] = {
			"title": Loc.tr_pair("🗿 ЗАСІДКА! Древній Колос (1000 HP)", "🗿 AMBUSH! Ancient Colossus (1000 HP)"),
			"text": Loc.tr_pair(
				"Земля здригається — попереду прокинувся легендарний кам'яний титан-одинак з 1000 HP! Перемога принесе +180 золота, +80 Слави та легендарний трофей.",
				"The earth shakes — a legendary solitary stone titan with 1000 HP awakens ahead! Victory grants +180 Gold, +80 Glory, and a legendary trophy."
			),
			"flee_fee": flee_fee,
		}


static func begin_ambush() -> bool:
	if not has_pending_ambush():
		return false
	data["pending_ambush"] = {}
	data["current_node"] = "ambush_colossus"
	save()
	MatchState.mode = "run"
	MatchState.p1_build = (data["build"] as Dictionary).duplicate(true)
	MatchState.p2_build = {
		"heroId": "brinn",
		"army": [{ "unitId": "colossus_boss", "count": 1 }],
		"spellIds": ["stone_skin", "bloodlust"],
		"artifactSetId": "",
		"talentIds": [],
	}
	MatchState.custom_enemy_build = {}
	MatchState.daily_challenge = {}
	MatchState.arena_scenario = "chasm"
	return true


static func flee_ambush() -> String:
	if not has_pending_ambush():
		return ""
	var fee: int = mini(gold(), int(pending_ambush().get("flee_fee", 0)))
	data["gold"] = maxi(0, gold() - fee)
	data["pending_ambush"] = {}
	save()
	return Loc.tr_pair("🏃 Ти відступив від Древнього Колоса (-%d золота).", "🏃 You retreated from the Ancient Colossus (-%d Gold).") % fee


## 8 varied dark-fantasy Riddles & Encounters in the Labyrinth.
static func make_riddle(node: Dictionary) -> Dictionary:
	var f: int = int(node.get("floor", 0))
	var mult: float = float(TIER_MULT.get(floor_tier(f), 1.0))
	var rng: RandomNumberGenerator = _node_rng(str(node.get("id", "")), 4)
	var biggest: String = ""
	var best: int = -1
	for slot_v in army():
		var c: int = int((slot_v as Dictionary).get("count", 0))
		if c > best:
			best = c
			biggest = str((slot_v as Dictionary).get("unitId", ""))
	var u_name: String = str(loader_ref().get_unit(biggest).get("name", Loc.s("загін")))
	var loss20: int = maxi(1, int(ceil(float(maxi(best, 1)) * 0.2)))
	var loss15: int = maxi(1, int(ceil(float(maxi(best, 1)) * 0.15)))
	var kind_i: int = rng.randi() % 8
	var base: Dictionary = {
		"node": str(node.get("id", "")),
		"floor": f,
		"kind": kind_i,
		"risky_loss_unit": biggest,
		"risky_loss": loss20,
		"risky_gold": int(round(130.0 * mult)),
		"risky_win": rng.randf() < 0.62,
		"safe_gold": int(round(20.0 * mult)),
	}
	match kind_i:
		0: # Cursed Chest
			base["title"] = Loc.tr_pair("❓ Проклята скриня", "❓ Cursed Chest")
			base["text"] = Loc.tr_pair("У глухому куті стоїть стара скриня, обплетена чорними рунами. Відкрити її може бути небезпечно.", "An ancient chest wrapped in dark runes rests in a dead end. Opening it could be dangerous.")
			base["risky_label"] = Loc.tr_pair("🗝️ Відкрити скриню: шанс на %d золота, або %s втратить до %d", "🗝️ Open chest: chance for %d Gold, or %s loses up to %d") % [int(base["risky_gold"]), u_name, loss20]
			base["safe_label"] = Loc.tr_pair("🚶 Обійти обережно: +%d золота", "🚶 Walk past safely: +%d Gold") % int(base["safe_gold"])
		1: # Blood Well
			base["title"] = Loc.tr_pair("🩸 Колодязь Крові", "🩸 Blood Well")
			base["text"] = Loc.tr_pair("Темний колодязь шепоче: віддай частину війська — і отримаєш стародавній артефакт.", "A dark well whispers: sacrifice part of your stack to claim an ancient artifact.")
			base["risky_loss"] = loss15
			base["risky_win"] = true
			base["reward_type"] = "artifact"
			base["risky_label"] = Loc.tr_pair("🩸 Принести жертву (-%d %s): гарантований артефакт!", "🩸 Make sacrifice (-%d %s): guaranteed artifact!") % [loss15, u_name]
			base["safe_label"] = Loc.tr_pair("🚶 Пройти повз: +%d золота", "🚶 Pass by: +%d Gold") % int(base["safe_gold"])
		2: # Lost Grimoire
			base["title"] = Loc.tr_pair("📖 Загублений Гримуар", "📖 Lost Grimoire")
			base["text"] = Loc.tr_pair("На кам'яному пюпітрі лежить фоліант із мерехтливими рунами. Спробувати прочитати?", "A tome with shimmering runes lies on a stone lectern. Try to decipher it?")
			base["risky_loss"] = loss15
			base["risky_win"] = rng.randf() < 0.68
			base["reward_type"] = "spell"
			base["risky_label"] = Loc.tr_pair("📖 Розшифрувати (68%%): нове закляття, або удар рун (-%d %s)", "📖 Decipher (68%%): new spell, or rune blast (-%d %s)") % [loss15, u_name]
			base["safe_label"] = Loc.tr_pair("🚶 Продати уламки палітурки: +%d золота", "🚶 Sell the gilded scraps: +%d Gold") % int(base["safe_gold"])
		3: # Old Blacksmith
			var fee: int = mini(gold(), int(round(45.0 * mult)))
			base["title"] = Loc.tr_pair("🔨 Старий Коваль", "🔨 Old Blacksmith")
			base["text"] = Loc.tr_pair("Підземний коваль пропонує перекувати зброю і доукомплектувати твій загін за плату.", "An underground smith offers to reforge arms and reinforce your stack for a fee.")
			base["gold_cost"] = fee
			base["risky_win"] = true
			base["reward_type"] = "reinforce"
			base["risky_label"] = Loc.tr_pair("🔨 Заплатити %d золота: +25%% підкріплення для %s", "🔨 Pay %d Gold: +25%% reinforcements for %s") % [fee, u_name]
			base["safe_label"] = Loc.tr_pair("🚶 Подякувати й іти далі: +%d золота", "🚶 Decline and move on: +%d Gold") % int(base["safe_gold"])
		4: # Shadow Merchant
			var bet: int = mini(gold(), int(round(40.0 * mult)))
			base["title"] = Loc.tr_pair("🎭 Торговець Тінями", "🎭 Shadow Merchant")
			base["text"] = Loc.tr_pair("Закутаний у плащ незнайомець пропонує зіграти в кості на реліквію з Лабіринту.", "A cloaked stranger offers a game of dice for a Labyrinth relic.")
			base["gold_cost"] = bet
			base["risky_win"] = rng.randf() < 0.60
			base["reward_type"] = "artifact"
			base["risky_label"] = Loc.tr_pair("🎲 Поставити %d золота (60%%): артефакт, або втрата ставки", "🎲 Wager %d Gold (60%%): artifact, or lose your bet") % bet
			base["safe_label"] = Loc.tr_pair("🚶 Відмовитися: +%d золота", "🚶 Refuse: +%d Gold") % int(base["safe_gold"])
		5: # Captive Warrior
			base["title"] = Loc.tr_pair("⛓️ Полонений Воїн", "⛓️ Captive Warrior")
			base["text"] = Loc.tr_pair("У клітці над проваллям сидить поранений боєць. Замок виглядає як пастка.", "A wounded fighter sits in a hanging cage. The lock looks trapped.")
			base["risky_loss"] = loss15
			base["risky_win"] = rng.randf() < 0.70
			base["reward_type"] = "reinforce"
			base["risky_label"] = Loc.tr_pair("🔓 Звільнити (70%%): підкріплення +%s, або пастка (-%d)", "🔓 Free them (70%%): +%s reinforcements, or trap (-%d)") % [u_name, loss15]
			base["safe_label"] = Loc.tr_pair("🚶 Не ризикувати: +%d золота", "🚶 Don't risk it: +%d Gold") % int(base["safe_gold"])
		6: # Crystal Obelisk
			base["title"] = Loc.tr_pair("💎 Кришталевий Обеліск", "💎 Crystal Obelisk")
			base["text"] = Loc.tr_pair("Обеліск гуде від чистої магії. Дотик може наповнити книгу заклять і гаманець — або обпекти.", "An obelisk hums with raw magic. Touching it may grant a spell and gold — or shock you.")
			base["risky_loss"] = loss15
			base["risky_gold"] = int(round(100.0 * mult))
			base["risky_win"] = rng.randf() < 0.65
			base["reward_type"] = "spell_and_gold"
			base["risky_label"] = Loc.tr_pair("✨ Торкнутися (65%%): +%d золота і закляття, або розряд (-%d %s)", "✨ Touch it (65%%): +%d Gold & spell, or shock (-%d %s)") % [int(base["risky_gold"]), loss15, u_name]
			base["safe_label"] = Loc.tr_pair("🚶 Зібрати уламки кристалів: +%d золота", "🚶 Gather crystal shards: +%d Gold") % int(base["safe_gold"])
		_: # Collapsed Mine
			base["title"] = Loc.tr_pair("⛏️ Засипана Шахта", "⛏️ Collapsed Mine")
			base["text"] = Loc.tr_pair("За обвалом блищить жила золота, але стеля тріщить щосекунди.", "A gold vein glints beyond the rubble, but the ceiling groans ominously.")
			base["risky_gold"] = int(round(180.0 * mult))
			base["risky_win"] = rng.randf() < 0.55
			base["risky_label"] = Loc.tr_pair("⛏️ Розкопати (55%%): +%d золота, або обвал (-%d %s)", "⛏️ Excavate (55%%): +%d Gold, or cave-in (-%d %s)") % [int(base["risky_gold"]), loss20, u_name]
			base["safe_label"] = Loc.tr_pair("🚶 Підібрати самородки біля входу: +%d золота", "🚶 Pick up nuggets outside: +%d Gold") % int(base["safe_gold"])
	return base


static func _lose_riddle_units(uid: String, amount: int) -> int:
	var lost: int = 0
	var new_army: Array = []
	for slot_v in army():
		var slot: Dictionary = (slot_v as Dictionary).duplicate()
		if str(slot.get("unitId", "")) == uid:
			lost = mini(amount, maxi(0, int(slot.get("count", 0)) - 1)) # never wipes a stack
			slot["count"] = int(slot["count"]) - lost
		new_army.append(slot)
	(data["build"] as Dictionary)["army"] = new_army
	return lost


## risky = take the risky choice; otherwise take the safe gold. Returns the result line.
static func answer_riddle(risky: bool) -> String:
	if not has_pending_riddle():
		return ""
	var r: Dictionary = pending_riddle()
	var msg: String = ""
	var rng: RandomNumberGenerator = _node_rng(str(r.get("node", "")), 14)
	var uid: String = str(r.get("risky_loss_unit", ""))
	var u_name: String = str(loader_ref().get_unit(uid).get("name", uid))
	var f: int = int(r.get("floor", int(data.get("floor", 0))))
	if not risky:
		data["gold"] = gold() + int(r.get("safe_gold", 0))
		msg = Loc.tr_pair("Ти обрав безпечний шлях і отримав +%d золота.", "You chose the safe path and gained +%d Gold.") % int(r.get("safe_gold", 0))
	else:
		var rtype: String = str(r.get("reward_type", "gold"))
		var kind_i: int = int(r.get("kind", 0))
		var cost: int = int(r.get("gold_cost", 0))
		if cost > 0:
			data["gold"] = maxi(0, gold() - cost)
		if kind_i == 1: # Blood Well: guaranteed sacrifice -> artifact
			var lost: int = _lose_riddle_units(uid, int(r.get("risky_loss", 1)))
			var aopt: Dictionary = _artifact_option(loader_ref(), rng)
			if not aopt.is_empty():
				apply_option(aopt)
				var p: Dictionary = ArtifactItems.get_piece(str(aopt["pieceId"]), loader_ref())
				msg = Loc.tr_pair("🩸 Колодязь прийняв жертву (-%d %s) і дарував артефакт: %s!", "🩸 The well accepted your sacrifice (-%d %s) and granted: %s!") % [lost, u_name, str(p.get("name", ""))]
			else:
				data["gold"] = gold() + int(r.get("risky_gold", 130))
				msg = Loc.tr_pair("🩸 Колодязь прийняв жертву (-%d %s) і віддав +%d золота.", "🩸 The well accepted your sacrifice (-%d %s) and yielded +%d Gold.") % [lost, u_name, int(r.get("risky_gold", 130))]
		elif bool(r.get("risky_win", false)):
			match rtype:
				"spell":
					var sopt: Dictionary = _spell_option(loader_ref(), rng, f)
					if not sopt.is_empty():
						apply_option(sopt)
						var sp: Dictionary = loader_ref().get_spell(str(sopt["spellId"]))
						msg = Loc.tr_pair("📖 Успіх! Вивчено нове закляття: %s!", "📖 Success! Learned new spell: %s!") % str(sp.get("name", ""))
					else:
						data["gold"] = gold() + int(r.get("risky_gold", 100))
						msg = Loc.tr_pair("📖 Книга заклять повна — ти забрав +%d золота!", "📖 Spellbook full — claimed +%d Gold!") % int(r.get("risky_gold", 100))
				"artifact":
					var aopt2: Dictionary = _artifact_option(loader_ref(), rng)
					if not aopt2.is_empty():
						apply_option(aopt2)
						var p2: Dictionary = ArtifactItems.get_piece(str(aopt2["pieceId"]), loader_ref())
						msg = Loc.tr_pair("🎭 Удача! Ти отримав артефакт: %s!", "🎭 Lucky roll! You received: %s!") % str(p2.get("name", ""))
					else:
						data["gold"] = gold() + int(r.get("risky_gold", 130))
						msg = Loc.tr_pair("🎭 Удача! Ти виграв +%d золота!", "🎭 Lucky roll! You won +%d Gold!") % int(r.get("risky_gold", 130))
				"reinforce":
					var gain: int = maxi(1, int(ceil(float(maxi(_start_count(uid), 1)) * 0.25)))
					add_units(uid, gain)
					msg = Loc.tr_pair("⚔️ Підкріплення! %s +%d приєднався до армії.", "⚔️ Reinforcements! +%d %s joined your army.") % ([u_name, gain] if not Loc.is_en() else [gain, u_name])
				"spell_and_gold":
					var g_add: int = int(r.get("risky_gold", 100))
					data["gold"] = gold() + g_add
					var sopt2: Dictionary = _spell_option(loader_ref(), rng, f)
					if not sopt2.is_empty():
						apply_option(sopt2)
						var sp2: Dictionary = loader_ref().get_spell(str(sopt2["spellId"]))
						msg = Loc.tr_pair("💎 Обеліск спалахнув! +%d золота і закляття «%s»!", "💎 The obelisk flared! +%d Gold and spell «%s»!") % [g_add, str(sp2.get("name", ""))]
					else:
						msg = Loc.tr_pair("💎 Обеліск спалахнув! +%d золота.", "💎 The obelisk flared! +%d Gold.") % g_add
				_:
					data["gold"] = gold() + int(r.get("risky_gold", 130))
					msg = Loc.tr_pair("✨ Успіх! Ти здобув +%d золота.", "✨ Success! You found +%d Gold.") % int(r.get("risky_gold", 130))
		else:
			if cost > 0:
				msg = Loc.tr_pair("🎭 Не пощастило — ти втратив %d золота.", "🎭 Bad luck — you lost %d Gold.") % cost
			else:
				var lost2: int = _lose_riddle_units(uid, int(r.get("risky_loss", 1)))
				msg = Loc.tr_pair("💀 Пастка спрацювала! %s втрачає %d.", "💀 Trap sprung! %s lost %d.") % [u_name, lost2]
	data["pending_riddle"] = {}
	save()
	return msg


# ───────────────────────── Camp: hiring and hero swap ─────────────────────────

static func hire_cost(unit_id: String) -> int:
	var u: Dictionary = loader_ref().get_unit(unit_id)
	return 10 + 15 * int(u.get("tier", 1))


static func hire_count(unit_id: String) -> int:
	return maxi(1, int(ceil(float(_start_count(unit_id)) * HIRE_SHARE)))


## Camp: buy reinforcements for one stack (also brings a fallen stack back). Returns true if paid.
static func hire(unit_id: String) -> bool:
	if not has_pending_camp():
		return false
	var cost: int = hire_cost(unit_id)
	if gold() < cost or _start_count(unit_id) <= 0:
		return false
	var known: bool = false
	for s_v in (data.get("start_army", []) as Array):
		if str((s_v as Dictionary).get("unitId", "")) == unit_id:
			known = true
	if not known:
		return false
	data["gold"] = gold() - cost
	add_units(unit_id, hire_count(unit_id))
	save()
	return true


## 3 heroes to swap to in this Camp (not the current one), the same each time it is opened.
static func hero_swap_offers(loader: DataLoader) -> Array:
	var cur: String = str((data["build"] as Dictionary).get("heroId", ""))
	var pool: Array = []
	for h_v in (loader.raw_data.get("heroes", []) as Array):
		var hid: String = str((h_v as Dictionary).get("id", ""))
		if hid != cur:
			pool.append(hid)
	var rng: RandomNumberGenerator = _node_rng("camp_f%d" % int(data.get("floor", 0)), 5)
	_shuffle(pool, rng)
	return pool.slice(0, 3)


## Swaps the hero once per Camp; the army stays, the hero's signature spell is swapped too.
static func swap_hero(hero_id: String, loader: DataLoader) -> bool:
	if not has_pending_camp() or bool(data.get("camp_hero_swapped", false)):
		return false
	if not hero_swap_offers(loader).has(hero_id):
		return false
	var build: Dictionary = data["build"] as Dictionary
	var old_sig: String = str(loader.get_hero(str(build.get("heroId", ""))).get("signatureSpell", ""))
	var new_sig: String = str(loader.get_hero(hero_id).get("signatureSpell", ""))
	var spells: Array = []
	for sid_v in (build.get("spellIds", []) as Array):
		if str(sid_v) != old_sig:
			spells.append(str(sid_v))
	if new_sig != "" and not spells.has(new_sig):
		spells.insert(0, new_sig)
	build["spellIds"] = spells
	build["heroId"] = hero_id
	build["useAltPassive"] = false
	data["camp_hero_swapped"] = true
	save()
	return true


# ───────────────────────── Camp: elites from the collection ─────────────────────────

## Stacks of the army that can become elite in the Camp: their elite is already in the collection.
static func elite_upgrade_offers() -> Array:
	var out: Array = []
	var prof: Dictionary = ProgressionSystem.load_profile()
	for s_v in (data.get("start_army", []) as Array):
		var uid: String = str((s_v as Dictionary).get("unitId", ""))
		if EliteUnits.has_elite(uid) and ProgressionSystem.has_elite(EliteUnits.elite_id(uid), prof):
			out.append(uid)
	return out


static func elite_upgrade_cost(unit_id: String) -> int:
	return 40 + 20 * int(loader_ref().get_unit(unit_id).get("tier", 1))


## Camp: turns a stack into its collected elite for gold. Returns true if paid.
static func buy_elite_upgrade(unit_id: String) -> bool:
	if not has_pending_camp() or not elite_upgrade_offers().has(unit_id):
		return false
	var cost: int = elite_upgrade_cost(unit_id)
	if gold() < cost:
		return false
	data["gold"] = gold() - cost
	make_elite(unit_id)
	save()
	return true


# ───────────────────────── Weekly challenge ─────────────────────────
## One run a week, the same for every player: the map, enemies, rewards and draft offers
## come from the week number, plus one rule of the week. The best score stays on the device.

const WEEKLY_RULES: Array[Dictionary] = [
	{ "id": "mana_x2", "icon": "🔮", "name": "Тиждень магії", "desc": "Мана обох героїв ×2 у кожному бою." },
	{ "id": "elite_enemies", "icon": "⭐", "name": "Тиждень еліти", "desc": "Усі вороги ведуть елітні війська, де вони є." },
	{ "id": "no_heal", "icon": "🩸", "name": "Тиждень без лікування", "desc": "У Таборі не лікують, лише наймають за золото." },
	{ "id": "double_gold", "icon": "💰", "name": "Тиждень скарбів", "desc": "Золото за бої ×2." },
]


## Weeks since 1970, counted from Monday (1970-01-01 was a Thursday).
static func week_index(unix_time: float = -1.0) -> int:
	var t: float = unix_time if unix_time >= 0.0 else Time.get_unix_time_from_system()
	@warning_ignore("integer_division")
	return (int(t / 86400.0) + 3) / 7


static func weekly_config(week: int = -1) -> Dictionary:
	var w: int = week if week >= 0 else week_index()
	var rule: Dictionary = WEEKLY_RULES[w % WEEKLY_RULES.size()]
	var monday: int = (w * 7 - 3) * 86400
	return {
		"week": w,
		"seed": 100000 + (w * 7919) % 900000,
		"rule": str(rule["id"]),
		"rule_icon": str(rule["icon"]),
		"rule_name": Loc.s(str(rule["name"])),
		"rule_desc": Loc.s(str(rule["desc"])),
		"from": Time.get_date_string_from_unix_time(monday),
		"to": Time.get_date_string_from_unix_time(monday + 6 * 86400),
	}


static func is_weekly() -> bool:
	return not (data.get("weekly", {}) as Dictionary).is_empty()


static func weekly_rule() -> String:
	return str((data.get("weekly", {}) as Dictionary).get("rule", ""))


## Score: battles and floors, the army that is left, and speed.
static func weekly_score() -> int:
	var start_total: int = 0
	for s_v in (data.get("start_army", []) as Array):
		start_total += int((s_v as Dictionary).get("count", 0))
	var left_share: float = float(army_unit_total()) / float(maxi(1, start_total))
	var score: int = int(data.get("battles_won", 0)) * 300 + int(data.get("floor", 0)) * 500
	score += int(round(left_share * 1000.0))
	if str(data.get("status", "")) == "won":
		score += 1000
	score += maxi(0, 70 - int(data.get("rounds_total", 0))) * 10
	return score


static func weekly_share_text() -> String:
	var w: Dictionary = data.get("weekly", {}) as Dictionary
	return Loc.s("FATEHEX • Тижневий виклик %s–%s\n%s %s\nБоїв: %d / %d • Очки: %d") % [
		str(w.get("from", "")), str(w.get("to", "")), str(w.get("rule_icon", "")), str(w.get("rule_name", "")),
		int(data.get("battles_won", 0)), total_battles(), int(data.get("weekly_score", weekly_score()))
	]
