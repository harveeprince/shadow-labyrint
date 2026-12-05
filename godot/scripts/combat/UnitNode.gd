class_name UnitNode
extends Node2D

## 2D Isometric Unit visual + runtime combat state.
## Positioned at the unit's feet (for accurate Y-sorting in isometric 2:1 view).

var unit_id: String = ""
var def: Dictionary = {}
var side: int = 0 # 0 = Player (Left / Gold), 1 = Enemy AI (Right / Crimson)
var cell: Vector2i = Vector2i.ZERO

var count: int = 1
var initial_count: int = 1
var top_hp: int = 10
var ammo: int = 0
var acted: bool = false
var waited: bool = false
var defending: bool = false
var retaliated_this_round: bool = false

var _visual_root: Node2D
var _sprite: Sprite2D
var _count_label: Label
var _hp_fill: ColorRect
var _idle_phase: float = 0.0


func setup(p_def: Dictionary, p_side: int, p_cell: Vector2i, p_count: int, hex_radius: float) -> void:
	def = p_def
	unit_id = str(p_def.get("id", ""))
	side = p_side
	cell = p_cell
	count = p_count
	initial_count = p_count
	top_hp = int(p_def.get("hp", 10))
	ammo = int(p_def.get("ammo", 0))
	_idle_phase = randf() * TAU

	position = HexMath.hex_to_iso(cell, hex_radius)
	_build_visuals()
	refresh_badges()


func _build_visuals() -> void:
	# 1. Ground shadow (separate layer under feet)
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * 28.0, sin(a) * 14.0))
	shadow.polygon = pts
	shadow.color = Color(0.0, 0.0, 0.0, 0.48)
	add_child(shadow)

	# 2. Visual root (offset upward from feet so feet sit on hex center)
	_visual_root = Node2D.new()
	_visual_root.position = Vector2(0, -34)
	add_child(_visual_root)

	# 3. Faction ring behind portrait
	var ring := Polygon2D.new()
	var rpts := PackedVector2Array()
	for i in range(24):
		var a := float(i) / 24.0 * TAU
		rpts.append(Vector2(cos(a) * 32.0, sin(a) * 32.0))
	ring.polygon = rpts
	ring.color = Color(0.92, 0.70, 0.12, 0.95) if side == 0 else Color(0.90, 0.25, 0.25, 0.95)
	_visual_root.add_child(ring)

	# 4. Unit sprite (loaded from res://assets/units/<id>.png)
	_sprite = Sprite2D.new()
	var tex_path := "res://assets/units/%s.png" % unit_id
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		if tex:
			_sprite.texture = tex
			var s := 56.0 / maxf(1.0, float(tex.get_width()))
			_sprite.scale = Vector2(s, s)
			if side == 1:
				_sprite.flip_h = true
	_visual_root.add_child(_sprite)

	# 5. HP bar under sprite
	var hp_bg := ColorRect.new()
	hp_bg.size = Vector2(46, 5)
	hp_bg.position = Vector2(-23, 30)
	hp_bg.color = Color(0.05, 0.06, 0.09, 0.85)
	_visual_root.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(46, 5)
	_hp_fill.position = Vector2(-23, 30)
	_hp_fill.color = Color(0.28, 0.86, 0.48) if side == 0 else Color(0.95, 0.35, 0.35)
	_visual_root.add_child(_hp_fill)

	# 6. Stack count pill
	var pill_bg := ColorRect.new()
	pill_bg.size = Vector2(30, 18)
	pill_bg.position = Vector2(8, 12)
	pill_bg.color = Color(0.78, 0.54, 0.04, 0.95) if side == 0 else Color(0.72, 0.12, 0.14, 0.95)
	_visual_root.add_child(pill_bg)

	_count_label = Label.new()
	_count_label.position = Vector2(8, 10)
	_count_label.size = Vector2(30, 20)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 12)
	_visual_root.add_child(_count_label)


func _process(delta: float) -> void:
	if count <= 0:
		return
	# Subtle skeletal-style idle breathing animation
	_idle_phase += delta * 2.6
	var breath := 1.0 + sin(_idle_phase) * 0.03
	_visual_root.scale = Vector2(1.0 / breath, breath)


func refresh_badges() -> void:
	if _count_label:
		_count_label.text = str(count)
	if _hp_fill:
		var max_hp := maxf(1.0, float(def.get("hp", 10)))
		_hp_fill.size.x = 46.0 * clampf(float(top_hp) / max_hp, 0.0, 1.0)
	if count <= 0:
		modulate = Color(0.45, 0.45, 0.5, 0.42)
		_visual_root.scale = Vector2(0.82, 0.82)
		_visual_root.position = Vector2(0, -14)


func apply_damage(dmg: int) -> Dictionary:
	var max_hp: int = int(def.get("hp", 10))
	var total_before := (count - 1) * max_hp + top_hp
	var total_after := maxi(0, total_before - dmg)
	var new_count := 0 if total_after == 0 else int(ceil(float(total_after) / float(max_hp)))
	var killed := count - new_count
	count = new_count
	if new_count == 0:
		top_hp = 0
	else:
		var rem := total_after % max_hp
		top_hp = max_hp if rem == 0 else rem

	refresh_badges()
	return { "killed": killed, "destroyed": count == 0 }


func animate_move_to(target_pos: Vector2) -> void:
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished


func animate_attack_lunge(target_pos: Vector2) -> void:
	var origin := position
	var mid := origin.lerp(target_pos, 0.42)
	var tw := create_tween()
	tw.tween_property(self, "position", mid, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", origin, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished


func animate_hit_flash(dmg_text: String, text_color: Color = Color(1.0, 0.35, 0.35)) -> void:
	var orig := modulate
	modulate = Color(1.6, 0.5, 0.5, 1.0)
	var lbl := Label.new()
	lbl.text = dmg_text
	lbl.position = Vector2(-36, -78)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 36.0, 0.75)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.75)
	tw.chain().tween_callback(lbl.queue_free)

	await get_tree().create_timer(0.18).timeout
	modulate = orig if count > 0 else Color(0.45, 0.45, 0.5, 0.42)
