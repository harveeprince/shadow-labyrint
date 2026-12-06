class_name ThemeBuilder
extends RefCounted

## Builds a classic HoMM3 / Arcanum inspired dark-fantasy UI Theme:
## Beveled dark mahogany/slate panels, antique bronze-gold borders, warm parchment text.

static var _cached_theme: Theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t: Theme = Theme.new()

	# PanelContainer style (ornate dark stone/wood with antique bronze trim)
	var panel_sb: StyleBoxFlat = StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.085, 0.072, 0.062, 0.94)
	panel_sb.border_color = Color(0.68, 0.52, 0.24, 0.95)
	panel_sb.set_border_width_all(3)
	panel_sb.set_corner_radius_all(5)
	panel_sb.content_margin_left = 18
	panel_sb.content_margin_right = 18
	panel_sb.content_margin_top = 14
	panel_sb.content_margin_bottom = 14
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	panel_sb.shadow_size = 10
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button Normal (sculpted antique dark bronze-iron with drop shadow & heavy bottom bevel)
	var btn_norm: StyleBoxFlat = make_ornate_button_style(
		Color(0.155, 0.122, 0.095, 0.97),
		Color(0.68, 0.52, 0.24, 0.94),
		5
	)
	t.set_stylebox("normal", "Button", btn_norm)

	# Button Hover (warm gilded highlight & glow)
	var btn_hov: StyleBoxFlat = make_ornate_button_style(
		Color(0.25, 0.19, 0.125, 0.99),
		Color(0.98, 0.80, 0.36, 1.0),
		8
	)
	btn_hov.shadow_color = Color(0.95, 0.72, 0.20, 0.28)
	t.set_stylebox("hover", "Button", btn_hov)

	# Button Pressed
	var btn_prs: StyleBoxFlat = make_ornate_button_style(
		Color(0.10, 0.08, 0.06, 1.0),
		Color(0.84, 0.66, 0.26, 1.0),
		2
	)
	btn_prs.border_width_top = 3
	btn_prs.border_width_bottom = 2
	t.set_stylebox("pressed", "Button", btn_prs)

	# Button Disabled
	var btn_dis: StyleBoxFlat = make_ornate_button_style(
		Color(0.09, 0.085, 0.08, 0.68),
		Color(0.32, 0.28, 0.22, 0.55),
		0
	)
	t.set_stylebox("disabled", "Button", btn_dis)

	# HSlider (antique bronze track + warm gold fill)
	var sl_bg: StyleBoxFlat = StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.06, 0.05, 0.04, 0.95)
	sl_bg.border_color = Color(0.55, 0.42, 0.20, 0.85)
	sl_bg.set_border_width_all(1)
	sl_bg.set_corner_radius_all(4)
	sl_bg.content_margin_top = 4
	sl_bg.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", sl_bg)

	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = Color(0.82, 0.62, 0.22, 0.96)
	sl_fill.set_corner_radius_all(4)
	t.set_stylebox("grabber_area", "HSlider", sl_fill)

	var sl_fill_hi: StyleBoxFlat = sl_fill.duplicate() as StyleBoxFlat
	sl_fill_hi.bg_color = Color(0.98, 0.78, 0.32, 1.0)
	t.set_stylebox("grabber_area_highlight", "HSlider", sl_fill_hi)

	# Button Focus (subtle warm gold rim)
	var btn_foc: StyleBoxFlat = StyleBoxFlat.new()
	btn_foc.bg_color = Color(0, 0, 0, 0)
	btn_foc.border_color = Color(1.0, 0.86, 0.42, 0.75)
	btn_foc.set_border_width_all(2)
	btn_foc.set_corner_radius_all(4)
	t.set_stylebox("focus", "Button", btn_foc)

	# Warm parchment text colors
	t.set_color("font_color", "Button", Color(0.95, 0.89, 0.74, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.82, 1.0))
	t.set_color("font_pressed_color", "Button", Color(0.92, 0.78, 0.46, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.50, 0.46, 0.40, 0.75))
	t.set_color("font_outline_color", "Button", Color(0.05, 0.04, 0.03, 0.9))
	t.set_constant("outline_size", "Button", 2)

	t.set_color("font_color", "Label", Color(0.94, 0.88, 0.74, 1.0))

	_cached_theme = t
	return t


static func make_ornate_button_style(bg: Color, border: Color, shadow_sz: int = 6) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func apply_button_variant(btn: Button, bg_norm: Color, bg_hov: Color, border_norm: Color, border_hov: Color) -> void:
	var n: StyleBoxFlat = make_ornate_button_style(bg_norm, border_norm, 6)
	var h: StyleBoxFlat = make_ornate_button_style(bg_hov, border_hov, 9)
	h.shadow_color = Color(border_hov.r, border_hov.g, border_hov.b, 0.30)
	var p: StyleBoxFlat = make_ornate_button_style(bg_norm.darkened(0.28), border_norm, 2)
	p.border_width_top = 4
	p.border_width_bottom = 2
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
