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
static var _walk_shader: Shader = null
static var _global_popup_seq: int = 0
static var anim_speed: float = 1.0 # 1.0 or 2.0 (safe tween/timer speed multiplier)

const WALK_SHADER_CODE := """
shader_type canvas_item;
uniform float walk_active = 0.0;
uniform float walk_phase = 0.0;
uniform float move_dir = 1.0;

void fragment() {
	vec2 uv = UV;
	if (walk_active > 0.01) {
		float leg_mask = smoothstep(0.58, 0.70, uv.y);
		float side_blend = smoothstep(0.42, 0.58, uv.x);
		float left_w = 1.0 - side_blend;
		float right_w = side_blend;

		float stride_l = sin(walk_phase);
		float stride_r = -stride_l;
		float foot_t = clamp((uv.y - 0.58) / 0.42, 0.0, 1.0);

		float shear_x = (left_w * stride_l + right_w * stride_r) * 0.072 * foot_t * leg_mask;
		float lift_l = max(0.0, stride_l) * 0.036;
		float lift_r = max(0.0, stride_r) * 0.036;
		float lift_y = (left_w * lift_l + right_w * lift_r) * foot_t * leg_mask;
		float torso_lean = (1.0 - uv.y) * 0.042 * move_dir;

		uv.x -= (shear_x + torso_lean) * walk_active;
		uv.y += lift_y * walk_active;
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		COLOR = texture(TEXTURE, uv);
	}
}
"""

enum FacingDir { RIGHT, LEFT, BACK_RIGHT, BACK_LEFT }

var facing: FacingDir = FacingDir.RIGHT
var unit_id: String = ""
var art_id: String = "" # pictures to use: the base unit's for an elite version
var def: Dictionary = {}
var side: int = 0
var cell: Vector2i = Vector2i.ZERO   # head hex (the only hex for normal units)
var size: int = 1                     # 2 = big unit standing on 2 hexes (see HexMath.footprint)

var count: int = 1
var initial_count: int = 1
var top_hp: int = 10
var ammo: int = 0
var acted: bool = false
var waited: bool = false
var defending: bool = false
var overwatch_ready: bool = false
var retaliated_this_round: bool = false
var morale_used_this_round: bool = false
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

# Combat spell buffs / debuffs (positive & negative tracked independently so they never overwrite!)
var buff_atk_turns: int = 0
var buff_atk_val: int = 0
var weakness_turns: int = 0
var buff_def_turns: int = 0
var buff_def_val: int = 0
var prayer_turns: int = 0
var shield_turns: int = 0
var fire_shield_turns: int = 0
var curse_turns: int = 0
var blind_turns: int = 0
var fortune_turns: int = 0
var precision_turns: int = 0
var active_rune: String = "" # "" | "fury" | "bastion" | "mana" (from Runic Altar arena hexes)
var hit_this_round: bool = false # Militia Shield Wall: first physical hit each round is reduced


## Battle state that a saved battle must bring back (see BattleSave). Side bonuses are not
## listed: they are recomputed from the hero build when the battle is resumed.
const SAVED_FIELDS: Array[String] = [
	"count", "initial_count", "top_hp", "ammo", "acted", "waited", "defending", "overwatch_ready",
	"retaliated_this_round", "morale_used_this_round", "haste_turns", "chill_turns",
	"buff_atk_turns", "buff_atk_val", "weakness_turns", "buff_def_turns", "buff_def_val",
	"prayer_turns", "shield_turns", "fire_shield_turns", "curse_turns", "blind_turns",
	"fortune_turns", "precision_turns", "active_rune", "hit_this_round"
]


func to_save_dict() -> Dictionary:
	var d: Dictionary = { "unit_id": unit_id, "side": side, "cell": cell, "facing": int(facing) }
	for f in SAVED_FIELDS:
		d[f] = get(f)
	return d


## Restores the battle state written by to_save_dict(). Call after setup() and apply_side_bonuses().
func apply_save_dict(d: Dictionary, hex_radius: float) -> void:
	for f in SAVED_FIELDS:
		if d.has(f):
			set(f, d[f])
	var saved_cell: Variant = d.get("cell", cell)
	if typeof(saved_cell) == TYPE_VECTOR2I:
		place_at_cell(saved_cell as Vector2i, hex_radius)
	var face_i: int = clampi(int(d.get("facing", int(facing))), 0, FacingDir.size() - 1)
	facing = face_i as FacingDir
	_set_facing_left(facing == FacingDir.LEFT or facing == FacingDir.BACK_LEFT)
	if count > 0:
		revive(count, top_hp)
	else:
		count = 0
		_was_alive = false
		refresh_badges()
	sync_defend_badge()


func clear_all_effects() -> void:
	haste_turns = 0
	chill_turns = 0
	buff_atk_turns = 0
	buff_atk_val = 0
	weakness_turns = 0
	buff_def_turns = 0
	buff_def_val = 0
	prayer_turns = 0
	shield_turns = 0
	fire_shield_turns = 0
	curse_turns = 0
	blind_turns = 0
	fortune_turns = 0
	precision_turns = 0
	active_rune = ""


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
	weakness_turns = maxi(0, weakness_turns - 1)
	if buff_def_turns > 0:
		buff_def_turns -= 1
		if buff_def_turns == 0:
			buff_def_val = 0
	prayer_turns = maxi(0, prayer_turns - 1)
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
	if prayer_turns > 0:
		spd += 2
	if chill_turns > 0:
		spd -= 2
	return maxi(2, spd)


func get_net_buff_atk() -> int:
	var v: int = 0
	if buff_atk_turns > 0:
		v += buff_atk_val
	if prayer_turns > 0:
		v += 3
	if precision_turns > 0:
		v += 3
	if weakness_turns > 0:
		v -= 5
	if active_rune == "fury":
		v += 3
	return v


func get_net_buff_def() -> int:
	var v: int = 0
	if buff_def_turns > 0:
		v += buff_def_val
	if prayer_turns > 0:
		v += 3
	if active_rune == "bastion":
		v += 4
	return v


func get_effective_magic_resist() -> int:
	var rune_mr: int = 20 if active_rune == "mana" else 0
	return clampi(int(def.get("magicResist", 0)) + bonus_magic_resist + rune_mr, 0, 75)


func revive(new_count: int, new_top_hp: int) -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = null
	_was_alive = true
	_squash = 0.0
	count = new_count
	top_hp = new_top_hp
	visible = true
	z_index = 5
	modulate = Color.WHITE
	if _visual_root:
		_visual_root.scale = Vector2.ONE
		_visual_root.position = Vector2(0, 0) if _is_full_body else Vector2(0, -32)
		_visual_root.rotation = 0.0
	if _anim_sprite and _anim_sprite.sprite_frames and _anim_sprite.sprite_frames.has_animation("idle"):
		_anim_sprite.play("idle")
	elif _sprite and _tex_idle:
		_sprite.texture = _tex_idle
	refresh_badges()


func get_effective_luck() -> int:
	return clampi(bonus_luck + int(def.get("luckBonus", 0)) + (35 if fortune_turns > 0 else 0), 0, 80)

var _is_full_body: bool = false
var _tex_idle: Texture2D = null
var _tex_attack: Texture2D = null
var _tex_hit: Texture2D = null
var _tex_death: Texture2D = null
var _tex_walk: Array[Texture2D] = []

var _visual_root: Node2D
const BADGE_Z: int = 28


const BADGE_FADED_ALPHA: float = 0.28


## Fade this unit when it stands in front of the unit in focus (active or under the cursor):
## the sprite and also its stack number / HP / status badges, which otherwise draw over
## the focused creature (a big demon behind a small stack was covered by the stack's badges).
func set_occluding(val: bool) -> void:
	var faded: bool = val and count > 0
	if _visual_root:
		_visual_root.modulate.a = 0.42 if faded else 1.0
	var a: float = BADGE_FADED_ALPHA if faded else 1.0
	for badge_v in [_hp_bg, _hp_ghost, _hp_fill, _pill_bg, _count_label, _status_bg, _status_label]:
		if badge_v != null:
			(badge_v as CanvasItem).self_modulate.a = a
	if _ranged_badge != null:
		# Its modulate already shows ammo (grey = empty), so fade its drawn parts instead.
		_ranged_badge.self_modulate.a = a
		for ch in _ranged_badge.get_children():
			if ch is CanvasItem:
				(ch as CanvasItem).self_modulate.a = a


## Badges of the unit in focus draw above every other unit's badges.
func _set_badges_on_top(on_top: bool) -> void:
	for badge_v in [_hp_bg, _hp_ghost, _hp_fill, _pill_bg, _count_label, _ranged_badge, _status_bg, _status_label]:
		if badge_v != null:
			(badge_v as CanvasItem).z_index = BADGE_Z + (2 if on_top else 0)
var _sprite: Sprite2D = null
var _anim_sprite: AnimatedSprite2D = null
var _walk_mat: ShaderMaterial = null
var _count_label: Label
var _pill_bg: ColorRect
var _ranged_badge: Node2D = null
var _hp_bg: ColorRect
var _status_bg: ColorRect
var _status_label: Label
var _active_ring: Polygon2D
var _team_ring: Line2D
var _active_arrow: Label
var _hover_tag: Label
var _no_retal_tag: Label
var _turn_order_badge: Label
var _hp_fill: ColorRect
var _idle_phase: float = 0.0
var _active_pulse: float = 0.0
var is_active_turn: bool = false
var _is_hovered: bool = false
var _is_walking: bool = false
var _walk_timer: float = 0.0
var _active_popups: int = 0
var _squash: float = 0.0 # >0 = squashed flat (landing, hit), <0 = stretched tall (wind-up)
var _was_alive: bool = true
var _death_tween: Tween = null
var _hp_ghost: ColorRect = null # light bar that trails the HP bar when it drops
var _hp_tween: Tween = null
var _last_count: int = -1


func set_hovered(val: bool) -> void:
	if _is_hovered == val:
		return
	_is_hovered = val
	if count > 0:
		z_index = 25 if val else 5
	_set_badges_on_top(val or is_active_turn)
	if _hover_tag:
		_hover_tag.visible = val and count > 0
	if _anim_sprite and count > 0:
		_anim_sprite.modulate = Color(1.22, 1.22, 1.28, 1.0) if val else Color.WHITE
	elif _sprite and count > 0:
		_sprite.modulate = Color(1.22, 1.22, 1.28, 1.0) if val else Color.WHITE


func set_turn_order_badge(order_num: int) -> void:
	if _turn_order_badge == null:
		return
	if order_num > 0 and count > 0:
		_turn_order_badge.text = "#%d" % order_num
		_turn_order_badge.visible = true
	else:
		_turn_order_badge.visible = false


func set_active_turn(val: bool) -> void:
	var became_active: bool = val and not is_active_turn and count > 0
	is_active_turn = val
	if became_active and is_inside_tree() and UIFx.enabled(get_tree()):
		# "My turn!": a small stretch-and-settle so the eye finds the unit.
		_squash = -0.09
		var tw: Tween = create_tween()
		tw.tween_property(self, "_squash", 0.0, 0.42 / anim_speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_set_badges_on_top(val or _is_hovered)
	if _active_ring:
		_active_ring.visible = val and count > 0
	if _active_arrow:
		_active_arrow.visible = val and count > 0


func setup(p_def: Dictionary, p_side: int, p_cell: Vector2i, p_count: int, hex_radius: float) -> void:
	def = p_def
	unit_id = str(p_def.get("id", ""))
	art_id = str(p_def.get("artId", unit_id))
	side = p_side
	size = HexMath.unit_size(p_def)
	cell = HexMath.fit_head(p_cell, size, side)
	count = p_count
	initial_count = p_count
	top_hp = int(p_def.get("hp", 10))
	ammo = int(p_def.get("ammo", 0))
	_idle_phase = SoundFX._rng().randf() * TAU

	position = anchor_pos(cell, hex_radius)
	_apply_depth_scale(float(cell.y))
	_load_textures()
	_build_visuals()
	refresh_badges()


func _apply_depth_scale(row_f: float) -> void:
	var d := HexMath.get_row_depth_scale(row_f)
	scale = Vector2(d, d)


func place_at_cell(new_cell: Vector2i, hex_radius: float) -> void:
	cell = new_cell
	position = anchor_pos(cell, hex_radius)
	_apply_depth_scale(float(cell.y))


## Where the unit stands in board pixels when its head is on `head`
## (between both hexes for a big unit).
func anchor_pos(head: Vector2i, hex_radius: float) -> Vector2:
	return HexMath.footprint_to_iso(head, size, side, hex_radius)


func occupied_cells() -> Array[Vector2i]:
	return HexMath.footprint(cell, size, side)


func occupies(c: Vector2i) -> bool:
	return c == cell or (size >= 2 and c == cell + HexMath.tail_offset(size, side))


func is_big() -> bool:
	return size >= 2


func _load_textures() -> void:
	var idle_path := "res://assets/units/%s_idle.png" % art_id
	if ResourceLoader.exists(idle_path):
		_is_full_body = true
		_tex_idle = load(idle_path)
		_tex_attack = _frame_or_idle("attack")
		_tex_hit = _frame_or_idle("hit")
		_tex_death = _frame_or_idle("death")

		_tex_walk.clear()
		for i in range(4):
			var wp := "res://assets/units/%s_walk_%d.png" % [art_id, i]
			if ResourceLoader.exists(wp):
				_tex_walk.append(load(wp))
	else:
		_is_full_body = false
		var p := "res://assets/units/%s.png" % art_id
		if ResourceLoader.exists(p):
			_tex_idle = load(p)


## One animation frame of art_id; an elite with its own art but a missing frame borrows the
## base unit's frame, and the idle frame is the last resort.
func _frame_or_idle(frame: String) -> Texture2D:
	var p := "res://assets/units/%s_%s.png" % [art_id, frame]
	if ResourceLoader.exists(p):
		return load(p)
	var base_art: String = str(def.get("baseId", ""))
	if base_art != "" and base_art != art_id:
		var bp := "res://assets/units/%s_%s.png" % [base_art, frame]
		if ResourceLoader.exists(bp):
			return load(bp)
	return _tex_idle


func _build_visuals() -> void:
	# 1. Soft two-layer feathered ground shadow anchored at feet (penumbra + umbra)
	var rx := 28.0 if _is_full_body else 24.0
	var ry := 12.0 if _is_full_body else 10.0
	if size >= 2:
		rx *= 2.1 # big units cover two hexes
		ry *= 1.25
	var outer_shadow := Polygon2D.new()
	var outer_pts := PackedVector2Array()
	var pts := PackedVector2Array()
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		outer_pts.append(Vector2(cos(a) * (rx * 1.24), sin(a) * (ry * 1.28)))
		pts.append(Vector2(cos(a) * (rx * 0.92), sin(a) * (ry * 0.90)))
	outer_shadow.polygon = outer_pts
	outer_shadow.color = Color(0.02, 0.01, 0.01, 0.24)
	add_child(outer_shadow)
	var shadow := Polygon2D.new()
	shadow.polygon = pts
	shadow.color = Color(0.0, 0.0, 0.0, 0.52)
	add_child(shadow)

	# 1b. Persistent Infernal Aura glow under Pit Fiend (shows adjacent ally melee aura)
	if bool(def.get("infernalAura", false)):
		var aura := Line2D.new()
		aura.name = "InfernalAuraRing"
		var a_pts := PackedVector2Array()
		for i in range(29):
			var a := float(i) / 28.0 * TAU
			a_pts.append(Vector2(cos(a) * (rx + 14.0), sin(a) * (ry + 8.0)))
		aura.points = a_pts
		aura.width = 4.0
		aura.default_color = Color(1.0, 0.34, 0.10, 0.52)
		add_child(aura)
		if get_tree() != null and not MatchState.is_automated_test_runner(get_tree()):
			var atw := create_tween().set_loops()
			atw.tween_property(aura, "modulate:a", 0.35, 1.1).set_trans(Tween.TRANS_SINE)
			atw.tween_property(aura, "modulate:a", 0.95, 1.1).set_trans(Tween.TRANS_SINE)

	# 1a. Crisp Faction Team Ring around feet (instant Gold P1 vs Crimson P2 readability!)
	_team_ring = Line2D.new()
	var t_pts: PackedVector2Array = PackedVector2Array()
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		t_pts.append(Vector2(cos(a) * (rx + 2.0), sin(a) * (ry + 1.5)))
	_team_ring.points = t_pts
	_team_ring.width = 2.4
	_team_ring.default_color = Color(0.98, 0.80, 0.22, 0.88) if side == 0 else Color(0.95, 0.26, 0.24, 0.88)
	add_child(_team_ring)

	# 1b. Pulsing Active Turn Ring under feet (crystal-clear "WHO IS ACTING" indicator!)
	_active_ring = Polygon2D.new()
	var r_pts: PackedVector2Array = PackedVector2Array()
	for i in range(28):
		var a: float = float(i) / 28.0 * TAU
		r_pts.append(Vector2(cos(a) * (44.0 if size < 2 else 84.0), sin(a) * (20.0 if size < 2 else 24.0)))
	_active_ring.polygon = r_pts
	_active_ring.color = Color(1.0, 0.88, 0.22, 0.72) if side == 0 else Color(1.0, 0.30, 0.22, 0.72)
	_active_ring.visible = false
	add_child(_active_ring)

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
		if _tex_walk.is_empty():
			if _walk_shader == null:
				_walk_shader = Shader.new()
				_walk_shader.code = WALK_SHADER_CODE
			_walk_mat = ShaderMaterial.new()
			_walk_mat.shader = _walk_shader
			_anim_sprite.material = _walk_mat
		if _tex_idle:
			var tier: int = int(def.get("tier", 3))
			var target_h: float = 98.0 if tier >= 6 else (88.0 if tier >= 4 else 82.0)
			if art_id == "human_militia":
				target_h = 92.0 # Compensate for tall halberd above head so soldier body is full human height
			elif art_id in ["deep_gnome_miner", "rock_gnome_tinker"]:
				target_h = 72.0 # Gnomes are naturally shorter than human soldiers
			if size >= 2:
				target_h = 132.0 # big 2-hex units tower over the rest
			var s: float = target_h / maxf(1.0, float(_tex_idle.get_height()))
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
			var s := (54.0 if size < 2 else 84.0) / maxf(1.0, float(_tex_idle.get_width()))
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
	_hp_bg = ColorRect.new()
	_hp_bg.size = Vector2(46, 5)
	_hp_bg.position = Vector2(-23, 6)
	_hp_bg.color = Color(0.05, 0.06, 0.09, 0.88)
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(46, 5)
	_hp_fill.position = Vector2(-23, 6)
	_hp_fill.color = Color(0.28, 0.88, 0.50) if side == 0 else Color(0.96, 0.34, 0.34)
	add_child(_hp_fill)

	_pill_bg = ColorRect.new()
	_pill_bg.size = Vector2(28, 18)
	_pill_bg.position = Vector2(12, -14)
	_pill_bg.color = Color(0.78, 0.54, 0.04, 0.96) if side == 0 else Color(0.74, 0.12, 0.14, 0.96)
	add_child(_pill_bg)

	_count_label = Label.new()
	_count_label.position = Vector2(12, -16)
	_count_label.size = Vector2(28, 20)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 12)
	add_child(_count_label)
	if bool(def.get("isElite", false)):
		# Elite stack: a wider pill with a ★ and a gold rim.
		_pill_bg.size.x = 38
		_count_label.size.x = 38
		_count_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6))
		_count_label.add_theme_color_override("font_outline_color", Color(0.35, 0.2, 0.0))
		_count_label.add_theme_constant_override("outline_size", 3)

	if bool(def.get("isRanged", false)):
		_ranged_badge = _build_vector_ranged_badge()
		_ranged_badge.position = Vector2(-24, -10)
		_ranged_badge.z_index = 4
		add_child(_ranged_badge)

	_status_bg = ColorRect.new()
	_status_bg.position = Vector2(-34, -14)
	_status_bg.size = Vector2(44, 17)
	_status_bg.color = Color(0.04, 0.04, 0.06, 0.84)
	_status_bg.visible = false
	add_child(_status_bg)

	_status_label = Label.new()
	_status_label.position = Vector2(-34, -15)
	_status_label.size = Vector2(44, 18)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	_status_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_status_label.add_theme_constant_override("outline_size", 2)
	add_child(_status_label)

	# Stack count, HP bar, ranged and status badges draw above ALL units (absolute z),
	# so a big creature standing in front no longer hides its neighbour's numbers.
	for badge_v in [_hp_bg, _hp_fill, _pill_bg, _count_label, _ranged_badge, _status_bg, _status_label]:
		if badge_v != null:
			(badge_v as CanvasItem).z_as_relative = false
			(badge_v as CanvasItem).z_index = BADGE_Z

	# Floating bouncing pointer above active unit's head (bold bright yellow so you ALWAYS spot whose turn it is!)
	_active_arrow = Label.new()
	_active_arrow.text = "▼"
	_active_arrow.position = Vector2(-22, -110 if _is_full_body else -88)
	_active_arrow.size = Vector2(44, 34)
	_active_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_arrow.z_index = 30
	_active_arrow.add_theme_font_size_override("font_size", 28)
	_active_arrow.add_theme_color_override("font_color", Color(1.0, 0.96, 0.16) if side == 0 else Color(1.0, 0.38, 0.24))
	_active_arrow.add_theme_color_override("font_outline_color", Color.BLACK)
	_active_arrow.add_theme_constant_override("outline_size", 5)
	_active_arrow.visible = false
	add_child(_active_arrow)

	# Hover name tag (pops above unit in crowded melee / spell targeting!)
	_hover_tag = Label.new()
	_hover_tag.position = Vector2(-75, -124 if _is_full_body else -98)
	_hover_tag.size = Vector2(150, 22)
	_hover_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_tag.add_theme_font_size_override("font_size", 13)
	_hover_tag.add_theme_color_override("font_color", Color(1.0, 0.96, 0.65) if side == 0 else Color(1.0, 0.65, 0.60))
	_hover_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	_hover_tag.add_theme_constant_override("outline_size", 3)
	_hover_tag.visible = false
	add_child(_hover_tag)

	# Tactical marker: unit has already used its retaliation this round (safe to melee!)
	_no_retal_tag = Label.new()
	_no_retal_tag.text = "↩✕"
	_no_retal_tag.position = Vector2(18, -32)
	_no_retal_tag.size = Vector2(30, 18)
	_no_retal_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_no_retal_tag.add_theme_font_size_override("font_size", 11)
	_no_retal_tag.add_theme_color_override("font_color", Color(1.0, 0.56, 0.46, 0.95))
	_no_retal_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	_no_retal_tag.add_theme_constant_override("outline_size", 3)
	_no_retal_tag.visible = false
	add_child(_no_retal_tag)

	# Tab-hold Turn Order badge (#1, #2, #3...)
	_turn_order_badge = Label.new()
	_turn_order_badge.position = Vector2(-26, -126 if _is_full_body else -100)
	_turn_order_badge.size = Vector2(52, 24)
	_turn_order_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_order_badge.z_index = 40
	_turn_order_badge.add_theme_font_size_override("font_size", 15)
	_turn_order_badge.add_theme_color_override("font_color", Color(1.0, 0.95, 0.42) if side == 0 else Color(1.0, 0.55, 0.45))
	_turn_order_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_turn_order_badge.add_theme_constant_override("outline_size", 4)
	_turn_order_badge.visible = false
	add_child(_turn_order_badge)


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
	var eff_melee_pct: int = melee_dmg_pct + (15 if active_rune == "fury" else 0)
	var eff_ranged_pct: int = ranged_dmg_pct + (30 if precision_turns > 0 else 0) + (15 if active_rune == "fury" else 0)
	var eff_taken_pct: int = dmg_taken_pct + (-25 if shield_turns > 0 else 0) + (-15 if active_rune == "bastion" else 0)
	return {
		"def": def,
		"side": side,
		"cell": cell,
		"count": count,
		"top_hp": top_hp,
		"ammo": ammo,
		"defending": defending,
		"retaliated": retaliated_this_round,
		"hit_this_round": hit_this_round,
		"hero_atk": hero_atk,
		"hero_def": hero_def,
		"buff_atk": get_net_buff_atk(),
		"buff_def": get_net_buff_def(),
		"melee_dmg_pct": eff_melee_pct,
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
		if _walk_mat:
			_walk_mat.set_shader_parameter("walk_active", 0.0)
		return
	if is_active_turn and count > 0:
		_active_pulse += delta * 7.5
		var p_val: float = 0.5 + 0.5 * sin(_active_pulse)
		if _active_ring:
			_active_ring.visible = true
			_active_ring.scale = Vector2(0.94 + p_val * 0.24, 0.94 + p_val * 0.24)
			_active_ring.modulate = Color(1.0, 0.96, 0.25, 0.65 + p_val * 0.35) if side == 0 else Color(1.0, 0.38, 0.22, 0.65 + p_val * 0.35)
		if _active_arrow:
			_active_arrow.visible = true
			var base_ay: float = -110.0 if _is_full_body else -88.0
			_active_arrow.position.y = base_ay - p_val * 12.0
		# Clear blinking warm-gold highlight on the active unit's sprite itself!
		if not _is_hovered:
			var glow_c: Color = Color(1.0 + p_val * 0.48, 1.0 + p_val * 0.40, 1.0 - p_val * 0.12, 1.0)
			if _anim_sprite:
				_anim_sprite.modulate = glow_c
			elif _sprite:
				_sprite.modulate = glow_c
	else:
		if _active_ring:
			_active_ring.visible = false
		if _active_arrow:
			_active_arrow.visible = false
		if not _is_hovered:
			if _anim_sprite:
				_anim_sprite.modulate = Color.WHITE
			elif _sprite:
				_sprite.modulate = Color.WHITE

	var is_flying: bool = bool(def.get("isFlying", false))
	if _is_walking:
		_walk_timer += delta * 15.0
		if is_flying:
			var hover: float = -14.0 + sin(_walk_timer * 0.6) * 3.5
			_visual_root.position.y = hover if _is_full_body else (-38.0 + hover * 0.4)
			_visual_root.rotation = -0.10 if _is_facing_left() else 0.10
			if _walk_mat:
				_walk_mat.set_shader_parameter("walk_active", 0.0)
		else:
			_play_anim("walk")
			# Smooth ground stride: no bunny-hopping! Tiny 1.8px cadence + procedural leg scissor shader
			var stride_bob: float = absf(sin(_walk_timer)) * -1.8
			_visual_root.position.y = stride_bob if _is_full_body else (-32.0 + stride_bob)
			_visual_root.rotation = (-0.045 if _is_facing_left() else 0.045) + sin(_walk_timer) * 0.018
			_visual_root.scale = Vector2(1.0 + _squash, 1.0 - _squash)
			if _walk_mat:
				_walk_mat.set_shader_parameter("walk_active", 1.0)
				_walk_mat.set_shader_parameter("walk_phase", _walk_timer)
				_walk_mat.set_shader_parameter("move_dir", 1.0)
	else:
		if _walk_mat:
			_walk_mat.set_shader_parameter("walk_active", 0.0)
		_idle_phase += delta * (3.0 if is_flying else 2.5)
		var breath: float = 1.0 + sin(_idle_phase) * 0.024
		_visual_root.scale = Vector2((1.0 / breath) * (1.0 + _squash), breath * (1.0 - _squash))
		if is_flying:
			var float_y: float = -5.0 + sin(_idle_phase) * 3.0
			_visual_root.position.y = float_y if _is_full_body else (-34.0 + sin(_idle_phase) * 3.0)
		else:
			_visual_root.position.y = 0.0 if _is_full_body else -32.0
		_visual_root.rotation = 0.0


func refresh_badges() -> void:
	if _defend_badge != null and count <= 0:
		_defend_badge.visible = false
	if _count_label:
		_count_label.text = ("★" if bool(def.get("isElite", false)) else "") + str(count)
	if _status_label:
		var parts: Array[String] = []
		if count > 0:
			if haste_turns > 0: parts.append("💨%d" % haste_turns)
			if chill_turns > 0: parts.append("❄️%d" % chill_turns)
			if buff_atk_turns > 0: parts.append("🩸%d" % buff_atk_turns)
			if weakness_turns > 0: parts.append("💧%d" % weakness_turns)
			if buff_def_turns > 0: parts.append("🪨%d" % buff_def_turns)
			if prayer_turns > 0: parts.append("🙏%d" % prayer_turns)
			if shield_turns > 0: parts.append("🛡️%d" % shield_turns)
			if fire_shield_turns > 0: parts.append("🔥%d" % fire_shield_turns)
			if curse_turns > 0: parts.append("☠️%d" % curse_turns)
			if blind_turns > 0: parts.append("🙈%d" % blind_turns)
			if fortune_turns > 0: parts.append("🍀%d" % fortune_turns)
			if precision_turns > 0: parts.append("🎯%d" % precision_turns)
			if active_rune == "fury": parts.append("🔥")
			elif active_rune == "bastion": parts.append("🛡️")
			elif active_rune == "mana": parts.append("✨")
		var txt: String = "".join(parts)
		_status_label.text = txt
		if _status_bg:
			_status_bg.visible = (txt != "")
			var w: float = clampf(float(parts.size()) * 24.0 + 6.0, 26.0, 72.0)
			_status_bg.size.x = w
			_status_bg.position.x = -w * 0.5 - 10.0
			_status_label.size.x = w
			_status_label.position.x = _status_bg.position.x
	if _hp_fill:
		var max_hp: float = maxf(1.0, float(def.get("hp", 10)))
		_set_hp_width(46.0 * clampf(float(top_hp) / max_hp, 0.0, 1.0), count < _last_count)
	if _count_label and _last_count >= 0 and count != _last_count and count > 0:
		UIFx.punch(_count_label, 0.35, 0.36)
	_last_count = count
	var is_alive: bool = (count > 0)
	if _hp_ghost: _hp_ghost.visible = is_alive
	if _hover_tag:
		var r_pref: String = "🏹 " if bool(def.get("isRanged", false)) else ""
		_hover_tag.text = "%s%s (×%d)" % [r_pref, str(def.get("name", "")), count]
	if _team_ring: _team_ring.visible = is_alive
	if _hp_bg: _hp_bg.visible = is_alive
	if _hp_fill: _hp_fill.visible = is_alive
	if _pill_bg: _pill_bg.visible = is_alive
	if _count_label: _count_label.visible = is_alive
	if _ranged_badge:
		_ranged_badge.visible = is_alive
		_ranged_badge.modulate = Color(1.0, 0.96, 0.80, 1.0) if ammo > 0 else Color(0.45, 0.45, 0.45, 0.55)
	if _no_retal_tag:
		_no_retal_tag.visible = is_alive and retaliated_this_round and not bool(def.get("infiniteRetaliation", false))
	if not is_alive and _turn_order_badge:
		_turn_order_badge.visible = false
	if not is_alive:
		_is_walking = false
		_is_hovered = false
		if _hover_tag: _hover_tag.visible = false
		set_active_turn(false)
		clear_all_effects()
		z_index = 1 # Above ArenaBg/HexBoard (0), cleanly BEHIND all alive units & obstacles (5)!
		if _status_bg: _status_bg.visible = false
		if _is_full_body and _anim_sprite:
			_play_anim("death")
		var just_died: bool = _was_alive
		_was_alive = false
		if just_died and is_inside_tree() and UIFx.enabled(get_tree()):
			_play_death_fall()
		elif _death_tween == null or not _death_tween.is_valid():
			var pose: Dictionary = _corpse_pose()
			_visual_root.scale = pose["scale"]
			_visual_root.position = pose["pos"]
			_visual_root.rotation = 0.0
			modulate = pose["mod"]
	else:
		_was_alive = true
		z_index = 25 if _is_hovered else 5


static func _build_vector_ranged_badge() -> Node2D:
	var badge: Node2D = Node2D.new()
	# Smooth vector dark medallion + thin gold rim (crisp at any camera zoom!)
	var bg: Polygon2D = Polygon2D.new()
	var rim: Line2D = Line2D.new()
	rim.width = 1.6
	rim.default_color = Color(0.95, 0.78, 0.30, 0.96)
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(21):
		var a: float = float(i) / 20.0 * TAU
		pts.append(Vector2(cos(a) * 10.5, sin(a) * 10.5))
	bg.polygon = pts
	bg.color = Color(0.06, 0.10, 0.16, 0.92)
	rim.points = pts
	badge.add_child(bg)
	badge.add_child(rim)

	# Crisp thin arrow shaft (bottom-left -> top-right)
	var shaft: Line2D = Line2D.new()
	shaft.width = 1.8
	shaft.default_color = Color(1.0, 0.95, 0.76, 1.0)
	shaft.points = PackedVector2Array([Vector2(-5.5, 5.5), Vector2(4.0, -4.0)])
	badge.add_child(shaft)

	# Sharp triangular steel-cyan arrowhead
	var tip: Polygon2D = Polygon2D.new()
	tip.polygon = PackedVector2Array([Vector2(6.5, -6.5), Vector2(0.5, -5.2), Vector2(5.2, -0.5)])
	tip.color = Color(0.68, 0.96, 1.0, 1.0)
	badge.add_child(tip)

	# Crisp V-fletching feathers at tail
	var f1: Line2D = Line2D.new()
	f1.width = 1.5
	f1.default_color = Color(1.0, 0.45, 0.28, 1.0)
	f1.points = PackedVector2Array([Vector2(-6.8, 3.2), Vector2(-4.0, 4.0), Vector2(-3.2, 6.8)])
	badge.add_child(f1)
	return badge


## Battle start: the stack fades in and drops into place with a little bounce.
func play_spawn_in(delay: float) -> void:
	if count <= 0 or not is_inside_tree() or not UIFx.enabled(get_tree()):
		return
	modulate.a = 0.0
	_squash = -0.18
	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_property(self, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(self, "_squash", 0.0, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## How a fallen stack lies on the field.
func _corpse_pose() -> Dictionary:
	if _is_full_body and _anim_sprite:
		return { "scale": Vector2(0.86, 0.72), "pos": Vector2(0, 12), "mod": Color(0.62, 0.62, 0.68, 0.78) }
	return { "scale": Vector2(0.75, 0.60), "pos": Vector2(0, -6), "mod": Color(0.45, 0.45, 0.52, 0.55) }


## The stack falls: a short stagger, it topples to the side, drops with a dust puff,
## then settles into the grey corpse pose (instead of snapping to it).
func _play_death_fall() -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	var pose: Dictionary = _corpse_pose()
	var tilt: float = -0.42 if _is_facing_left() else 0.42
	var sp: float = anim_speed
	var tw: Tween = create_tween()
	_death_tween = tw
	tw.tween_interval(0.16 / sp) # the hit flash shows first
	tw.tween_property(_visual_root, "rotation", tilt * 0.35, 0.10 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual_root, "rotation", tilt, 0.22 / sp).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_visual_root, "position", (pose["pos"] as Vector2) + Vector2(0, 6), 0.22 / sp).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_spawn_dust_puff)
	tw.tween_property(_visual_root, "rotation", 0.0, 0.30 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual_root, "scale", pose["scale"], 0.30 / sp).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual_root, "position", pose["pos"], 0.30 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate", pose["mod"], 0.55 / sp).set_trans(Tween.TRANS_SINE)


## The HP bar slides to its new width; when it drops, a light "ghost" part shows
## for a moment how much was lost and then shrinks after it.
func _set_hp_width(w: float, stack_lost: bool) -> void:
	if not is_inside_tree() or not UIFx.enabled(get_tree()):
		_hp_fill.size.x = w
		if _hp_ghost:
			_hp_ghost.size.x = w
		return
	if _hp_ghost == null:
		_hp_ghost = ColorRect.new()
		_hp_ghost.name = "HpGhost"
		_hp_ghost.color = Color(1.0, 0.93, 0.72, 0.85)
		_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_ghost.position = _hp_fill.position
		_hp_ghost.size = _hp_fill.size
		_hp_ghost.z_index = _hp_fill.z_index
		add_child(_hp_ghost)
		move_child(_hp_ghost, _hp_fill.get_index())
	_hp_ghost.position = _hp_fill.position
	_hp_ghost.z_index = _hp_fill.z_index
	_hp_ghost.self_modulate.a = _hp_fill.self_modulate.a
	var old_w: float = _hp_fill.size.x
	if is_equal_approx(old_w, w) and not stack_lost:
		return
	if _hp_tween != null and _hp_tween.is_valid():
		_hp_tween.kill()
	var sp: float = anim_speed
	var tw: Tween = create_tween()
	_hp_tween = tw
	if w < old_w or stack_lost:
		# Lost health: the bar drops fast, the ghost follows a moment later.
		_hp_ghost.size.x = 46.0 if stack_lost else maxf(_hp_ghost.size.x, old_w)
		tw.tween_property(_hp_fill, "size:x", w, 0.12 / sp).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.28 / sp)
		tw.tween_property(_hp_ghost, "size:x", w, 0.38 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		# Healed: the bar grows smoothly.
		_hp_ghost.size.x = w
		tw.tween_property(_hp_fill, "size:x", w, 0.42 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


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


## Where the unit stands on a cell while walking (one place to change for big units).
func _walk_pos(step_cell: Vector2i, hex_radius: float) -> Vector2:
	return anchor_pos(step_cell, hex_radius)


## Smooth continuous running along the whole path: one motion that speeds up at the start
## and slows down at the end (no stop between hexes), turning to face each step,
## with dust and footsteps, a small hop for flyers and a soft landing squash.
func animate_walk_path(path: Array[Vector2i], hex_radius: float) -> void:
	if path.is_empty():
		return
	_is_walking = true
	_walk_timer = 0.0
	var pts: Array[Vector2] = [position]
	var depths: Array[float] = [scale.x]
	for step_cell in path:
		pts.append(_walk_pos(step_cell, hex_radius))
		depths.append(HexMath.get_row_depth_scale(float(step_cell.y)))
	var n: int = path.size()
	var is_flying: bool = bool(def.get("isFlying", false))
	var dur: float = (0.24 if n == 1 else 0.15 * float(n) + 0.10) / anim_speed
	var seg_state: Array[int] = [-1]
	var walk_step: Callable = func(t: float) -> void:
		var f: float = clampf(t, 0.0, 1.0) * float(n)
		var i: int = mini(int(floor(f)), n - 1)
		var local: float = f - float(i)
		position = pts[i].lerp(pts[i + 1], local)
		var d: float = lerpf(depths[i], depths[i + 1], local)
		scale = Vector2(d, d)
		if i != seg_state[0]:
			seg_state[0] = i
			set_facing_toward(pts[i + 1])
			position = pts[i].lerp(pts[i + 1], local) # set_facing_toward reads position
			if i % 2 == 0:
				if not is_flying:
					_spawn_dust_puff()
				SoundFX.play(self, "wing" if is_flying else "step", -4.0, 0.12)
	if not is_flying:
		_squash = -0.05 # small push-off
	var tw: Tween = create_tween()
	tw.tween_method(walk_step, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_squash", 0.0, 0.12 / anim_speed)
	await tw.finished
	position = pts[n]
	scale = Vector2(depths[n], depths[n])
	cell = path[n - 1]
	_is_walking = false
	if _walk_mat:
		_walk_mat.set_shader_parameter("walk_active", 0.0)
	if count > 0:
		_play_anim("idle")
		# Landing: a quick squash that springs back.
		_squash = 0.10 if not is_flying else 0.05
		if not is_flying:
			_spawn_dust_puff()
		var land: Tween = create_tween()
		land.tween_property(self, "_squash", 0.0, 0.26 / anim_speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Smooth knockback slide with hop, landing squash, and dust sparks.
func animate_knockback_to(new_cell: Vector2i, hex_radius: float) -> void:
	cell = new_cell
	var dst: Vector2 = HexMath.footprint_to_iso(new_cell, size, side, hex_radius)
	var depth: float = HexMath.get_row_depth_scale(float(new_cell.y))
	z_index = 10 + new_cell.y * 2
	var dur: float = 0.20 / anim_speed
	_squash = -0.07
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(self, "position", dst, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(depth, depth), dur)
	tw.tween_property(_visual_root, "position:y", -16.0, dur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(_visual_root, "position:y", 0.0, dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	position = dst
	scale = Vector2(depth, depth)
	_visual_root.position.y = 0.0
	_spawn_dust_puff()
	spawn_impact_sparks(Color(0.88, 0.72, 0.46))
	_squash = 0.14
	var land: Tween = create_tween()
	land.tween_property(self, "_squash", 0.0, 0.24 / anim_speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func animate_ranged_attack(target_pos: Vector2) -> void:
	_set_facing_left(target_pos.x < position.x)
	var back: float = 7.0 if target_pos.x < position.x else -7.0
	var sp: float = anim_speed
	# Draw: lean back and stretch a little, then release with a recoil.
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "_squash", -0.06, 0.10 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual_root, "position:x", back, 0.10 / sp).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	_play_anim("attack")
	var rel: Tween = create_tween()
	rel.set_parallel(true)
	rel.tween_property(self, "_squash", 0.07, 0.06 / sp)
	rel.tween_property(_visual_root, "position:x", back * 1.6, 0.06 / sp).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	rel.chain().tween_property(self, "_squash", 0.0, 0.22 / sp).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	rel.parallel().tween_property(_visual_root, "position:x", 0.0, 0.24 / sp).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.14 / sp).timeout
	if count > 0:
		_play_anim("idle")


func animate_attack_lunge(target_pos: Vector2) -> void:
	_set_facing_left(target_pos.x < position.x)
	var origin: Vector2 = position
	var windup: Vector2 = origin.lerp(target_pos, -0.14)
	var strike: Vector2 = origin.lerp(target_pos, 0.48)

	# Wind-up: step back and crouch (squash), then burst forward stretched, hit, spring back.
	var tw1: Tween = create_tween()
	tw1.set_parallel(true)
	tw1.tween_property(self, "position", windup, 0.15 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw1.tween_property(self, "_squash", 0.09, 0.15 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw1.finished

	_play_anim("attack")
	var tw2: Tween = create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(self, "position", strike, 0.16 / anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw2.tween_property(self, "_squash", -0.08, 0.08 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.chain().tween_property(self, "_squash", 0.05, 0.08 / anim_speed)
	await tw2.finished

	await get_tree().create_timer(0.10 / anim_speed).timeout

	var tw3: Tween = create_tween()
	tw3.set_parallel(true)
	tw3.tween_property(self, "position", origin, 0.24 / anim_speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw3.tween_property(self, "_squash", 0.0, 0.30 / anim_speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await tw3.finished
	if count > 0:
		_play_anim("idle")


func animate_hit_flash(dmg_text: String, text_color: Color = Color(1.0, 0.35, 0.35), is_crit: bool = false) -> void:
	var orig_mod: Color = modulate
	var orig_vx: float = _visual_root.position.x
	var knock_dir: float = (15.0 if is_crit else 10.0) * (1.0 if _is_facing_left() else -1.0)

	# Crisp bright hitstop flash + expressive knockback recoil
	modulate = Color(2.6, 2.2, 1.4, 1.0) if is_crit else Color(2.1, 1.75, 1.55, 1.0)
	spawn_impact_sparks(Color(1.0, 0.92, 0.32) if is_crit else text_color)
	if is_crit:
		# Expanding golden shockwave ring for Critical / Lucky strikes!
		var crit_ring: Line2D = Line2D.new()
		crit_ring.width = 4.5
		crit_ring.z_index = 42
		crit_ring.default_color = Color(1.0, 0.92, 0.32, 0.96)
		var cpts: PackedVector2Array = PackedVector2Array()
		for i in range(25):
			var a: float = float(i) / 24.0 * TAU
			cpts.append(Vector2(cos(a) * 18.0, sin(a) * 12.0 - 38.0))
		crit_ring.points = cpts
		add_child(crit_ring)
		var ctw: Tween = create_tween()
		ctw.set_parallel(true)
		ctw.tween_property(crit_ring, "scale", Vector2(2.4, 2.4), 0.28 / anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		ctw.tween_property(crit_ring, "modulate:a", 0.0, 0.28 / anim_speed)
		ctw.chain().tween_callback(crit_ring.queue_free)

	if count > 0:
		_play_anim("hit")
		var kt: Tween = create_tween()
		kt.tween_property(_visual_root, "position:x", orig_vx + knock_dir, 0.055 / anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		kt.tween_property(_visual_root, "position:x", orig_vx, 0.16 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var slot_idx: int = _active_popups
	_active_popups += 1
	_global_popup_seq += 1
	var h_jitter: float = float((_global_popup_seq % 3) - 1) * 18.0
	var base_y: float = (-112.0 if _is_full_body else -86.0) - float(slot_idx) * 28.0

	var popup_root: Node2D = Node2D.new()
	popup_root.position = Vector2(h_jitter, base_y)
	popup_root.z_index = 48 if is_crit else 45
	popup_root.scale = Vector2(1.55, 1.55) if is_crit else Vector2(1.22, 1.22)
	add_child(popup_root)

	# Dark high-contrast pill behind damage text so it is 100% readable even over bright runes/explosions
	var pill_w: float = clampf(float(dmg_text.length()) * (12.5 if is_crit else 10.5) + 18.0, 48.0, 180.0)
	var pill_h: float = 30.0 if is_crit else 24.0
	var bg_pill: ColorRect = ColorRect.new()
	bg_pill.position = Vector2(-pill_w * 0.5, -pill_h * 0.5)
	bg_pill.size = Vector2(pill_w, pill_h)
	bg_pill.color = Color(0.14, 0.09, 0.02, 0.86) if is_crit else Color(0.04, 0.04, 0.06, 0.78)
	bg_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_root.add_child(bg_pill)

	var lbl: Label = Label.new()
	lbl.text = dmg_text
	lbl.position = Vector2(-pill_w * 0.5, -pill_h * 0.5 - 2.0)
	lbl.size = Vector2(pill_w, pill_h + 4.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 24 if is_crit else 19)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	popup_root.add_child(lbl)

	var pop_tw: Tween = create_tween()
	pop_tw.tween_property(popup_root, "scale", Vector2.ONE, 0.14 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(popup_root, "position:y", base_y - (52.0 if is_crit else 44.0), 0.92 / anim_speed)
	tw.tween_property(popup_root, "modulate:a", 0.0, 0.92 / anim_speed).set_delay(0.18 / anim_speed)
	tw.chain().tween_callback(func() -> void:
		_active_popups = maxi(0, _active_popups - 1)
		popup_root.queue_free()
	)

	# Hitstop beat: brief dramatic pause at peak impact flash before settling
	await get_tree().create_timer((0.095 if is_crit else 0.065) / anim_speed).timeout
	if count > 0:
		modulate = Color(1.45, 0.60, 0.60, 1.0)
	await get_tree().create_timer(0.16).timeout
	if count > 0:
		modulate = orig_mod
		_play_anim("idle")
	else:
		# The fall itself was started by refresh_badges() when the stack died (_play_death_fall).
		if _death_tween != null and _death_tween.is_valid() and _death_tween.is_running():
			await _death_tween.finished
		refresh_badges()


# --- Wait / Defend -------------------------------------------------------------

var _defend_badge: Node2D = null


static func _shield_points(w: float, h: float) -> PackedVector2Array:
	# Heater shield: flat top, curved sides, pointed bottom.
	var pts := PackedVector2Array()
	pts.append(Vector2(-w, -h))
	pts.append(Vector2(w, -h))
	for i in range(1, 9):
		var t: float = float(i) / 8.0
		pts.append(Vector2(w * (1.0 - t * t), -h + t * h * 2.0))
	for i in range(7, 0, -1):
		var t: float = float(i) / 8.0
		pts.append(Vector2(-w * (1.0 - t * t), -h + t * h * 2.0))
	return pts


static func _make_shield(w: float, h: float) -> Node2D:
	var root := Node2D.new()
	var body := Polygon2D.new()
	body.polygon = _shield_points(w, h)
	body.color = Color(0.20, 0.36, 0.62, 0.92)
	root.add_child(body)
	var rim := Line2D.new()
	var rp := _shield_points(w, h)
	rp.append(rp[0])
	rim.points = rp
	rim.width = maxf(1.5, w * 0.16)
	rim.default_color = Color(0.95, 0.80, 0.38, 1.0)
	rim.joint_mode = Line2D.LINE_JOINT_ROUND
	root.add_child(rim)
	var cross := Line2D.new()
	cross.points = PackedVector2Array([Vector2(0, -h * 0.65), Vector2(0, h * 0.55)])
	cross.width = maxf(1.2, w * 0.14)
	cross.default_color = Color(0.95, 0.80, 0.38, 0.95)
	root.add_child(cross)
	var cross2 := Line2D.new()
	cross2.points = PackedVector2Array([Vector2(-w * 0.55, -h * 0.25), Vector2(w * 0.55, -h * 0.25)])
	cross2.width = cross.width
	cross2.default_color = cross.default_color
	root.add_child(cross2)
	return root


## Small shield next to the unit while it is in defence (until the next round).
func sync_defend_badge() -> void:
	var show_it: bool = defending and count > 0
	if show_it and _defend_badge == null:
		_defend_badge = _make_shield(8.0, 10.0)
		_defend_badge.name = "DefendBadge"
		_defend_badge.z_index = 30
		_defend_badge.position = Vector2(-26.0 if side == 0 else 26.0, -62.0 if _is_full_body else -48.0)
		add_child(_defend_badge)
	if _defend_badge != null:
		_defend_badge.visible = show_it
		_defend_badge.modulate = Color(1.15, 0.94, 0.42, 1.0) if overwatch_ready else Color.WHITE


## Defend: the unit crouches behind a big shield that flashes, then shrinks into the badge.
func animate_defend() -> void:
	var top_y: float = -70.0 if _is_full_body else -56.0
	var shield := _make_shield(22.0, 27.0)
	shield.z_index = 44
	var front: float = 22.0 if side == 0 else -22.0
	shield.position = Vector2(front, top_y + 18.0)
	shield.scale = Vector2(0.2, 0.2)
	shield.modulate = Color(1.6, 1.6, 1.8, 0.0)
	add_child(shield)
	var ring := Line2D.new()
	var rpts := PackedVector2Array()
	for i in range(25):
		var a: float = float(i) / 24.0 * TAU
		rpts.append(Vector2(cos(a) * 26.0, sin(a) * 12.0))
	ring.points = rpts
	ring.width = 3.5 if overwatch_ready else 3.0
	ring.default_color = Color(1.0, 0.84, 0.34, 0.95) if overwatch_ready else Color(0.55, 0.80, 1.0, 0.9)
	ring.z_index = 3
	add_child(ring)

	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_squash", 0.10, 0.14 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shield, "scale", Vector2.ONE, 0.22 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(shield, "modulate", Color(1, 1, 1, 1), 0.18 / anim_speed)
	tw.tween_property(ring, "scale", Vector2(1.9, 1.9), 0.42 / anim_speed).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.42 / anim_speed)
	await tw.finished
	ring.queue_free()
	# Hold the pose a moment, then shrink the shield into the small badge.
	var badge_pos := Vector2(-26.0 if side == 0 else 26.0, -62.0 if _is_full_body else -48.0)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(shield, "position", badge_pos, 0.24 / anim_speed).set_delay(0.14 / anim_speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw2.tween_property(shield, "scale", Vector2(0.37, 0.37), 0.24 / anim_speed).set_delay(0.14 / anim_speed).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw2.tween_property(self, "_squash", 0.0, 0.34 / anim_speed).set_delay(0.10 / anim_speed).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await tw2.finished
	shield.queue_free()
	sync_defend_badge()


## Wait: an hourglass turns over above the unit, which steps back and fades a bit.
func animate_wait() -> void:
	var top_y: float = -104.0 if _is_full_body else -82.0
	var glass := Node2D.new()
	glass.z_index = 44
	glass.position = Vector2(0, top_y)
	glass.scale = Vector2(0.3, 0.3)
	glass.modulate.a = 0.0
	add_child(glass)
	var frame := Line2D.new()
	frame.points = PackedVector2Array([Vector2(-10, -14), Vector2(10, -14), Vector2(2, 0), Vector2(10, 14), Vector2(-10, 14), Vector2(-2, 0), Vector2(-10, -14)])
	frame.width = 2.6
	frame.default_color = Color(0.95, 0.82, 0.45, 1.0)
	frame.joint_mode = Line2D.LINE_JOINT_ROUND
	glass.add_child(frame)
	var sand_top := Polygon2D.new()
	sand_top.polygon = PackedVector2Array([Vector2(-7, -11), Vector2(7, -11), Vector2(1, -1), Vector2(-1, -1)])
	sand_top.color = Color(1.0, 0.84, 0.42, 0.95)
	glass.add_child(sand_top)
	var sand_bot := Polygon2D.new()
	sand_bot.polygon = PackedVector2Array([Vector2(-1, 11), Vector2(1, 11), Vector2(7, 11), Vector2(-7, 11)])
	sand_bot.color = sand_top.color
	glass.add_child(sand_bot)
	var orig_mod: Color = modulate
	var origin_x: float = _visual_root.position.x
	var back: float = -8.0 if side == 0 else 8.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(glass, "scale", Vector2(1.45, 1.45), 0.18 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(glass, "modulate:a", 1.0, 0.14 / anim_speed)
	tw.tween_property(_visual_root, "position:x", origin_x + back, 0.20 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate", orig_mod * Color(0.78, 0.80, 0.92, 1.0), 0.20 / anim_speed)
	await tw.finished
	# Sand runs down, then the glass flips over.
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(sand_top, "scale", Vector2(0.15, 0.15), 0.30 / anim_speed)
	tw2.tween_method(func(v: float) -> void:
		sand_bot.polygon = PackedVector2Array([Vector2(-1.0 * v, 11.0 - 9.0 * v), Vector2(1.0 * v, 11.0 - 9.0 * v), Vector2(7, 11), Vector2(-7, 11)])
	, 0.0, 1.0, 0.30 / anim_speed)
	tw2.chain().tween_property(glass, "rotation", PI, 0.22 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	await tw2.finished
	var tw3 := create_tween().set_parallel(true)
	tw3.tween_property(glass, "position:y", top_y - 22.0, 0.30 / anim_speed)
	tw3.tween_property(glass, "modulate:a", 0.0, 0.30 / anim_speed)
	tw3.tween_property(_visual_root, "position:x", origin_x, 0.26 / anim_speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw3.tween_property(self, "modulate", orig_mod, 0.30 / anim_speed)
	await tw3.finished
	glass.queue_free()


## Triumphant double-hop + golden sparks + celebratory icon when this stack kills an enemy stack!
func animate_victory_cheer() -> void:
	if count <= 0 or _visual_root == null or not is_inside_tree():
		return
	SoundFX.play(self, "kill_cheer", -3.0, 0.06)
	spawn_impact_sparks(Color(1.0, 0.86, 0.32))
	var base_y: float = 0.0 if _is_full_body else -32.0
	var tilt: float = 0.09 if side == 0 else -0.09
	var cheer_lbl: Label = Label.new()
	var icons: Array[String] = ["⚔️!", "🔥!", "👑!"]
	cheer_lbl.text = icons[randi() % icons.size()]
	cheer_lbl.position = Vector2(-18, -110.0 if _is_full_body else -84.0)
	cheer_lbl.z_index = 48
	cheer_lbl.add_theme_font_size_override("font_size", 22)
	cheer_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38))
	cheer_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.0, 0.95))
	cheer_lbl.add_theme_constant_override("outline_size", 5)
	add_child(cheer_lbl)
	var tw_lbl: Tween = create_tween().set_parallel(true)
	tw_lbl.tween_property(cheer_lbl, "position:y", cheer_lbl.position.y - 34.0, 0.72 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_lbl.tween_property(cheer_lbl, "modulate:a", 0.0, 0.28 / anim_speed).set_delay(0.46 / anim_speed)
	tw_lbl.finished.connect(func() -> void:
		if is_instance_valid(cheer_lbl):
			cheer_lbl.queue_free()
	)
	var tw: Tween = create_tween()
	tw.tween_property(_visual_root, "position:y", base_y - 18.0, 0.14 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual_root, "rotation", tilt, 0.14 / anim_speed)
	tw.parallel().tween_property(_visual_root, "modulate", Color(1.25, 1.18, 0.92, 1.0), 0.14 / anim_speed)
	tw.tween_property(_visual_root, "position:y", base_y, 0.12 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "_squash", 0.12, 0.08 / anim_speed)
	tw.tween_property(_visual_root, "position:y", base_y - 10.0, 0.11 / anim_speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual_root, "rotation", -tilt * 0.6, 0.11 / anim_speed)
	tw.parallel().tween_property(self, "_squash", -0.04, 0.09 / anim_speed)
	tw.tween_property(_visual_root, "position:y", base_y, 0.12 / anim_speed).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_visual_root, "rotation", 0.0, 0.12 / anim_speed)
	tw.parallel().tween_property(_visual_root, "modulate", Color.WHITE, 0.16 / anim_speed)
	tw.parallel().tween_property(self, "_squash", 0.0, 0.14 / anim_speed)
