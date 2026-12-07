class_name ArenaScenarios
extends RefCounted

## 4 tactical battlefield scenarios for FATEHEX (11x9 hex arena):
## - ruins:  Classic Forest Ruins (4 central pillars)
## - pass:   Mountain Pass (chokepoint wall with 3-hex center gap)
## - plains: Open Plains (minimal obstacles for fast flank rushes)
## - altar:  Runic Altar (4 corner obelisks + 3 interactive Rune Power hexes)

const SCENARIO_ORDER: Array[String] = ["random", "ruins", "pass", "plains", "altar"]


static func resolve_id(selected_id: String) -> String:
	if selected_id == "random":
		var pool: Array[String] = ["ruins", "pass", "plains", "altar"]
		return pool[randi() % pool.size()]
	if selected_id in ["ruins", "pass", "plains", "altar"]:
		return selected_id
	return "ruins"


static func get_display_label(scenario_id: String) -> String:
	match scenario_id:
		"random": return "🎲 Випадкова арена"
		"ruins":  return "🏛️ Лісові руїни"
		"pass":   return "⛰️ Кам'яний перевал"
		"plains": return "🌾 Відкрите поле"
		"altar":  return "🔮 Рунічний вівтар"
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
				"runes": {}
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
