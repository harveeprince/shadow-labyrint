class_name StatSheet
extends RefCounted

## FATEHEX — readable description of a unit or hero («Таблиця»):
## name in large small caps, one line of type, stats in two columns with their words,
## a grey note and the special ability in its own block.
## spec = {
##   name, count (e.g. "×5", optional), subtitle,
##   stats: [[label, value], ...] (filled row by row, 2 per row),
##   note (optional), ability_title (optional), ability (optional),
##   extra: [lines] (optional, under the ability)
## }

const GOLD: Color = Color(0.96, 0.82, 0.50, 1.0)
const INK: Color = Color(0.93, 0.89, 0.80, 1.0)
const VALUE: Color = Color(1.0, 0.95, 0.84, 1.0)
const MUTED: Color = Color(0.62, 0.57, 0.48, 1.0)
const LINE: Color = Color(0.30, 0.25, 0.17, 0.9)


## width: the sheet's width, so wrapped lines know their height before layout.
static func build(spec: Dictionary, base_size: int = 16, width: float = 380.0) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.name = "StatSheet"
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var head: HBoxContainer = HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var nm: Label = _label(str(spec.get("name", "")), base_size + 8, GOLD, MenuStyle.display_font(1))
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(nm)
	if str(spec.get("count", "")) != "":
		var cnt: Label = _label(str(spec["count"]), base_size + 5, GOLD, MenuStyle.item_font())
		cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(cnt)
	if str(spec.get("subtitle", "")) != "":
		var sub: Label = _label(str(spec["subtitle"]), base_size - 1, MUTED.lightened(0.25))
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size.x = width
		v.add_child(sub)

	var stats: Array = spec.get("stats", []) as Array
	if not stats.is_empty():
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 2)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for pair_v in stats:
			var pair: Array = pair_v as Array
			grid.add_child(_stat_cell(str(pair[0]), str(pair[1]), base_size))
		v.add_child(grid)

	if str(spec.get("note", "")) != "":
		var note: Label = _label(str(spec["note"]), base_size - 3, MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = width
		v.add_child(note)

	var ability: String = str(spec.get("ability", ""))
	if ability != "":
		var box: PanelContainer = PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.058, 0.044, 0.9)
		sb.border_color = Color(0.79, 0.64, 0.29)
		sb.border_width_left = 3
		sb.content_margin_left = 10
		sb.content_margin_right = 8
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		box.add_theme_stylebox_override("panel", sb)
		var rt: RichTextLabel = RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rt.custom_minimum_size.x = width - 21.0
		rt.add_theme_font_size_override("normal_font_size", base_size - 1)
		rt.add_theme_font_size_override("bold_font_size", base_size - 1)
		var bf: Font = MenuStyle.item_font()
		if bf != null:
			rt.add_theme_font_override("bold_font", bf)
		var nf: Font = MenuStyle.body_font()
		if nf != null:
			rt.add_theme_font_override("normal_font", nf)
		rt.add_theme_color_override("default_color", INK)
		var title: String = str(spec.get("ability_title", ""))
		var head_s: String = ("[b][color=#e9c46a]%s.[/color][/b] " % _esc(title)) if title != "" else ""
		rt.text = head_s + _esc(ability.substr(0, 1).to_upper() + ability.substr(1))
		box.add_child(rt)
		v.add_child(box)

	for line_v in (spec.get("extra", []) as Array):
		var ex: Label = _label(str(line_v), base_size - 2, INK)
		ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ex.custom_minimum_size.x = width
		v.add_child(ex)
	return v


## Splits "Назва вміння: що воно робить" into a title and the rest.
static func split_ability(text: String) -> Array:
	var i: int = text.find(":")
	if i > 0 and i < 40:
		return [text.substr(0, i).strip_edges(), text.substr(i + 1).strip_edges()]
	return ["", text]


static func _stat_cell(label: String, value: String, base_size: int) -> Control:
	var cell: VBoxContainer = VBoxContainer.new()
	cell.add_theme_constant_override("separation", 1)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = _label(label, base_size, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var val: Label = _label(value, base_size, VALUE, MenuStyle.font("AlegreyaSans-Bold"))
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	cell.add_child(row)
	var line: ColorRect = ColorRect.new()
	line.color = LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(line)
	return cell


static func _label(text: String, size: int, color: Color, f: Font = null) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var ff: Font = f if f != null else MenuStyle.body_font()
	if ff != null:
		l.add_theme_font_override("font", ff)
	return l


## JSON numbers come as floats: show 118, not 118.0.
static func _num(v: Variant) -> String:
	if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
		return str(int(v))
	return str(v)


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


## Unit sheet for the draft and the battle inspector.
## extra_stats are added after the base ones; count_n <= 0 hides the count.
static func unit_spec(u: Dictionary, count_n: int, values: Dictionary = {}) -> Dictionary:
	var ranged: bool = bool(u.get("isRanged", false))
	var parts: Array[String] = [Loc.tr_pair("Рівень %d", "Tier %d") % int(u.get("tier", 1))]
	parts.append(Loc.tr_pair("Літає", "Flying") if bool(u.get("isFlying", false)) else Loc.tr_pair("Наземний", "Ground"))
	if HexMath.unit_size(u) >= 2:
		parts.append(Loc.tr_pair("Велика: 2 клітинки", "Large: 2 hexes"))
	parts.append((Loc.tr_pair("Стрілець, %d пострілів", "Ranged, %d shots") % int(values.get("ammo", u.get("ammo", 8)))) if ranged else Loc.tr_pair("Ближній бій", "Melee"))
	var min_d: int = int(u.get("minDmg", 1))
	var max_d: int = int(u.get("maxDmg", 2))
	var mr: int = int(values.get("magic_resist", u.get("magicResist", 0)))
	var stats: Array = [
		[Loc.tr_pair("Здоров'я", "Health"), _num(values.get("hp", u.get("hp", 10)))],
		[Loc.tr_pair("Урон", "Damage"), "%d–%d" % [min_d, max_d]],
		[Loc.tr_pair("Атака", "Attack"), _num(values.get("attack", u.get("attack", 5)))],
		[Loc.tr_pair("Захист", "Defense"), _num(values.get("defense", u.get("defense", 5)))],
		[Loc.tr_pair("Швидкість", "Speed"), _num(values.get("speed", u.get("speed", 4)))],
		[Loc.tr_pair("Опір магії", "Magic Resist"), "%d%%" % mr],
	]
	for extra_v in (values.get("extra_stats", []) as Array):
		stats.append(extra_v)
	var ability_s: String = str(u.get("ability", ""))
	var low: String = ability_s.to_lower()
	# An ability that only restates magic resist is already in the table.
	if (low.begins_with("опір магії") or low.ends_with("magic resistance")) and not low.contains(","):
		ability_s = ""
	# Flying is already in the type line.
	for pre in ["Політ, ", "Політ + ", "Політ", "Flying, ", "Flying + ", "Flying"]:
		if ability_s.begins_with(pre):
			ability_s = ability_s.substr(pre.length()).strip_edges()
			break
	var ab: Array = split_ability(ability_s)
	var n: int = maxi(1, count_n)
	return {
		"name": str(u.get("name", "")),
		"count": ("×%d" % count_n) if count_n > 0 else "",
		"subtitle": " · ".join(parts),
		"stats": stats,
		"note": Loc.tr_pair("Урон усього загону: %d–%d", "Full stack damage: %d–%d") % [min_d * n, max_d * n],
		"ability_title": str(ab[0]),
		"ability": str(ab[1]),
	}
