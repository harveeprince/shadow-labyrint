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
##
## Besides solid obstacles a map can have "hazards" (passable hexes with an effect):
## - bog:    a ground unit that steps in must stop there (flyers ignore it)
## - thorns: a stack that ends its move on it loses 10% of its health (never the last creature)

const SCENARIO_ORDER: Array[String] = ["random", "ruins", "pass", "plains", "altar", "swamp", "canyon", "bramble"]
## Every real map (what "random" picks from)
const ALL_IDS: Array[String] = ["ruins", "pass", "plains", "altar", "swamp", "canyon", "bramble"]

const THORNS_DMG_PCT: float = 0.10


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
				"name": "🟫 Болото",
				"desc": "Наземний загін, що зайшов у болото, зупиняється. Літуни пролітають.",
				"color": Color(0.36, 0.44, 0.20, 1.0)
			}
		"thorns":
			return {
				"name": "🌵 Терни",
				"desc": "Загін, що закінчує рух на тернах, втрачає 10% здоров'я (останню істоту не вбиває).",
				"color": Color(0.70, 0.24, 0.18, 1.0)
			}
		_:
			return {}


static func get_display_label(scenario_id: String) -> String:
	match scenario_id:
		"random": return "🎲 Випадкова арена"
		"ruins":  return "🏛️ Лісові руїни"
		"pass":   return "⛰️ Кам'яний перевал"
		"plains": return "🌾 Відкрите поле"
		"altar":  return "🔮 Рунічний вівтар"
		"swamp":  return "🟫 Багнисті топи"
		"canyon": return "🏜️ Звивиста ущелина"
		"bramble": return "🌵 Терновий гай"
		_:        return "🏛️ Лісові руїни"


static func get_scenario(scenario_id: String) -> Dictionary:
	match scenario_id:
		"pass":
			return {
				"id": "pass",
				"name": "Кам'яний перевал",
				"icon": "⛰️",
				"desc": "Вузький прохід у центрі: ідеально для танків і стрільців.",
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
				"name": "Багнисті топи",
				"icon": "🟫",
				"desc": "Болото зупиняє наземні загони: шукай сухі стежки або бери літунів.",
				"bg_path": "res://assets/environments/open_plains_arena.png",
				"bg_tint": Color(0.78, 0.88, 0.74, 1.0),
				"obstacles": [
					Vector2i(5, 4)
				],
				"runes": {},
				"hazards": {
					Vector2i(4, 3): "bog", Vector2i(6, 3): "bog",
					Vector2i(4, 5): "bog", Vector2i(6, 5): "bog",
					Vector2i(5, 0): "bog", Vector2i(5, 8): "bog",
					Vector2i(3, 1): "bog", Vector2i(7, 1): "bog",
					Vector2i(3, 7): "bog", Vector2i(7, 7): "bog"
				}
			}
		"canyon":
			return {
				"id": "canyon",
				"name": "Звивиста ущелина",
				"icon": "🏜️",
				"desc": "Дві стіни зі зсувом і терни в проходах: обхід займає час.",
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
				"name": "Терновий гай",
				"icon": "🌵",
				"desc": "Кільце тернів довкола каменя: хто лізе в центр, той платить кров'ю.",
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
		"plains":
			return {
				"id": "plains",
				"name": "Відкрите поле",
				"icon": "🌾",
				"desc": "Майже без перешкод: простір для швидких флангових атак.",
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
				"name": "Рунічний вівтар",
				"icon": "🔮",
				"desc": "3 рунічні гекси в центрі дають бонуси стекам, що їх утримують!",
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
				"name": "Лісові руїни",
				"icon": "🏛️",
				"desc": "Класичний баланс із 4 стародавніми руїнами в центрі.",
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
				"name": "🔥 Руна Люті",
				"short": "🔥+3А",
				"desc": "+3 Атаки та +15% урону, поки загін стоїть на цьому гексі",
				"color": Color(1.0, 0.44, 0.16, 1.0)
			}
		"bastion":
			return {
				"name": "🛡️ Руна Бастіону",
				"short": "🛡️+4З",
				"desc": "+4 Захисту та -15% вхідного урону, поки загін стоїть на цьому гексі",
				"color": Color(0.32, 0.82, 1.0, 1.0)
			}
		"mana":
			return {
				"name": "✨ Руна Мани",
				"short": "✨+20%",
				"desc": "+20% опір магії та +10 мани герою щораунду",
				"color": Color(0.76, 0.42, 1.0, 1.0)
			}
		_:
			return {}
