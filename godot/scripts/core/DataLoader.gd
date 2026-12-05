class_name DataLoader
extends RefCounted

## Loads shared FATEHEX JSON data (factions, units, heroes, spells, artifacts) from res://data/game_data.json

var raw_data: Dictionary = {}
var units_by_id: Dictionary = {}
var heroes_by_id: Dictionary = {}
var spells_by_id: Dictionary = {}


func load_all(path: String = "res://data/game_data.json") -> bool:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: File not found: %s" % path)
		return false

	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: Failed to parse JSON at %s" % path)
		return false

	raw_data = parsed
	units_by_id.clear()
	heroes_by_id.clear()
	spells_by_id.clear()

	for u in raw_data.get("units", []):
		units_by_id[u["id"]] = u
	for h in raw_data.get("heroes", []):
		heroes_by_id[h["id"]] = h
	for s in raw_data.get("spells", []):
		spells_by_id[s["id"]] = s

	return true


func get_unit(unit_id: String) -> Dictionary:
	return units_by_id.get(unit_id, {})


func get_hero(hero_id: String) -> Dictionary:
	return heroes_by_id.get(hero_id, {})


func get_spell(spell_id: String) -> Dictionary:
	return spells_by_id.get(spell_id, {})
