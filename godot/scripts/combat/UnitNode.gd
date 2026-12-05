class_name UnitNode
extends Node2D

## 2D Isometric Unit visual + runtime combat state.
## Supports FULL-BODY animated sprites (idle/attack/hit/death with transparent background)
## AND circular-masked portrait fallback for units without full-body sprites yet.

const CIRCLE_SHADER_CODE := """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv);
	float alpha = smoothstep(0.49, 0.46, d);
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb, tex.a * alpha);
}
"""

static var _circle_shader: Shader = null

var unit_id: String = ""
var def: Dictionary = {}
var side: int = 0
var cell: Vector2i = Vector2i.ZERO

var count: int = 1
var initial_count: int = 1
var top_hp: int = 10
var ammo: int = 0
var acted: bool = false
var waited: bool = false
var defending: bool = false
var retaliated_this_round: bool = false

var _is_full_body: bool = false
var _tex_idle: Texture2D = null
var _tex_attack: Texture2D = null
var _tex_hit: Texture2D = null
var _tex_death: Texture2D = null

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
	_load_textures()
	_build_visuals()
	refresh_badges()


func _load_textures() -> void:
	var idle_path := "res://assets/units/%s_idle.png" % unit_id
	if ResourceLoader.exists(idle_path):
		_is_full_body = true
		_tex_idle = load(idle_path)
		var atk_p := "res://assets/units/%s_attack.png" % unit_id
		var hit_p := "res://assets/units/%s_hit.png" % unit_id
		var death_p := "res://assets/units/%s_death.png" % unit_id
		_tex_attack = load(atk_p) if ResourceLoader.exists(atk_p) else _tex_idle
		_tex_hit = load(hit_p) if ResourceLoader.exists(hit_p) else _tex_idle
		_tex_death = load(death_p) if ResourceLoader.exists(death_p) else _tex_idle
	else:
		_is_full_body = false
		var p := "res://assets/units/%s.png" % unit_id
		if ResourceLoader.exists(p):
			_tex_idle = load(p)


func _build_visuals() -> void:
	# 1. Ground shadow under feet
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	var rx := 34.0 if _is_full_body else 28.0
	var ry := 15.0 if _is_full_body else 13.0
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	shadow.polygon = pts
	shadow.color = Color(0.0, 0.0, 0.0, 0.52)
	add_child(shadow)

	# 2. Visual root
	_visual_root = Node2D.new()
	_visual_root.position = Vector2(0, 0) if _is_full_body else Vector2(0, -34)
	add_child(_visual_root)

	if _is_full_body:
		# Full-body isometric sprite anchored at feet!
		_sprite = Sprite2D.new()
		_sprite.texture = _tex_idle
		if _tex_idle:
			var target_h := 112.0
			var s := target_h / maxf(1.0, float(_tex_idle.get_height()))
			_sprite.scale = Vector2(s, s)
			_sprite.offset = Vector2(0, -float(_tex_idle.get_height()) * 0.44)
			if side == 1:
				_sprite.flip_h = true
		_visual_root.add_child(_sprite)
	else:
		# Circular-masked portrait token (no square corners!)
		var ring := Polygon2D.new()
		var rpts := PackedVector2Array()
		for i in range(28):
			var a := float(i) / 28.0 * TAU
			rpts.append(Vector2(cos(a) * 31.0, sin(a) * 31.0))
		ring.polygon = rpts
		ring.color = Color(0.92, 0.70, 0.12, 0.96) if side == 0 else Color(0.90, 0.25, 0.25, 0.96)
		_visual_root.add_child(ring)

		_sprite = Sprite2D.new()
		if _tex_idle:
			_sprite.texture = _tex_idle
			var s := 56.0 / maxf(1.0, float(_tex_idle.get_width()))
			_sprite.scale = Vector2(s, s)
			if side == 1:
				_sprite.flip_h = true
			if _circle_shader == null:
				_circle_shader = Shader.new()
				_circle_shader.code = CIRCLE_SHADER_CODE
			var mat := ShaderMaterial.new()
			mat.shader = _circle_shader
			_sprite.material = mat
		_visual_root.add_child(_sprite)

	# 3. HP bar + Stack count badge (attached to UnitNode at feet so they don't squish during breathing)
	var hp_bg := ColorRect.new()
	hp_bg.size = Vector2(48, 5)
	hp_bg.position = Vector2(-24, 6)
	hp_bg.color = Color(0.05, 0.06, 0.09, 0.88)
	add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(48, 5)
	_hp_fill.position = Vector2(-24, 6)
	_hp_fill.color = Color(0.28, 0.88, 0.50) if side == 0 else Color(0.96, 0.34, 0.34)
	add_child(_hp_fill)

	var pill_bg := ColorRect.new()
	pill_bg.size = Vector2(30, 18)
	pill_bg.position = Vector2(12, -14)
	pill_bg.color = Color(0.78, 0.54, 0.04, 0.96) if side == 0 else Color(0.74, 0.12, 0.14, 0.96)
	add_child(pill_bg)

	_count_label = Label.new()
	_count_label.position = Vector2(12, -16)
	_count_label.size = Vector2(30, 20)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 12)
	add_child(_count_label)


func _process(delta: float) -> void:
	if count <= 0:
		return
	_idle_phase += delta * 2.5
	var breath := 1.0 + sin(_idle_phase) * 0.028
	_visual_root.scale = Vector2(1.0 / breath, breath)


func refresh_badges() -> void:
	if _count_label:
		_count_label.text = str(count)
	if _hp_fill:
		var max_hp := maxf(1.0, float(def.get("hp", 10)))
		_hp_fill.size.x = 48.0 * clampf(float(top_hp) / max_hp, 0.0, 1.0)
	if count <= 0:
		if _is_full_body and _tex_death:
			_sprite.texture = _tex_death
			modulate = Color(0.75, 0.75, 0.78, 0.85)
		else:
			modulate = Color(0.45, 0.45, 0.5, 0.45)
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
	if _sprite and absf(target_pos.x - position.x) > 2.0:
		_sprite.flip_h = target_pos.x < position.x
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished


func animate_attack_lunge(target_pos: Vector2) -> void:
	if _sprite:
		_sprite.flip_h = target_pos.x < position.x
		if _is_full_body and _tex_attack:
			_sprite.texture = _tex_attack
	var origin := position
	var mid := origin.lerp(target_pos, 0.42)
	var tw := create_tween()
	tw.tween_property(self, "position", mid, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", origin, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if _is_full_body and count > 0 and _tex_idle:
		_sprite.texture = _tex_idle


func animate_hit_flash(dmg_text: String, text_color: Color = Color(1.0, 0.35, 0.35)) -> void:
	var orig := modulate
	modulate = Color(1.6, 0.55, 0.55, 1.0)
	if _is_full_body and count > 0 and _tex_hit:
		_sprite.texture = _tex_hit

	var lbl := Label.new()
	lbl.text = dmg_text
	lbl.position = Vector2(-36, -96 if _is_full_body else -78)
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 38.0, 0.78)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.78)
	tw.chain().tween_callback(lbl.queue_free)

	await get_tree().create_timer(0.22).timeout
	if count > 0:
		modulate = orig
		if _is_full_body and _tex_idle:
			_sprite.texture = _tex_idle
	else:
		refresh_badges()
