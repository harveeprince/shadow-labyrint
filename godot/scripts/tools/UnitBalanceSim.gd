extends SceneTree
## Unit balance report (headless engine, AI on both sides, no hero stats, no spells).
##   godot --headless --path godot --script res://scripts/tools/UnitBalanceSim.gd
## 1) Tier duels: every pair of same-tier units, one stack each at baseStack, both sides.
##    Prints each unit's win rate inside its tier (50% = average for the tier).
## 2) Faction wars: each faction's 7 tiers at baseStack vs every other faction.
## 3) Spell table: damage per mana of damage spells at spell power 3 and 6.
## Note: the headless engine ignores most unit abilities, so read 1-2 together with abilities.

const SEEDS: int = 80


func _init() -> void:
	ProgressionSystem.save_path_override = "user://sim_prog.json"
	var loader := DataLoader.new()
	loader.load_all("res://data/game_data.json")
	var units: Array = loader.raw_data["units"]
	var only: String = OS.get_environment("PART")
	if only == "" or only == "duels":
		_tier_duels(units, loader)
	if only == "" or only == "factions":
		_faction_wars(units, loader)
	if only == "" or only == "spells":
		_spell_table(loader)
	quit()


static func _build(army: Array, hero_id: String = "") -> Dictionary:
	return {"heroId": hero_id, "army": army, "spells": [], "talents": [], "artifacts": []}


static func _play(a: Array, b: Array, loader: DataLoader, seed_val: int, ha: String = "", hb: String = "") -> int:
	var eng := BattleEngine.new()
	eng.setup_match(_build(a, ha), _build(b, hb), loader, seed_val)
	var t: int = 0
	while eng.winner == -1 and t < 2000:
		eng.step_ai_turn()
		t += 1
	return eng.winner


func _tier_duels(units: Array, loader: DataLoader) -> void:
	print("== Tier duels (win rate inside tier) ==")
	for tier in range(1, 8):
		var list: Array = []
		for u in units:
			if int(u["tier"]) == tier:
				list.append(u)
		var wins: Dictionary = {}
		var games: Dictionary = {}
		for i in range(list.size()):
			for j in range(i + 1, list.size()):
				var a: Dictionary = list[i]
				var b: Dictionary = list[j]
				for s in range(SEEDS):
					var swap: bool = s % 2 == 1
					var sa: Array = [{"unitId": a["id"], "count": int(a["baseStack"])}]
					var sb: Array = [{"unitId": b["id"], "count": int(b["baseStack"])}]
					var w: int = _play(sb if swap else sa, sa if swap else sb, loader, 777 + s * 13 + i * 101 + j)
					var a_won: bool = (w == 0 and not swap) or (w == 1 and swap)
					var b_won: bool = (w == 1 and not swap) or (w == 0 and swap)
					wins[a["id"]] = int(wins.get(a["id"], 0)) + (1 if a_won else 0)
					wins[b["id"]] = int(wins.get(b["id"], 0)) + (1 if b_won else 0)
					games[a["id"]] = int(games.get(a["id"], 0)) + 1
					games[b["id"]] = int(games.get(b["id"], 0)) + 1
		var line: String = "T%d:" % tier
		for u in list:
			line += "  %s %d%%" % [u["id"], roundi(100.0 * int(wins.get(u["id"], 0)) / maxf(1.0, int(games.get(u["id"], 0))))]
		print(line)


func _faction_wars(units: Array, loader: DataLoader) -> void:
	var with_heroes: bool = OS.get_environment("HEROES") == "1"
	print("== Faction wars (7 tiers at baseStack, %s) ==" % ("faction heroes" if with_heroes else "no hero"))
	var facs: Array = ["humans", "tieflings", "elves", "dwarves"]
	var heroes: Dictionary = {}
	for f in facs:
		heroes[f] = []
		for h in loader.raw_data["heroes"]:
			if str(h["faction"]) == f:
				heroes[f].append(str(h["id"]))
	var armies: Dictionary = {}
	for f in facs:
		var arr: Array = []
		for tier in range(1, 8):
			for u in units:
				if str(u["faction"]) == f and int(u["tier"]) == tier:
					arr.append({"unitId": u["id"], "count": int(u["baseStack"])})
		armies[f] = arr
	var total: Dictionary = {}
	for i in range(facs.size()):
		for j in range(i + 1, facs.size()):
			var wa: int = 0
			for s in range(SEEDS):
				var swap: bool = s % 2 == 1
				var hi: String = heroes[facs[i]][s % heroes[facs[i]].size()] if with_heroes else ""
				var hj: String = heroes[facs[j]][(s / 2) % heroes[facs[j]].size()] if with_heroes else ""
				var w: int = _play(armies[facs[j]] if swap else armies[facs[i]], armies[facs[i]] if swap else armies[facs[j]], loader, 4242 + s * 7, hj if swap else hi, hi if swap else hj)
				if (w == 0 and not swap) or (w == 1 and swap):
					wa += 1
			print("  %s vs %s: %d%%" % [facs[i], facs[j], roundi(100.0 * wa / SEEDS)])
			total[facs[i]] = int(total.get(facs[i], 0)) + wa
			total[facs[j]] = int(total.get(facs[j], 0)) + SEEDS - wa
	for f in facs:
		print("  %s overall %d%%" % [f, roundi(100.0 * int(total.get(f, 0)) / (SEEDS * 3.0))])


func _spell_table(loader: DataLoader) -> void:
	print("== Damage spells: damage per mana (SP 3 / SP 6) ==")
	for sp in loader.raw_data["spells"]:
		if str(sp.get("type", "")) != "damage" and not str(sp.get("type", "")).contains("damage"):
			continue
		var mana: float = maxf(1.0, float(sp.get("mana", 1)))
		var d3: float = float(sp.get("basePower", 0)) + 3.0 * float(sp.get("spMult", 0))
		var d6: float = float(sp.get("basePower", 0)) + 6.0 * float(sp.get("spMult", 0))
		print("  %s (%s, lvl %d, %d mana, target %s): %d / %d dmg -> %.1f / %.1f per mana" % [sp["id"], sp.get("type", ""), int(sp.get("level", 0)), int(mana), sp.get("target", ""), d3, d6, d3 / mana, d6 / mana])
