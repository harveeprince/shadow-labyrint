class_name EliteUnits
extends RefCounted

## Elite versions of existing units («Похід Лабіринтом», plan step 4): not new creatures, but a
## stronger take on one of the 28 units: +1 attack, +1 defense, +10% HP, and one new property.
## They use their own pictures (assets/units/<id>_elite*.png) when those exist, otherwise the
## base unit's pictures (artId), with a ★ by the stack number.
## They are added to DataLoader.units_by_id only, not to raw_data.units, so the draft and the
## random enemy armies never pick them: they are found in a run (Guardian rewards, the Boss).

const SUFFIX: String = "_elite"

## base unit id -> { extra fields to set on top of the base, text of the new property }
const ELITES: Dictionary = {
	# Humans
	"rune_guard": { "set": { "firstHitReductionPct": 25, "magicResist": 30 }, "text": "Рунна броня: -25% урону від першої атаки в раунді, опір магії 30%" },
	"storm_archer": { "set": { "noMeleePenalty": true, "ammo": 10 }, "text": "Без штрафу впритул, 10 стріл" },
	# Tieflings
	"hell_hound": { "set": { "luckBonus": 10 }, "add": { "speed": 1 }, "text": "+1 швидкість, +10% крит-шанс" },
	"bearded_devil": { "set": { "chillOnHit": true }, "text": "Крижані вила: удар сповільнює ціль (-2 швидкості)" },
	# Elves
	"moon_elf_archer": { "set": { "noMeleePenalty": true, "ammo": 10 }, "text": "Без штрафу впритул, 10 стріл" },
	"drow_shadowblade": { "set": { "luckBonus": 15 }, "text": "Отруєний клинок: +15% крит-шанс" },
	# Dwarves
	"rock_gnome_tinker": { "set": { "noMeleePenalty": true, "ammo": 10 }, "text": "Без штрафу впритул, 10 болтів" },
	"duergar_guard": { "set": { "infiniteRetaliation": true }, "text": "Незламний страж: б'є у відповідь на кожну атаку" },
}


static func elite_id(base_id: String) -> String:
	return base_id + SUFFIX


static func has_elite(unit_id: String) -> bool:
	return ELITES.has(unit_id)


static func is_elite(unit_id: String) -> bool:
	return unit_id.ends_with(SUFFIX) and ELITES.has(unit_id.trim_suffix(SUFFIX))


static func base_of(unit_id: String) -> String:
	return unit_id.trim_suffix(SUFFIX) if is_elite(unit_id) else unit_id


## Pictures to use for the elite version of base_id: its own art once the idle frame exists.
static func art_id_for(base_id: String) -> String:
	var own: String = elite_id(base_id)
	if ResourceLoader.exists("res://assets/units/%s_idle.png" % own):
		return own
	return base_id


## Builds the elite unit definitions from the loaded base units.
static func build_defs(units_by_id: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for base_id in ELITES.keys():
		if not units_by_id.has(base_id):
			continue
		var base: Dictionary = units_by_id[base_id] as Dictionary
		var spec: Dictionary = ELITES[base_id] as Dictionary
		var d: Dictionary = base.duplicate(true)
		d["id"] = elite_id(str(base_id))
		d["artId"] = art_id_for(str(base_id))
		d["baseId"] = str(base_id)
		d["isElite"] = true
		d["name"] = "%s ★" % str(base.get("name", base_id))
		d["attack"] = int(base.get("attack", 0)) + 1
		d["defense"] = int(base.get("defense", 0)) + 1
		d["hp"] = int(ceil(float(int(base.get("hp", 10))) * 1.1))
		for k in (spec.get("set", {}) as Dictionary).keys():
			d[k] = spec["set"][k]
		for k in (spec.get("add", {}) as Dictionary).keys():
			d[k] = int(d.get(k, 0)) + int(spec["add"][k])
		d["ability"] = Loc.s("%s  ★ Еліта: +1 атака, +1 захист, +10%% здоров'я. %s") % [str(base.get("ability", "")), Loc.s(str(spec.get("text", "")))]
		out[d["id"]] = d
	return out
