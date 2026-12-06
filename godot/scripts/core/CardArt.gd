class_name CardArt
extends RefCounted

## Generates crisp HoMM3/Arcanum-style medieval framed spell icons (96x96 ImageTexture)
## with unique recognizable silhouettes per spell + school glow, until custom PNGs are added.

static var _cache: Dictionary = {}


static func get_spell_emblem(school: String, spell_id: String = "") -> ImageTexture:
	var key: String = "spell_" + school + "_" + spell_id
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var c_outer: Color
	var c_inner: Color
	var c_accent: Color
	var c_rim: Color = Color(0.78, 0.60, 0.24, 1.0)
	match school:
		"fire":
			c_outer = Color(0.24, 0.04, 0.02, 1.0)
			c_inner = Color(0.76, 0.22, 0.04, 1.0)
			c_accent = Color(1.0, 0.84, 0.28, 1.0)
		"water":
			c_outer = Color(0.03, 0.10, 0.24, 1.0)
			c_inner = Color(0.08, 0.42, 0.72, 1.0)
			c_accent = Color(0.68, 0.96, 1.0, 1.0)
		"air":
			c_outer = Color(0.10, 0.08, 0.26, 1.0)
			c_inner = Color(0.30, 0.34, 0.76, 1.0)
			c_accent = Color(0.92, 0.96, 1.0, 1.0)
		"earth":
			c_outer = Color(0.09, 0.14, 0.06, 1.0)
			c_inner = Color(0.32, 0.40, 0.16, 1.0)
			c_accent = Color(0.96, 0.84, 0.42, 1.0)
		_:
			c_outer = Color(0.18, 0.10, 0.26, 1.0)
			c_inner = Color(0.50, 0.32, 0.70, 1.0)
			c_accent = Color(1.0, 0.92, 0.72, 1.0)

	var shape: String = _shape_for_spell(spell_id, school)
	var tex: ImageTexture = _build_framed_icon(88, c_outer, c_inner, c_accent, c_rim, shape)
	_cache[key] = tex
	return tex


static func _shape_for_spell(spell_id: String, school: String) -> String:
	match spell_id:
		"fireball", "inferno", "meteor_shower", "armageddon": return "orb"
		"lightning_bolt", "chain_lightning", "thunder_storm": return "bolt"
		"ice_bolt", "magic_arrow", "precision": return "arrow"
		"frost_ring", "death_ripple", "implosion": return "ring"
		"cure", "mass_cure", "resurrection", "prayer": return "cross"
		"shield", "fire_shield", "stone_skin", "mass_stone_skin": return "shield"
		"haste", "mass_haste": return "wing"
		"slow", "mass_slow": return "hourglass"
		"bloodlust", "slayer", "weakness": return "sword"
		"curse": return "skull"
		"blind": return "eye"
		"fortune": return "clover"
		"summon_earth": return "fist"
		_: return school


static func get_artifact_emblem(art_id: String) -> ImageTexture:
	var key: String = "art_" + art_id
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var c_out: Color = Color(0.18, 0.11, 0.04, 1.0)
	var c_in: Color = Color(0.62, 0.42, 0.14, 1.0)
	var c_acc: Color = Color(1.0, 0.92, 0.56, 1.0)
	var shape: String = "shield"
	if art_id.contains("luck") or art_id.contains("duel"):
		c_out = Color(0.06, 0.16, 0.08, 1.0); c_in = Color(0.18, 0.52, 0.24, 1.0); c_acc = Color(0.76, 1.0, 0.62, 1.0); shape = "clover"
	elif art_id.contains("mage") or art_id.contains("arch") or art_id.contains("magic"):
		c_out = Color(0.10, 0.08, 0.24, 1.0); c_in = Color(0.32, 0.26, 0.72, 1.0); c_acc = Color(0.84, 0.92, 1.0, 1.0); shape = "orb"
	elif art_id.contains("hell") or art_id.contains("inferno") or art_id.contains("war") or art_id.contains("blood"):
		c_out = Color(0.24, 0.05, 0.03, 1.0); c_in = Color(0.72, 0.20, 0.06, 1.0); c_acc = Color(1.0, 0.84, 0.32, 1.0); shape = "sword"
	elif art_id.contains("speed") or art_id.contains("wind"):
		c_out = Color(0.06, 0.14, 0.22, 1.0); c_in = Color(0.20, 0.48, 0.74, 1.0); c_acc = Color(0.86, 0.98, 1.0, 1.0); shape = "wing"
	elif art_id.contains("titan") or art_id.contains("iron") or art_id.contains("guardian"):
		shape = "shield"
	var tex: ImageTexture = _build_framed_icon(76, c_out, c_in, c_acc, Color(0.92, 0.76, 0.32, 1.0), shape)
	_cache[key] = tex
	return tex


static func get_talent_emblem(talent_id: String) -> ImageTexture:
	var key: String = "tal_" + talent_id
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var c_out: Color = Color(0.08, 0.12, 0.22, 1.0)
	var c_in: Color = Color(0.24, 0.44, 0.68, 1.0)
	var c_acc: Color = Color(0.96, 0.92, 0.62, 1.0)
	var shape: String = "cross"
	match talent_id:
		"offense":
			c_out = Color(0.24, 0.06, 0.04, 1.0); c_in = Color(0.70, 0.20, 0.10, 1.0); shape = "sword"
		"armorer":
			c_out = Color(0.14, 0.14, 0.16, 1.0); c_in = Color(0.42, 0.46, 0.54, 1.0); shape = "shield"
		"archery":
			c_out = Color(0.06, 0.16, 0.12, 1.0); c_in = Color(0.18, 0.52, 0.38, 1.0); shape = "arrow"
		"sorcery":
			c_out = Color(0.14, 0.06, 0.24, 1.0); c_in = Color(0.46, 0.20, 0.74, 1.0); shape = "bolt"
		"resistance":
			c_out = Color(0.06, 0.12, 0.24, 1.0); c_in = Color(0.18, 0.42, 0.76, 1.0); shape = "ring"
		"luck":
			c_out = Color(0.06, 0.18, 0.08, 1.0); c_in = Color(0.20, 0.58, 0.24, 1.0); shape = "clover"
		"intelligence":
			c_out = Color(0.05, 0.12, 0.24, 1.0); c_in = Color(0.16, 0.48, 0.78, 1.0); shape = "orb"
		"tactics", "logistics":
			c_out = Color(0.18, 0.12, 0.04, 1.0); c_in = Color(0.58, 0.40, 0.12, 1.0); shape = "wing"
		_:
			shape = "cross"
	var tex: ImageTexture = _build_framed_icon(76, c_out, c_in, c_acc, Color(0.82, 0.68, 0.34, 1.0), shape)
	_cache[key] = tex
	return tex


static func _build_framed_icon(sz: int, c_outer: Color, c_inner: Color, c_accent: Color, c_rim: Color, shape: String) -> ImageTexture:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var edge_d: int = mini(mini(x, y), mini(sz - 1 - x, sz - 1 - y))
			if edge_d <= 2:
				img.set_pixel(x, y, c_rim)
				continue
			if edge_d == 3:
				img.set_pixel(x, y, Color(0.08, 0.06, 0.04, 1.0))
				continue

			var nx: float = (float(x) + 0.5 - half) / (half - 4.0)
			var ny: float = (float(y) + 0.5 - half) / (half - 4.0)
			var r: float = sqrt(nx * nx + ny * ny)
			var col: Color = c_inner.lerp(c_outer, clampf(r * 0.95, 0.0, 1.0))

			var hit: bool = false
			var core: bool = false
			match shape:
				"orb":
					hit = r < 0.52 or (nx < 0.0 and absf(ny + nx * 0.35) < (0.48 + nx * 0.35) and nx > -0.78)
					core = r < 0.28
				"bolt":
					hit = (ny < 0.05 and absf(nx - (-0.18 - ny * 0.55)) < 0.17 and ny > -0.78) or (ny >= -0.05 and absf(nx - (0.14 - ny * 0.55)) < 0.17 and ny < 0.78)
					core = hit and absf(nx) < 0.22
				"arrow":
					var d_diag: float = absf(nx + ny)
					hit = (d_diag < 0.14 and absf(nx) < 0.62) or (nx > 0.15 and ny < -0.15 and (nx - ny) > 0.55 and absf(nx) < 0.72 and absf(ny) < 0.72)
					core = d_diag < 0.06 and absf(nx) < 0.55
				"ring":
					hit = (r > 0.34 and r < 0.66)
					core = (r > 0.44 and r < 0.56)
				"cross":
					hit = (absf(nx) < 0.19 and absf(ny) < 0.66) or (absf(ny) < 0.19 and absf(nx) < 0.66)
					core = (absf(nx) < 0.09 and absf(ny) < 0.55) or (absf(ny) < 0.09 and absf(nx) < 0.55)
				"shield":
					hit = absf(nx) < (0.58 - maxf(0.0, ny) * 0.52) and ny > -0.60 and ny < 0.68
					core = absf(nx) < (0.36 - maxf(0.0, ny) * 0.36) and ny > -0.42 and ny < 0.44
				"wing":
					hit = (ny > -0.45 and ny < 0.45 and nx > -0.68 and nx < 0.68 and (ny + nx * 0.45) < 0.38 and (ny - nx * 0.25) > -0.32)
					core = hit and ny < 0.08
				"hourglass":
					hit = (absf(nx) < absf(ny) * 0.85 + 0.08 and absf(ny) < 0.66)
					core = hit and absf(ny) > 0.25
				"sword":
					hit = (absf(nx) < 0.12 and ny > -0.72 and ny < 0.52) or (absf(ny - 0.26) < 0.10 and absf(nx) < 0.42)
					core = absf(nx) < 0.05 and ny > -0.64 and ny < 0.22
				"skull":
					hit = (r < 0.48 and ny < 0.25) or (absf(nx) < 0.28 and ny >= 0.15 and ny < 0.56)
					if (Vector2(nx + 0.18, ny + 0.04).length() < 0.12) or (Vector2(nx - 0.18, ny + 0.04).length() < 0.12):
						hit = false
					core = hit and ny < -0.10
				"eye":
					hit = absf(ny) < (0.44 * (1.0 - nx * nx * 1.3)) and absf(nx) < 0.76
					core = r < 0.22
				"clover":
					var c1: float = Vector2(nx - 0.24, ny - 0.22).length()
					var c2: float = Vector2(nx + 0.24, ny - 0.22).length()
					var c3: float = Vector2(nx - 0.24, ny + 0.22).length()
					var c4: float = Vector2(nx + 0.24, ny + 0.22).length()
					hit = minf(minf(c1, c2), minf(c3, c4)) < 0.28
					core = r < 0.20
				_:
					hit = (absf(nx) < 0.44 and absf(ny) < 0.44)
					core = r < 0.22

			if core:
				col = Color(1.0, 0.99, 0.90, 1.0)
			elif hit:
				col = col.lerp(c_accent, 0.82)

			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
