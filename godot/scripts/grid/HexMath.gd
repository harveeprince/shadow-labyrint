class_name HexMath
extends RefCounted

## Pure logical hex-grid math (odd-r offset, 9x9 test arena) + 2:1 Isometric projection.
## Combat rules depend ONLY on logical Vector2i(col, row), never on visual pixels.

const COLS: int = 9
const ROWS: int = 9
const ISO_Y_SCALE: float = 0.54  # ~2:1 isometric perspective compression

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


## Returns Dictionary: Vector2i -> { "dist": int, "parent": Vector2i }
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


## Project logical hex (col, row) to 2:1 Isometric pixel position (centered around origin)
static func hex_to_iso(cell: Vector2i, hex_radius: float) -> Vector2:
	var w := sqrt(3.0) * hex_radius
	var h := 1.5 * hex_radius
	var flat_x := cell.x * w + (w * 0.5 if (cell.y & 1) == 1 else 0.0)
	var flat_y := cell.y * h
	# Center grid around (0, 0)
	var total_w := w * (COLS - 0.5)
	var total_h := h * (ROWS - 1)
	var cx := flat_x - total_w * 0.5
	var cy := (flat_y - total_h * 0.5) * ISO_Y_SCALE
	return Vector2(cx, cy)


## Find closest logical hex to a local 2D pixel position
static func iso_to_hex(local_pos: Vector2, hex_radius: float) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_dist := INF
	# Un-squash Y for accurate radial distance check
	var un_pos := Vector2(local_pos.x, local_pos.y / ISO_Y_SCALE)
	for r in range(ROWS):
		for c in range(COLS):
			var cell := Vector2i(c, r)
			var center := hex_to_iso(cell, hex_radius)
			var un_center := Vector2(center.x, center.y / ISO_Y_SCALE)
			var d := un_pos.distance_to(un_center)
			if d < hex_radius * 0.96 and d < best_dist:
				best_dist = d
				best = cell
	return best


## Returns PackedVector2Array of the 6 vertices of an isometric pointy-top hex
static func get_iso_hex_polygon(center: Vector2, hex_radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var angle := deg_to_rad(60.0 * i - 30.0)
		var vx := center.x + hex_radius * cos(angle)
		var vy := center.y + hex_radius * sin(angle) * ISO_Y_SCALE
		pts.append(Vector2(vx, vy))
	return pts
