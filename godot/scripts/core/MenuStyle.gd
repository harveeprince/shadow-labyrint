class_name MenuStyle
extends RefCounted

## FATEHEX — main menu look: dark side panel, gold small-caps serif (Alegreya SC)
## for titles and menu items, Alegreya Sans for text. Fonts: SIL Open Font License 1.1.

const GOLD: Color = Color(0.93, 0.76, 0.40, 1.0)
const GOLD_SOFT: Color = Color(0.78, 0.63, 0.36, 0.95)
const INK: Color = Color(0.93, 0.89, 0.80, 1.0)
const INK_MUTED: Color = Color(0.70, 0.66, 0.58, 1.0)

static var _cache: Dictionary = {}


static func font(file_name: String, spacing: int = 0) -> Font:
	var key: String = "%s#%d" % [file_name, spacing]
	if _cache.has(key):
		return _cache[key] as Font
	var path: String = "res://assets/fonts/%s.ttf" % file_name
	if not ResourceLoader.exists(path):
		return null
	var base: FontFile = load(path) as FontFile
	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	_cache[key] = fv
	return fv


static func display_font(spacing: int = 1) -> Font:
	return font("AlegreyaSC-Bold", spacing)


static func item_font() -> Font:
	return font("AlegreyaSC-Medium", 1)


static func body_font() -> Font:
	return font("AlegreyaSans-Medium")


## The menu theme: the game theme with Alegreya Sans as the default font.
static func menu_theme() -> Theme:
	var t: Theme = ThemeBuilder.get_theme().duplicate() as Theme
	var f: Font = body_font()
	if f != null:
		t.default_font = f
	t.default_font_size = 17
	return t


static func _box(bg: Color, border: Color, left: int = 0, all: int = 0, radius: int = 3) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(all)
	if left > 0:
		sb.border_width_left = left
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func _apply(btn: Button, normal: StyleBoxFlat, hover: StyleBoxFlat, pressed: StyleBoxFlat) -> void:
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover.duplicate() as StyleBoxFlat)
	btn.add_theme_stylebox_override("disabled", normal.duplicate() as StyleBoxFlat)
	btn.add_theme_constant_override("outline_size", 0)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT


## A main menu entry: plain text, a gold bar and soft light on hover.
static func style_nav(btn: Button, size: int = 26) -> void:
	_apply(btn,
		_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 3),
		_box(Color(0.93, 0.70, 0.32, 0.10), GOLD, 3),
		_box(Color(0.93, 0.70, 0.32, 0.18), GOLD, 3))
	var f: Font = item_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", size)
	btn.add_theme_color_override("font_color", INK)
	btn.add_theme_color_override("font_hover_color", GOLD)
	btn.add_theme_color_override("font_focus_color", GOLD)
	btn.add_theme_color_override("font_pressed_color", GOLD)
	btn.custom_minimum_size.y = maxf(46.0, size * 1.9)


## The main call to action: a deep red plate with a gold edge.
static func style_primary(btn: Button, size: int = 26) -> void:
	_apply(btn,
		_box(Color(0.42, 0.10, 0.07, 0.88), GOLD, 3),
		_box(Color(0.55, 0.14, 0.09, 0.95), Color(1.0, 0.86, 0.50), 4),
		_box(Color(0.34, 0.08, 0.05, 0.95), GOLD, 4))
	var f: Font = item_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		btn.add_theme_color_override(c, Color(1.0, 0.93, 0.76))
	btn.custom_minimum_size.y = maxf(52.0, size * 2.1)


## A game-mode card: dark plate, coloured edge on the left, two lines of text.
static func style_card(btn: Button, accent: Color, size: int = 17, height: float = 58.0) -> void:
	_apply(btn,
		_box(Color(0.09, 0.075, 0.062, 0.82), Color(accent, 0.85), 4, 0, 4),
		_box(Color(0.16, 0.12, 0.09, 0.92), accent.lightened(0.25), 4, 1, 4),
		_box(Color(0.06, 0.05, 0.04, 0.95), accent, 4, 1, 4))
	var f: Font = body_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", size)
	btn.add_theme_color_override("font_color", INK)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.84))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.84))
	btn.custom_minimum_size.y = height


## Small secondary button (back, arrows, toggles).
static func style_quiet(btn: Button, size: int = 16, centered: bool = false) -> void:
	_apply(btn,
		_box(Color(0.08, 0.07, 0.06, 0.55), Color(0.55, 0.45, 0.28, 0.45), 0, 1, 4),
		_box(Color(0.16, 0.13, 0.09, 0.85), GOLD_SOFT, 0, 1, 4),
		_box(Color(0.05, 0.04, 0.03, 0.9), GOLD, 0, 1, 4))
	var f: Font = body_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", size)
	btn.add_theme_color_override("font_color", INK_MUTED)
	btn.add_theme_color_override("font_hover_color", INK)
	if centered:
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER


static func recess() -> StyleBoxFlat:
	var sb: StyleBoxFlat = _box(Color(0.045, 0.038, 0.032, 0.78), Color(0.55, 0.45, 0.26, 0.35), 0, 1, 4)
	sb.content_margin_left = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func style_header(lbl: Label, size: int = 24) -> void:
	var f: Font = display_font(2)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", GOLD)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## A horizontal gold line that fades out to the right.
static func fade_line(width: float, alpha: float = 0.8) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(GOLD, alpha))
	g.set_color(1, Color(GOLD, 0.0))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 2
	var tr: TextureRect = TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = Vector2(width, 2)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Dark band on the left that fades into the background art.
static func side_shade(width: float) -> TextureRect:
	var g: Gradient = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	g.colors = PackedColorArray([Color(0.035, 0.028, 0.022, 0.95), Color(0.035, 0.028, 0.022, 0.88), Color(0.035, 0.028, 0.022, 0.0)])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var tr: TextureRect = TextureRect.new()
	tr.name = "SideShade"
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.anchor_bottom = 1.0
	tr.offset_right = width
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
