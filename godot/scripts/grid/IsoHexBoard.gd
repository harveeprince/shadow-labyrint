class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Isometric 2:1 forest-ruins battlefield, obstacles, reachable hexes, and attack highlights.

@export var hex_radius: float = 54.0

var obstacles: Dictionary = {}       # Vector2i -> true
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)


func _draw() -> void:
	# 1. Atmospheric ground plate under the 9x9 hex island
	var bg_pts := PackedVector2Array([
		Vector2(-520, 0),
		Vector2(0, -265),
		Vector2(520, 0),
		Vector2(0, 265)
	])
	draw_colored_polygon(bg_pts, Color(0.06, 0.11, 0.09, 0.9))

	# 2. Draw all 9x9 isometric hex tiles
	for r in range(HexMath.ROWS):
		for c in range(HexMath.COLS):
			var cell := Vector2i(c, r)
			var center := HexMath.hex_to_iso(cell, hex_radius)
			var poly := HexMath.get_iso_hex_polygon(center, hex_radius * 0.96)

			var fill_col := Color(0.11, 0.18, 0.14, 0.96) if ((c + r) % 2 == 0) else Color(0.13, 0.21, 0.16, 0.96)
			var line_col := Color(0.32, 0.48, 0.38, 0.35)
			var line_w := 1.4

			if obstacles.has(cell):
				fill_col = Color(0.18, 0.20, 0.23, 0.98)
				line_col = Color(0.45, 0.48, 0.55, 0.5)
			elif cell == active_cell:
				fill_col = Color(0.75, 0.60, 0.12, 0.42)
				line_col = Color(1.0, 0.92, 0.45, 0.95)
				line_w = 2.8
			elif attackable.has(cell):
				fill_col = Color(0.85, 0.20, 0.20, 0.46 if cell == hover_cell else 0.28)
				line_col = Color(1.0, 0.42, 0.42, 0.95)
				line_w = 2.6 if cell == hover_cell else 2.0
			elif reachable.has(cell):
				fill_col = Color(0.12, 0.72, 0.65, 0.42 if cell == hover_cell else 0.22)
				line_col = Color(0.35, 0.92, 0.85, 0.85)
				line_w = 2.2 if cell == hover_cell else 1.6
			elif cell == hover_cell:
				line_col = Color(0.95, 0.85, 0.4, 0.75)
				line_w = 2.0

			draw_colored_polygon(poly, fill_col)
			# Close outline loop
			var outline := PackedVector2Array(poly)
			outline.append(poly[0])
			draw_polyline(outline, line_col, line_w, true)

			# Draw stylized stone ruin pillar on obstacle tiles
			if obstacles.has(cell):
				_draw_ruin_obstacle(center)


func _draw_ruin_obstacle(center: Vector2) -> void:
	# Shadow
	draw_set_transform(center + Vector2(6, 4), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 24.0, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Mossy stone monolith
	var rock := PackedVector2Array([
		center + Vector2(-20, 6),
		center + Vector2(-14, -22),
		center + Vector2(4, -28),
		center + Vector2(19, -12),
		center + Vector2(21, 7),
		center + Vector2(0, 12)
	])
	draw_colored_polygon(rock, Color(0.32, 0.36, 0.42, 1.0))
	var highlight := PackedVector2Array([
		center + Vector2(-14, -22),
		center + Vector2(4, -28),
		center + Vector2(8, -8),
		center + Vector2(-10, -4)
	])
	draw_colored_polygon(highlight, Color(0.45, 0.50, 0.56, 0.85))
