class_name ArenaAmbience
extends Node2D

## Living, purely visual effects for each battle map (no effect on the rules).
## Two layers are made per map:
##  - the ground layer sits between the hex board and the units (fog, cloud shadows, bubbles);
##  - the air layer is drawn above the units (leaves, snow, sparks, light rays).
## Hazard and rune hexes get their own small animations on every map.
##
## Usage (BattleController): ArenaAmbience.spawn(self, scenario_id, board, units_layer)

const AREA_HALF: Vector2 = Vector2(600, 270)   # roughly the visible arena around (0, 0)

var _ground: Node2D
var _air: Node2D
var _board: IsoHexBoard

static var _soft_tex: Texture2D
static var _leaf_tex: Texture2D
static var _flake_tex: Texture2D
static var _fog_tex: Texture2D


## Removes the old effects (if any) and builds the ones for `scenario_id`.
static func spawn(parent: Node, scenario_id: String, board: IsoHexBoard, units_layer: Node) -> ArenaAmbience:
	for old in parent.get_children():
		if old is ArenaAmbience:
			(old as ArenaAmbience).free_layers()
			old.queue_free()
	var amb := ArenaAmbience.new()
	amb.name = "ArenaAmbience"
	parent.add_child(amb)
	amb._build(parent, scenario_id, board, units_layer)
	return amb


func free_layers() -> void:
	if is_instance_valid(_ground):
		_ground.queue_free()
	if is_instance_valid(_air):
		_air.queue_free()


func _exit_tree() -> void:
	free_layers()


func _build(parent: Node, scenario_id: String, board: IsoHexBoard, units_layer: Node) -> void:
	_board = board
	_ground = Node2D.new()
	_ground.name = "AmbienceGround"
	parent.add_child(_ground)
	# Draw right after the board and before the units
	if units_layer != null and units_layer.get_parent() == parent:
		parent.move_child(_ground, units_layer.get_index())
	_air = Node2D.new()
	_air.name = "AmbienceAir"
	_air.z_index = 20
	parent.add_child(_air)

	match scenario_id:
		"pass":
			_snow()
			_fog_bands(4, Color(0.90, 0.94, 1.0, 0.24), 300.0)
		"plains":
			_cloud_shadows()
			_pollen(Color(1.0, 0.96, 0.70, 0.55))
			_light_rays(Color(1.0, 0.95, 0.75, 0.11), 3)
		"altar":
			_arcane_motes()
			_light_rays(Color(0.78, 0.55, 1.0, 0.13), 2)
		"swamp":
			_fog_bands(6, Color(0.86, 0.96, 0.82, 0.42), 260.0)
			_wisps()
		"canyon":
			_dust_gusts()
			_fog_bands(3, Color(0.95, 0.82, 0.62, 0.20), 320.0)
		"bramble":
			_falling_leaves([Color(0.72, 0.16, 0.14), Color(0.55, 0.10, 0.12), Color(0.86, 0.42, 0.20)], 14)
			_fireflies(Color(1.0, 0.55, 0.40, 0.50), 14)
			_fog_bands(3, Color(0.42, 0.18, 0.16, 0.22), 260.0)
		"river":
			_fog_bands(3, Color(0.84, 0.94, 1.0, 0.22), 280.0)
			_pollen(Color(0.90, 1.0, 0.86, 0.45))
			_light_rays(Color(0.90, 1.0, 0.95, 0.10), 2)
		"chasm":
			_dust_gusts()
			_fog_bands(3, Color(0.30, 0.22, 0.20, 0.26), 300.0)
		"forest":
			_falling_leaves([Color(0.30, 0.52, 0.18), Color(0.46, 0.62, 0.22), Color(0.62, 0.48, 0.16)], 18)
			_fireflies(Color(0.86, 1.0, 0.62, 0.70), 22)
			_fog_bands(3, Color(0.70, 0.86, 0.66, 0.18), 260.0)
		_:
			# ruins (forest)
			_fireflies(Color(1.0, 0.92, 0.62, 0.85), 28)
			_falling_leaves([Color(0.46, 0.62, 0.22), Color(0.78, 0.60, 0.20), Color(0.62, 0.42, 0.16)], 12)
			_light_rays(Color(1.0, 0.92, 0.66, 0.12), 3)

	_hazard_effects()
	_rune_effects()


# --- textures -----------------------------------------------------------------

static func soft_texture() -> Texture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft_tex = t
	return _soft_tex


## Like soft_texture() but with a fuller middle, so wide fog bands read as mist.
static func fog_texture() -> Texture2D:
	if _fog_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.85))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_fog_tex = t
	return _fog_tex


static func leaf_texture() -> Texture2D:
	if _leaf_tex == null:
		var img := Image.create(14, 8, false, Image.FORMAT_RGBA8)
		for y in range(8):
			for x in range(14):
				var nx: float = (x - 6.5) / 6.5
				var ny: float = (y - 3.5) / 3.5
				var v: float = nx * nx + ny * ny * (1.0 + nx * 0.6)
				if v <= 1.0:
					var shade: float = 0.82 + 0.18 * (1.0 - absf(ny))
					img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
		_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex


static func flake_texture() -> Texture2D:
	if _flake_tex == null:
		var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
		for y in range(6):
			for x in range(6):
				var d: float = Vector2(x - 2.5, y - 2.5).length()
				if d <= 2.6:
					img.set_pixel(x, y, Color(1, 1, 1, clampf(1.4 - d / 2.6, 0.0, 1.0)))
		_flake_tex = ImageTexture.create_from_image(img)
	return _flake_tex


# --- building blocks ------------------------------------------------------------

func _particles(layer: Node2D, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = GfxSettings.amount(amount)
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = AREA_HALF
	layer.add_child(p)
	return p


func _alpha_ramp(c: Color, fade_in: float = 0.15, fade_out: float = 0.8) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.0))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	g.add_point(fade_in, c)
	g.add_point(fade_out, c)
	return g


func _fireflies(col: Color, amount: int) -> void:
	var p := _particles(_air, amount, 6.5)
	p.texture = soft_texture()
	p.direction = Vector2(0.3, -0.4)
	p.spread = 70.0
	p.gravity = Vector2(0, -2.0)
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 14.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.28
	p.color_ramp = _alpha_ramp(col, 0.25, 0.7)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat


func _falling_leaves(colors: Array, amount: int) -> void:
	for i in range(colors.size()):
		var p := _particles(_air, maxi(3, amount / colors.size()), 9.0)
		p.texture = leaf_texture()
		p.position = Vector2(0, -AREA_HALF.y * 0.6)
		p.emission_rect_extents = Vector2(AREA_HALF.x * 1.1, AREA_HALF.y * 0.5)
		p.direction = Vector2(0.5, 1.0)
		p.spread = 25.0
		p.gravity = Vector2(6.0, 14.0)
		p.initial_velocity_min = 10.0
		p.initial_velocity_max = 26.0
		p.angular_velocity_min = -120.0
		p.angular_velocity_max = 120.0
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.scale_amount_min = 1.5
		p.scale_amount_max = 2.4
		p.color_ramp = _alpha_ramp(colors[i] as Color, 0.1, 0.85)
		p.preprocess = 4.0 + i


func _snow() -> void:
	var p := _particles(_air, 110, 8.0)
	p.texture = flake_texture()
	p.position = Vector2(0, -AREA_HALF.y * 0.4)
	p.emission_rect_extents = Vector2(AREA_HALF.x * 1.2, AREA_HALF.y * 0.8)
	p.direction = Vector2(-0.35, 1.0)
	p.spread = 15.0
	p.gravity = Vector2(-4.0, 10.0)
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 36.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.4
	p.color_ramp = _alpha_ramp(Color(1, 1, 1, 0.75), 0.1, 0.85)


func _pollen(col: Color) -> void:
	var p := _particles(_air, 34, 7.0)
	p.texture = soft_texture()
	p.direction = Vector2(1.0, -0.15)
	p.spread = 20.0
	p.gravity = Vector2(3.0, -1.0)
	p.initial_velocity_min = 22.0
	p.initial_velocity_max = 42.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.10
	p.color_ramp = _alpha_ramp(col, 0.2, 0.75)


func _dust_gusts() -> void:
	var p := _particles(_air, 46, 4.5)
	p.texture = soft_texture()
	p.direction = Vector2(1.0, 0.05)
	p.spread = 8.0
	p.gravity = Vector2(10.0, 0.0)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 120.0
	p.scale_amount_min = 0.15
	p.scale_amount_max = 0.55
	p.color_ramp = _alpha_ramp(Color(0.92, 0.78, 0.56, 0.22), 0.2, 0.7)


func _arcane_motes() -> void:
	var p := _particles(_air, 30, 5.0)
	p.texture = soft_texture()
	p.direction = Vector2(0, -1)
	p.spread = 20.0
	p.gravity = Vector2(0, -8.0)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 20.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.18
	p.color_ramp = _alpha_ramp(Color(0.80, 0.58, 1.0, 0.65), 0.2, 0.7)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat


## Will-o'-wisps: a few bigger green lights that slowly float around.
func _wisps() -> void:
	if GfxSettings.is_low():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(5):
		var s := Sprite2D.new()
		s.texture = soft_texture()
		s.scale = Vector2(0.42, 0.42)
		s.modulate = Color(0.62, 1.0, 0.55, 0.0)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = mat
		var a := Vector2(rng.randf_range(-480, 480), rng.randf_range(-200, 200))
		var b := a + Vector2(rng.randf_range(-120, 120), rng.randf_range(-60, 60))
		s.position = a
		_air.add_child(s)
		var dur: float = rng.randf_range(5.0, 8.0)
		var tw := s.create_tween().set_loops()
		tw.tween_interval(rng.randf_range(0.0, 3.0))
		tw.tween_property(s, "modulate:a", 0.55, 1.2)
		tw.parallel().tween_property(s, "position", b, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(s, "modulate:a", 0.0, 1.4)
		tw.tween_property(s, "position", a, 0.01)


## Soft fog bands that drift slowly from side to side over the ground.
func _fog_bands(count: int, col: Color, width: float) -> void:
	if GfxSettings.is_low():
		count = maxi(1, int(ceil(count / 2.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + count
	for i in range(count):
		var s := Sprite2D.new()
		s.texture = fog_texture()
		s.scale = Vector2(width / 64.0 * 2.0, rng.randf_range(1.6, 2.6))
		s.modulate = col
		var y: float = lerpf(-AREA_HALF.y * 0.7, AREA_HALF.y * 0.8, (float(i) + 0.5) / float(count))
		var x0: float = rng.randf_range(-AREA_HALF.x * 0.6, AREA_HALF.x * 0.6)
		s.position = Vector2(x0, y)
		_ground.add_child(s)
		var shift: float = rng.randf_range(120.0, 220.0) * (1.0 if i % 2 == 0 else -1.0)
		var dur: float = rng.randf_range(14.0, 22.0)
		var tw := s.create_tween().set_loops()
		tw.tween_property(s, "position:x", x0 + shift, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(s, "modulate:a", col.a * 0.55, dur * 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "position:x", x0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(s, "modulate:a", col.a, dur * 0.5).set_trans(Tween.TRANS_SINE)


## Big dark blobs sliding across the field, like shadows of passing clouds.
func _cloud_shadows() -> void:
	for i in range(2):
		var s := Sprite2D.new()
		s.texture = soft_texture()
		s.scale = Vector2(7.0, 3.2)
		s.modulate = Color(0.0, 0.02, 0.05, 0.16)
		var y: float = -90.0 + i * 170.0
		s.position = Vector2(-AREA_HALF.x - 300.0 - i * 500.0, y)
		_ground.add_child(s)
		var tw := s.create_tween().set_loops()
		tw.tween_property(s, "position:x", AREA_HALF.x + 300.0, 26.0 + i * 6.0).from(-AREA_HALF.x - 300.0)


## Slanted light shafts that slowly breathe.
func _light_rays(col: Color, count: int) -> void:
	# Big additive shapes over the whole field cost a lot of fill rate on weak phones.
	if GfxSettings.is_low():
		return
	for i in range(count):
		var poly := Polygon2D.new()
		var x: float = -380.0 + i * (760.0 / maxf(1.0, float(count - 1))) if count > 1 else 0.0
		var top_w: float = 50.0
		var bot_w: float = 150.0
		var top := Vector2(x - 120.0, -AREA_HALF.y - 60.0)
		var bot := Vector2(x + 120.0, AREA_HALF.y + 40.0)
		poly.polygon = PackedVector2Array([
			top + Vector2(-top_w, 0), top + Vector2(top_w, 0),
			bot + Vector2(bot_w, 0), bot + Vector2(-bot_w, 0)
		])
		poly.vertex_colors = PackedColorArray([col, col, Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.0)])
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		poly.material = mat
		poly.modulate = Color(1, 1, 1, 0.6)
		_air.add_child(poly)
		var tw := poly.create_tween().set_loops()
		tw.tween_property(poly, "modulate:a", 1.0, 3.5 + i).set_trans(Tween.TRANS_SINE)
		tw.tween_property(poly, "modulate:a", 0.35, 3.5 + i).set_trans(Tween.TRANS_SINE)


## Bog bubbles and thorn embers on hazard hexes (every map that has them).
func _hazard_effects() -> void:
	if _board == null:
		return
	for c_v in _board.hazards.keys():
		var cell: Vector2i = c_v as Vector2i
		var pos: Vector2 = _board.position + HexMath.hex_to_iso(cell, _board.hex_radius)
		var d: float = HexMath.get_row_depth_scale(float(cell.y))
		var p := CPUParticles2D.new()
		p.position = pos
		p.local_coords = false
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(20.0 * d, 8.0 * d)
		p.texture = soft_texture()
		if str(_board.hazards[c_v]) == "forest":
			p.free()
			continue
		if str(_board.hazards[c_v]) == "bog":
			p.amount = GfxSettings.amount(4)
			p.lifetime = 1.6
			p.direction = Vector2(0, -1)
			p.spread = 10.0
			p.gravity = Vector2(0, -6.0)
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 7.0
			p.scale_amount_min = 0.05 * d
			p.scale_amount_max = 0.12 * d
			p.color_ramp = _alpha_ramp(Color(0.72, 0.84, 0.50, 0.65), 0.2, 0.8)
			_ground.add_child(p)
		else:
			p.amount = GfxSettings.amount(5)
			p.lifetime = 1.8
			p.direction = Vector2(0, -1)
			p.spread = 30.0
			p.gravity = Vector2(0, -10.0)
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 12.0
			p.scale_amount_min = 0.03 * d
			p.scale_amount_max = 0.07 * d
			p.color_ramp = _alpha_ramp(Color(1.0, 0.36, 0.20, 0.7), 0.2, 0.7)
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			p.material = mat
			_ground.add_child(p)


## Rune hexes: a soft column of their colour rising up.
func _rune_effects() -> void:
	if _board == null:
		return
	for c_v in _board.rune_hexes.keys():
		var cell: Vector2i = c_v as Vector2i
		var info: Dictionary = ArenaScenarios.get_rune_info(str(_board.rune_hexes[c_v]))
		if info.is_empty():
			continue
		var col: Color = info["color"] as Color
		var d: float = HexMath.get_row_depth_scale(float(cell.y))
		var p := CPUParticles2D.new()
		p.position = _board.position + HexMath.hex_to_iso(cell, _board.hex_radius)
		p.local_coords = false
		p.amount = GfxSettings.amount(10)
		p.lifetime = 2.2
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(16.0 * d, 6.0 * d)
		p.texture = soft_texture()
		p.direction = Vector2(0, -1)
		p.spread = 6.0
		p.gravity = Vector2(0, -14.0)
		p.initial_velocity_min = 8.0
		p.initial_velocity_max = 18.0
		p.scale_amount_min = 0.05 * d
		p.scale_amount_max = 0.11 * d
		p.color_ramp = _alpha_ramp(Color(col.r, col.g, col.b, 0.75), 0.15, 0.7)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
		_air.add_child(p)
