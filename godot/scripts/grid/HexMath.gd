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


static func cube_to_offset(cube: Vector3i) -> Vector2i:
	var col: int = cube.x + ((cube.z - (cube.z & 1)) >> 1)
	return Vector2i(col, cube.z)


## Returns the hex directly behind `to_cell` along the line from adjacent `from_cell`,
## or Vector2i(-1, -1) if not adjacent or out of bounds.
static func step_beyond(from_cell: Vector2i, to_cell: Vector2i) -> Vector2i:
	if distance(from_cell, to_cell) != 1:
		return Vector2i(-1, -1)
	var cf := offset_to_cube(from_cell)
	var ct := offset_to_cube(to_cell)
	var beyond := cube_to_offset(ct + (ct - cf))
	return beyond if in_bounds(beyond) else Vector2i(-1, -1)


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


## --- Big (2-hex) units -------------------------------------------------------
## A big unit stands on two hexes of the same row: the "head" (its logical cell,
## facing the enemy) and the "tail" right behind it. Side 0 faces right, so its
## tail is one hex to the left; side 1 is mirrored.

static func unit_size(unit_def: Dictionary) -> int:
	return 2 if int(unit_def.get("size", 1)) >= 2 else 1


static func tail_offset(size: int, side: int) -> Vector2i:
	if size < 2:
		return Vector2i.ZERO
	return Vector2i(-1, 0) if side == 0 else Vector2i(1, 0)


## All hexes covered by a unit whose head is at `head`.
static func footprint(head: Vector2i, size: int, side: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [head]
	if size >= 2:
		cells.append(head + tail_offset(size, side))
	return cells


## Moves the head so the whole footprint is on the board (e.g. a big unit put in
## column 0 gets its head in column 1 and its tail in column 0).
static func fit_head(head: Vector2i, size: int, side: int) -> Vector2i:
	if size < 2:
		return head
	var off := tail_offset(size, side)
	if not in_bounds(head + off):
		return head - off
	return head


## True when every hex of the footprint is on the board and free.
static func footprint_fits(head: Vector2i, size: int, side: int, blocked: Dictionary) -> bool:
	for c in footprint(head, size, side):
		if not in_bounds(c) or blocked.has(c):
			return false
	return true


## Smallest hex distance between any hex of `a` and any hex of `b`.
static func cells_distance(a: Array, b: Array) -> int:
	var best: int = 999
	for ca in a:
		for cb in b:
			best = mini(best, distance(ca as Vector2i, cb as Vector2i))
	return best


## Middle point of a footprint in board pixels (where the sprite stands).
static func footprint_to_iso(head: Vector2i, size: int, side: int, hex_radius: float) -> Vector2:
	var p := hex_to_iso(head, hex_radius)
	if size >= 2:
		p = (p + hex_to_iso(head + tail_offset(size, side), hex_radius)) * 0.5
	return p


## Head cells from which a unit (footprint size/side) stands next to `target_cells`.
## Only cells in `reachable` are returned, plus `current_head` when it is already adjacent.
static func melee_slots(current_head: Vector2i, size: int, side: int, target_cells: Array, reachable: Dictionary) -> Array[Vector2i]:
	var slots: Array[Vector2i] = []
	if cells_distance(footprint(current_head, size, side), target_cells) == 1:
		slots.append(current_head)
	for k in reachable.keys():
		var h: Vector2i = k as Vector2i
		if h != current_head and cells_distance(footprint(h, size, side), target_cells) == 1:
			slots.append(h)
	return slots


## `tail` = tail_offset() of the moving unit (Vector2i.ZERO for normal units).
## For big units the result holds head positions whose tail hex is free too.
## `stop` = hexes (bog) where a ground unit must end its move: it can enter them but not go on.
static func get_reachable_hexes(start: Vector2i, speed: int, is_flying: bool, blocked: Dictionary, tail: Vector2i = Vector2i.ZERO, stop: Dictionary = {}) -> Dictionary:
	var reachable: Dictionary = {}
	if is_flying:
		for r in range(ROWS):
			for c in range(COLS):
				var cell := Vector2i(c, r)
				var d := distance(start, cell)
				if d > 0 and d <= speed and not blocked.has(cell) and _tail_ok(cell, tail, blocked):
					reachable[cell] = { "dist": d, "parent": start }
		return reachable

	var queue: Array = [{ "cell": start, "dist": 0, "halt": false }]
	var visited: Dictionary = { start: true }

	while queue.size() > 0:
		var curr: Dictionary = queue.pop_front()
		if curr["dist"] >= speed or bool(curr["halt"]):
			continue
		for n in get_neighbors(curr["cell"]):
			if visited.has(n) or blocked.has(n) or not _tail_ok(n, tail, blocked):
				continue
			visited[n] = true
			var nd: int = curr["dist"] + 1
			reachable[n] = { "dist": nd, "parent": curr["cell"] }
			var halt: bool = stop.has(n) or (tail != Vector2i.ZERO and stop.has(n + tail))
			queue.append({ "cell": n, "dist": nd, "halt": halt })

	return reachable


static func _tail_ok(head: Vector2i, tail: Vector2i, blocked: Dictionary) -> bool:
	if tail == Vector2i.ZERO:
		return true
	var t := head + tail
	return in_bounds(t) and not blocked.has(t)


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


## Start rows for n stacks on a side: spread evenly over rows 1..7 and centred (like HoMM),
## instead of filling from the top. 7 stacks keep rows 1..7.
static func spread_rows(n: int) -> Array[int]:
	var out: Array[int] = []
	var slots: int = 7
	for i in range(mini(n, slots)):
		var r: int = 1 + int(round((float(i) + 0.5) * float(slots) / float(n) - 0.5))
		if not out.is_empty() and r <= out[out.size() - 1]:
			r = out[out.size() - 1] + 1
		out.append(r)
	return out
