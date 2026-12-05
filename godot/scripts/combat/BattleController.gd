extends Node2D

## FATEHEX — Godot 4 Vertical Slice Battle Controller (9x9 Isometric 3v3 Test Arena)
## Demonstrates: 2:1 Iso Hex Grid, Y-Sorted Units, Movement, Ranged/Melee Attack, Retaliation, AI, Camera Zoom/Pan.

@onready var board: IsoHexBoard = $IsoHexBoard
@onready var units_layer: Node2D = $UnitsLayer
@onready var camera: Camera2D = $Camera2D
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var log_label: Label = $HUD/BottomBar/LogLabel

var loader := DataLoader.new()
var units: Array[UnitNode] = []
var active_unit: UnitNode = null
var round_num: int = 1
var is_busy: bool = false
var winner: int = -1

var _panning: bool = false
var _pan_start_mouse: Vector2 = Vector2.ZERO
var _pan_start_cam: Vector2 = Vector2.ZERO


func _ready() -> void:
	units_layer.y_sort_enabled = true
	if not loader.load_all("res://data/game_data.json"):
		status_label.text = "Помилка завантаження data/game_data.json"
		return

	$HUD/BottomBar/BtnWait.pressed.connect(_on_wait_pressed)
	$HUD/BottomBar/BtnDefend.pressed.connect(_on_defend_pressed)
	$HUD/BottomBar/BtnRestart.pressed.connect(_start_test_battle)

	_start_test_battle()


func _start_test_battle() -> void:
	is_busy = false
	winner = -1
	round_num = 1

	for child in units_layer.get_children():
		child.queue_free()
	units.clear()

	# Place 4 Y-sorted 3D-like stone ruins in the middle
	board.obstacles = {
		Vector2i(4, 2): true,
		Vector2i(4, 6): true,
		Vector2i(3, 4): true,
		Vector2i(5, 4): true
	}
	for obs_cell in board.obstacles.keys():
		_spawn_ruin_prop(obs_cell)

	# Vertical Slice 3v3: Melee Tank + Ranged Archer + Flying/Magic Unit on each side
	_spawn_unit("iron_sentinel", 0, Vector2i(0, 4), 6)
	_spawn_unit("storm_archer", 0, Vector2i(0, 2), 14)
	_spawn_unit("fire_elemental", 0, Vector2i(0, 6), 5)

	_spawn_unit("bearded_devil", 1, Vector2i(8, 4), 10)
	_spawn_unit("erinyes", 1, Vector2i(8, 2), 5)
	_spawn_unit("ice_devil", 1, Vector2i(8, 6), 3)

	_set_log("⚔️ Тестова ізометрична арена 9×9 готова! Тисни на підсвічені гекси або ворогів.")
	_start_new_round(true)


func _spawn_ruin_prop(cell: Vector2i) -> void:
	var prop := Node2D.new()
	prop.position = HexMath.hex_to_iso(cell, board.hex_radius)
	var d := HexMath.get_row_depth_scale(float(cell.y))
	prop.scale = Vector2(d, d)

	# Ground shadow
	var sh := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in range(14):
		var a := float(i) / 14.0 * TAU
		spts.append(Vector2(cos(a) * 32.0 + 8.0, sin(a) * 14.0 + 4.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.52)
	prop.add_child(sh)

	# Dark stone base
	var base := Polygon2D.new()
	base.polygon = PackedVector2Array([
		Vector2(-26, 6), Vector2(-22, -26), Vector2(-4, -38),
		Vector2(16, -30), Vector2(24, -8), Vector2(22, 8), Vector2(0, 14)
	])
	base.color = Color(0.22, 0.25, 0.27, 1.0)
	prop.add_child(base)

	# Lit top facet
	var lit := Polygon2D.new()
	lit.polygon = PackedVector2Array([
		Vector2(-22, -26), Vector2(-4, -38), Vector2(16, -30), Vector2(6, -12), Vector2(-14, -10)
	])
	lit.color = Color(0.38, 0.43, 0.44, 0.95)
	prop.add_child(lit)

	# Moss patch on ruin
	var moss := Polygon2D.new()
	moss.polygon = PackedVector2Array([
		Vector2(-16, -24), Vector2(-2, -33), Vector2(8, -26), Vector2(0, -16), Vector2(-12, -16)
	])
	moss.color = Color(0.18, 0.36, 0.20, 0.85)
	prop.add_child(moss)

	units_layer.add_child(prop)


func _spawn_unit(unit_id: String, side: int, cell: Vector2i, count: int) -> void:
	var u_def := loader.get_unit(unit_id)
	if u_def.is_empty():
		return
	var node := UnitNode.new()
	units_layer.add_child(node)
	node.setup(u_def, side, cell, count, board.hex_radius)
	units.append(node)


func _start_new_round(is_first: bool) -> void:
	if not is_first:
		round_num += 1
	for u in units:
		if u.count <= 0:
			continue
		u.acted = false
		u.waited = false
		u.defending = false
		u.retaliated_this_round = false
	_advance_turn()


func _advance_turn() -> void:
	if _check_winner():
		return

	var unacted: Array[UnitNode] = []
	var waited: Array[UnitNode] = []
	for u in units:
		if u.count <= 0 or u.acted:
			continue
		if u.waited:
			waited.append(u)
		else:
			unacted.append(u)

	if unacted.is_empty() and waited.is_empty():
		_start_new_round(false)
		return

	unacted.sort_custom(func(a, b):
		var sa := int(a.def.get("speed", 4))
		var sb := int(b.def.get("speed", 4))
		return sa > sb if sa != sb else a.side < b.side
	)
	waited.sort_custom(func(a, b):
		return int(a.def.get("speed", 4)) < int(b.def.get("speed", 4))
	)

	active_unit = unacted[0] if not unacted.is_empty() else waited[0]
	_refresh_highlights()

	if active_unit.side == 1:
		_run_ai_turn()


func _check_winner() -> bool:
	var p1_alive := 0
	var p2_alive := 0
	for u in units:
		if u.count > 0:
			if u.side == 0:
				p1_alive += 1
			else:
				p2_alive += 1
	if p2_alive == 0:
		winner = 0
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.active_cell = Vector2i(-1, -1)
		board.queue_redraw()
		status_label.text = "🏆 ПЕРЕМОГА ГРАВЦЯ! (Раунд %d)" % round_num
		return true
	if p1_alive == 0:
		winner = 1
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.active_cell = Vector2i(-1, -1)
		board.queue_redraw()
		status_label.text = "💀 ПЕРЕМОГА ШІ (Раунд %d)" % round_num
		return true
	return false


func _get_blocked_cells(exclude: UnitNode) -> Dictionary:
	var blocked := board.obstacles.duplicate()
	for u in units:
		if u.count > 0 and u != exclude:
			blocked[u.cell] = true
	return blocked


func _is_enemy_adjacent(u: UnitNode) -> bool:
	for n in HexMath.get_neighbors(u.cell):
		for other in units:
			if other.count > 0 and other.side != u.side and other.cell == n:
				return true
	return false


func _can_shoot(u: UnitNode) -> bool:
	return bool(u.def.get("isRanged", false)) and u.ammo > 0 and not _is_enemy_adjacent(u)


func _refresh_highlights() -> void:
	if active_unit == null:
		return
	board.active_cell = active_unit.cell
	var speed := int(active_unit.def.get("speed", 4))
	var is_flying := bool(active_unit.def.get("isFlying", false))
	board.reachable = HexMath.get_reachable_hexes(active_unit.cell, speed, is_flying, _get_blocked_cells(active_unit))
	board.attackable.clear()

	var can_ranged := _can_shoot(active_unit)
	for u in units:
		if u.count <= 0 or u.side == active_unit.side:
			continue
		if can_ranged and HexMath.distance(active_unit.cell, u.cell) > 1:
			board.attackable[u.cell] = "ranged"
		elif HexMath.distance(active_unit.cell, u.cell) == 1:
			board.attackable[u.cell] = "melee"
		else:
			for n in HexMath.get_neighbors(u.cell):
				if board.reachable.has(n):
					board.attackable[u.cell] = "melee"
					break

	board.queue_redraw()
	var owner_txt := "🟡 ХІД ГРАВЦЯ" if active_unit.side == 0 else "🔴 ХІД ШІ..."
	status_label.text = "Раунд %d | %s: %s (×%d) • HP %d/%d • SPD %d" % [
		round_num,
		owner_txt,
		str(active_unit.def.get("name", "")),
		active_unit.count,
		active_unit.top_hp,
		int(active_unit.def.get("hp", 10)),
		speed
	]


func _unhandled_input(event: InputEvent) -> void:
	# Camera Zoom (Mouse Wheel)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			camera.zoom = (camera.zoom * 1.1).clamp(Vector2(0.65, 0.65), Vector2(2.0, 2.0))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			camera.zoom = (camera.zoom * 0.9).clamp(Vector2(0.65, 0.65), Vector2(2.0, 2.0))
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			_pan_start_mouse = event.position
			_pan_start_cam = camera.position
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_board_click()

	if event is InputEventMouseMotion:
		if _panning:
			var delta_m: Vector2 = (event.position - _pan_start_mouse) / camera.zoom
			camera.position = _pan_start_cam - delta_m
		else:
			var local_pos := board.to_local(get_global_mouse_position())
			var h := HexMath.iso_to_hex(local_pos, board.hex_radius)
			if h != board.hover_cell:
				board.hover_cell = h
				board.queue_redraw()


func _handle_board_click() -> void:
	if is_busy or winner != -1 or active_unit == null or active_unit.side != 0:
		return

	var local_pos := board.to_local(get_global_mouse_position())
	var cell := HexMath.iso_to_hex(local_pos, board.hex_radius)
	if not HexMath.in_bounds(cell):
		return

	var clicked_enemy := _get_unit_at(cell)
	if clicked_enemy != null and clicked_enemy.side != active_unit.side and board.attackable.has(cell):
		var mode: String = board.attackable[cell]
		if mode == "ranged":
			await _execute_attack(active_unit, clicked_enemy, active_unit.cell, true)
		else:
			var move_cell := active_unit.cell
			if HexMath.distance(active_unit.cell, cell) > 1:
				var best_d := 999
				for n in HexMath.get_neighbors(cell):
					if board.reachable.has(n) and board.reachable[n]["dist"] < best_d:
						best_d = board.reachable[n]["dist"]
						move_cell = n
			await _execute_attack(active_unit, clicked_enemy, move_cell, false)
		return

	if clicked_enemy == null and board.reachable.has(cell):
		await _execute_move(active_unit, cell)


func _get_unit_at(cell: Vector2i) -> UnitNode:
	for u in units:
		if u.count > 0 and u.cell == cell:
			return u
	return null


func _animate_projectile(from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	var proj := Node2D.new()
	proj.position = from_pos + Vector2(0, -44)
	var target := to_pos + Vector2(0, -44)
	var angle := (target - proj.position).angle()
	proj.rotation = angle

	var bolt := Polygon2D.new()
	bolt.polygon = PackedVector2Array([
		Vector2(-16, -2.5), Vector2(10, -2.5), Vector2(18, 0), Vector2(10, 2.5), Vector2(-16, 2.5)
	])
	bolt.color = col
	proj.add_child(bolt)

	var trail := CPUParticles2D.new()
	trail.emitting = true
	trail.amount = 14
	trail.lifetime = 0.22
	trail.spread = 20.0
	trail.initial_velocity_min = 10.0
	trail.initial_velocity_max = 30.0
	trail.scale_amount_min = 2.5
	trail.scale_amount_max = 5.0
	trail.color = col
	proj.add_child(trail)

	add_child(proj)
	var tw := create_tween()
	tw.tween_property(proj, "position", target, 0.24).set_trans(Tween.TRANS_LINEAR)
	await tw.finished
	proj.queue_free()


func _shake_camera(intensity: float = 6.0) -> void:
	var orig := camera.offset
	var tw := create_tween()
	tw.tween_property(camera, "offset", orig + Vector2(intensity, -intensity * 0.6), 0.04)
	tw.tween_property(camera, "offset", orig + Vector2(-intensity, intensity * 0.6), 0.05)
	tw.tween_property(camera, "offset", orig, 0.06)


func _execute_move(unit: UnitNode, dest: Vector2i) -> void:
	is_busy = true
	var path := HexMath.reconstruct_path(unit.cell, dest, board.reachable)
	await unit.animate_walk_path(path, board.hex_radius)
	unit.acted = true
	_set_log("👣 %s перемістився на (%d, %d)." % [str(unit.def.get("name", "")), dest.x + 1, dest.y + 1])
	is_busy = false
	_advance_turn()


func _compute_damage(attacker: UnitNode, defender: UnitNode, is_ranged: bool) -> int:
	var min_d := int(attacker.def.get("minDmg", 3))
	var max_d := int(attacker.def.get("maxDmg", 6))
	var base := 0.0
	for i in range(attacker.count):
		base += float(randi_range(min_d, max_d))

	var atk := int(attacker.def.get("attack", 8))
	var def_val := int(defender.def.get("defense", 8))
	if defender.defending:
		def_val += maxi(2, int(round(def_val * 0.25)))

	var mod := 1.0
	if atk >= def_val:
		mod += minf(3.0, float(atk - def_val) * 0.05)
	else:
		mod -= minf(0.7, float(def_val - atk) * 0.025)

	if is_ranged and HexMath.distance(attacker.cell, defender.cell) > 5:
		mod *= 0.5
	if not is_ranged and bool(attacker.def.get("isRanged", false)) and not bool(attacker.def.get("noMeleePenalty", false)):
		mod *= 0.5

	return maxi(1, int(round(base * mod)))


func _execute_attack(attacker: UnitNode, defender: UnitNode, move_cell: Vector2i, is_ranged: bool) -> void:
	is_busy = true
	if move_cell != attacker.cell:
		var path := HexMath.reconstruct_path(attacker.cell, move_cell, board.reachable)
		await attacker.animate_walk_path(path, board.hex_radius)

	if is_ranged:
		attacker.ammo = maxi(0, attacker.ammo - 1)
		await attacker.animate_ranged_attack(defender.position)
		var p_col := Color(0.45, 0.85, 1.0) if attacker.side == 0 else Color(1.0, 0.45, 0.25)
		await _animate_projectile(attacker.position, defender.position, p_col)
	else:
		await attacker.animate_attack_lunge(defender.position)

	_shake_camera(5.5)
	var dmg := _compute_damage(attacker, defender, is_ranged)
	var res := defender.apply_damage(dmg)
	var tag := "-%d%s" % [dmg, " (☠%d)" % res["killed"] if res["killed"] > 0 else ""]
	await defender.animate_hit_flash(tag)
	_set_log("%s %s → %s: %d урону (вбито %d)" % [
		"🏹" if is_ranged else "⚔️",
		str(attacker.def.get("name", "")),
		str(defender.def.get("name", "")),
		dmg,
		res["killed"]
	])

	# Retaliation in melee
	if not is_ranged and not res["destroyed"] and not defender.retaliated_this_round and not bool(attacker.def.get("noRetaliation", false)):
		defender.retaliated_this_round = true
		await get_tree().create_timer(0.25).timeout
		await defender.animate_attack_lunge(attacker.position)
		var ret_dmg := _compute_damage(defender, attacker, false)
		var ret_res := attacker.apply_damage(ret_dmg)
		await attacker.animate_hit_flash("-%d" % ret_dmg, Color(1.0, 0.6, 0.2))
		_set_log("↩️ %s відповів: %d урону (вбито %d)" % [str(defender.def.get("name", "")), ret_dmg, ret_res["killed"]])

	attacker.acted = true
	is_busy = false
	_advance_turn()


func _run_ai_turn() -> void:
	is_busy = true
	await get_tree().create_timer(0.45).timeout
	if winner != -1 or active_unit == null:
		is_busy = false
		return
	var act := SimpleAI.choose_action(active_unit, units, board.obstacles)
	match act["type"]:
		"attack":
			await _execute_attack(active_unit, act["target"], act["move_cell"], act["ranged"])
		"move":
			await _execute_move(active_unit, act["cell"])
		_:
			active_unit.defending = true
			active_unit.acted = true
			_set_log("🛡️ %s зайняв оборону." % str(active_unit.def.get("name", "")))
			is_busy = false
			_advance_turn()


func _on_wait_pressed() -> void:
	if is_busy or active_unit == null or active_unit.side != 0 or active_unit.waited:
		return
	active_unit.waited = true
	_set_log("⏳ %s очікує." % str(active_unit.def.get("name", "")))
	_advance_turn()


func _on_defend_pressed() -> void:
	if is_busy or active_unit == null or active_unit.side != 0:
		return
	active_unit.defending = true
	active_unit.acted = true
	_set_log("🛡️ %s зайняв оборону (+25%% захисту)." % str(active_unit.def.get("name", "")))
	_advance_turn()


func _set_log(msg: String) -> void:
	log_label.text = msg
