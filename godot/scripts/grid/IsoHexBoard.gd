class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Perspective Isometric hex overlay (receding trapezoid plane) over the Forest Ruins arena.
## Obstacles are now spawned as Y-sorted 2D prop nodes in UnitsLayer so units properly walk behind/in front of them!

@export var hex_radius: float = 50.0

var obstacles: Dictionary = {}       # Vector2i -> true
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var aoe_preview: Dictionary = {}     # Vector2i -> true (Fireball radius preview)
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)


func _draw() -> void:
	for r in range(HexMath.ROWS):
		for c in range(HexMath.COLS):
			var cell := Vector2i(c, r)
			var poly := HexMath.get_iso_hex_polygon(cell, hex_radius)

			var fill_col := Color(0.04, 0.08, 0.06, 0.10) if ((c + r) % 2 == 0) else Color(0.06, 0.11, 0.08, 0.16)
			var line_col := Color(0.75, 0.88, 0.74, 0.19)
			var line_w := 1.1

			if aoe_preview.has(cell):
				fill_col = Color(0.98, 0.45, 0.10, 0.46)
				line_col = Color(1.0, 0.85, 0.30, 0.98)
				line_w = 2.8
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
			var outline := PackedVector2Array(poly)
			outline.append(poly[0])
			draw_polyline(outline, line_col, line_w, true)
