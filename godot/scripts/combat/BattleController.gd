extends Node2D

## FATEHEX — Godot 4 Combat Prototype (Stage 4: 9x9 Perspective Isometric 3v3 + Magic + VFX + Passives)

@onready var board: IsoHexBoard = $IsoHexBoard
@onready var units_layer: Node2D = $UnitsLayer
@onready var camera: Camera2D = $Camera2D
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var mana_label: Label = $HUD/TopBar/ManaLabel
@onready var log_label: Label = $HUD/BottomBar/LogLabel

@onready var btn_fireball: Button = $HUD/SpellBar/BtnFireball
@onready var btn_lightning: Button = $HUD/SpellBar/BtnLightning
@onready var btn_haste: Button = $HUD/SpellBar/BtnHaste
@onready var btn_cure: Button = $HUD/SpellBar/BtnCure

var loader := DataLoader.new()
var units: Array[UnitNode] = []
var active_unit: UnitNode = null
var hero_left: Node2D = null
var hero_right: Node2D = null
var round_num: int = 1
var is_busy: bool = false
var winner: int = -1

# Stage 4 Magic State
var player_mana: int = 100
var max_mana: int = 100
var spell_power: int = 5
var cast_this_round: bool = false
var pending_spell: String = "" # "", "fireball", "lightning", "haste", "cure"

const SPELL_COSTS := {
	"fireball": 20,
	"lightning": 14,
	"haste": 8,
	"cure": 10
}

var _panning: bool = false
var _pan_start_mouse: Vector2 = Vector2.ZERO
var _pan_start_cam: Vector2 = Vector2.ZERO


func _ready() -> void:
	units_layer.y_sort_enabled = true
	assert(HexMath.run_self_test(board.hex_radius), "HexMath geometry self-test failed!")
	# Start zoomed-in comfortably so the battlefield & units fill the viewport crisply!
	camera.position = Vector2(0, 8)
	camera.zoom = Vector2(1.22, 1.22)

	if not loader.load_all("res://data/game_data.json"):
		status_label.text = "Помилка завантаження data/game_data.json"
		return

	$HUD/BottomBar/BtnWait.pressed.connect(_on_wait_pressed)
	$HUD/BottomBar/BtnDefend.pressed.connect(_on_defend_pressed)
	$HUD/BottomBar/BtnZoomIn.pressed.connect(func(): _zoom_step(1.15))
	$HUD/BottomBar/BtnZoomOut.pressed.connect(func(): _zoom_step(0.87))
	$HUD/BottomBar/BtnRestart.pressed.connect(_start_test_battle)

	btn_fireball.pressed.connect(func(): _select_spell("fireball"))
	btn_lightning.pressed.connect(func(): _select_spell("lightning"))
	btn_haste.pressed.connect(func(): _select_spell("haste"))
	btn_cure.pressed.connect(func(): _select_spell("cure"))

	_start_test_battle()


func _zoom_step(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clamp(Vector2(0.85, 0.85), Vector2(2.1, 2.1))


func _start_test_battle() -> void:
	is_busy = false
	winner = -1
	round_num = 1
	player_mana = max_mana
	cast_this_round = false
	pending_spell = ""
	board.aoe_preview.clear()

	for child in units_layer.get_children():
		child.queue_free()
	units.clear()

	# Spawn both Heroes flanking the battlefield (HoMM3 style!)
	hero_left = _spawn_hero_node("lyra", "Ліра Небесна", 0, Vector2(-470, -55))
	hero_right = _spawn_hero_node("asmodeus", "Асмодей", 1, Vector2(470, -55))

	board.obstacles = {
		Vector2i(4, 2): true,
		Vector2i(4, 6): true,
		Vector2i(3, 4): true,
		Vector2i(5, 4): true
	}
	for obs_cell in board.obstacles.keys():
		_spawn_ruin_prop(obs_cell)

	# Vertical Slice 3v3: Melee Tank + Ranged Archer + Flying/Magic Spirit
	_spawn_unit("iron_sentinel", 0, Vector2i(0, 4), 6)
	_spawn_unit("storm_archer", 0, Vector2i(0, 2), 14)
	_spawn_unit("fire_elemental", 0, Vector2i(0, 6), 5)

	_spawn_unit("bearded_devil", 1, Vector2i(8, 4), 10)
	_spawn_unit("erinyes", 1, Vector2i(8, 2), 5)
	_spawn_unit("ice_devil", 1, Vector2i(8, 6), 3)

	_set_log("⚔️ Арена 9×9 готова! Обирай закляття знизу або тисни по гексах/ворогах.")
	_start_new_round(true)


func _spawn_hero_node(hero_id: String, display_name: String, side: int, pos: Vector2) -> Node2D:
	var h := Node2D.new()
	h.position = pos

	# Pedestal shadow
	var sh := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		spts.append(Vector2(cos(a) * 40.0, sin(a) * 16.0 + 36.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.55)
	h.add_child(sh)

	# Ornate faction ring
	var ring := Polygon2D.new()
	var rpts := PackedVector2Array()
	for i in range(32):
		var a := float(i) / 32.0 * TAU
		rpts.append(Vector2(cos(a) * 44.0, sin(a) * 44.0))
	ring.polygon = rpts
	ring.color = Color(0.95, 0.74, 0.16, 1.0) if side == 0 else Color(0.92, 0.24, 0.24, 1.0)
	h.add_child(ring)

	# Hero portrait with circular mask shader
	var spr := Sprite2D.new()
	var tex_path := "res://assets/heroes/%s.png" % hero_id
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		if tex:
			spr.texture = tex
			var s := 80.0 / maxf(1.0, float(tex.get_width()))
			spr.scale = Vector2(s, s)
			if side == 1:
				spr.flip_h = true
			var shader := Shader.new()
			shader.code = UnitNode.CIRCLE_SHADER_CODE
			var mat := ShaderMaterial.new()
			mat.shader = shader
			spr.material = mat
	h.add_child(spr)

	# Hero name plate
	var lbl := Label.new()
	lbl.text = display_name
	lbl.position = Vector2(-60, 46)
	lbl.size = Vector2(120, 22)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56) if side == 0 else Color(1.0, 0.6, 0.6))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	h.add_child(lbl)

	units_layer.add_child(h)
	return h


func _animate_hero_cast(hero_node: Node2D, aura_color: Color) -> void:
	if hero_node == null:
		return
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 24
	p.lifetime = 0.45
	p.spread = 180.0
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	p.color = aura_color
	hero_node.add_child(p)
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)

	var orig_s := hero_node.scale
	var orig_m := hero_node.modulate
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(hero_node, "scale", orig_s * 1.16, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero_node, "modulate", Color(1.35, 1.35, 1.45, 1.0), 0.14)
	await tw.finished
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(hero_node, "scale", orig_s, 0.16)
	tw2.tween_property(hero_node, "modulate", orig_m, 0.16)
	await tw2.finished


func _spawn_ruin_prop(cell: Vector2i) -> void:
	var prop := Node2D.new()
	prop.position = HexMath.hex_to_iso(cell, board.hex_radius)
	var d := HexMath.get_row_depth_scale(float(cell.y))
	prop.scale = Vector2(d, d)

	var sh := Polygon2D.new()
	var spts := PackedVector2Array()
	for i in range(14):
		var a := float(i) / 14.0 * TAU
		spts.append(Vector2(cos(a) * 32.0 + 8.0, sin(a) * 14.0 + 4.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.52)
	prop.add_child(sh)

	var base := Polygon2D.new()
	base.polygon = PackedVector2Array([
		Vector2(-26, 6), Vector2(-22, -26), Vector2(-4, -38),
		Vector2(16, -30), Vector2(24, -8), Vector2(22, 8), Vector2(0, 14)
	])
	base.color = Color(0.22, 0.25, 0.27, 1.0)
	prop.add_child(base)

	var lit := Polygon2D.new()
	lit.polygon = PackedVector2Array([
		Vector2(-22, -26), Vector2(-4, -38), Vector2(16, -30), Vector2(6, -12), Vector2(-14, -10)
	])
	lit.color = Color(0.38, 0.43, 0.44, 0.95)
	prop.add_child(lit)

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
	cast_this_round = false
	for u in units:
		if u.count <= 0:
			continue
		u.acted = false
		u.waited = false
		u.defending = false
		u.retaliated_this_round = false
		if not is_first:
			u.haste_turns = maxi(0, u.haste_turns - 1)
			u.chill_turns = maxi(0, u.chill_turns - 1)
	_advance_turn()


func _advance_turn() -> void:
	if _check_winner():
		_update_spell_buttons()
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

	unacted.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		var sa: int = a.get_effective_speed()
		var sb: int = b.get_effective_speed()
		return sa > sb if sa != sb else a.side < b.side
	)
	waited.sort_custom(func(a: UnitNode, b: UnitNode) -> bool:
		return a.get_effective_speed() < b.get_effective_speed()
	)

	active_unit = unacted[0] if not unacted.is_empty() else waited[0]
	pending_spell = ""
	board.aoe_preview.clear()
	_refresh_highlights()
	_update_spell_buttons()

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
		board.aoe_preview.clear()
		board.active_cell = Vector2i(-1, -1)
		board.queue_redraw()
		status_label.text = "🏆 ПЕРЕМОГА ГРАВЦЯ! (Раунд %d)" % round_num
		return true
	if p1_alive == 0:
		winner = 1
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.aoe_preview.clear()
		board.active_cell = Vector2i(-1, -1)
		board.queue_redraw()
		status_label.text = "💀 ПЕРЕМОГА ШІ (Раунд %d)" % round_num
		return true
	return false


func _update_spell_buttons() -> void:
	mana_label.text = "💧 Мана: %d/%d %s" % [player_mana, max_mana, "• Каст: ❌" if cast_this_round else "• Каст: ✅"]
	var can_cast := (not is_busy) and winner == -1 and active_unit != null and active_unit.side == 0 and not cast_this_round
	btn_fireball.disabled = not can_cast or player_mana < SPELL_COSTS["fireball"]
	btn_lightning.disabled = not can_cast or player_mana < SPELL_COSTS["lightning"]
	btn_haste.disabled = not can_cast or player_mana < SPELL_COSTS["haste"]
	btn_cure.disabled = not can_cast or player_mana < SPELL_COSTS["cure"]


func _select_spell(spell_id: String) -> void:
	if is_busy or winner != -1 or active_unit == null or active_unit.side != 0 or cast_this_round:
		return
	if pending_spell == spell_id:
		pending_spell = ""
		board.aoe_preview.clear()
		_refresh_highlights()
		_set_log("Каст скасовано.")
		return
	pending_spell = spell_id
	board.reachable.clear()
	board.attackable.clear()
	board.queue_redraw()
	var hints := {
		"fireball": "☄️ Вогняна куля (20 мани): клікни будь-який гекс — вибух по радіусу 1!",
		"lightning": "⚡ Блискавка (14 мани): клікни ворожий стек!",
		"haste": "💨 Прискорення (8 мани): клікни союзний стек (+2 SPD)!",
		"cure": "💚 Лікування (10 мани): клікни союзний стек!"
	}
	_set_log(hints.get(spell_id, "Оберіть ціль закляття"))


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
	var speed := active_unit.get_effective_speed()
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
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_step(1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_step(0.91)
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
				board.aoe_preview.clear()
				if pending_spell == "fireball" and HexMath.in_bounds(h):
					board.aoe_preview[h] = true
					for n in HexMath.get_neighbors(h):
						board.aoe_preview[n] = true
				board.queue_redraw()


func _handle_board_click() -> void:
	if is_busy or winner != -1 or active_unit == null or active_unit.side != 0:
		return

	var local_pos := board.to_local(get_global_mouse_position())
	var cell := HexMath.iso_to_hex(local_pos, board.hex_radius)
	if not HexMath.in_bounds(cell):
		return

	if pending_spell != "":
		await _cast_pending_spell(cell)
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


func _cast_pending_spell(cell: Vector2i) -> void:
	var spell_id := pending_spell
	var cost: int = SPELL_COSTS.get(spell_id, 10)
	var target := _get_unit_at(cell)

	if spell_id == "lightning" and (target == null or target.side == 0):
		_set_log("⚠️ Оберіть ворожий стек для Блискавки!")
		return
	if (spell_id == "haste" or spell_id == "cure") and (target == null or target.side != 0):
		_set_log("⚠️ Оберіть союзний стек!")
		return

	is_busy = true
	pending_spell = ""
	board.aoe_preview.clear()
	player_mana -= cost
	cast_this_round = true
	_update_spell_buttons()

	if spell_id == "fireball":
		await _animate_hero_cast(hero_left, Color(1.0, 0.55, 0.15))
		var center_pos := HexMath.hex_to_iso(cell, board.hex_radius)
		if hero_left:
			await _animate_projectile(hero_left.position + Vector2(36, 44), center_pos, Color(1.0, 0.55, 0.12))
		_spawn_fireball_vfx(center_pos)
		_shake_camera(9.0)
		var area: Array[Vector2i] = [cell]
		for n in HexMath.get_neighbors(cell):
			area.append(n)
		var hits := 0
		for h in area:
			var u := _get_unit_at(h)
			if u != null:
				var dmg := 40 + spell_power * 18
				var resist := int(u.def.get("magicResist", 0))
				dmg = maxi(1, int(round(float(dmg) * (1.0 - float(resist) / 100.0))))
				var res := u.apply_damage(dmg)
				var tag := "-%d%s" % [dmg, " (☠%d)" % res["killed"] if res["killed"] > 0 else ""]
				u.animate_hit_flash(tag, Color(1.0, 0.55, 0.15))
				hits += 1
		await get_tree().create_timer(0.45).timeout
		_set_log("☄️ Ліра Небесна кинула Вогняну кулю! Зачеплено стеків: %d." % hits)

	elif spell_id == "lightning":
		await _animate_hero_cast(hero_left, Color(0.45, 0.88, 1.0))
		_spawn_lightning_vfx(target.position)
		_shake_camera(7.0)
		var dmg := 55 + spell_power * 26
		var resist := int(target.def.get("magicResist", 0))
		dmg = maxi(1, int(round(float(dmg) * (1.0 - float(resist) / 100.0))))
		var res := target.apply_damage(dmg)
		var tag := "-%d%s" % [dmg, " (☠%d)" % res["killed"] if res["killed"] > 0 else ""]
		await target.animate_hit_flash(tag, Color(0.45, 0.88, 1.0))
		_set_log("⚡ Ліра вдарила Блискавкою по %s: %d урону (вбито %d)!" % [str(target.def.get("name", "")), dmg, res["killed"]])

	elif spell_id == "haste":
		await _animate_hero_cast(hero_left, Color(1.0, 0.92, 0.35))
		target.haste_turns = 3
		target.spawn_impact_sparks(Color(1.0, 0.92, 0.35))
		await target.animate_hit_flash("💨 +2 SPD", Color(1.0, 0.92, 0.35))
		_set_log("💨 Ліра наклала Прискорення на %s (+2 швидкості)!" % str(target.def.get("name", "")))

	elif spell_id == "cure":
		await _animate_hero_cast(hero_left, Color(0.35, 0.95, 0.55))
		var heal := 45 + spell_power * 18
		target.top_hp = mini(int(target.def.get("hp", 10)), target.top_hp + heal)
		target.chill_turns = 0
		target.refresh_badges()
		target.spawn_impact_sparks(Color(0.35, 0.95, 0.55))
		await target.animate_hit_flash("+%d HP" % heal, Color(0.35, 0.95, 0.55))
		_set_log("💚 Ліра зцілила %s (+%d HP)!" % [str(target.def.get("name", "")), heal])

	is_busy = false
	if not _check_winner():
		_refresh_highlights()
	_update_spell_buttons()


func _spawn_fireball_vfx(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos + Vector2(0, -18)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 48
	p.lifetime = 0.55
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 210.0
	p.gravity = Vector2(0, -40)
	p.scale_amount_min = 6.0
	p.scale_amount_max = 14.0
	p.color = Color(1.0, 0.52, 0.12, 0.95)
	add_child(p)
	get_tree().create_timer(0.8).timeout.connect(p.queue_free)


func _spawn_lightning_vfx(target_pos: Vector2) -> void:
	var line := Line2D.new()
	line.width = 5.0
	line.default_color = Color(0.65, 0.92, 1.0, 1.0)
	var top := target_pos + Vector2(randf_range(-24, 24), -380)
	var pts := PackedVector2Array([top])
	for i in range(1, 7):
		var t := float(i) / 7.0
		var pt := top.lerp(target_pos + Vector2(0, -40), t) + Vector2(randf_range(-22, 22), 0)
		pts.append(pt)
	pts.append(target_pos + Vector2(0, -32))
	line.points = pts
	add_child(line)
	var tw := create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.34)
	tw.tween_callback(line.queue_free)


func _get_unit_at(cell: Vector2i) -> UnitNode:
	for u in units:
		if u.count > 0 and u.cell == cell:
			return u
	return null


func _animate_projectile(from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	var proj := Node2D.new()
	proj.position = from_pos + Vector2(0, -44)
	var target := to_pos + Vector2(0, -44)
	proj.rotation = (target - proj.position).angle()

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

	# Passive: Ice Devil chill on hit
	if not res["destroyed"] and bool(attacker.def.get("chillOnHit", false)):
		defender.chill_turns = 2
		defender.spawn_impact_sparks(Color(0.45, 0.88, 1.0))

	# Passive: Fire Elemental fire shield (15% melee reflect)
	if not is_ranged and not res["destroyed"] and defender.unit_id == "fire_elemental" and attacker.count > 0:
		var ref_dmg := maxi(1, int(round(float(dmg) * 0.15)))
		attacker.apply_damage(ref_dmg)
		await attacker.animate_hit_flash("🔥-%d" % ref_dmg, Color(1.0, 0.55, 0.15))

	# Retaliation in melee
	if not is_ranged and not res["destroyed"] and attacker.count > 0 and not defender.retaliated_this_round and not bool(attacker.def.get("noRetaliation", false)):
		defender.retaliated_this_round = true
		await get_tree().create_timer(0.24).timeout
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
