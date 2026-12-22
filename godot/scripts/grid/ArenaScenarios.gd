class_name ArenaScenarios
extends RefCounted

## 4 tactical battlefield scenarios for FATEHEX (11x9 hex arena):
## - ruins:  Classic Forest Ruins (4 central pillars)
## - pass:   Mountain Pass (chokepoint wall with 3-hex center gap)
## - plains: Open Plains (minimal obstacles for fast flank rushes)
## - altar:  Runic Altar (4 corner obelisks + 3 interactive Rune Power hexes)
## - swamp:  Bog Marsh (bog hexes stop ground units)
## - canyon: Twisted Canyon (two offset walls + thorns in the lanes)
## - bramble: Bramble Grove (thorn ring around a central stone)
## - river:  River Fords (a river splits the field; ground units cross only at 2 fords)
## - chasm:  The Rift (a broken chasm with two crossings, rock ridges)
## - forest: Old Forest (groves give cover from arrows, rock ridges)
##
## Big terrain ("terrain": cell -> type) covers several hexes, HoMM-style:
## - river / chasm: nobody can stand there; ground units go around (flyers fly over)
## - ford:   a shallow crossing in a river, walkable
## - ridge:  a rocky ridge, solid like a stone
## - forest: walkable; a stack standing in the forest takes less damage from shooters
##
## Besides solid obstacles a map can have "hazards" (passable hexes with an effect):
## - bog:    a ground unit that steps in must stop there (flyers ignore it)
## - thorns: a stack that ends its move on it loses 10% of its health (never the last creature)

const SCENARIO_ORDER: Array[String] = ["random", "ruins", "pass", "plains", "altar", "swamp", "canyon", "bramble", "river", "chasm", "forest"]
## Every real map (what "random" picks from)
const ALL_IDS: Array[String] = ["ruins", "pass", "plains", "altar", "swamp", "canyon", "bramble", "river", "chasm", "forest"]

const THORNS_DMG_PCT: float = 0.10
## Forest cover: a stack in the forest takes this much less damage from shots.
const FOREST_COVER_PCT: float = 0.25
## Terrain types nobody can stand on (they join the obstacles).
const SOLID_TERRAIN: Array[String] = ["river", "chasm", "ridge"]


## Solid hexes of a scenario: its stones plus river, chasm and ridge terrain.
static func solid_cells(scenario: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for c in (scenario.get("obstacles", []) as Array):
		out[c as Vector2i] = true
	var terr: Dictionary = scenario.get("terrain", {}) as Dictionary
	for c in terr.keys():
		if str(terr[c]) in SOLID_TERRAIN:
			out[c as Vector2i] = true
	return out


## Passable hexes with an effect: bog / thorns plus forest terrain.
static func hazard_cells(scenario: Dictionary) -> Dictionary:
	var out: Dictionary = (scenario.get("hazards", {}) as Dictionary).duplicate()
	var terr: Dictionary = scenario.get("terrain", {}) as Dictionary
	for c in terr.keys():
		if str(terr[c]) == "forest":
			out[c as Vector2i] = "forest"
	return out


static func get_terrain_info(terrain_type: String) -> Dictionary:
	match terrain_type:
		"river":
			return { "name": Loc.tr_pair("🌊 Річка", "🌊 River"), "desc": Loc.tr_pair("Тут не можна стояти. Наземні загони переходять лише вбрід, літуни перелітають.", "Impassable. Ground units cross at fords; flyers pass over.") }
		"ford":
			return { "name": Loc.tr_pair("🪨 Брід", "🪨 Ford"), "desc": Loc.tr_pair("Мілке місце: тут річку можна перейти пішки.", "Shallow crossing: ground units can walk across.") }
		"chasm":
			return { "name": Loc.tr_pair("🕳️ Розлом", "🕳️ Chasm"), "desc": Loc.tr_pair("Прірва: наземні загони обходять її, літуни перелітають.", "Abyss: ground units must go around; flyers pass over.") }
		"ridge":
			return { "name": Loc.tr_pair("⛰️ Скелі", "⛰️ Ridge"), "desc": Loc.tr_pair("Скелястий кряж: пройти не можна, лише перелетіти.", "Rocky ridge: impassable on foot, flyers pass over.") }
		"forest":
			return get_hazard_info("forest")
		_:
			return {}


## Builds a terrain dictionary from {type: [cells]}.
static func _terrain(groups: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for t in groups.keys():
		for c in (groups[t] as Array):
			out[c as Vector2i] = str(t)
	return out


static func resolve_id(selected_id: String) -> String:
	if selected_id == "random":
		return ALL_IDS[randi() % ALL_IDS.size()]
	if selected_id in ALL_IDS:
		return selected_id
	return "ruins"


## Bog hexes of a hazards map, in the form HexMath.get_reachable_hexes() takes as `stop`.
static func stop_cells(hazards: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in hazards.keys():
		if str(hazards[k]) == "bog":
			out[k] = true
	return out


static func get_hazard_info(hazard_type: String) -> Dictionary:
	match hazard_type:
		"bog":
			return {
				"name": Loc.tr_pair("🟫 Болото", "🟫 Bog"),
				"desc": Loc.tr_pair("Наземний загін, що зайшов у болото, зупиняється. Літуни пролітають.", "Ground units stepping into a bog stop immediately. Flyers ignore it."),
				"color": Color(0.36, 0.44, 0.20, 1.0)
			}
		"forest":
			return {
				"name": Loc.tr_pair("🌲 Ліс", "🌲 Forest"),
				"desc": Loc.tr_pair("Загін у лісі отримує на %d%% менше шкоди від пострілів.", "Units in forest take %d%% less ranged damage.") % int(round(FOREST_COVER_PCT * 100.0)),
				"color": Color(0.16, 0.34, 0.14, 1.0)
			}
		"thorns":
			return {
				"name": Loc.tr_pair("🌵 Терни", "🌵 Thorns"),
				"desc": Loc.tr_pair("Загін, що закінчує рух на тернах, втрачає 10% здоров'я (останню істоту не вбиває).", "Ending movement on thorns deals 10% HP damage (non-lethal to last unit)."),
				"color": Color(0.70, 0.24, 0.18, 1.0)
			}
		_:
			return {}


static func get_display_label(scenario_id: String) -> String:
	match scenario_id:
		"random": return Loc.tr_pair("🎲 Випадкова арена", "🎲 Random Arena")
		"ruins":  return Loc.tr_pair("🏛️ Лісові руїни", "🏛️ Forest Ruins")
		"pass":   return Loc.tr_pair("⛰️ Кам'яний перевал", "⛰️ Mountain Pass")
		"plains": return Loc.tr_pair("🌾 Відкрите поле", "🌾 Open Plains")
		"altar":  return Loc.tr_pair("🔮 Рунічний вівтар", "🔮 Runic Altar")
		"swamp":  return Loc.tr_pair("🟫 Багнисті топи", "🟫 Bog Marsh")
		"canyon": return Loc.tr_pair("🏜️ Звивиста ущелина", "🏜️ Twisted Canyon")
		"bramble": return Loc.tr_pair("🌵 Терновий гай", "🌵 Bramble Grove")
		"river":  return Loc.tr_pair("🌊 Річкові броди", "🌊 River Fords")
		"chasm":  return Loc.tr_pair("🕳️ Розлом", "🕳️ The Rift")
		"forest": return Loc.tr_pair("🌲 Старий ліс", "🌲 Old Forest")
		_:        return Loc.tr_pair("🏛️ Лісові руїни", "🏛️ Forest Ruins")


static func get_scenario(scenario_id: String) -> Dictionary:
	match scenario_id:
		"pass":
			return {
				"id": "pass",
				"name": Loc.s("Кам'яний перевал"),
				"icon": "⛰️",
				"desc": Loc.s("Вузький прохід у центрі: ідеально для танків і стрільців."),
				"bg_path": "res://assets/environments/mountain_pass_arena.png",
				"bg_tint": Color(0.94, 0.96, 1.0, 1.0),
				"obstacles": [
					Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 2),
					Vector2i(5, 6), Vector2i(5, 7), Vector2i(5, 8)
				],
				"runes": {}
			}
		"swamp":
			return {
				"id": "swamp",
				"name": Loc.s("Багнисті топи"),
				"icon": "🟫",
				"desc": Loc.s("Болото зупиняє наземні загони: шукай сухі стежки або бери літунів."),
				"bg_path": "res://assets/environments/open_plains_arena.png",
				"bg_tint": Color(0.78, 0.88, 0.74, 1.0),
				"obstacles": [
					Vector2i(5, 4)
				],
				"runes": {},
				"hazards": {
					Vector2i(4, 3): "bog", Vector2i(6, 5): "bog",
					Vector2i(5, 1): "bog", Vector2i(5, 7): "bog"
				}
			}
		"canyon":
			return {
				"id": "canyon",
				"name": Loc.s("Звивиста ущелина"),
				"icon": "🏜️",
				"desc": Loc.s("Дві стіни зі зсувом і терни в проходах: обхід займає час."),
				"bg_path": "res://assets/environments/mountain_pass_arena.png",
				"bg_tint": Color(1.0, 0.92, 0.82, 1.0),
				"obstacles": [
					Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3),
					Vector2i(6, 5), Vector2i(6, 6), Vector2i(6, 7), Vector2i(6, 8)
				],
				"runes": {},
				"hazards": {
					Vector2i(5, 2): "thorns", Vector2i(5, 6): "thorns",
					Vector2i(3, 6): "bog", Vector2i(7, 2): "bog"
				}
			}
		"bramble":
			return {
				"id": "bramble",
				"name": Loc.s("Терновий гай"),
				"icon": "🌵",
				"desc": Loc.s("Кільце тернів довкола каменя: хто лізе в центр, той платить кров'ю."),
				"bg_path": "res://assets/environments/forest_ruins_arena.png",
				"bg_tint": Color(1.0, 0.88, 0.84, 1.0),
				"obstacles": [
					Vector2i(5, 4), Vector2i(3, 0), Vector2i(7, 8)
				],
				"runes": {},
				"hazards": {
					Vector2i(4, 3): "thorns", Vector2i(5, 3): "thorns",
					Vector2i(4, 5): "thorns", Vector2i(5, 5): "thorns",
					Vector2i(4, 4): "thorns", Vector2i(6, 4): "thorns",
					Vector2i(5, 1): "bog", Vector2i(5, 7): "bog"
				}
			}
		"river":
			return {
				"id": "river",
				"name": Loc.s("Річкові броди"),
				"icon": "🌊",
				"desc": Loc.s("Річка ділить поле навпіл: пішки її переходять лише двома бродами. Ліс на берегах ховає від стріл."),
				"bg_path": "res://assets/environments/open_plains_arena.png",
				"bg_tint": Color(0.86, 0.95, 0.88, 1.0),
				"obstacles": [],
				"runes": {},
				"terrain": _terrain({
					"river": [Vector2i(5, 0), Vector2i(5, 1), Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(5, 7), Vector2i(5, 8)],
					"ford": [Vector2i(5, 2), Vector2i(5, 6)],
					"forest": [Vector2i(3, 3), Vector2i(3, 4), Vector2i(2, 4), Vector2i(7, 4), Vector2i(7, 5), Vector2i(8, 4)]
				})
			}
		"chasm":
			return {
				"id": "chasm",
				"name": Loc.s("Розлом"),
				"icon": "🕳️",
				"desc": Loc.s("Земля тріснула: розлом пропускає лише в центрі та знизу. Скелі й гайки ламають прямі шляхи."),
				"bg_path": "res://assets/environments/mountain_pass_arena.png",
				"bg_tint": Color(0.96, 0.90, 0.86, 1.0),
				"obstacles": [],
				"runes": {},
				"terrain": _terrain({
					"chasm": [Vector2i(6, 0), Vector2i(6, 1), Vector2i(5, 2), Vector2i(5, 3), Vector2i(5, 5), Vector2i(4, 6), Vector2i(4, 7)],
					"ridge": [Vector2i(3, 2), Vector2i(7, 6), Vector2i(8, 6)],
					"forest": [Vector2i(7, 3), Vector2i(3, 5)]
				})
			}
		"forest":
			return {
				"id": "forest",
				"name": Loc.s("Старий ліс"),
				"icon": "🌲",
				"desc": Loc.s("Гаї ховають від стріл: стрільцям важче, піхоті легше підійти. Скелі перекривають стежки."),
				"bg_path": "res://assets/environments/forest_ruins_arena.png",
				"bg_tint": Color(0.82, 0.92, 0.80, 1.0),
				"obstacles": [],
				"runes": {},
				"terrain": _terrain({
					"forest": [Vector2i(3, 1), Vector2i(4, 1), Vector2i(4, 2), Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 7), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)],
					"ridge": [Vector2i(3, 6), Vector2i(4, 7), Vector2i(6, 1), Vector2i(7, 2)]
				})
			}
		"plains":
			return {
				"id": "plains",
				"name": Loc.s("Відкрите поле"),
				"icon": "🌾",
				"desc": Loc.s("Майже без перешкод: простір для швидких флангових атак."),
				"bg_path": "res://assets/environments/open_plains_arena.png",
				"bg_tint": Color(0.96, 0.95, 0.92, 1.0),
				"obstacles": [
					Vector2i(5, 1), Vector2i(5, 7)
				],
				"runes": {},
				"hazards": {
					Vector2i(5, 3): "bog", Vector2i(5, 5): "bog"
				}
			}
		"altar":
			return {
				"id": "altar",
				"name": Loc.s("Рунічний вівтар"),
				"icon": "🔮",
				"desc": Loc.s("3 рунічні гекси в центрі дають бонуси стекам, що їх утримують!"),
				"bg_path": "res://assets/environments/runic_altar_arena.png",
				"bg_tint": Color(0.96, 0.94, 1.0, 1.0),
				"obstacles": [
					Vector2i(4, 2), Vector2i(6, 2),
					Vector2i(4, 6), Vector2i(6, 6)
				],
				"runes": {
					Vector2i(5, 4): "fury",
					Vector2i(5, 2): "bastion",
					Vector2i(5, 6): "mana"
				}
			}
		_:
			return {
				"id": "ruins",
				"name": Loc.s("Лісові руїни"),
				"icon": "🏛️",
				"desc": Loc.s("Класичний баланс із 4 стародавніми руїнами в центрі."),
				"bg_path": "res://assets/environments/forest_ruins_arena.png",
				"bg_tint": Color(0.92, 0.94, 0.92, 1.0),
				"obstacles": [
					Vector2i(5, 2), Vector2i(5, 6),
					Vector2i(4, 4), Vector2i(6, 4)
				],
				"runes": {}
			}


static func get_rune_info(rune_type: String) -> Dictionary:
	match rune_type:
		"fury":
			return {
				"name": Loc.tr_pair("🔥 Руна Люті", "🔥 Rune of Fury"),
				"short": Loc.tr_pair("🔥+3А", "🔥+3A"),
				"desc": Loc.tr_pair("+3 Атаки та +15% урону, поки загін стоїть на цьому гексі", "+3 Attack and +15% damage while standing on this hex"),
				"color": Color(1.0, 0.44, 0.16, 1.0)
			}
		"bastion":
			return {
				"name": Loc.tr_pair("🛡️ Руна Бастіону", "🛡️ Rune of Bastion"),
				"short": Loc.tr_pair("🛡️+4З", "🛡️+4D"),
				"desc": Loc.tr_pair("+4 Захисту та -15% вхідного урону, поки загін стоїть на цьому гексі", "+4 Defense and -15% damage taken while standing on this hex"),
				"color": Color(0.32, 0.82, 1.0, 1.0)
			}
		"mana":
			return {
				"name": Loc.tr_pair("✨ Руна Мани", "✨ Rune of Mana"),
				"short": "✨+20%",
				"desc": Loc.tr_pair("+20% опір магії та +10 мани герою щораунду", "+20% Magic Resistance and +10 Hero Mana each round"),
				"color": Color(0.76, 0.42, 1.0, 1.0)
			}
		_:
			return {}
