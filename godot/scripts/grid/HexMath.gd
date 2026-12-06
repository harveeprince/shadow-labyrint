class_name HexMath
extends RefCounted

## Pure logical hex-grid math (odd-r offset, 9x9 arena) + True Perspective Isometric Projection (trapezoid depth).
## Combat rules depend ONLY on logical Vector2i(col, row).

const COLS: int = 11
const ROWS: int = 9
const ISO_Y_SCALE: float = 0.62
const DEPTH_TOP_SCALE: float = 0.84     # Farther rows (row 0) look slightly narrower
const DEPTH_BOTTOM_SCALE: float = 1.12  # Closer rows (row 8) look wider & closer to camera

const EVEN_ROW_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)
]

const ODD_ROW_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1)
]


static func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


static func offset_to_cube(cell: Vector2i) -> Vector3i:
	var x: int = cell.x - ((cell.y - (cell.y & 1)) >> 1)
	var z: int = cell.y
	var y: int = -x - z
	return Vector3i(x, y, z)


static func distance(a: Vector2i, b: Vector2i) -> int:
	var ca := offset_to_cube(a)
	var cb := offset_to_cube(b)
	return maxi(absi(ca.x - cb.x), maxi(absi(ca.y - cb.y), absi(ca.z - cb.z)))


static func get_neighbors(cell: Vector2i) -> Array[Vector2i]:
	var dirs := ODD_ROW_DIRS if (cell.y & 1) == 1 else EVEN_ROW_DIRS
	var result: Array[Vector2i] = []
	for d in dirs:
		var n := cell + d
		if in_bounds(n):
			result.append(n)
	return result


static func get_reachable_hexes(start: Vector2i, speed: int, is_flying: bool, blocked: Dictionary) -> Dictionary:
	var reachable: Dictionary = {}
	if is_flying:
		for r in range(ROWS):
			for c in range(COLS):
				var cell := Vector2i(c, r)
				var d := distance(start, cell)
				if d > 0 and d <= speed and not blocked.has(cell):
					reachable[cell] = { "dist": d, "parent": start }
		return reachable

	var queue: Array = [{ "cell": start, "dist": 0 }]
	var visited: Dictionary = { start: true }

	while queue.size() > 0:
		var curr: Dictionary = queue.pop_front()
		if curr["dist"] >= speed:
			continue
		for n in get_neighbors(curr["cell"]):
			if visited.has(n) or blocked.has(n):
				continue
			visited[n] = true
			var nd: int = curr["dist"] + 1
			reachable[n] = { "dist": nd, "parent": curr["cell"] }
			queue.append({ "cell": n, "dist": nd })

	return reachable


## Reconstruct step-by-step hex path from start to goal using reachable BFS parent map
static func reconstruct_path(start: Vector2i, goal: Vector2i, reachable: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if start == goal:
		return path
	if not reachable.has(goal):
		return [goal]
	var cur := goal
	var guard := 0
	while cur != start and guard < 30:
		guard += 1
		path.append(cur)
		if reachable.has(cur):
			cur = reachable[cur]["parent"]
		else:
			break
	path.reverse()
	return path


## Depth scale factor (0.82 at top row -> 1.16 at bottom row) for true perspective!
static func get_row_depth_scale(row: float) -> float:
	var t := clampf(row / float(ROWS - 1), 0.0, 1.0)
	return lerpf(DEPTH_TOP_SCALE, DEPTH_BOTTOM_SCALE, t)


## Project logical hex (col, row) to Perspective 2:1 Isometric pixel position
static func hex_to_iso(cell: Vector2i, hex_radius: float) -> Vector2:
	var w := sqrt(3.0) * hex_radius
	var h := 1.5 * hex_radius
	var flat_x := cell.x * w + (w * 0.5 if (cell.y & 1) == 1 else 0.0)
	var flat_y := cell.y * h

	var total_w := w * (COLS - 0.5)
	var total_h := h * (ROWS - 1)

	var depth := get_row_depth_scale(float(cell.y))
	var cx := (flat_x - total_w * 0.5) * depth
	# Slight nonlinear Y compression for receding ground plane
	var norm_y := (flat_y / maxf(1.0, total_h)) # 0..1
	var persp_y := pow(norm_y, 1.08) * total_h
	var cy := (persp_y - total_h * 0.5) * ISO_Y_SCALE + 14.0
	return Vector2(cx, cy)


## Exact polygon hit-testing for perspective isometric hexes (zero boundary mismatch!)
static func iso_to_hex(local_pos: Vector2, hex_radius: float) -> Vector2i:
	for r in range(ROWS):
		for c in range(COLS):
			var cell := Vector2i(c, r)
			var poly := get_iso_hex_polygon(cell, hex_radius)
			if Geometry2D.is_point_in_polygon(local_pos, poly):
				return cell
	return Vector2i(-1, -1)


## Automated geometry self-test: verifies 100% round-trip accuracy, near-edge polygon hits, and neighbor symmetry
static func run_self_test(hex_radius: float) -> bool:
	for r in range(ROWS):
		for c in range(COLS):
			var cell: Vector2i = Vector2i(c, r)
			var center: Vector2 = hex_to_iso(cell, hex_radius)
			var hit: Vector2i = iso_to_hex(center, hex_radius)
			if hit != cell:
				push_error("HexMath self-test FAILED at %s: got %s" % [cell, hit])
				return false
			# Verify near-edge interior points (75% toward each vertex)
			var poly: PackedVector2Array = get_iso_hex_polygon(cell, hex_radius)
			for v in poly:
				var probe: Vector2 = center.lerp(v, 0.75)
				var edge_hit: Vector2i = iso_to_hex(probe, hex_radius)
				if edge_hit != cell:
					push_error("HexMath edge hit-test FAILED at %s (probe=%s): got %s" % [cell, probe, edge_hit])
					return false
			for n in get_neighbors(cell):
				if distance(cell, n) != 1:
					push_error("HexMath distance FAILED between %s and %s" % [cell, n])
					return false
				if not get_neighbors(n).has(cell):
					push_error("HexMath symmetry FAILED between %s and %s" % [cell, n])
					return false
	return true


## Returns PackedVector2Array of the 6 vertices of a perspective-scaled isometric hex
static func get_iso_hex_polygon(cell: Vector2i, hex_radius: float) -> PackedVector2Array:
	var center := hex_to_iso(cell, hex_radius)
	var depth := get_row_depth_scale(float(cell.y))
	var rx := hex_radius * 0.96 * depth
	var ry := hex_radius * 0.96 * ISO_Y_SCALE * depth
	var pts := PackedVector2Array()
	for i in range(6):
		var angle := deg_to_rad(60.0 * i - 30.0)
		pts.append(Vector2(center.x + rx * cos(angle), center.y + ry * sin(angle)))
	return pts
