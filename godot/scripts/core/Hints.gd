class_name Hints
extends RefCounted

## One-time tips for a newcomer: the first time the player meets Tactics, artifact sets,
## bog or thorns, a short card explains it (UIFx.toast: centred, stays long, tap closes).
## Seen tips are kept in the profile ("hints_seen"), so each shows once per player.

const TEXTS: Dictionary = {
	"tactics": "💡 Тактика: твоя зона розстановки ширша — 4 колонки замість 2. Постав загони ближче до ворога або сховай стрільців за перешкодою.",
	"artifact_sets": "💡 Артефакти: кожна річ дає свій бонус. Збери всі 3 речі одного сету — отримаєш ще й бонус сету. Річ у зайнятому слоті замінює стару. Усе видно в картці героя (тап по портрету).",
	"bog": "💡 Болото: наземний загін, що зайшов у болото, зупиняється до кінця ходу. Літуни пролітають. Шукай сухі стежки.",
	"forest": "💡 Ліс: загін, що стоїть у лісі, отримує на 25% менше шкоди від пострілів. Ховай туди піхоту від стрільців.",
	"river": "💡 Річка і розлом: стояти там не можна. Наземні загони переходять лише бродами чи обходять, а літуни перелітають.",
	"thorns": "💡 Терни: загін, що закінчив рух на тернах, втрачає 10% здоров'я. Обходь їх або заманюй туди ворога.",
}


static func seen(id: String) -> bool:
	return (ProgressionSystem.load_profile().get("hints_seen", []) as Array).has(id)


static func mark(id: String) -> void:
	var p: Dictionary = ProgressionSystem.load_profile()
	var arr: Array = p.get("hints_seen", []) as Array
	if not arr.has(id):
		arr.append(id)
	p["hints_seen"] = arr
	ProgressionSystem.save_profile(p)


## Shows the tip once. Returns true when it was shown now. Automated runs never show tips.
static func show_once(parent: Node, id: String) -> bool:
	if parent == null or not parent.is_inside_tree() or not TEXTS.has(id) or seen(id):
		return false
	if MatchState.is_automated_test_runner(parent.get_tree()) and not force_show:
		return false
	mark(id)
	UIFx.toast(parent, Loc.s(str(TEXTS[id])))
	return true


## Screenshots and tests can show tips in an automated run.
static var force_show: bool = false
