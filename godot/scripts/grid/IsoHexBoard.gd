class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Isometric 2:1 hex overlay on top of the painted Forest Ruins arena.

@export var hex_radius: float = 54.0

var obstacles: Dictionary = {}       # Vector2i -> true
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)


func _draw() -> void:
	for r in range(HexMath.ROWS):
		for c in range(HexMath.COLS):
			var cell := Vector2i(c, r)
			var center := HexMath.hex_to_iso(cell, hex_radius)
			var poly := HexMath.get_iso_hex_polygon(center, hex_radius * 0.96)

			# Subtle semi-transparent hexes so painted forest floor shines through!
			var fill_col := Color(0.05, 0.08, 0.06, 0.14) if ((c + r) % 2 == 0) else Color(0.08, 0.12, 0.09, 0.20)
			var line_col := Color(0.75, 0.85, 0.72, 0.22)
			var line_w := 1.2

			if obstacles.has(cell):
				fill_col = Color(0.10, 0.12, 0.15, 0.45)
				line_col = Color(0.55, 0.58, 0.65, 0.45)
			elif cell == active_cell:
				fill_col = Color(0.95, 0.78, 0.18, 0.38)
				line_col = Color(1.0, 0.94, 0.52, 0.98)
				line_w = 3.0
			elif attackable.has(cell):
				fill_col = Color(0.92, 0.18, 0.18, 0.48 if cell == hover_cell else 0.30)
				line_col = Color(1.0, 0.45, 0.45, 0.98)
				line_w = 2.8 if cell == hover_cell else 2.2
			elif reachable.has(cell):
				fill_col = Color(0.10, 0.82, 0.74, 0.40 if cell == hover_cell else 0.22)
				line_col = Color(0.40, 0.96, 0.88, 0.85)
				line_w = 2.4 if cell == hover_cell else 1.6
			elif cell == hover_cell:
				fill_col = Color(1.0, 0.9, 0.4, 0.14)
				line_col = Color(1.0, 0.9, 0.45, 0.85)
				line_w = 2.0

			draw_colored_polygon(poly, fill_col)
			var outline := PackedVector2Array(poly)
			outline.append(poly[0])
			draw_polyline(outline, line_col, line_w, true)

			if obstacles.has(cell):
				_draw_ruin_obstacle(center)


func _draw_ruin_obstacle(center: Vector2) -> void:
	draw_set_transform(center + Vector2(6, 5), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 24.0, Color(0, 0, 0, 0.52))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var rock := PackedVector2Array([
		center + Vector2(-20, 6),
		center + Vector2(-14, -22),
		center + Vector2(4, -28),
		center + Vector2(19, -12),
		center + Vector2(21, 7),
		center + Vector2(0, 12)
	])
	draw_colored_polygon(rock, Color(0.28, 0.32, 0.36, 0.96))
	var highlight := PackedVector2Array([
		center + Vector2(-14, -22),
		center + Vector2(4, -28),
		center + Vector2(8, -8),
		center + Vector2(-10, -4)
	])
	draw_colored_polygon(highlight, Color(0.44, 0.50, 0.54, 0.88))
