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

## Enemy army size relative to a normal draft army (baseStack), per battle 1..7.
## A first guess so the run is playable; the real balance pass comes at the end, as agreed.
const ENEMY_POWER: Array[float] = [0.35, 0.42, 0.55, 0.70, 0.85, 0.90, 1.10]
## Camp after a floor's Guardian: share of the fallen that comes back with "heal all".
const CAMP_HEAL_SHARE: float = 0.5
const ARENAS: Array[String] = ["ruins", "pass", "plains", "altar"]

## The active run ({} when there is none). Loaded lazily from disk by ensure_loaded().
static var data: Dictionary = {}


# ───────────────────────── lifecycle ─────────────────────────

static func total_battles() -> int:
	var n: int = 0
	for f in FLOOR_LAYOUT:
		n += int(f["steps"]) + 1
	return n


## Starts a new run with the player's drafted build and saves it. run_seed 0 = random seed.
static func start_new_run(player_build: Dictionary, loader: DataLoader, run_seed: int = 0) -> Dictionary:
	if run_seed <= 0:
		run_seed = randi_range(100000, 999999)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = run_seed
	var army: Array = []
	for slot_v in (player_build.get("army", []) as Array):
		var slot: Dictionary = slot_v as Dictionary
		army.append({ "unitId": str(slot.get("unitId", "")), "count": int(slot.get("count", 1)) })
	var build: Dictionary = player_build.duplicate(true)
	build["army"] = army
	data = {
		"version": VERSION,
		"seed": run_seed,
		"status": "active",          # "active" | "won" | "lost"
		"build": build,              # current player build; build.army shrinks with losses
		"start_army": army.duplicate(true),
		"floors": generate_floors(loader, rng, str(loader.get_hero(str(build.get("heroId", ""))).get("faction", ""))),
		"floor": 0,                  # current floor index
		"step": 0,                   # current step index on that floor (the end fight is the last step)
		"current_node": "",          # node id of the battle being fought, "" on the map
		"pending_camp": false,       # true after a Guardian falls: the Camp choice waits on the map
		"battles_won": 0,
		"history": [],               # [{ node, won, lost_units }]
	}
	save()
	return data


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
			for c in range(int(layout["choices"])):
				var fac: String = pool[c % pool.size()]
				nodes.append(_make_node("f%ds%dn%d" % [f, s, c], "battle", f, s, battle_idx, fac, loader, rng))
			steps.append(nodes)
			battle_idx += 1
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
	var power: float = ENEMY_POWER[mini(battle_idx, ENEMY_POWER.size() - 1)]
	return {
		"id": id,
		"kind": kind,                 # "battle" | "guard" | "boss"
		"floor": floor_i,
		"step": step_i,
		"battle_index": battle_idx,   # 0..6
		"faction": faction,
		"arena": ARENAS[rng.randi() % ARENAS.size()],
		"enemy_build": make_enemy_build(loader, rng, faction, power, kind),
	}


## An AI army of one faction: its hero, one stack per tier, stack sizes = baseStack * power.
## Guardians and the Boss bring every tier; early ordinary fights bring only the lower tiers.
static func make_enemy_build(loader: DataLoader, rng: RandomNumberGenerator, faction: String, power: float, kind: String) -> Dictionary:
	var heroes: Array = []
	for h_v in (loader.raw_data.get("heroes", []) as Array):
		if str((h_v as Dictionary).get("faction", "")) == faction:
			heroes.append(h_v)
	if heroes.is_empty():
		heroes = (loader.raw_data.get("heroes", []) as Array).duplicate()
	var hero: Dictionary = heroes[rng.randi() % heroes.size()]

	var max_tier: int = 7
	if kind == "battle":
		# Battles 1-2 hold tiers 1-5, battles 4-6 tiers 1-6: the enemy grows with the floor.
		max_tier = 5 if power < 0.6 else (6 if power < 1.0 else 7)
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
		army.append({ "unitId": str(chosen.get("id", "")), "count": cnt })

	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if sig != "":
		spell_ids.append(sig)
	var spells: Array = (loader.raw_data.get("spells", []) as Array).duplicate()
	_shuffle(spells, rng)
	for sp_v in spells:
		if spell_ids.size() >= MatchState.DRAFT_SPELL_PICKS + 1:
			break
		var sid: String = str((sp_v as Dictionary).get("id", ""))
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
	if node.is_empty() or army().is_empty() or has_pending_camp():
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
static func finish_battle(won: bool, survivors: Array) -> Dictionary:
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
	data["current_node"] = ""
	if not won or new_army.is_empty():
		data["status"] = "lost"
	else:
		data["battles_won"] = int(data.get("battles_won", 0)) + 1
		var steps: Array = steps_on_floor(int(node.get("floor", 0)))
		if int(node.get("step", 0)) >= steps.size() - 1:
			result["floor_cleared"] = str((FLOOR_LAYOUT[int(node.get("floor", 0))] as Dictionary)["medal"])
			data["floor"] = int(data.get("floor", 0)) + 1
			data["step"] = 0
			if int(data["floor"]) >= floor_count():
				data["status"] = "won"
			else:
				data["pending_camp"] = true
		else:
			data["step"] = int(data.get("step", 0)) + 1
	result["status"] = str(data["status"])
	save()
	return result


static func node_title(node: Dictionary) -> String:
	match str(node.get("kind", "battle")):
		"guard":
			return "🛡️ Страж поверху"
		"boss":
			return "👹 Бос Лабіринту"
		_:
			return "⚔️ Бій"


# ───────────────────────── Camp (rest after a Guardian) ─────────────────────────

static func has_pending_camp() -> bool:
	return is_active() and bool(data.get("pending_camp", false))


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
		n += int(ceil(float(int((f_v as Dictionary)["fallen"])) * CAMP_HEAL_SHARE))
	return n


## Applies the Camp choice. choice "all" = half of the fallen back in every stack;
## "one" = the stack unit_id fully restored. Returns the number of units brought back.
static func apply_camp(choice: String, unit_id: String = "") -> int:
	if not has_pending_camp():
		return 0
	var gained: int = 0
	var new_army: Array = []
	for f_v in fallen_by_stack():
		var f: Dictionary = f_v as Dictionary
		var back: int = 0
		if choice == "all":
			back = int(ceil(float(int(f["fallen"])) * CAMP_HEAL_SHARE))
		elif choice == "one" and str(f["unitId"]) == unit_id:
			back = int(f["fallen"])
		var cnt: int = int(f["now"]) + back
		gained += back
		if cnt > 0:
			new_army.append({ "unitId": str(f["unitId"]), "count": cnt })
	if choice != "all" and choice != "one":
		return 0
	(data["build"] as Dictionary)["army"] = new_army
	data["pending_camp"] = false
	(data["history"] as Array).append({ "node": "camp_f%d" % int(data.get("floor", 0)), "won": true, "camp": choice, "gained": gained })
	save()
	return gained
