class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Perspective Isometric hex overlay + movement path arrows + attack direction arrows.

@export var hex_radius: float = 43.0

var obstacles: Dictionary = {}       # Vector2i -> true
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var aoe_preview: Dictionary = {}     # Vector2i -> true (AoE radius preview)
var spell_targets: Dictionary = {}   # Vector2i -> true (Valid spell target highlight)
var deploy_cells: Dictionary = {}    # Vector2i -> true (Pre-battle deployment zone)
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)
var _pulse_t: float = 0.0


func _process(delta: float) -> void:
	if active_cell != Vector2i(-1, -1) or not deploy_cells.is_empty() or not spell_targets.is_empty():
		_pulse_t += delta * 5.0
		queue_redraw()

# Hover movement path & attack arrow previews
var path_preview: Array[Vector2i] = []
var attack_arrow_from: Vector2i = Vector2i(-1, -1)
var attack_arrow_to: Vector2i = Vector2i(-1, -1)
var attack_arrow_ranged: bool = false


func clear_hover_arrows() -> void:
	path_preview.clear()
	attack_arrow_from = Vector2i(-1, -1)
	attack_arrow_to = Vector2i(-1, -1)
	attack_arrow_ranged = false


func _draw() -> void:
	for r in range(HexMath.ROWS):
		for c in range(HexMath.COLS):
			var cell: Vector2i = Vector2i(c, r)
			var poly: PackedVector2Array = HexMath.get_iso_hex_polygon(cell, hex_radius)

			var fill_col: Color = Color(0.05, 0.05, 0.04, 0.07) if ((c + r) % 2 == 0) else Color(0.08, 0.07, 0.05, 0.12)
			var line_col: Color = Color(0.76, 0.68, 0.48, 0.20)
			var line_w: float = 1.0

			var pulse: float = 0.5 + 0.5 * sin(_pulse_t)
			if aoe_preview.has(cell):
				fill_col = Color(0.95, 0.38, 0.08, 0.44)
				line_col = Color(1.0, 0.82, 0.28, 0.96)
				line_w = 2.6
			elif spell_targets.has(cell):
				fill_col = Color(0.55, 0.28, 0.96, 0.36 + pulse * 0.16)
				line_col = Color(0.84, 0.65, 1.0, 0.95)
				line_w = 2.6
			elif deploy_cells.has(cell):
				fill_col = Color(0.95, 0.78, 0.18, 0.46 if cell == hover_cell else (0.24 + pulse * 0.12))
				line_col = Color(1.0, 0.92, 0.42, 0.96)
				line_w = 3.0 if cell == hover_cell else 2.2
			elif obstacles.has(cell):
				fill_col = Color(0.05, 0.05, 0.04, 0.28)
				line_col = Color(0.42, 0.38, 0.32, 0.28)
			elif cell == active_cell:
				fill_col = Color(1.0, 0.84, 0.20, 0.30 + pulse * 0.26)
				line_col = Color(1.0, 0.96, 0.58, 1.0)
				line_w = 3.4
			elif attackable.has(cell):
				fill_col = Color(0.84, 0.14, 0.12, 0.46 if cell == hover_cell else 0.26)
				line_col = Color(1.0, 0.40, 0.32, 0.96)
				line_w = 2.8 if cell == hover_cell else 2.0
			elif reachable.has(cell):
				# Classic HoMM3 warm parchment-olive reachable hex highlight
				fill_col = Color(0.68, 0.62, 0.36, 0.36 if cell == hover_cell else 0.17)
				line_col = Color(0.92, 0.84, 0.52, 0.76)
				line_w = 2.2 if cell == hover_cell else 1.4
			elif cell == hover_cell:
				fill_col = Color(0.95, 0.86, 0.50, 0.15)
				line_col = Color(0.98, 0.88, 0.52, 0.78)
				line_w = 1.8

			draw_colored_polygon(poly, fill_col)
			var outline: PackedVector2Array = PackedVector2Array(poly)
			outline.append(poly[0])
			draw_polyline(outline, line_col, line_w, true)

	# 1. Movement path arrow
	if path_preview.size() >= 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for p_cell in path_preview:
			pts.append(HexMath.hex_to_iso(p_cell, hex_radius))
		var path_col: Color = Color(0.42, 0.98, 0.86, 0.90)
		draw_polyline(pts, path_col, 3.2, true)
		for i in range(1, pts.size()):
			draw_circle(pts[i], 3.5, path_col)
		if attack_arrow_to == Vector2i(-1, -1):
			_draw_arrowhead(pts[pts.size() - 2], pts[pts.size() - 1], path_col, 13.0)

	# 2. Attack direction arrow (melee red-gold / ranged sky-gold)
	if attack_arrow_from != Vector2i(-1, -1) and attack_arrow_to != Vector2i(-1, -1):
		var p_from: Vector2 = HexMath.hex_to_iso(attack_arrow_from, hex_radius)
		var p_to: Vector2 = HexMath.hex_to_iso(attack_arrow_to, hex_radius)
		var dir: Vector2 = (p_to - p_from).normalized()
		var p_end: Vector2 = p_to - dir * 10.0
		var atk_col: Color = Color(0.45, 0.88, 1.0, 0.95) if attack_arrow_ranged else Color(1.0, 0.34, 0.24, 0.96)
		draw_line(p_from, p_end, atk_col, 4.0, true)
		_draw_arrowhead(p_from, p_end, atk_col, 16.0)
		if attack_arrow_ranged:
			# Crisp HoMM3-style ranged target crosshair + arrow badge on target hex
			draw_arc(p_to, 18.0, 0.0, TAU, 24, Color(0.65, 0.96, 1.0, 0.92), 2.5, true)
			draw_line(p_to + Vector2(-24, 0), p_to + Vector2(-12, 0), atk_col, 2.5, true)
			draw_line(p_to + Vector2(12, 0), p_to + Vector2(24, 0), atk_col, 2.5, true)
			draw_line(p_to + Vector2(0, -24), p_to + Vector2(0, -12), atk_col, 2.5, true)
			draw_line(p_to + Vector2(0, 12), p_to + Vector2(0, 24), atk_col, 2.5, true)


func _draw_arrowhead(from_pt: Vector2, to_pt: Vector2, col: Color, size: float) -> void:
	var dir: Vector2 = (to_pt - from_pt).normalized()
	if dir.length_squared() < 0.01:
		return
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var tip: Vector2 = to_pt + dir * 4.0
	var left: Vector2 = to_pt - dir * size + perp * (size * 0.55)
	var right: Vector2 = to_pt - dir * size - perp * (size * 0.55)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
