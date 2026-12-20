class_name IsoHexBoard
extends Node2D

## Draws the 9x9 Perspective Isometric hex overlay + movement path arrows + attack direction arrows.

@export var hex_radius: float = 43.0

var obstacles: Dictionary = {}       # Vector2i -> true
var rune_hexes: Dictionary = {}      # Vector2i -> "fury" | "bastion" | "mana"
var hazards: Dictionary = {}         # Vector2i -> "bog" | "thorns" | "forest" (passable hexes with an effect)
var terrain: Dictionary = {}         # Vector2i -> "river" | "ford" | "chasm" | "ridge" | "forest" (big multi-hex terrain)
var reachable: Dictionary = {}       # Vector2i -> { dist, parent }
var attackable: Dictionary = {}      # Vector2i -> "melee" | "ranged"
var aoe_preview: Dictionary = {}     # Vector2i -> true (AoE radius preview)
var spell_targets: Dictionary = {}   # Vector2i -> true (Valid spell target highlight)
var threat_cells: Dictionary = {}    # Vector2i -> true (Enemy threat / movement range preview)
var deploy_cells: Dictionary = {}    # Vector2i -> true (Pre-battle deployment zone)
var approach_cells: Dictionary = {}  # Vector2i -> true (Touch: hexes you can strike the chosen enemy from)
var active_cell: Vector2i = Vector2i(-1, -1)
var hover_cell: Vector2i = Vector2i(-1, -1)
# Big (2-hex) units: second hex of the acting unit, tail of the hovered move target, tail offset used by reachable
var active_tail: Vector2i = Vector2i(-1, -1)
var hover_tail: Vector2i = Vector2i(-1, -1)
var move_tail: Vector2i = Vector2i.ZERO
var _pulse_t: float = 0.0
var _redraw_acc: float = 0.0


func _process(delta: float) -> void:
	if active_cell != Vector2i(-1, -1) or not deploy_cells.is_empty() or not spell_targets.is_empty() or not rune_hexes.is_empty() or not approach_cells.is_empty():
		_pulse_t += delta * 5.0
		# The whole board is redrawn for the pulse; on low graphics ~20 times a second is enough.
		_redraw_acc += delta
		if not GfxSettings.is_low() or _redraw_acc >= 0.05:
			_redraw_acc = 0.0
			queue_redraw()

# Hover movement path & attack arrow previews
var path_preview: Array[Vector2i] = []
var attack_arrow_from: Vector2i = Vector2i(-1, -1)
var attack_arrow_to: Vector2i = Vector2i(-1, -1)
var attack_arrow_ranged: bool = false
# Tactical previews for Dragon Breath, Mountain Titan Cleave, and Knockback
var breath_preview_cell: Vector2i = Vector2i(-1, -1)
var cleave_preview_cells: Array[Vector2i] = []
var knockback_preview_cell: Vector2i = Vector2i(-1, -1)
var knockback_wall_slam: bool = false


func clear_hover_arrows() -> void:
	path_preview.clear()
	attack_arrow_from = Vector2i(-1, -1)
	attack_arrow_to = Vector2i(-1, -1)
	attack_arrow_ranged = false
	breath_preview_cell = Vector2i(-1, -1)
	cleave_preview_cells.clear()
	knockback_preview_cell = Vector2i(-1, -1)
	knockback_wall_slam = false


func _draw() -> void:
	_draw_terrain()
	for r in range(HexMath.ROWS):
		for c in range(HexMath.COLS):
			var cell: Vector2i = Vector2i(c, r)
			var poly: PackedVector2Array = HexMath.get_iso_hex_polygon(cell, hex_radius)

			var fill_col: Color = Color(0.04, 0.035, 0.03, 0.035) if ((c + r) % 2 == 0) else Color(0.06, 0.05, 0.04, 0.065)
			var line_col: Color = Color(0.82, 0.72, 0.48, 0.16)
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
			elif cell == active_cell or cell == active_tail:
				fill_col = Color(1.0, 0.90, 0.12, 0.36 + pulse * 0.34)
				line_col = Color(1.0, 0.98, 0.36, 1.0)
				line_w = 4.6
			elif approach_cells.has(cell):
				# Touch melee: hexes to strike from, the chosen one is brighter
				var chosen: bool = (cell == attack_arrow_from)
				fill_col = Color(1.0, 0.70, 0.18, (0.42 if chosen else 0.18) + pulse * 0.14)
				line_col = Color(1.0, 0.90, 0.38, 1.0 if chosen else 0.85)
				line_w = 3.6 if chosen else 2.4
			elif deploy_cells.has(cell):
				fill_col = Color(0.95, 0.78, 0.18, 0.46 if cell == hover_cell else (0.24 + pulse * 0.12))
				line_col = Color(1.0, 0.92, 0.42, 0.96)
				line_w = 3.0 if cell == hover_cell else 2.2
			elif obstacles.has(cell):
				if str(terrain.get(cell, "")) in ["river", "chasm"]:
					# The river / chasm itself is drawn under the grid; keep it clear
					fill_col = Color(0, 0, 0, 0)
					line_col = Color(0.42, 0.38, 0.32, 0.12)
				else:
					fill_col = Color(0.05, 0.05, 0.04, 0.28)
					line_col = Color(0.42, 0.38, 0.32, 0.28)
			elif attackable.has(cell):
				fill_col = Color(0.84, 0.14, 0.12, 0.46 if cell == hover_cell else 0.26)
				line_col = Color(1.0, 0.40, 0.32, 0.96)
				line_w = 2.8 if cell == hover_cell else 2.0
			elif reachable.has(cell) or cell == hover_tail:
				# Classic HoMM3 warm parchment-olive reachable hex highlight
				var hov: bool = (cell == hover_cell or cell == hover_tail)
				fill_col = Color(0.68, 0.62, 0.36, 0.36 if hov else 0.17)
				line_col = Color(0.92, 0.84, 0.52, 0.76)
				line_w = 2.2 if hov else 1.4
			elif cell == hover_cell:
				fill_col = Color(0.95, 0.86, 0.50, 0.15)
				line_col = Color(0.98, 0.88, 0.52, 0.78)
				line_w = 1.8

			draw_colored_polygon(poly, fill_col)
			var outline: PackedVector2Array = PackedVector2Array(poly)
			outline.append(poly[0])
			draw_polyline(outline, line_col, line_w, true)

			if threat_cells.has(cell) and not obstacles.has(cell):
				draw_colored_polygon(poly, Color(0.92, 0.16, 0.24, 0.18))
				draw_polyline(outline, Color(1.0, 0.30, 0.34, 0.82), 2.2, true)

			# Tactical previews: Dragon Breath behind-hex, Titan Cleave arc, Knockback landing
			if cell == breath_preview_cell:
				draw_colored_polygon(poly, Color(0.18, 0.90, 0.60, 0.30 + pulse * 0.18))
				draw_polyline(outline, Color(0.45, 1.0, 0.78, 0.96), 3.0, true)
			if cleave_preview_cells.has(cell):
				draw_colored_polygon(poly, Color(1.0, 0.68, 0.16, 0.24 + pulse * 0.14))
				draw_polyline(outline, Color(1.0, 0.86, 0.36, 0.92), 2.6, true)
			if cell == knockback_preview_cell:
				draw_colored_polygon(poly, Color(0.98, 0.74, 0.22, 0.22 + pulse * 0.14))
				draw_polyline(outline, Color(1.0, 0.88, 0.42, 0.92), 2.6, true)
			if knockback_wall_slam and cell == attack_arrow_to:
				draw_polyline(outline, Color(1.0, 0.28, 0.16, 0.96), 3.6, true)

			if hazards.has(cell):
				_draw_hazard(cell, str(hazards[cell]))
			if rune_hexes.has(cell):
				_draw_rune_sigil(cell, str(rune_hexes[cell]), pulse)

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

	# 2. Attack direction arrow (melee red-gold / ranged sky-gold) + highlight the melee approach hex clearly!
	if attack_arrow_from != Vector2i(-1, -1) and attack_arrow_to != Vector2i(-1, -1):
		var p_from: Vector2 = HexMath.hex_to_iso(attack_arrow_from, hex_radius)
		var p_to: Vector2 = HexMath.hex_to_iso(attack_arrow_to, hex_radius)
		var dir: Vector2 = (p_to - p_from).normalized()
		var p_end: Vector2 = p_to - dir * 10.0
		var atk_col: Color = Color(0.45, 0.88, 1.0, 0.95) if attack_arrow_ranged else Color(1.0, 0.34, 0.24, 0.96)
		if not attack_arrow_ranged:
			var app_poly: PackedVector2Array = HexMath.get_iso_hex_polygon(attack_arrow_from, hex_radius)
			draw_colored_polygon(app_poly, Color(1.0, 0.68, 0.16, 0.34))
			var app_out: PackedVector2Array = PackedVector2Array(app_poly)
			app_out.append(app_poly[0])
			draw_polyline(app_out, Color(1.0, 0.88, 0.28, 0.98), 3.4, true)
			draw_circle(p_from, 6.0, Color(1.0, 0.90, 0.32, 0.96))
		draw_line(p_from, p_end, atk_col, 4.5, true)
		_draw_arrowhead(p_from, p_end, atk_col, 17.0)
		if breath_preview_cell != Vector2i(-1, -1):
			var p_br: Vector2 = HexMath.hex_to_iso(breath_preview_cell, hex_radius)
			draw_line(p_to, p_br, Color(0.32, 0.98, 0.70, 0.92), 4.0, true)
			_draw_arrowhead(p_to, p_br, Color(0.32, 0.98, 0.70, 0.95), 14.0)
		if knockback_preview_cell != Vector2i(-1, -1):
			var p_kb: Vector2 = HexMath.hex_to_iso(knockback_preview_cell, hex_radius)
			draw_line(p_to, p_kb, Color(1.0, 0.82, 0.30, 0.92), 3.2, true)
			_draw_arrowhead(p_to, p_kb, Color(1.0, 0.82, 0.30, 0.95), 13.0)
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


func _draw_rune_sigil(cell: Vector2i, rune_type: String, pulse: float) -> void:
	var info: Dictionary = ArenaScenarios.get_rune_info(rune_type)
	if info.is_empty():
		return
	var col: Color = info["color"] as Color
	var center: Vector2 = HexMath.hex_to_iso(cell, hex_radius)
	var d_scale: float = HexMath.get_row_depth_scale(float(cell.y))
	var rx: float = 20.0 * d_scale
	var ry: float = 12.0 * d_scale
	var ring_pts: PackedVector2Array = PackedVector2Array()
	for i in range(21):
		var a: float = float(i) / 20.0 * TAU
		ring_pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	var glow_col: Color = Color(col.r, col.g, col.b, 0.12 + pulse * 0.08)
	draw_colored_polygon(ring_pts, glow_col)
	draw_polyline(ring_pts, Color(col.r, col.g, col.b, 0.56 + pulse * 0.22), 1.8, true)
	# Inner runic diamond (subtle so stack badges & damage popups stay 100% legible)
	var d_pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0, -ry * 0.58),
		center + Vector2(rx * 0.48, 0),
		center + Vector2(0, ry * 0.58),
		center + Vector2(-rx * 0.48, 0),
		center + Vector2(0, -ry * 0.58)
	])
	draw_polyline(d_pts, Color(1.0, 0.96, 0.85, 0.52 + pulse * 0.18), 1.4, true)


## Big terrain under the grid: rivers and chasms as one continuous band.
## Each water / chasm hex first gets a slightly larger "bank" shape, then all of them get their
## fill on top, so the seams between neighbouring hexes disappear.
func _draw_terrain() -> void:
	if terrain.is_empty():
		return
	var water: Array[Vector2i] = []
	var chasm: Array[Vector2i] = []
	for c_v in terrain.keys():
		var t: String = str(terrain[c_v])
		if t == "river" or t == "ford":
			water.append(c_v as Vector2i)
		elif t == "chasm":
			chasm.append(c_v as Vector2i)
	var flow: float = _pulse_t * 0.35
	for c_v in terrain.keys():
		if str(terrain[c_v]) == "forest":
			draw_colored_polygon(_scaled_hex(c_v as Vector2i, 1.1), Color(0.06, 0.16, 0.04, 0.50))
	# banks / rims
	for c in water:
		draw_colored_polygon(_scaled_hex(c, 1.16), Color(0.30, 0.26, 0.14, 0.55))
	for c in chasm:
		draw_colored_polygon(_scaled_hex(c, 1.18), Color(0.52, 0.44, 0.34, 0.70))
	# fills
	for c in water:
		var shallow: bool = str(terrain[c]) == "ford"
		draw_colored_polygon(_scaled_hex(c, 1.04), Color(0.30, 0.52, 0.62, 0.80) if shallow else Color(0.12, 0.30, 0.46, 0.86))
	for c in chasm:
		draw_colored_polygon(_scaled_hex(c, 1.05), Color(0.10, 0.07, 0.06, 0.92))
	# the flowing middle of the river and the deep crack of the chasm
	_draw_links(water, Color(0.36, 0.62, 0.78, 0.55), 15.0)
	_draw_links(chasm, Color(0.02, 0.01, 0.01, 0.95), 16.0)
	for c in chasm:
		var cc: Vector2 = HexMath.hex_to_iso(c, hex_radius)
		var d: float = HexMath.get_row_depth_scale(float(c.y))
		draw_colored_polygon(_scaled_hex(c, 0.62), Color(0.02, 0.01, 0.01, 0.95))
		# a few jagged rock edges on the rim
		for k in range(4):
			var a: float = float(k) / 4.0 * TAU + float(c.x + c.y)
			var rp: Vector2 = cc + Vector2(cos(a) * 30.0, sin(a) * 15.0) * d
			draw_colored_polygon(PackedVector2Array([rp + Vector2(-5, 2) * d, rp + Vector2(0, -6) * d, rp + Vector2(6, 1) * d]), Color(0.62, 0.54, 0.44, 0.85))
	# glints moving along the water + ford stepping stones
	for c in water:
		var cc: Vector2 = HexMath.hex_to_iso(c, hex_radius)
		var d: float = HexMath.get_row_depth_scale(float(c.y))
		if str(terrain[c]) == "ford":
			for st in [Vector2(-18, 3), Vector2(-4, -4), Vector2(10, 4), Vector2(22, -3)]:
				_draw_ellipse(cc + (st as Vector2) * d, 7.0 * d, 3.6 * d, Color(0.62, 0.60, 0.54, 0.95))
				_draw_ellipse(cc + ((st as Vector2) + Vector2(-1, -1.5)) * d, 4.0 * d, 1.8 * d, Color(0.80, 0.78, 0.72, 0.9))
		else:
			for k in range(3):
				var ph: float = fposmod(flow + float(k) / 3.0 + float(c.x * 7 + c.y * 3) * 0.13, 1.0)
				var gp: Vector2 = cc + Vector2((ph - 0.5) * 22.0, (ph - 0.5) * 30.0 + float(k - 1) * 6.0) * d
				draw_line(gp, gp + Vector2(7.0, 2.0) * d, Color(0.80, 0.92, 1.0, 0.55 * sin(ph * PI)), 1.6, true)


## Thick line + round joints between every two neighbouring cells of the list.
func _draw_links(cells: Array[Vector2i], col: Color, width: float) -> void:
	var setc: Dictionary = {}
	for c in cells:
		setc[c] = true
	for c in cells:
		var cc: Vector2 = HexMath.hex_to_iso(c, hex_radius)
		var d: float = HexMath.get_row_depth_scale(float(c.y))
		draw_circle(cc, width * 0.5 * d, col)
		for n in HexMath.get_neighbors(c):
			if setc.has(n) and (n.y > c.y or (n.y == c.y and n.x > c.x)):
				draw_line(cc, HexMath.hex_to_iso(n, hex_radius), col, width * d, true)


func _scaled_hex(cell: Vector2i, k: float) -> PackedVector2Array:
	var poly: PackedVector2Array = HexMath.get_iso_hex_polygon(cell, hex_radius)
	var cc: Vector2 = HexMath.hex_to_iso(cell, hex_radius)
	var out: PackedVector2Array = PackedVector2Array()
	for pt in poly:
		out.append(cc + (pt - cc) * k)
	return out


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k in range(14):
		var a: float = float(k) / 14.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


## Bog = murky puddle with ripples; thorns = a cluster of dark-red spikes.
func _draw_hazard(cell: Vector2i, hazard_type: String) -> void:
	var center: Vector2 = HexMath.hex_to_iso(cell, hex_radius)
	var d: float = HexMath.get_row_depth_scale(float(cell.y))
	var poly: PackedVector2Array = HexMath.get_iso_hex_polygon(cell, hex_radius)
	if hazard_type == "bog":
		draw_colored_polygon(poly, Color(0.20, 0.26, 0.10, 0.42))
		for i in range(3):
			var rx: float = (10.0 + i * 8.0) * d
			var ry: float = (4.0 + i * 3.4) * d
			var off: Vector2 = Vector2((i - 1) * 5.0 * d, (i % 2) * 3.0 * d)
			var pts: PackedVector2Array = PackedVector2Array()
			for k in range(19):
				var a: float = float(k) / 18.0 * TAU
				pts.append(center + off + Vector2(cos(a) * rx, sin(a) * ry))
			draw_polyline(pts, Color(0.56, 0.66, 0.34, 0.55 - i * 0.12), 1.4, true)
	elif hazard_type == "forest":
		# Trees at the back of the hex, so a stack standing in front stays visible
		var trees: Array[Vector2] = [Vector2(-20, -8), Vector2(2, -14), Vector2(22, -6)]
		for i in range(trees.size()):
			var tb: Vector2 = center + trees[i] * d
			var th: float = (36.0 + float((cell.x * 2 + cell.y + i) % 3) * 6.0) * d
			draw_line(tb, tb + Vector2(0, -th * 0.3), Color(0.28, 0.18, 0.09, 0.98), 3.0 * d, true)
			for layer in range(3):
				var ly: float = th * (0.22 + 0.22 * float(layer))
				var lw: float = (15.0 - 3.6 * float(layer)) * d
				var shade: float = 0.06 + 0.05 * float(layer)
				var tri: PackedVector2Array = PackedVector2Array([
					tb + Vector2(-lw, -ly), tb + Vector2(0, -ly - th * 0.36), tb + Vector2(lw, -ly)
				])
				draw_colored_polygon(tri, Color(shade, 0.26 + shade * 1.4, 0.10, 0.97))
				# lit edge on the right side of each layer
				draw_line(tb + Vector2(0, -ly - th * 0.36), tb + Vector2(lw, -ly), Color(0.36, 0.56, 0.22, 0.75), 1.3 * d, true)
	elif hazard_type == "thorns":
		draw_colored_polygon(poly, Color(0.30, 0.10, 0.06, 0.34))
		var spikes: Array[Vector2] = [Vector2(-16, 4), Vector2(-7, -3), Vector2(3, 5), Vector2(12, -2), Vector2(-2, -9), Vector2(17, 6)]
		for sp in spikes:
			var base: Vector2 = center + sp * d
			var h: float = 13.0 * d
			draw_colored_polygon(PackedVector2Array([
				base + Vector2(-3.2 * d, 0), base + Vector2(0, -h), base + Vector2(3.2 * d, 0)
			]), Color(0.42, 0.12, 0.08, 0.92))
			draw_line(base + Vector2(0, -h * 0.4), base + Vector2(4.0 * d, -h * 0.75), Color(0.62, 0.20, 0.12, 0.9), 1.2, true)
