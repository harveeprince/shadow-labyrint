class_name GfxSettings
extends RefCounted

## Graphics quality for weak phones. Two levels:
##  - "high": every map effect (fog, light rays, many particles), board redrawn every frame.
##  - "low" (default on phones): half the particles, no light rays or wisps, fewer fog bands,
##    the pulsing board highlight is redrawn ~20 times a second instead of every frame.
## Saved to user://gfx.cfg.

const CFG_PATH: String = "user://gfx.cfg"

static var _loaded: bool = false
static var _low: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_low = OS.has_feature("mobile")
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		_low = str(cfg.get_value("gfx", "quality", "low" if _low else "high")) == "low"


static func is_low() -> bool:
	_load()
	return _low


static func set_low(val: bool) -> void:
	_load()
	_low = val
	var cfg := ConfigFile.new()
	cfg.set_value("gfx", "quality", "low" if val else "high")
	cfg.save(CFG_PATH)


static func toggle() -> bool:
	set_low(not is_low())
	return is_low()


## Scales a particle amount for the current quality (never below `min_amount`).
static func amount(base: int, min_amount: int = 2) -> int:
	if not is_low():
		return base
	return maxi(min_amount, int(round(base * 0.5)))


static func label() -> String:
	return Loc.tr_pair(
		"Графіка: економ (для слабких телефонів)",
		"Graphics: Eco (for older phones)"
	) if is_low() else Loc.tr_pair("Графіка: висока", "Graphics: High")
