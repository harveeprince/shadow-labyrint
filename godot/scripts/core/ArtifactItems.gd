class_name ArtifactItems
extends RefCounted

## Artifacts as single items. Every set of game_data.json has 3 "pieces" (one slot each) and a
## "setBonus" that works only when all 3 pieces are worn. pieces + setBonus = the set's old
## "bonuses", so a whole set (the draft's artifactSetId) is as strong as before.
## A run build wears single pieces: build["artifacts"] = [piece ids], one piece per slot.

const SLOT_NAMES: Dictionary = {
	"head": "Голова", "neck": "Шия", "armor": "Броня", "cloak": "Плащ", "weapon": "Зброя",
	"shield": "Щит", "hands": "Руки", "ring": "Кільце", "belt": "Пояс", "boots": "Чоботи", "charm": "Оберіг",
}
const STAT_NAMES: Array = [
	["attack", "Атака", ""], ["defense", "Захист", ""], ["spellPower", "Сила магії", ""],
	["knowledge", "Знання", ""], ["speed", "Швидкість", ""], ["luck", "Удача", "%"], ["magicResist", "Опір магії", "%"],
]


## piece id -> piece (with "set" = its set id), built from the data once.
static func pieces(loader: DataLoader) -> Dictionary:
	var out: Dictionary = {}
	for s_v in (loader.raw_data.get("artifactSets", []) as Array):
		var s: Dictionary = s_v as Dictionary
		for p_v in (s.get("pieces", []) as Array):
			var p: Dictionary = (p_v as Dictionary).duplicate()
			p["set"] = str(s.get("id", ""))
			out[str(p.get("id", ""))] = p
	return out


static func get_piece(piece_id: String, loader: DataLoader) -> Dictionary:
	return pieces(loader).get(piece_id, {}) as Dictionary


static func set_piece_ids(set_id: String, loader: DataLoader) -> Array:
	var out: Array = []
	for p_v in (loader.get_artifact_set(set_id).get("pieces", []) as Array):
		out.append(str((p_v as Dictionary).get("id", "")))
	return out


## The sets the worn pieces belong to: [{ set, name, have, total, complete }].
static func set_progress(worn: Array, loader: DataLoader) -> Array:
	var have: Dictionary = {}
	var order: Array = []
	var all: Dictionary = pieces(loader)
	for pid_v in worn:
		var p: Dictionary = all.get(str(pid_v), {}) as Dictionary
		if p.is_empty():
			continue
		var sid: String = str(p["set"])
		if not have.has(sid):
			order.append(sid)
		have[sid] = int(have.get(sid, 0)) + 1
	var out: Array = []
	for sid in order:
		var total: int = set_piece_ids(sid, loader).size()
		out.append({ "set": sid, "name": str(loader.get_artifact_set(sid).get("name", sid)),
			"have": int(have[sid]), "total": total, "complete": int(have[sid]) >= total })
	return out


## Total stat bonus of the worn pieces, with the set bonus of every complete set.
static func bonus_of(worn: Array, loader: DataLoader) -> Dictionary:
	var total: Dictionary = {}
	var all: Dictionary = pieces(loader)
	for pid_v in worn:
		_add(total, ((all.get(str(pid_v), {}) as Dictionary).get("bonus", {})) as Dictionary)
	for sp_v in set_progress(worn, loader):
		if bool((sp_v as Dictionary)["complete"]):
			_add(total, loader.get_artifact_set(str((sp_v as Dictionary)["set"])).get("setBonus", {}) as Dictionary)
	return total


static func _add(total: Dictionary, b: Dictionary) -> void:
	for k in b.keys():
		total[k] = int(total.get(k, 0)) + int(b[k])


## "+2 Атака, +15% Опір магії"
static func describe_bonus(b: Dictionary) -> String:
	var parts: Array[String] = []
	for s in STAT_NAMES:
		var v: int = int(b.get(s[0], 0))
		if v != 0:
			parts.append("%+d%s %s" % [v, s[2], Loc.s(str(s[1]))])
	return ", ".join(parts) if not parts.is_empty() else "—"


static func slot_name(slot: String) -> String:
	return Loc.s(str(SLOT_NAMES.get(slot, slot)))


## Wears a piece: a piece already in the same slot is taken off. Returns the piece taken off ("" if none).
static func equip(worn: Array, piece_id: String, loader: DataLoader) -> String:
	var all: Dictionary = pieces(loader)
	var p: Dictionary = all.get(piece_id, {}) as Dictionary
	if p.is_empty() or worn.has(piece_id):
		return ""
	var removed: String = ""
	for i in range(worn.size() - 1, -1, -1):
		var other: Dictionary = all.get(str(worn[i]), {}) as Dictionary
		if str(other.get("slot", "")) == str(p["slot"]):
			removed = str(worn[i])
			worn.remove_at(i)
	worn.append(piece_id)
	return removed
