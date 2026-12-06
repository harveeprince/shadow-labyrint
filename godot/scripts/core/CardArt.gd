class_name CardArt
extends RefCounted

## Generates crisp HoMM3/Arcanum-style medieval medallion emblems (96x96 ImageTexture)
## for Spells (by magic school), Artifact Sets, and Talents so Draft cards are never empty!

static var _cache: Dictionary = {}


static func get_spell_emblem(school: String) -> ImageTexture:
	var key: String = "spell_" + school
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var c_outer: Color
	var c_inner: Color
	var c_rim: Color = Color(0.88, 0.70, 0.30, 1.0)
	match school:
		"fire":
			c_outer = Color(0.45, 0.08, 0.04, 1.0)
			c_inner = Color(1.0, 0.56, 0.14, 1.0)
		"water":
			c_outer = Color(0.05, 0.22, 0.45, 1.0)
			c_inner = Color(0.36, 0.88, 1.0, 1.0)
		"air":
			c_outer = Color(0.18, 0.14, 0.42, 1.0)
			c_inner = Color(0.74, 0.86, 1.0, 1.0)
		"earth":
			c_outer = Color(0.14, 0.28, 0.10, 1.0)
			c_inner = Color(0.76, 0.68, 0.28, 1.0)
		_:
			c_outer = Color(0.24, 0.16, 0.36, 1.0)
			c_inner = Color(0.88, 0.72, 1.0, 1.0)

	var tex: ImageTexture = _build_medallion(84, c_outer, c_inner, c_rim, school)
	_cache[key] = tex
	return tex


static func get_artifact_emblem(art_id: String) -> ImageTexture:
	var key: String = "art_" + art_id
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var tex: ImageTexture = _build_medallion(84, Color(0.28, 0.18, 0.08, 1.0), Color(0.96, 0.78, 0.28, 1.0), Color(0.95, 0.82, 0.40, 1.0), "diamond")
	_cache[key] = tex
	return tex


static func get_talent_emblem(talent_id: String) -> ImageTexture:
	var key: String = "tal_" + talent_id
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var tex: ImageTexture = _build_medallion(84, Color(0.14, 0.18, 0.28, 1.0), Color(0.55, 0.82, 1.0, 1.0), Color(0.82, 0.68, 0.34, 1.0), "star")
	_cache[key] = tex
	return tex


static func _build_medallion(sz: int, c_outer: Color, c_inner: Color, c_rim: Color, glyph: String) -> ImageTexture:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	var rad: float = half - 3.0
	for y in range(sz):
		for x in range(sz):
			var dx: float = float(x) + 0.5 - half
			var dy: float = float(y) + 0.5 - half
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > rad:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif dist > rad - 3.5:
				img.set_pixel(x, y, c_rim)
			else:
				var t: float = clampf(dist / (rad - 3.5), 0.0, 1.0)
				var col: Color = c_inner.lerp(c_outer, t * t)
				# Subtle decorative rune glyph in center
				var nx: float = dx / rad
				var ny: float = dy / rad
				var highlight: bool = false
				if glyph == "fire":
					highlight = (absf(nx) < (0.38 - ny * 0.35) and ny > -0.45 and ny < 0.45)
				elif glyph == "water":
					highlight = (absf(nx) < 0.28 * (0.6 + ny) and ny > -0.45 and ny < 0.42)
				elif glyph == "air":
					highlight = (absf(ny + nx * 0.6) < 0.12 and absf(nx) < 0.42) or (absf(ny - 0.18) < 0.08 and absf(nx) < 0.35)
				elif glyph == "earth" or glyph == "diamond":
					highlight = (absf(nx) + absf(ny) < 0.48) and (absf(nx) + absf(ny) > 0.28)
				elif glyph == "star":
					highlight = (absf(nx) < 0.10 and absf(ny) < 0.48) or (absf(ny) < 0.10 and absf(nx) < 0.48)
				if highlight:
					col = col.lerp(Color(1.0, 0.96, 0.82, 1.0), 0.55)
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
