class_name MatchState
extends RefCounted

## Static match state shared between MainMenu -> DraftScene -> BattleScene.

static var mode: String = "ai"          # "ai" | "hotseat" | "quick3v3"
static var p1_build: Dictionary = {}
static var p2_build: Dictionary = {}


static func reset() -> void:
	mode = "ai"
	p1_build = {}
	p2_build = {}


static func pick_random(items: Array, count: int) -> Array:
	var copy: Array = items.duplicate()
	copy.shuffle()
	return copy.slice(0, mini(count, copy.size()))


static func create_auto_build(loader: DataLoader) -> Dictionary:
	var heroes: Array = loader.raw_data.get("heroes", [])
	var units: Array = loader.raw_data.get("units", [])
	var spells: Array = loader.raw_data.get("spells", [])
	var art_sets: Array = loader.raw_data.get("artifactSets", [])
	var talents: Array = loader.raw_data.get("talents", [])

	var hero: Dictionary = heroes[randi() % heroes.size()]
	var army: Array = []
	for tier in range(1, 8):
		var tier_units: Array = []
		for u in units:
			if int(u.get("tier", 0)) == tier:
				tier_units.append(u)
		if not tier_units.is_empty():
			var chosen: Dictionary = tier_units[randi() % tier_units.size()]
			var base_cnt: int = int(chosen.get("baseStack", 5))
			var cnt: int = maxi(1, int(round(float(base_cnt) * randf_range(0.9, 1.15))))
			army.append({ "unitId": str(chosen.get("id", "")), "count": cnt })

	var spell_ids: Array = []
	var sig: String = str(hero.get("signatureSpell", ""))
	if sig != "":
		spell_ids.append(sig)
	for sp in pick_random(spells, 4):
		var sid: String = str(sp.get("id", ""))
		if not spell_ids.has(sid):
			spell_ids.append(sid)

	var art_set: Dictionary = art_sets[randi() % art_sets.size()]
	var picked_talents: Array = []
	for t in pick_random(talents, 2):
		picked_talents.append(str(t.get("id", "")))

	return {
		"heroId": str(hero.get("id", "")),
		"army": army,
		"spellIds": spell_ids,
		"artifactSetId": str(art_set.get("id", "")),
		"talentIds": picked_talents
	}
