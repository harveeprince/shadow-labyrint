extends Node2D

## FATEHEX — Godot 4 Combat Controller (Stage 5: Full Draft + Hot-Seat + Mobile Pinch-Zoom + Attack Confirmation)

@onready var board: IsoHexBoard = $IsoHexBoard
@onready var units_layer: Node2D = $UnitsLayer
@onready var camera: Camera2D = $Camera2D
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var mana_label: Label = $HUD/TopBar/ManaLabel
@onready var log_label: Label = $HUD/BottomBar/LogLabel

@onready var confirm_bar: HBoxContainer = $HUD/ConfirmBar
@onready var confirm_label: Label = $HUD/ConfirmBar/ConfirmLabel
@onready var btn_confirm_attack: Button = $HUD/ConfirmBar/BtnConfirmAttack
@onready var btn_cancel_attack: Button = $HUD/ConfirmBar/BtnCancelAttack

@onready var btn_fireball: Button = $HUD/SpellBar/BtnFireball
@onready var btn_lightning: Button = $HUD/SpellBar/BtnLightning
@onready var btn_haste: Button = $HUD/SpellBar/BtnHaste
@onready var btn_cure: Button = $HUD/SpellBar/BtnCure

var loader: DataLoader = DataLoader.new()
var units: Array[UnitNode] = []
var active_unit: UnitNode = null
var hero_left: Node2D = null
var hero_right: Node2D = null
var round_num: int = 1
var is_busy: bool = false
var winner: int = -1

# Per-side hero & magic state (index 0 = P1, index 1 = P2)
var hero_names: Array[String] = ["Ліра Небесна", "Асмодей"]
var side_mana: Array[int] = [100, 100]
var side_max_mana: Array[int] = [100, 100]
var side_spell_power: Array[int] = [5, 5]
var side_cast_this_round: Array[bool] = [false, false]
var pending_spell: String = "" # "", "fireball", "lightning", "haste", "cure"

const SPELL_COSTS: Dictionary = {
	"fireball": 20,
	"lightning": 14,
	"haste": 8,
	"cure": 10
}

# Desktop pan + Mobile multi-touch / pinch-zoom
var _panning: bool = false
var _pan_start_mouse: Vector2 = Vector2.ZERO
var _pan_start_cam: Vector2 = Vector2.ZERO
var _touch_points: Dictionary = {}
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: Vector2 = Vector2.ONE
var _touch_dragged: bool = false

# Stage 5: Attack Confirmation (tap 1 = preview, tap 2 or button = execute)
var _pending_attack: Dictionary = {}


func _ready() -> void:
	units_layer.y_sort_enabled = true
	assert(CombatTests.run_all(board.hex_radius), "FATEHEX automated combat/hex tests failed!")
	camera.position = Vector2(0, 8)
	camera.zoom = Vector2(1.22, 1.22)

	if not loader.load_all("res://data/game_data.json"):
		status_label.text = "Помилка завантаження data/game_data.json"
		return

	$HUD/BottomBar/BtnWait.pressed.connect(_on_wait_pressed)
	$HUD/BottomBar/BtnDefend.pressed.connect(_on_defend_pressed)
	$HUD/BottomBar/BtnZoomIn.pressed.connect(func() -> void: _zoom_step(1.15))
	$HUD/BottomBar/BtnZoomOut.pressed.connect(func() -> void: _zoom_step(0.87))
	$HUD/BottomBar/BtnRestart.pressed.connect(_start_battle)
	$HUD/BottomBar/BtnMenu.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/menus/MainMenu.tscn")
	)

	btn_confirm_attack.pressed.connect(_on_confirm_attack_pressed)
	btn_cancel_attack.pressed.connect(_clear_pending_attack)

	btn_fireball.pressed.connect(func() -> void: _select_spell("fireball"))
	btn_lightning.pressed.connect(func() -> void: _select_spell("lightning"))
	btn_haste.pressed.connect(func() -> void: _select_spell("haste"))
	btn_cure.pressed.connect(func() -> void: _select_spell("cure"))

	_start_battle()


func _is_human_turn() -> bool:
	return active_unit != null and (active_unit.side == 0 or MatchState.mode == "hotseat")


func _zoom_step(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clamp(Vector2(0.85, 0.85), Vector2(2.1, 2.1))


func _clear_pending_attack() -> void:
	_pending_attack.clear()
	confirm_bar.visible = false


func _start_battle() -> void:
	is_busy = false
	winner = -1
	round_num = 1
	side_cast_this_round = [false, false]
	pending_spell = ""
	_clear_pending_attack()
	board.aoe_preview.clear()

	for child in units_layer.get_children():
		child.queue_free()
	units.clear()

	board.obstacles = {
		Vector2i(4, 2): true,
		Vector2i(4, 6): true,
		Vector2i(3, 4): true,
		Vector2i(5, 4): true
	}
	for obs_cell in board.obstacles.keys():
		_spawn_ruin_prop(obs_cell as Vector2i)

	var use_draft: bool = (MatchState.mode != "quick3v3") and (not MatchState.p1_build.is_empty()) and (not MatchState.p2_build.is_empty())
	if use_draft:
		_setup_drafted_battle()
	else:
		_setup_quick_3v3_battle()

	_set_log("⚔️ Арена 9×9 готова! Обирай закляття знизу або тисни по гексах/ворогах.")
	_start_new_round(true)


func _setup_quick_3v3_battle() -> void:
	hero_names = ["Ліра Небесна", "Асмодей"]
	side_mana = [100, 100]
	side_max_mana = [100, 100]
	side_spell_power = [5, 5]

	hero_left = _spawn_hero_node("lyra", hero_names[0], 0, Vector2(-470, -55), "iron_sentinel")
	hero_right = _spawn_hero_node("asmodeus", hero_names[1], 1, Vector2(470, -55), "bearded_devil")

	_spawn_unit("iron_sentinel", 0, Vector2i(0, 4), 6)
	_spawn_unit("storm_archer", 0, Vector2i(0, 2), 14)
	_spawn_unit("fire_elemental", 0, Vector2i(0, 6), 5)

	_spawn_unit("bearded_devil", 1, Vector2i(8, 4), 10)
	_spawn_unit("erinyes", 1, Vector2i(8, 2), 5)
	_spawn_unit("ice_devil", 1, Vector2i(8, 6), 3)


func _setup_drafted_battle() -> void:
	var h1_id: String = str(MatchState.p1_build.get("heroId", "lyra"))
	var h2_id: String = str(MatchState.p2_build.get("heroId", "asmodeus"))
	var h1: Dictionary = loader.get_hero(h1_id)
	var h2: Dictionary = loader.get_hero(h2_id)

	var st1: Dictionary = h1.get("stats", {})
	var st2: Dictionary = h2.get("stats", {})
	hero_names = [str(h1.get("name", "Гравець 1")), str(h2.get("name", "Гравець 2"))]
	side_max_mana = [maxi(60, int(st1.get("knowledge", 5)) * 15), maxi(60, int(st2.get("knowledge", 5)) * 15)]
	side_mana = [side_max_mana[0], side_max_mana[1]]
	side_spell_power = [maxi(3, int(st1.get("spellPower", 4))), maxi(3, int(st2.get("spellPower", 4)))]

	var army1: Array = MatchState.p1_build.get("army", [])
	var army2: Array = MatchState.p2_build.get("army", [])
	var fb1: String = str((army1[0] as Dictionary).get("unitId", "iron_sentinel")) if not army1.is_empty() else "iron_sentinel"
	var fb2: String = str((army2[0] as Dictionary).get("unitId", "bearded_devil")) if not army2.is_empty() else "bearded_devil"

	hero_left = _spawn_hero_node(h1_id, hero_names[0], 0, Vector2(-470, -55), fb1)
	hero_right = _spawn_hero_node(h2_id, hero_names[1], 1, Vector2(470, -55), fb2)

	var rows: Array[int] = [1, 2, 3, 4, 5, 6, 7]
	for i in range(mini(army1.size(), rows.size())):
		var slot: Dictionary = army1[i]
		_spawn_unit(str(slot.get("unitId", "")), 0, Vector2i(0, rows[i]), int(slot.get("count", 1)))
	for i in range(mini(army2.size(), rows.size())):
		var slot: Dictionary = army2[i]
		_spawn_unit(str(slot.get("unitId", "")), 1, Vector2i(8, rows[i]), int(slot.get("count", 1)))


func _spawn_hero_node(hero_id: String, display_name: String, side: int, pos: Vector2, fallback_unit_id: String = "") -> Node2D:
	var h: Node2D = Node2D.new()
	h.position = pos

	# Pedestal shadow
	var sh: Polygon2D = Polygon2D.new()
	var spts: PackedVector2Array = PackedVector2Array()
	for i in range(16):
		var a: float = float(i) / 16.0 * TAU
		spts.append(Vector2(cos(a) * 40.0, sin(a) * 16.0 + 36.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.55)
	h.add_child(sh)

	# Ornate faction ring
	var ring: Polygon2D = Polygon2D.new()
	var rpts: PackedVector2Array = PackedVector2Array()
	for i in range(32):
		var a: float = float(i) / 32.0 * TAU
		rpts.append(Vector2(cos(a) * 44.0, sin(a) * 44.0))
	ring.polygon = rpts
	ring.color = Color(0.95, 0.74, 0.16, 1.0) if side == 0 else Color(0.92, 0.24, 0.24, 1.0)
	h.add_child(ring)

	# Hero portrait with circular mask shader (with fallback to unit art if hero portrait missing)
	var spr: Sprite2D = Sprite2D.new()
	var tex_path: String = "res://assets/heroes/%s.png" % hero_id
	if not ResourceLoader.exists(tex_path) and fallback_unit_id != "":
		tex_path = "res://assets/units/%s.png" % fallback_unit_id
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		if tex:
			spr.texture = tex
			var s: float = 80.0 / maxf(1.0, float(tex.get_width()))
			spr.scale = Vector2(s, s)
			if side == 1:
				spr.flip_h = true
			var shader: Shader = Shader.new()
			shader.code = UnitNode.CIRCLE_SHADER_CODE
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = shader
			spr.material = mat
	h.add_child(spr)

	# Hero name plate
	var lbl: Label = Label.new()
	lbl.text = display_name
	lbl.position = Vector2(-68, 46)
	lbl.size = Vector2(136, 22)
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
	var p: CPUParticles2D = CPUParticles2D.new()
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

	var orig_s: Vector2 = hero_node.scale
	var orig_m: Color = hero_node.modulate
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(hero_node, "scale", orig_s * 1.16, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hero_node, "modulate", Color(1.35, 1.35, 1.45, 1.0), 0.14)
	await tw.finished
	var tw2: Tween = create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(hero_node, "scale", orig_s, 0.16)
	tw2.tween_property(hero_node, "modulate", orig_m, 0.16)
	await tw2.finished


func _spawn_ruin_prop(cell: Vector2i) -> void:
	var prop: Node2D = Node2D.new()
	prop.position = HexMath.hex_to_iso(cell, board.hex_radius)
	var d: float = HexMath.get_row_depth_scale(float(cell.y))
	prop.scale = Vector2(d, d)

	var sh: Polygon2D = Polygon2D.new()
	var spts: PackedVector2Array = PackedVector2Array()
	for i in range(14):
		var a: float = float(i) / 14.0 * TAU
		spts.append(Vector2(cos(a) * 32.0 + 8.0, sin(a) * 14.0 + 4.0))
	sh.polygon = spts
	sh.color = Color(0.0, 0.0, 0.0, 0.52)
	prop.add_child(sh)

	var base: Polygon2D = Polygon2D.new()
	base.polygon = PackedVector2Array([
		Vector2(-26, 6), Vector2(-22, -26), Vector2(-4, -38),
		Vector2(16, -30), Vector2(24, -8), Vector2(22, 8), Vector2(0, 14)
	])
	base.color = Color(0.22, 0.25, 0.27, 1.0)
	prop.add_child(base)

	var lit: Polygon2D = Polygon2D.new()
	lit.polygon = PackedVector2Array([
		Vector2(-22, -26), Vector2(-4, -38), Vector2(16, -30), Vector2(6, -12), Vector2(-14, -10)
	])
	lit.color = Color(0.38, 0.43, 0.44, 0.95)
	prop.add_child(lit)

	var moss: Polygon2D = Polygon2D.new()
	moss.polygon = PackedVector2Array([
		Vector2(-16, -24), Vector2(-2, -33), Vector2(8, -26), Vector2(0, -16), Vector2(-12, -16)
	])
	moss.color = Color(0.18, 0.36, 0.20, 0.85)
	prop.add_child(moss)

	units_layer.add_child(prop)


func _spawn_unit(unit_id: String, side: int, cell: Vector2i, count: int) -> void:
	var u_def: Dictionary = loader.get_unit(unit_id)
	if u_def.is_empty():
		return
	var node: UnitNode = UnitNode.new()
	units_layer.add_child(node)
	node.setup(u_def, side, cell, count, board.hex_radius)
	units.append(node)


func _start_new_round(is_first: bool) -> void:
	if not is_first:
		round_num += 1
	side_cast_this_round = [false, false]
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
	_clear_pending_attack()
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

	if active_unit.side == 1 and MatchState.mode != "hotseat":
		_run_ai_turn()


func _check_winner() -> bool:
	var p1_alive: int = 0
	var p2_alive: int = 0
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
		status_label.text = "🏆 ПЕРЕМОГА %s! (Раунд %d)" % [hero_names[0], round_num]
		return true
	if p1_alive == 0:
		winner = 1
		active_unit = null
		board.reachable.clear()
		board.attackable.clear()
		board.aoe_preview.clear()
		board.active_cell = Vector2i(-1, -1)
		board.queue_redraw()
		var win_txt: String = hero_names[1] if MatchState.mode == "hotseat" else "ШІ (" + hero_names[1] + ")"
		status_label.text = "💀 ПЕРЕМОГА %s (Раунд %d)" % [win_txt, round_num]
		return true
	return false


func _update_spell_buttons() -> void:
	var s: int = active_unit.side if _is_human_turn() else 0
	var cur_mana: int = side_mana[s]
	var cur_max: int = side_max_mana[s]
	var casted: bool = side_cast_this_round[s]
	mana_label.text = "💧 Мана: %d/%d %s" % [cur_mana, cur_max, "• Каст: ❌" if casted else "• Каст: ✅"]
	var can_cast: bool = (not is_busy) and winner == -1 and _is_human_turn() and not casted
	btn_fireball.disabled = not can_cast or cur_mana < int(SPELL_COSTS["fireball"])
	btn_lightning.disabled = not can_cast or cur_mana < int(SPELL_COSTS["lightning"])
	btn_haste.disabled = not can_cast or cur_mana < int(SPELL_COSTS["haste"])
	btn_cure.disabled = not can_cast or cur_mana < int(SPELL_COSTS["cure"])


func _select_spell(spell_id: String) -> void:
	if is_busy or winner != -1 or not _is_human_turn():
		return
	var s: int = active_unit.side
	if side_cast_this_round[s]:
		return
	_clear_pending_attack()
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
	var hints: Dictionary = {
		"fireball": "☄️ Вогняна куля (20 мани): клікни будь-який гекс — вибух по радіусу 1!",
		"lightning": "⚡ Блискавка (14 мани): клікни ворожий стек!",
		"haste": "💨 Прискорення (8 мани): клікни союзний стек (+2 SPD)!",
		"cure": "💚 Лікування (10 мани): клікни союзний стек!"
	}
	_set_log(str(hints.get(spell_id, "Оберіть ціль закляття")))


func _get_blocked_cells(exclude: UnitNode) -> Dictionary:
	var blocked: Dictionary = board.obstacles.duplicate()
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
	var speed: int = active_unit.get_effective_speed()
	var is_flying: bool = bool(active_unit.def.get("isFlying", false))
	board.reachable = HexMath.get_reachable_hexes(active_unit.cell, speed, is_flying, _get_blocked_cells(active_unit))
	board.attackable.clear()

	var can_ranged: bool = _can_shoot(active_unit)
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
	var owner_txt: String = "🟡 ХІД Г1" if active_unit.side == 0 else ("🔴 ХІД Г2" if MatchState.mode == "hotseat" else "🔴 ХІД ШІ...")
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
	# Mobile Multi-Touch: 2-finger pinch-zoom + 1-finger pan
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			_touch_points[te.index] = te.position
			_touch_dragged = false
			if _touch_points.size() == 2:
				var keys: Array = _touch_points.keys()
				var p0: Vector2 = _touch_points[keys[0]]
				var p1: Vector2 = _touch_points[keys[1]]
				_pinch_start_dist = p0.distance_to(p1)
				_pinch_start_zoom = camera.zoom
		else:
			_touch_points.erase(te.index)
			if _touch_points.size() < 2:
				_pinch_start_dist = 0.0
		return

	if event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		_touch_points[de.index] = de.position
		if _touch_points.size() == 2:
			var keys: Array = _touch_points.keys()
			var p0: Vector2 = _touch_points[keys[0]]
			var p1: Vector2 = _touch_points[keys[1]]
			var cur_dist: float = p0.distance_to(p1)
			if _pinch_start_dist > 10.0:
				camera.zoom = (_pinch_start_zoom * (cur_dist / _pinch_start_dist)).clamp(Vector2(0.85, 0.85), Vector2(2.1, 2.1))
			_touch_dragged = true
		elif _touch_points.size() == 1 and de.relative.length() > 2.5:
			camera.position -= de.relative / camera.zoom
			_touch_dragged = true
		return

	# Desktop Mouse: wheel zoom, right/middle drag pan, left click
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_step(1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_step(0.91)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
			_pan_start_mouse = mb.position
			_pan_start_cam = camera.position
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _touch_dragged:
				_touch_dragged = false
				return
			_handle_board_click()

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _panning:
			var delta_m: Vector2 = (mm.position - _pan_start_mouse) / camera.zoom
			camera.position = _pan_start_cam - delta_m
		else:
			var local_pos: Vector2 = board.to_local(get_global_mouse_position())
			var h: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
			if h != board.hover_cell:
				board.hover_cell = h
				board.aoe_preview.clear()
				if pending_spell == "fireball" and HexMath.in_bounds(h):
					board.aoe_preview[h] = true
					for n in HexMath.get_neighbors(h):
						board.aoe_preview[n] = true
				board.queue_redraw()


func _handle_board_click() -> void:
	if is_busy or winner != -1 or not _is_human_turn():
		return

	var local_pos: Vector2 = board.to_local(get_global_mouse_position())
	var cell: Vector2i = HexMath.iso_to_hex(local_pos, board.hex_radius)
	if not HexMath.in_bounds(cell):
		_clear_pending_attack()
		return

	if pending_spell != "":
		await _cast_pending_spell(cell)
		return

	var clicked_enemy: UnitNode = _get_unit_at(cell)
	if clicked_enemy != null and clicked_enemy.side != active_unit.side and board.attackable.has(cell):
		var atk_mode: String = str(board.attackable[cell])
		var is_ranged: bool = (atk_mode == "ranged")
		var move_cell: Vector2i = active_unit.cell
		if not is_ranged and HexMath.distance(active_unit.cell, cell) > 1:
			var best_d: int = 999
			for n in HexMath.get_neighbors(cell):
				if board.reachable.has(n):
					var node_info: Dictionary = board.reachable[n]
					var d_val: int = int(node_info["dist"])
					if d_val < best_d:
						best_d = d_val
						move_cell = n

		# 2nd tap/click on the same enemy executes immediately!
		if not _pending_attack.is_empty() and _pending_attack.get("target") == clicked_enemy:
			_clear_pending_attack()
			await _execute_attack(active_unit, clicked_enemy, move_cell, is_ranged)
			return

		# 1st tap/click shows Attack Confirmation preview banner
		var est: Dictionary = CombatRules.estimate_attack(active_unit.to_rule_state(), clicked_enemy.to_rule_state(), is_ranged)
		_pending_attack = {
			"target": clicked_enemy,
			"move_cell": move_cell,
			"is_ranged": is_ranged
		}
		var icon_s: String = "🏹" if is_ranged else "⚔️"
		var half_s: String = " (½ дальн.)" if bool(est.get("is_half_range", false)) else ""
		var ret_s: String = " • ↩️ Відповідь!" if bool(est.get("retaliates", false)) else " • ✅ Без відповіді"
		confirm_label.text = "%s %s: %d–%d ур. (☠ %d–%d)%s%s" % [
			icon_s,
			str(clicked_enemy.def.get("name", "")),
			int(est["min_dmg"]),
			int(est["max_dmg"]),
			int(est["min_kills"]),
			int(est["max_kills"]),
			half_s,
			ret_s
		]
		confirm_bar.visible = true
		_set_log("👆 Підтвердь атаку кнопкою «✅ Вдарити!» або натисни по ворогу ще раз.")
		return

	_clear_pending_attack()
	if clicked_enemy == null and board.reachable.has(cell):
		await _execute_move(active_unit, cell)


func _on_confirm_attack_pressed() -> void:
	if is_busy or winner != -1 or not _is_human_turn() or _pending_attack.is_empty():
		return
	var target: UnitNode = _pending_attack["target"] as UnitNode
	var move_cell: Vector2i = _pending_attack["move_cell"] as Vector2i
	var is_ranged: bool = bool(_pending_attack["is_ranged"])
	_clear_pending_attack()
	if target != null and target.count > 0:
		await _execute_attack(active_unit, target, move_cell, is_ranged)


func _cast_pending_spell(cell: Vector2i) -> void:
	var spell_id: String = pending_spell
	var cost: int = int(SPELL_COSTS.get(spell_id, 10))
	var target: UnitNode = _get_unit_at(cell)
	var caster_side: int = active_unit.side
	var caster_hero: Node2D = hero_left if caster_side == 0 else hero_right
	var caster_name: String = hero_names[caster_side]
	var sp: int = side_spell_power[caster_side]

	if spell_id == "lightning" and (target == null or target.side == caster_side):
		_set_log("⚠️ Оберіть ворожий стек для Блискавки!")
		return
	if (spell_id == "haste" or spell_id == "cure") and (target == null or target.side != caster_side):
		_set_log("⚠️ Оберіть союзний стек!")
		return

	is_busy = true
	pending_spell = ""
	board.aoe_preview.clear()
	side_mana[caster_side] -= cost
	side_cast_this_round[caster_side] = true
	_update_spell_buttons()

	if spell_id == "fireball":
		await _animate_hero_cast(caster_hero, Color(1.0, 0.55, 0.15))
		var center_pos: Vector2 = HexMath.hex_to_iso(cell, board.hex_radius)
		if caster_hero:
			var offset_x: float = 36.0 if caster_side == 0 else -36.0
			await _animate_projectile(caster_hero.position + Vector2(offset_x, 44), center_pos, Color(1.0, 0.55, 0.12))
		_spawn_fireball_vfx(center_pos)
		_shake_camera(9.0)
		var area: Array[Vector2i] = [cell]
		for n in HexMath.get_neighbors(cell):
			area.append(n)
		var hits: int = 0
		for h in area:
			var u: UnitNode = _get_unit_at(h)
			if u != null:
				var dmg: int = 40 + sp * 18
				var resist: int = int(u.def.get("magicResist", 0))
				dmg = maxi(1, int(round(float(dmg) * (1.0 - float(resist) / 100.0))))
				var res: Dictionary = u.apply_damage(dmg)
				var killed: int = int(res["killed"])
				var tag: String = "-%d%s" % [dmg, " (☠%d)" % killed if killed > 0 else ""]
				u.animate_hit_flash(tag, Color(1.0, 0.55, 0.15))
				hits += 1
		await get_tree().create_timer(0.45).timeout
		_set_log("☄️ %s кинув Вогняну кулю! Зачеплено стеків: %d." % [caster_name, hits])

	elif spell_id == "lightning":
		await _animate_hero_cast(caster_hero, Color(0.45, 0.88, 1.0))
		_spawn_lightning_vfx(target.position)
		_shake_camera(7.0)
		var dmg: int = 55 + sp * 26
		var resist: int = int(target.def.get("magicResist", 0))
		dmg = maxi(1, int(round(float(dmg) * (1.0 - float(resist) / 100.0))))
		var res: Dictionary = target.apply_damage(dmg)
		var killed: int = int(res["killed"])
		var tag: String = "-%d%s" % [dmg, " (☠%d)" % killed if killed > 0 else ""]
		await target.animate_hit_flash(tag, Color(0.45, 0.88, 1.0))
		_set_log("⚡ %s вдарив Блискавкою по %s: %d урону (вбито %d)!" % [caster_name, str(target.def.get("name", "")), dmg, killed])

	elif spell_id == "haste":
		await _animate_hero_cast(caster_hero, Color(1.0, 0.92, 0.35))
		target.haste_turns = 3
		target.spawn_impact_sparks(Color(1.0, 0.92, 0.35))
		await target.animate_hit_flash("💨 +2 SPD", Color(1.0, 0.92, 0.35))
		_set_log("💨 %s наклав Прискорення на %s (+2 швидкості)!" % [caster_name, str(target.def.get("name", ""))])

	elif spell_id == "cure":
		await _animate_hero_cast(caster_hero, Color(0.35, 0.95, 0.55))
		var heal: int = 45 + sp * 18
		target.top_hp = mini(int(target.def.get("hp", 10)), target.top_hp + heal)
		target.chill_turns = 0
		target.refresh_badges()
		target.spawn_impact_sparks(Color(0.35, 0.95, 0.55))
		await target.animate_hit_flash("+%d HP" % heal, Color(0.35, 0.95, 0.55))
		_set_log("💚 %s зцілив %s (+%d HP)!" % [caster_name, str(target.def.get("name", "")), heal])

	is_busy = false
	if not _check_winner():
		_refresh_highlights()
	_update_spell_buttons()


func _spawn_fireball_vfx(pos: Vector2) -> void:
	var p: CPUParticles2D = CPUParticles2D.new()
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
	var line: Line2D = Line2D.new()
	line.width = 5.0
	line.default_color = Color(0.65, 0.92, 1.0, 1.0)
	var top: Vector2 = target_pos + Vector2(randf_range(-24, 24), -380)
	var pts: PackedVector2Array = PackedVector2Array([top])
	for i in range(1, 7):
		var t: float = float(i) / 7.0
		var pt: Vector2 = top.lerp(target_pos + Vector2(0, -40), t) + Vector2(randf_range(-22, 22), 0)
		pts.append(pt)
	pts.append(target_pos + Vector2(0, -32))
	line.points = pts
	add_child(line)
	var tw: Tween = create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.34)
	tw.tween_callback(line.queue_free)


func _get_unit_at(cell: Vector2i) -> UnitNode:
	for u in units:
		if u.count > 0 and u.cell == cell:
			return u
	return null


func _animate_projectile(from_pos: Vector2, to_pos: Vector2, col: Color) -> void:
	var proj: Node2D = Node2D.new()
	proj.position = from_pos + Vector2(0, -44)
	var target_pt: Vector2 = to_pos + Vector2(0, -44)
	proj.rotation = (target_pt - proj.position).angle()

	var bolt: Polygon2D = Polygon2D.new()
	bolt.polygon = PackedVector2Array([
		Vector2(-16, -2.5), Vector2(10, -2.5), Vector2(18, 0), Vector2(10, 2.5), Vector2(-16, 2.5)
	])
	bolt.color = col
	proj.add_child(bolt)

	var trail: CPUParticles2D = CPUParticles2D.new()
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
	var tw: Tween = create_tween()
	tw.tween_property(proj, "position", target_pt, 0.24).set_trans(Tween.TRANS_LINEAR)
	await tw.finished
	proj.queue_free()


func _shake_camera(intensity: float = 6.0) -> void:
	var orig: Vector2 = camera.offset
	var tw: Tween = create_tween()
	tw.tween_property(camera, "offset", orig + Vector2(intensity, -intensity * 0.6), 0.04)
	tw.tween_property(camera, "offset", orig + Vector2(-intensity, intensity * 0.6), 0.05)
	tw.tween_property(camera, "offset", orig, 0.06)


func _execute_move(unit: UnitNode, dest: Vector2i) -> void:
	is_busy = true
	var path: Array[Vector2i] = HexMath.reconstruct_path(unit.cell, dest, board.reachable)
	await unit.animate_walk_path(path, board.hex_radius)
	unit.acted = true
	_set_log("👣 %s перемістився на (%d, %d)." % [str(unit.def.get("name", "")), dest.x + 1, dest.y + 1])
	is_busy = false
	_advance_turn()


func _compute_damage(attacker: UnitNode, defender: UnitNode, is_ranged: bool) -> int:
	var min_d: int = int(attacker.def.get("minDmg", 3))
	var max_d: int = int(attacker.def.get("maxDmg", 6))
	var base: float = 0.0
	for i in range(attacker.count):
		base += float(randi_range(min_d, max_d))
	var mod: float = CombatRules.compute_damage_multiplier(attacker.to_rule_state(), defender.to_rule_state(), is_ranged)
	return maxi(1, int(round(base * mod)))


func _execute_attack(attacker: UnitNode, defender: UnitNode, move_cell: Vector2i, is_ranged: bool) -> void:
	is_busy = true
	if move_cell != attacker.cell:
		var path: Array[Vector2i] = HexMath.reconstruct_path(attacker.cell, move_cell, board.reachable)
		await attacker.animate_walk_path(path, board.hex_radius)

	if is_ranged:
		attacker.ammo = maxi(0, attacker.ammo - 1)
		await attacker.animate_ranged_attack(defender.position)
		var p_col: Color = Color(0.45, 0.85, 1.0) if attacker.side == 0 else Color(1.0, 0.45, 0.25)
		await _animate_projectile(attacker.position, defender.position, p_col)
	else:
		await attacker.animate_attack_lunge(defender.position)

	_shake_camera(5.5)
	var dmg: int = _compute_damage(attacker, defender, is_ranged)
	var res: Dictionary = defender.apply_damage(dmg)
	var killed: int = int(res["killed"])
	var destroyed: bool = bool(res["destroyed"])
	var tag: String = "-%d%s" % [dmg, " (☠%d)" % killed if killed > 0 else ""]
	await defender.animate_hit_flash(tag)
	_set_log("%s %s → %s: %d урону (вбито %d)" % [
		"🏹" if is_ranged else "⚔️",
		str(attacker.def.get("name", "")),
		str(defender.def.get("name", "")),
		dmg,
		killed
	])

	# Passive: Ice Devil chill on hit
	if not destroyed and bool(attacker.def.get("chillOnHit", false)):
		defender.chill_turns = 2
		defender.spawn_impact_sparks(Color(0.45, 0.88, 1.0))

	# Passive: Fire Elemental fire shield (15% melee reflect)
	if not is_ranged and not destroyed and defender.unit_id == "fire_elemental" and attacker.count > 0:
		var ref_dmg: int = maxi(1, int(round(float(dmg) * 0.15)))
		attacker.apply_damage(ref_dmg)
		await attacker.animate_hit_flash("🔥-%d" % ref_dmg, Color(1.0, 0.55, 0.15))

	# Retaliation in melee
	if not is_ranged and not destroyed and attacker.count > 0 and not defender.retaliated_this_round and not bool(attacker.def.get("noRetaliation", false)):
		defender.retaliated_this_round = true
		await get_tree().create_timer(0.24).timeout
		await defender.animate_attack_lunge(attacker.position)
		var ret_dmg: int = _compute_damage(defender, attacker, false)
		var ret_res: Dictionary = attacker.apply_damage(ret_dmg)
		var ret_killed: int = int(ret_res["killed"])
		await attacker.animate_hit_flash("-%d" % ret_dmg, Color(1.0, 0.6, 0.2))
		_set_log("↩️ %s відповів: %d урону (вбито %d)" % [str(defender.def.get("name", "")), ret_dmg, ret_killed])

	attacker.acted = true
	is_busy = false
	_advance_turn()


func _run_ai_turn() -> void:
	is_busy = true
	await get_tree().create_timer(0.45).timeout
	if winner != -1 or active_unit == null:
		is_busy = false
		return
	var act: Dictionary = SimpleAI.choose_action(active_unit, units, board.obstacles)
	var act_type: String = str(act.get("type", "defend"))
	match act_type:
		"attack":
			await _execute_attack(active_unit, act["target"] as UnitNode, act["move_cell"] as Vector2i, bool(act["ranged"]))
		"move":
			await _execute_move(active_unit, act["cell"] as Vector2i)
		_:
			active_unit.defending = true
			active_unit.acted = true
			_set_log("🛡️ %s зайняв оборону." % str(active_unit.def.get("name", "")))
			is_busy = false
			_advance_turn()


func _on_wait_pressed() -> void:
	if is_busy or not _is_human_turn() or active_unit.waited:
		return
	_clear_pending_attack()
	active_unit.waited = true
	_set_log("⏳ %s очікує." % str(active_unit.def.get("name", "")))
	_advance_turn()


func _on_defend_pressed() -> void:
	if is_busy or not _is_human_turn():
		return
	_clear_pending_attack()
	active_unit.defending = true
	active_unit.acted = true
	_set_log("🛡️ %s зайняв оборону (+25%% захисту)." % str(active_unit.def.get("name", "")))
	_advance_turn()


func _set_log(msg: String) -> void:
	log_label.text = msg
