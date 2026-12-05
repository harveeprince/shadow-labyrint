class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Perspective Isometric hex overlay + movement path arrows + attack direction arrows.

@export var hex_radius: float = 43.0

var obstacles: Dictionary = {}       # Vector2i -> true
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var aoe_preview: Dictionary = {}     # Vector2i -> true (AoE radius preview)
var deploy_cells: Dictionary = {}    # Vector2i -> true (Pre-battle deployment zone)
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)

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

			var fill_col: Color = Color(0.04, 0.08, 0.06, 0.10) if ((c + r) % 2 == 0) else Color(0.06, 0.11, 0.08, 0.16)
			var line_col: Color = Color(0.75, 0.88, 0.74, 0.19)
			var line_w: float = 1.1

			if aoe_preview.has(cell):
				fill_col = Color(0.98, 0.45, 0.10, 0.46)
				line_col = Color(1.0, 0.85, 0.30, 0.98)
				line_w = 2.8
			elif deploy_cells.has(cell):
				fill_col = Color(0.95, 0.78, 0.18, 0.36 if cell == hover_cell else 0.18)
				line_col = Color(1.0, 0.88, 0.35, 0.88)
				line_w = 2.4 if cell == hover_cell else 1.6
			elif obstacles.has(cell):
				fill_col = Color(0.06, 0.08, 0.09, 0.35)
				line_col = Color(0.45, 0.50, 0.54, 0.35)
			elif cell == active_cell:
				fill_col = Color(0.95, 0.78, 0.18, 0.38)
				line_col = Color(1.0, 0.94, 0.52, 0.98)
				line_w = 2.8
			elif attackable.has(cell):
				fill_col = Color(0.92, 0.18, 0.18, 0.48 if cell == hover_cell else 0.30)
				line_col = Color(1.0, 0.45, 0.45, 0.98)
				line_w = 2.8 if cell == hover_cell else 2.2
			elif reachable.has(cell):
				fill_col = Color(0.10, 0.82, 0.74, 0.38 if cell == hover_cell else 0.19)
				line_col = Color(0.40, 0.96, 0.88, 0.82)
				line_w = 2.4 if cell == hover_cell else 1.5
			elif cell == hover_cell:
				fill_col = Color(1.0, 0.9, 0.4, 0.16)
				line_col = Color(1.0, 0.9, 0.45, 0.85)
				line_w = 2.0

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


func _draw_arrowhead(from_pt: Vector2, to_pt: Vector2, col: Color, size: float) -> void:
	var dir: Vector2 = (to_pt - from_pt).normalized()
	if dir.length_squared() < 0.01:
		return
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var tip: Vector2 = to_pt + dir * 4.0
	var left: Vector2 = to_pt - dir * size + perp * (size * 0.55)
	var right: Vector2 = to_pt - dir * size - perp * (size * 0.55)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
