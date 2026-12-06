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

	# Button Normal (beveled antique dark bronze-iron)
	var btn_norm: StyleBoxFlat = StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.145, 0.118, 0.095, 0.96)
	btn_norm.border_color = Color(0.64, 0.49, 0.22, 0.92)
	btn_norm.border_width_left = 2
	btn_norm.border_width_top = 2
	btn_norm.border_width_right = 2
	btn_norm.border_width_bottom = 3
	btn_norm.set_corner_radius_all(4)
	btn_norm.content_margin_left = 10
	btn_norm.content_margin_right = 10
	btn_norm.content_margin_top = 6
	btn_norm.content_margin_bottom = 6
	t.set_stylebox("normal", "Button", btn_norm)

	# Button Hover (warm gilded highlight)
	var btn_hov: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_hov.bg_color = Color(0.24, 0.185, 0.125, 0.98)
	btn_hov.border_color = Color(0.96, 0.78, 0.34, 1.0)
	t.set_stylebox("hover", "Button", btn_hov)

	# Button Pressed
	var btn_prs: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_prs.bg_color = Color(0.10, 0.08, 0.06, 1.0)
	btn_prs.border_color = Color(0.82, 0.64, 0.25, 1.0)
	btn_prs.border_width_top = 3
	btn_prs.border_width_bottom = 2
	t.set_stylebox("pressed", "Button", btn_prs)

	# Button Disabled
	var btn_dis: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_dis.bg_color = Color(0.09, 0.085, 0.08, 0.68)
	btn_dis.border_color = Color(0.32, 0.28, 0.22, 0.55)
	t.set_stylebox("disabled", "Button", btn_dis)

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
