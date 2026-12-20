class_name DataLoader
extends RefCounted

## Loads shared FATEHEX JSON data (factions, units, heroes, spells, artifacts, talents) from res://data/game_data.json

var raw_data: Dictionary = {}
var units_by_id: Dictionary = {}
var heroes_by_id: Dictionary = {}
var spells_by_id: Dictionary = {}
var artifacts_by_id: Dictionary = {}
var talents_by_id: Dictionary = {}


func load_all(path: String = "res://data/game_data.json") -> bool:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: File not found: %s" % path)
		return false

	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: Failed to parse JSON at %s" % path)
		return false

	raw_data = parsed as Dictionary
	Loc.apply_to_game_data(raw_data)
	units_by_id.clear()
	heroes_by_id.clear()
	spells_by_id.clear()
	artifacts_by_id.clear()
	talents_by_id.clear()

	for u in raw_data.get("units", []):
		units_by_id[str(u["id"])] = u
	for h in raw_data.get("heroes", []):
		heroes_by_id[str(h["id"])] = h
	for s in raw_data.get("spells", []):
		spells_by_id[str(s["id"])] = s
	for a in raw_data.get("artifactSets", []):
		artifacts_by_id[str(a["id"])] = a
	for t in raw_data.get("talents", []):
		talents_by_id[str(t["id"])] = t
	# Elite versions (found in «Похід Лабіринтом»): known by id, never offered in the draft.
	var elites: Dictionary = EliteUnits.build_defs(units_by_id)
	for eid in elites.keys():
		units_by_id[eid] = elites[eid]
	# Secret rare ambush boss in «Похід Лабіринтом» (1000 HP 2-hex Super-Titan).
	units_by_id["colossus_boss"] = {
		"id": "colossus_boss",
		"artId": "mountain_titan",
		"baseId": "mountain_titan",
		"faction": "dwarves",
		"tier": 7,
		"size": 2,
		"name": "Древній Колос",
		"nameEn": "Ancient Colossus",
		"icon": "🗿",
		"hp": 1000,
		"minDmg": 60,
		"maxDmg": 92,
		"attack": 24,
		"defense": 22,
		"speed": 6,
		"magicResist": 45,
		"affinity": "earth",
		"baseStack": 1,
		"isRanged": false,
		"isFlying": false,
		"ammo": 0,
		"cleavePct": 40,
		"knockback": true,
		"ability": Loc.tr_pair(
			"Секретний Бос (1000 HP): удар по дузі 40%, відштовхування, опір магії 45%",
			"Secret Boss (1000 HP): 40% Cleave arc, Knockback, 45% Magic Resistance"
		)
	}
	if Loc.is_en():
		units_by_id["colossus_boss"]["name"] = "Ancient Colossus"

	return true


func refresh_locale() -> void:
	if not raw_data.is_empty():
		Loc.apply_to_game_data(raw_data)
		if units_by_id.has("colossus_boss"):
			var cb: Dictionary = units_by_id["colossus_boss"]
			cb["name"] = "Ancient Colossus" if Loc.is_en() else "Древній Колос"
			cb["ability"] = Loc.tr_pair(
				"Секретний Бос (1000 HP): удар по дузі 40%, відштовхування, опір магії 45%",
				"Secret Boss (1000 HP): 40% Cleave arc, Knockback, 45% Magic Resistance"
			)


func get_unit(unit_id: String) -> Dictionary:
	return units_by_id.get(unit_id, {})


func get_hero(hero_id: String) -> Dictionary:
	return heroes_by_id.get(hero_id, {})


func get_spell(spell_id: String) -> Dictionary:
	return spells_by_id.get(spell_id, {})


func get_artifact_set(art_id: String) -> Dictionary:
	return artifacts_by_id.get(art_id, {})


func get_talent(talent_id: String) -> Dictionary:
	return talents_by_id.get(talent_id, {})
