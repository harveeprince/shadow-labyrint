class_name UnitNode
extends Node2D

## 2D Isometric Unit with Full-Body Hybrid Animation:
## - Idle breathing + subtle sway
## - 4-frame Walk cycle (legs stepping!) + step-by-step hex pathing + dust particles
## - Attack lunge + Attack frame + impact sparks
## - Hit recoil frame + floating damage + Death frame
## - True perspective depth scaling per row (farther = smaller, closer = larger)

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

enum FacingDir { RIGHT, LEFT, BACK_RIGHT, BACK_LEFT }

var facing: FacingDir = FacingDir.RIGHT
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
var haste_turns: int = 0
var chill_turns: int = 0

# Hero + Artifact Set + Talent bonuses inherited from side's resolved build
var hero_atk: int = 0
var hero_def: int = 0
var bonus_speed: int = 0
var bonus_magic_resist: int = 0
var bonus_luck: int = 0
var melee_dmg_pct: int = 0
var ranged_dmg_pct: int = 0
var dmg_taken_pct: int = 0

# Combat spell buffs / debuffs
var buff_atk_turns: int = 0
var buff_atk_val: int = 0
var buff_def_turns: int = 0
var buff_def_val: int = 0
var shield_turns: int = 0
var fire_shield_turns: int = 0
var curse_turns: int = 0
var blind_turns: int = 0
var fortune_turns: int = 0
var precision_turns: int = 0


func apply_side_bonuses(resolved: Dictionary) -> void:
	hero_atk = int(resolved.get("attack", 0))
	hero_def = int(resolved.get("defense", 0))
	bonus_speed = int(resolved.get("speed", 0))
	bonus_magic_resist = int(resolved.get("magic_resist", 0))
	bonus_luck = int(resolved.get("luck", 0))
	melee_dmg_pct = int(resolved.get("melee_dmg_pct", 0))
	ranged_dmg_pct = int(resolved.get("ranged_dmg_pct", 0))
	dmg_taken_pct = int(resolved.get("dmg_taken_pct", 0))


func tick_round_effects() -> void:
	haste_turns = maxi(0, haste_turns - 1)
	chill_turns = maxi(0, chill_turns - 1)
	if buff_atk_turns > 0:
		buff_atk_turns -= 1
		if buff_atk_turns == 0:
			buff_atk_val = 0
	if buff_def_turns > 0:
		buff_def_turns -= 1
		if buff_def_turns == 0:
			buff_def_val = 0
	shield_turns = maxi(0, shield_turns - 1)
	fire_shield_turns = maxi(0, fire_shield_turns - 1)
	curse_turns = maxi(0, curse_turns - 1)
	blind_turns = maxi(0, blind_turns - 1)
	fortune_turns = maxi(0, fortune_turns - 1)
	precision_turns = maxi(0, precision_turns - 1)


func get_effective_speed() -> int:
	var spd: int = int(def.get("speed", 4)) + bonus_speed
	if haste_turns > 0:
		spd += 3
	if chill_turns > 0:
		spd -= 2
	return maxi(2, spd)


func get_effective_magic_resist() -> int:
	return clampi(int(def.get("magicResist", 0)) + bonus_magic_resist, 0, 75)


func revive(new_count: int, new_top_hp: int) -> void:
	count = new_count
	top_hp = new_top_hp
	visible = true
	modulate = Color.WHITE
	if _anim_sprite and _anim_sprite.sprite_frames and _anim_sprite.sprite_frames.has_animation("idle"):
		_anim_sprite.play("idle")
	elif _sprite and _tex_idle:
		_sprite.texture = _tex_idle
	refresh_badges()


func get_effective_luck() -> int:
	return clampi(bonus_luck + (35 if fortune_turns > 0 else 0), 0, 80)

var _is_full_body: bool = false
var _tex_idle: Texture2D = null
var _tex_attack: Texture2D = null
var _tex_hit: Texture2D = null
var _tex_death: Texture2D = null
var _tex_walk: Array[Texture2D] = []

var _visual_root: Node2D
var _sprite: Sprite2D = null
var _anim_sprite: AnimatedSprite2D = null
var _count_label: Label
var _hp_fill: ColorRect
var _idle_phase: float = 0.0
var _is_walking: bool = false
var _walk_timer: float = 0.0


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
	_apply_depth_scale(float(cell.y))
	_load_textures()
	_build_visuals()
	refresh_badges()


func _apply_depth_scale(row_f: float) -> void:
	var d := HexMath.get_row_depth_scale(row_f)
	scale = Vector2(d, d)


func place_at_cell(new_cell: Vector2i, hex_radius: float) -> void:
	cell = new_cell
	position = HexMath.hex_to_iso(cell, hex_radius)
	_apply_depth_scale(float(cell.y))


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

		_tex_walk.clear()
		for i in range(4):
			var wp := "res://assets/units/%s_walk_%d.png" % [unit_id, i]
			if ResourceLoader.exists(wp):
				_tex_walk.append(load(wp))
	else:
		_is_full_body = false
		var p := "res://assets/units/%s.png" % unit_id
		if ResourceLoader.exists(p):
			_tex_idle = load(p)


func _build_visuals() -> void:
	# 1. Soft elliptical ground shadow anchored at feet
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	var rx := 34.0 if _is_full_body else 27.0
	var ry := 14.0 if _is_full_body else 12.0
	for i in range(18):
		var a := float(i) / 18.0 * TAU
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	shadow.polygon = pts
	shadow.color = Color(0.0, 0.0, 0.0, 0.56)
	add_child(shadow)

	# 2. Visual root
	_visual_root = Node2D.new()
	_visual_root.position = Vector2(0, 0) if _is_full_body else Vector2(0, -32)
	add_child(_visual_root)

	if _is_full_body:
		# Native Godot 4 AnimatedSprite2D + SpriteFrames state machine (idle/walk/attack/hit/death)
		var sf := SpriteFrames.new()
		sf.add_animation("idle")
		sf.set_animation_speed("idle", 4.0)
		sf.set_animation_loop("idle", true)
		sf.add_frame("idle", _tex_idle)

		sf.add_animation("walk")
		sf.set_animation_speed("walk", 9.0)
		sf.set_animation_loop("walk", true)
		if not _tex_walk.is_empty():
			for wf in _tex_walk:
				sf.add_frame("walk", wf)
		else:
			sf.add_frame("walk", _tex_idle)

		sf.add_animation("attack")
		sf.set_animation_speed("attack", 8.0)
		sf.set_animation_loop("attack", false)
		sf.add_frame("attack", _tex_attack)

		sf.add_animation("hit")
		sf.set_animation_speed("hit", 8.0)
		sf.set_animation_loop("hit", false)
		sf.add_frame("hit", _tex_hit)

		sf.add_animation("death")
		sf.set_animation_speed("death", 6.0)
		sf.set_animation_loop("death", false)
		sf.add_frame("death", _tex_death)

		_anim_sprite = AnimatedSprite2D.new()
		_anim_sprite.sprite_frames = sf
		_anim_sprite.play("idle")
		if _tex_idle:
			var tier := int(def.get("tier", 3))
			var target_h := 130.0 if tier >= 6 else (116.0 if tier >= 4 else 102.0)
			var s := target_h / maxf(1.0, float(_tex_idle.get_height()))
			_anim_sprite.scale = Vector2(s, s)
			_anim_sprite.offset = Vector2(0, -float(_tex_idle.get_height()) * 0.44)
			if side == 1:
				_anim_sprite.flip_h = true
		_visual_root.add_child(_anim_sprite)
	else:
		var ring := Polygon2D.new()
		var rpts := PackedVector2Array()
		for i in range(28):
			var a := float(i) / 28.0 * TAU
			rpts.append(Vector2(cos(a) * 30.0, sin(a) * 30.0))
		ring.polygon = rpts
		ring.color = Color(0.92, 0.70, 0.12, 0.96) if side == 0 else Color(0.90, 0.25, 0.25, 0.96)
		_visual_root.add_child(ring)

		_sprite = Sprite2D.new()
		if _tex_idle:
			_sprite.texture = _tex_idle
			var s := 54.0 / maxf(1.0, float(_tex_idle.get_width()))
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

	# 3. HP bar + Stack count pill
	var hp_bg := ColorRect.new()
	hp_bg.size = Vector2(46, 5)
	hp_bg.position = Vector2(-23, 6)
	hp_bg.color = Color(0.05, 0.06, 0.09, 0.88)
	add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(46, 5)
	_hp_fill.position = Vector2(-23, 6)
	_hp_fill.color = Color(0.28, 0.88, 0.50) if side == 0 else Color(0.96, 0.34, 0.34)
	add_child(_hp_fill)

	var pill_bg := ColorRect.new()
	pill_bg.size = Vector2(28, 18)
	pill_bg.position = Vector2(12, -14)
	pill_bg.color = Color(0.78, 0.54, 0.04, 0.96) if side == 0 else Color(0.74, 0.12, 0.14, 0.96)
	add_child(pill_bg)

	_count_label = Label.new()
	_count_label.position = Vector2(12, -16)
	_count_label.size = Vector2(28, 20)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 12)
	add_child(_count_label)


func set_facing_toward(target_pos: Vector2) -> void:
	var dx := target_pos.x - position.x
	var dy := target_pos.y - position.y
	var go_left := dx < -2.0 if absf(dx) > 2.0 else _is_facing_left()
	var go_back := dy < -14.0
	if go_back:
		facing = FacingDir.BACK_LEFT if go_left else FacingDir.BACK_RIGHT
	else:
		facing = FacingDir.LEFT if go_left else FacingDir.RIGHT
	_set_facing_left(go_left)


func to_rule_state() -> Dictionary:
	var eff_ranged_pct: int = ranged_dmg_pct + (30 if precision_turns > 0 else 0)
	var eff_taken_pct: int = dmg_taken_pct + (-25 if shield_turns > 0 else 0)
	return {
		"def": def,
		"side": side,
		"cell": cell,
		"count": count,
		"top_hp": top_hp,
		"ammo": ammo,
		"defending": defending,
		"retaliated": retaliated_this_round,
		"hero_atk": hero_atk,
		"hero_def": hero_def,
		"buff_atk": buff_atk_val if buff_atk_turns > 0 else 0,
		"buff_def": buff_def_val if buff_def_turns > 0 else 0,
		"melee_dmg_pct": melee_dmg_pct,
		"ranged_dmg_pct": eff_ranged_pct,
		"dmg_taken_pct": eff_taken_pct,
		"blind_turns": blind_turns,
		"curse_turns": curse_turns,
		"luck": get_effective_luck()
	}


func _set_facing_left(face_left: bool) -> void:
	if _anim_sprite:
		_anim_sprite.flip_h = face_left
	elif _sprite:
		_sprite.flip_h = face_left


func _is_facing_left() -> bool:
	if _anim_sprite:
		return _anim_sprite.flip_h
	if _sprite:
		return _sprite.flip_h
	return false


func _play_anim(anim_name: String) -> void:
	if _is_full_body and _anim_sprite:
		var use_back := (facing == FacingDir.BACK_LEFT or facing == FacingDir.BACK_RIGHT)
		var candidate := (anim_name + "_back") if use_back else anim_name
		var final_name := candidate if _anim_sprite.sprite_frames.has_animation(candidate) else anim_name
		if _anim_sprite.sprite_frames.has_animation(final_name) and _anim_sprite.animation != final_name:
			_anim_sprite.play(final_name)


func _process(delta: float) -> void:
	if count <= 0:
		return
	var is_flying := bool(def.get("isFlying", false))
	if _is_walking:
		_walk_timer += delta * 10.0
		if is_flying:
			var hover := -14.0 + sin(_walk_timer * 0.9) * 4.0
			_visual_root.position.y = hover if _is_full_body else (-38.0 + hover * 0.4)
			_visual_root.rotation = -0.10 if _is_facing_left() else 0.10
		else:
			_play_anim("walk")
			var bob := absf(sin(_walk_timer * 1.4)) * -6.0
			_visual_root.position.y = bob if _is_full_body else (-32.0 + bob)
			_visual_root.rotation = sin(_walk_timer * 1.4) * 0.045
	else:
		_idle_phase += delta * (3.0 if is_flying else 2.5)
		var breath := 1.0 + sin(_idle_phase) * 0.026
		_visual_root.scale = Vector2(1.0 / breath, breath)
		if is_flying:
			var float_y := -10.0 + sin(_idle_phase) * 5.0
			_visual_root.position.y = float_y if _is_full_body else (-36.0 + sin(_idle_phase) * 4.0)
		else:
			_visual_root.position.y = 0.0 if _is_full_body else -32.0
		_visual_root.rotation = 0.0


func refresh_badges() -> void:
	if _count_label:
		_count_label.text = str(count)
	if _hp_fill:
		var max_hp := maxf(1.0, float(def.get("hp", 10)))
		_hp_fill.size.x = 46.0 * clampf(float(top_hp) / max_hp, 0.0, 1.0)
	if count <= 0:
		_is_walking = false
		if _is_full_body and _anim_sprite:
			_play_anim("death")
			_visual_root.scale = Vector2.ONE
			_visual_root.rotation = 0.0
			modulate = Color(0.75, 0.75, 0.78, 0.88)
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


func _spawn_dust_puff() -> void:
	var p := CPUParticles2D.new()
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 8
	p.lifetime = 0.35
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 42.0
	p.gravity = Vector2(0, 60)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.color = Color(0.72, 0.68, 0.55, 0.55)
	add_child(p)
	get_tree().create_timer(0.5).timeout.connect(p.queue_free)


func spawn_impact_sparks(spark_color: Color = Color(1.0, 0.78, 0.25)) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(0, -48 if _is_full_body else -32)
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 18
	p.lifetime = 0.42
	p.spread = 180.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2(0, 180)
	p.scale_amount_min = 3.5
	p.scale_amount_max = 7.0
	p.color = spark_color
	add_child(p)
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)


## Walk step-by-step along a hex path with real leg frames, dust puffs, and perspective depth scaling!
func animate_walk_path(path: Array[Vector2i], hex_radius: float) -> void:
	if path.is_empty():
		return
	_is_walking = true
	_walk_timer = 0.0
	for step_cell in path:
		var target_pos := HexMath.hex_to_iso(step_cell, hex_radius)
		var target_depth := HexMath.get_row_depth_scale(float(step_cell.y))
		set_facing_toward(target_pos)
		_spawn_dust_puff()
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(self, "position", target_pos, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(self, "scale", Vector2(target_depth, target_depth), 0.22)
		await tw.finished
		cell = step_cell
	_is_walking = false
	if count > 0:
		_play_anim("idle")


func animate_ranged_attack(target_pos: Vector2) -> void:
	_set_facing_left(target_pos.x < position.x)
	_play_anim("attack")
	await get_tree().create_timer(0.24).timeout
	if count > 0:
		_play_anim("idle")


func animate_attack_lunge(target_pos: Vector2) -> void:
	_set_facing_left(target_pos.x < position.x)
	var origin := position
	var windup := origin.lerp(target_pos, -0.10)
	var strike := origin.lerp(target_pos, 0.44)

	var tw1 := create_tween()
	tw1.tween_property(self, "position", windup, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw1.finished

	_play_anim("attack")
	var tw2 := create_tween()
	tw2.tween_property(self, "position", strike, 0.13).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await tw2.finished

	var tw3 := create_tween()
	tw3.tween_property(self, "position", origin, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw3.finished
	if count > 0:
		_play_anim("idle")


func animate_hit_flash(dmg_text: String, text_color: Color = Color(1.0, 0.35, 0.35)) -> void:
	var orig := modulate
	modulate = Color(1.6, 0.55, 0.55, 1.0)
	spawn_impact_sparks(text_color)
	if count > 0:
		_play_anim("hit")

	var lbl := Label.new()
	lbl.text = dmg_text
	lbl.position = Vector2(-36, -104 if _is_full_body else -78)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 40.0, 0.8)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(lbl.queue_free)

	await get_tree().create_timer(0.24).timeout
	if count > 0:
		modulate = orig
		_play_anim("idle")
	else:
		refresh_badges()
