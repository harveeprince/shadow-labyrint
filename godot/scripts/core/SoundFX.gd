class_name SoundFX
extends RefCounted

## Zero-dependency procedural HoMM3/Arcanum-style combat SFX + seamless dark-fantasy ambient music loop.
## Supports independent SFX & Music volume sliders persisted to user://audio.cfg.

const SAMPLE_RATE: int = 22050
const AUDIO_CFG_PATH: String = "user://audio.cfg"

static var _cache: Dictionary = {}
static var _loaded_cfg: bool = false
static var master_volume: float = 0.90 # SFX volume (kept name for full compatibility)
static var music_volume: float = 0.60  # Ambient music volume
static var _music_player: AudioStreamPlayer = null
static var _current_music_theme: String = ""
## Own RNG for sound synthesis/pitch jitter, so audio never consumes the global
## generator that BattleController seeds for deterministic battles (report N5).
static var fx_rng: RandomNumberGenerator = null


static func _rng() -> RandomNumberGenerator:
	if fx_rng == null:
		fx_rng = RandomNumberGenerator.new()
		fx_rng.randomize()
	return fx_rng


static func load_settings() -> void:
	if _loaded_cfg:
		return
	_loaded_cfg = true
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(AUDIO_CFG_PATH) == OK:
		master_volume = clampf(float(cfg.get_value("audio", "sfx", 0.85)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music", 0.45)), 0.0, 1.0)


static func _save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "sfx", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.save(AUDIO_CFG_PATH)


static func set_master_volume(linear_val: float) -> void:
	load_settings()
	master_volume = clampf(linear_val, 0.0, 1.0)
	_save_settings()


static func set_music_volume(linear_val: float) -> void:
	load_settings()
	music_volume = clampf(linear_val, 0.0, 1.0)
	_save_settings()
	_apply_music_volume()


static func _apply_music_volume() -> void:
	if _music_player == null or not is_instance_valid(_music_player):
		return
	if not _music_player.is_inside_tree():
		return
	if music_volume <= 0.01:
		_music_player.volume_db = -80.0
		if _music_player.playing:
			_music_player.stream_paused = true
	else:
		_music_player.volume_db = linear_to_db(music_volume) - 3.0
		_music_player.stream_paused = false
		if not _music_player.playing:
			_music_player.play()


static func pause_ambient_music() -> void:
	if _music_player != null and is_instance_valid(_music_player):
		_music_player.stream_paused = true


static func ensure_ambient_music(host: Node, theme_id: String = "menu") -> void:
	play_music_theme(host, theme_id)


static func play_music_theme(host: Node, theme_id: String = "menu") -> void:
	load_settings()
	if DisplayServer.get_name() == "headless":
		return
	if host == null or not host.is_inside_tree():
		return
	var target_theme: String = theme_id if theme_id != "" else "menu"
	var root_node: Window = host.get_tree().root
	if _music_player == null or not is_instance_valid(_music_player):
		var existing: AudioStreamPlayer = root_node.get_node_or_null("FatehexAmbientMusic") as AudioStreamPlayer
		if existing != null:
			_music_player = existing
		else:
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.name = "FatehexAmbientMusic"
			p.stream = _get_music_theme_stream(target_theme)
			_music_player = p
			_current_music_theme = target_theme
			p.tree_entered.connect(func() -> void: _apply_music_volume(), CONNECT_ONE_SHOT)
			root_node.add_child.call_deferred(p)
			return
	if _current_music_theme != target_theme:
		_current_music_theme = target_theme
		if _music_player.is_inside_tree() and _music_player.playing:
			_music_player.stop()
		_music_player.stream = _get_music_theme_stream(target_theme)
		if _music_player.is_inside_tree() and music_volume > 0.01:
			_music_player.play()
	_apply_music_volume()


## Per-arena musical theme definitions (10 distinct battle arenas + menu).
## Each entry configures chord roots/fifths/thirds, melody notes, drum beat pattern, and timbre weights.
static func _theme_spec(theme_id: String) -> Dictionary:
	match theme_id:
		"ruins": # E minor — mystical ancient stone ruins
			return {
				"roots": [82.41, 65.41, 73.42, 61.74],
				"fifths": [123.47, 98.00, 110.00, 92.50],
				"thirds": [196.00, 164.81, 174.61, 146.83],
				"melody": [329.63, 392.00, 493.88, 392.00, 523.25, 493.88, 392.00, 329.63,
						   261.63, 329.63, 392.00, 329.63, 440.00, 392.00, 329.63, 293.66],
				"beats": [0.0, 2.0], "drum_f": 58.0, "harp_w": 0.34, "brass_w": 0.08, "bell_w": 0.14
			}
		"pass": # C minor — heavy mountain fortress march
			return {
				"roots": [65.41, 51.91, 58.27, 49.00],
				"fifths": [98.00, 77.78, 87.31, 73.42],
				"thirds": [155.56, 130.81, 146.83, 123.47],
				"melody": [261.63, 311.13, 392.00, 392.00, 415.30, 392.00, 349.23, 311.13,
						   233.08, 293.66, 349.23, 311.13, 293.66, 261.63, 246.94, 261.63],
				"beats": [0.0, 0.5, 1.0, 2.0, 2.5, 3.0], "drum_f": 70.0, "harp_w": 0.22, "brass_w": 0.28, "bell_w": 0.0
			}
		"plains": # G Dorian — brisk heroic cavalry charge
			return {
				"roots": [98.00, 87.31, 65.41, 73.42],
				"fifths": [146.83, 130.81, 98.00, 110.00],
				"thirds": [233.08, 220.00, 164.81, 174.61],
				"melody": [392.00, 440.00, 466.16, 587.33, 523.25, 466.16, 440.00, 392.00,
						   349.23, 392.00, 440.00, 523.25, 466.16, 440.00, 392.00, 349.23],
				"beats": [0.0, 0.75, 1.0, 1.75, 2.0, 2.75, 3.0, 3.5], "drum_f": 76.0, "harp_w": 0.34, "brass_w": 0.16, "bell_w": 0.0
			}
		"altar": # F# Phrygian — shimmering arcane crystal ritual
			return {
				"roots": [92.50, 98.00, 82.41, 73.42],
				"fifths": [138.59, 146.83, 123.47, 110.00],
				"thirds": [220.00, 246.94, 196.00, 185.00],
				"melody": [369.99, 392.00, 440.00, 554.37, 493.88, 440.00, 392.00, 369.99,
						   329.63, 369.99, 440.00, 493.88, 554.37, 493.88, 440.00, 369.99],
				"beats": [0.0, 1.5, 3.0], "drum_f": 54.0, "harp_w": 0.18, "brass_w": 0.06, "bell_w": 0.30
			}
		"swamp": # B minor — eerie dark bog drone & hollow percussion
			return {
				"roots": [61.74, 55.00, 65.41, 58.27],
				"fifths": [92.50, 82.41, 98.00, 87.31],
				"thirds": [146.83, 130.81, 155.56, 138.59],
				"melody": [246.94, 293.66, 277.18, 246.94, 329.63, 293.66, 246.94, 220.00,
						   261.63, 246.94, 220.00, 196.00, 220.00, 246.94, 277.18, 246.94],
				"beats": [0.0, 1.75, 3.25], "drum_f": 50.0, "harp_w": 0.26, "brass_w": 0.14, "bell_w": 0.12
			}
		"canyon": # D Phrygian — tense desert/canyon ambush
			return {
				"roots": [73.42, 77.78, 65.41, 73.42],
				"fifths": [110.00, 116.54, 98.00, 110.00],
				"thirds": [174.61, 196.00, 155.56, 174.61],
				"melody": [293.66, 311.13, 349.23, 440.00, 466.16, 440.00, 349.23, 311.13,
						   293.66, 349.23, 392.00, 440.00, 392.00, 349.23, 311.13, 293.66],
				"beats": [0.0, 0.5, 1.25, 2.0, 2.5, 3.25], "drum_f": 72.0, "harp_w": 0.36, "brass_w": 0.14, "bell_w": 0.0
			}
		"bramble": # A minor — cursed thorny woods pulse
			return {
				"roots": [55.00, 65.41, 73.42, 61.74],
				"fifths": [82.41, 98.00, 110.00, 92.50],
				"thirds": [130.81, 164.81, 174.61, 146.83],
				"melody": [440.00, 392.00, 349.23, 329.63, 349.23, 440.00, 493.88, 440.00,
						   392.00, 349.23, 329.63, 293.66, 329.63, 349.23, 392.00, 329.63],
				"beats": [0.0, 1.0, 2.0, 2.75, 3.5], "drum_f": 62.0, "harp_w": 0.32, "brass_w": 0.12, "bell_w": 0.08
			}
		"river": # D Dorian — flowing bright harp & water shimmer
			return {
				"roots": [73.42, 82.41, 87.31, 65.41],
				"fifths": [110.00, 123.47, 130.81, 98.00],
				"thirds": [174.61, 196.00, 220.00, 164.81],
				"melody": [293.66, 349.23, 440.00, 493.88, 523.25, 493.88, 440.00, 392.00,
						   349.23, 440.00, 493.88, 587.33, 523.25, 493.88, 440.00, 349.23],
				"beats": [0.0, 1.5, 2.0, 3.5], "drum_f": 66.0, "harp_w": 0.36, "brass_w": 0.04, "bell_w": 0.18
			}
		"chasm": # C# minor — abyssal doom horns & heavy drums
			return {
				"roots": [69.30, 61.74, 55.00, 51.91],
				"fifths": [103.83, 92.50, 82.41, 77.78],
				"thirds": [164.81, 146.83, 130.81, 123.47],
				"melody": [277.18, 329.63, 293.66, 277.18, 246.94, 277.18, 311.13, 277.18,
						   220.00, 246.94, 277.18, 246.94, 207.65, 220.00, 246.94, 207.65],
				"beats": [0.0, 0.75, 1.5, 2.0, 2.75, 3.5], "drum_f": 52.0, "harp_w": 0.16, "brass_w": 0.34, "bell_w": 0.06
			}
		"forest": # A Dorian — enchanting elven woodland harp
			return {
				"roots": [55.00, 73.42, 65.41, 82.41],
				"fifths": [82.41, 110.00, 98.00, 123.47],
				"thirds": [130.81, 174.61, 164.81, 196.00],
				"melody": [329.63, 392.00, 440.00, 523.25, 587.33, 523.25, 440.00, 392.00,
						   440.00, 493.88, 523.25, 659.25, 587.33, 523.25, 493.88, 440.00],
				"beats": [0.0, 2.0, 3.0], "drum_f": 60.0, "harp_w": 0.36, "brass_w": 0.04, "bell_w": 0.20
			}
		_: # "menu" — D minor noble dark-fantasy HoMM3 theme
			return {
				"roots": [73.42, 58.27, 65.41, 55.00],
				"fifths": [110.00, 87.31, 98.00, 82.41],
				"thirds": [174.61, 146.83, 164.81, 130.81],
				"melody": [293.66, 349.23, 440.00, 349.23, 523.25, 440.00, 349.23, 329.63,
						   233.08, 293.66, 349.23, 293.66, 440.00, 349.23, 293.66, 261.63],
				"beats": [0.0, 1.0, 1.5, 2.0, 3.0], "drum_f": 64.0, "harp_w": 0.30, "brass_w": 0.14, "bell_w": 0.06
			}


static func _get_music_theme_stream(theme_id: String) -> AudioStreamWAV:
	var cache_key: String = "__music__" + theme_id
	if _cache.has(cache_key):
		return _cache[cache_key] as AudioStreamWAV
	var spec: Dictionary = _theme_spec(theme_id)
	var bar_roots: Array = spec["roots"] as Array
	var bar_fifths: Array = spec["fifths"] as Array
	var bar_thirds: Array = spec["thirds"] as Array
	var notes: Array = spec["melody"] as Array
	var beats: Array = spec["beats"] as Array
	var drum_f: float = float(spec["drum_f"])
	var harp_w: float = float(spec["harp_w"])
	var brass_w: float = float(spec["brass_w"])
	var bell_w: float = float(spec["bell_w"])

	var dur: float = 16.0
	var n: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	var step_sec: float = dur / float(notes.size())
	for i in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var bar: int = mini(3, int(t / 4.0))
		var bar_t: float = fmod(t, 4.0)
		var chord_env: float = minf(1.0, bar_t * 3.0) * (0.85 + 0.15 * sin(TAU * t * 0.25))
		var r_f: float = float(bar_roots[bar])
		var f5: float = float(bar_fifths[bar])
		var f3: float = float(bar_thirds[bar])
		var strings: float = (
			sin(TAU * r_f * t) * 0.28
			+ sin(TAU * r_f * 2.0 * t) * 0.13
			+ sin(TAU * f5 * t) * 0.19
			+ sin(TAU * f3 * t) * 0.13
		) * chord_env
		var brass: float = 0.0
		if brass_w > 0.01:
			var b_env: float = minf(1.0, bar_t * 1.8) * exp(-bar_t * 0.35)
			brass = (sin(TAU * r_f * 2.0 * t) * 0.55 + sin(TAU * f5 * 2.0 * t) * 0.30 + sin(TAU * r_f * 4.0 * t) * 0.15) * b_env * brass_w

		var drum: float = 0.0
		for beat_v in beats:
			var dt: float = bar_t - float(beat_v)
			if dt >= 0.0 and dt < 0.22:
				var accent: float = 0.28 if float(beat_v) == 0.0 else 0.18
				drum += sin(TAU * (drum_f * exp(-dt * 9.0)) * dt) * exp(-dt * 14.0) * accent

		var step_idx: int = mini(notes.size() - 1, int(t / step_sec))
		var local_t: float = t - float(step_idx) * step_sec
		var f: float = float(notes[step_idx])
		var pluck_env: float = minf(1.0, local_t * 45.0) * exp(-local_t * 3.6)
		var harp: float = (sin(TAU * f * t) * 0.62 + sin(TAU * f * 2.0 * t) * 0.24 + sin(TAU * f * 3.0 * t) * 0.10) * pluck_env * harp_w
		var bell: float = 0.0
		if bell_w > 0.01:
			var bell_env: float = minf(1.0, local_t * 60.0) * exp(-local_t * 2.2)
			bell = (sin(TAU * f * 2.0 * t) * 0.60 + sin(TAU * f * 4.0 * t) * 0.25) * bell_env * bell_w

		var edge: float = 1.0
		if t < 0.18:
			edge = t / 0.18
		elif t > dur - 0.18:
			edge = (dur - t) / 0.18
		samples[i] = clampf((strings + brass + drum + harp + bell) * edge * 0.72, -0.95, 0.95)

	var wav: AudioStreamWAV = _make_wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	# Keep loop_end strictly inside the sample buffer so Android cubic resampler never reads past EOF (SIGSEGV).
	wav.loop_end = maxi(1, n - 4)
	_cache[cache_key] = wav
	return wav


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


static func _get_stream(sfx_name: String) -> AudioStreamWAV:
	if _cache.has(sfx_name):
		return _cache[sfx_name] as AudioStreamWAV

	var samples: PackedFloat32Array = PackedFloat32Array()
	match sfx_name:
		"click":
			var n: int = int(SAMPLE_RATE * 0.045)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 85.0)
				samples[i] = sin(TAU * 520.0 * t) * env * 0.30
		"step":
			var n: int = int(SAMPLE_RATE * 0.075)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 48.0)
				var noise: float = (_rng().randf() * 2.0 - 1.0) * 0.62
				samples[i] = clampf((sin(TAU * (120.0 - t * 550.0) * t) * 0.58 + noise * 0.42) * env * 0.62, -0.95, 0.95)
		"wing":
			var n: int = int(SAMPLE_RATE * 0.15)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = sin(PI * clampf(t / 0.15, 0.0, 1.0))
				var whoosh: float = (_rng().randf() * 2.0 - 1.0) * 0.45 + sin(TAU * (140.0 + t * 220.0) * t) * 0.35
				samples[i] = clampf(whoosh * env * 0.48, -0.95, 0.95)
		"melee":
			var n: int = int(SAMPLE_RATE * 0.22)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 19.0)
				var clang: float = sin(TAU * 920.0 * t) * 0.32 + sin(TAU * 1410.0 * t) * 0.24 + sin(TAU * 165.0 * t) * 0.58
				var burst: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 36.0) * 0.52
				samples[i] = clampf((clang + burst) * env * 0.72, -0.95, 0.95)
		"ranged":
			var n: int = int(SAMPLE_RATE * 0.18)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 21.0)
				var twang: float = sin(TAU * (340.0 + t * 1050.0) * t) * 0.42
				var whoosh: float = (_rng().randf() * 2.0 - 1.0) * 0.36
				samples[i] = clampf((twang + whoosh) * env * 0.65, -0.95, 0.95)
		"death":
			var n: int = int(SAMPLE_RATE * 0.40)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 7.8)
				var fall: float = sin(TAU * (175.0 * exp(-t * 3.8)) * t) * 0.62
				var thud: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 16.0) * 0.48
				samples[i] = clampf((fall + thud) * env * 0.74, -0.95, 0.95)
		"defend_shield":
			var n: int = int(SAMPLE_RATE * 0.20)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 18.0)
				var metal: float = sin(TAU * 420.0 * t) * 0.45 + sin(TAU * 630.0 * t) * 0.30 + sin(TAU * 180.0 * t) * 0.40
				samples[i] = clampf(metal * env * 0.65, -0.95, 0.95)
		"round_horn":
			var n: int = int(SAMPLE_RATE * 0.56)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = minf(1.0, t * 12.0) * exp(-t * 3.8)
				var horn: float = sin(TAU * 146.83 * t) * 0.48 + sin(TAU * 220.0 * t) * 0.30 + sin(TAU * 293.66 * t) * 0.18
				samples[i] = clampf(horn * env * 0.62, -0.95, 0.95)
		"kill_cheer":
			var n: int = int(SAMPLE_RATE * 0.34)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var f: float = 440.0 if t < 0.11 else 587.33
				var lt: float = t if t < 0.11 else (t - 0.11)
				var env: float = minf(1.0, lt * 50.0) * exp(-lt * 10.5)
				var tone: float = sin(TAU * f * t) * 0.48 + sin(TAU * f * 1.5 * t) * 0.26 + sin(TAU * f * 2.0 * t) * 0.14
				samples[i] = clampf(tone * env * 0.62, -0.95, 0.95)
		"fireball":
			var n: int = int(SAMPLE_RATE * 0.42)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 7.5)
				var boom: float = sin(TAU * (85.0 * exp(-t * 3.0)) * t) * 0.55
				var roar: float = (_rng().randf() * 2.0 - 1.0) * 0.50
				samples[i] = (boom + roar) * env * 0.48
		"lightning":
			var n: int = int(SAMPLE_RATE * 0.28)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 14.0)
				var crack: float = (_rng().randf() * 2.0 - 1.0) * 0.65
				var buzz: float = sin(TAU * (1400.0 - t * 2800.0) * t) * 0.35
				samples[i] = (crack + buzz) * env * 0.42
		"buff":
			var n: int = int(SAMPLE_RATE * 0.34)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 6.5) * minf(1.0, t * 40.0)
				var chord: float = sin(TAU * 440.0 * t) * 0.30 + sin(TAU * 554.37 * t) * 0.25 + sin(TAU * 659.25 * t) * 0.25
				samples[i] = chord * env * 0.38
		"victory":
			var n: int = int(SAMPLE_RATE * 0.60)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var freq: float = 392.0 if t < 0.15 else (493.88 if t < 0.30 else 587.33)
				var env: float = exp(-fmod(t, 0.15) * 8.0) if t < 0.30 else exp(-(t - 0.30) * 4.5)
				samples[i] = (sin(TAU * freq * t) * 0.5 + sin(TAU * freq * 1.5 * t) * 0.25) * env * 0.36
		"dragon_breath":
			var n: int = int(SAMPLE_RATE * 0.46)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = minf(1.0, t * 22.0) * exp(-t * 5.2)
				var roar: float = sin(TAU * (110.0 - t * 48.0) * t) * 0.48 + sin(TAU * (220.0 - t * 80.0) * t) * 0.22
				var hiss: float = (_rng().randf() * 2.0 - 1.0) * 0.55
				samples[i] = (roar + hiss) * env * 0.46
		"cleave_heavy":
			var n: int = int(SAMPLE_RATE * 0.28)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 14.0)
				var sweep: float = sin(TAU * (145.0 - t * 220.0) * t) * 0.55 + sin(TAU * 620.0 * t) * exp(-t * 28.0) * 0.28
				var crunch: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 26.0) * 0.48
				samples[i] = (sweep + crunch) * env * 0.48
		"knockback_slam":
			var n: int = int(SAMPLE_RATE * 0.26)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 16.0)
				var thump: float = sin(TAU * (92.0 * exp(-t * 5.0)) * t) * 0.70
				var grit: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 32.0) * 0.45
				samples[i] = (thump + grit) * env * 0.52
		"overwatch_arm":
			var n: int = int(SAMPLE_RATE * 0.22)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 16.0)
				var ring: float = sin(TAU * 780.0 * t) * 0.35 + sin(TAU * 1170.0 * t) * 0.25 + sin(TAU * 390.0 * t) * 0.25
				samples[i] = ring * env * 0.38
		"overwatch_strike":
			var n: int = int(SAMPLE_RATE * 0.18)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 24.0)
				var clang: float = sin(TAU * 1050.0 * t) * 0.34 + sin(TAU * 240.0 * t) * 0.42
				var burst: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 45.0) * 0.42
				samples[i] = (clang + burst) * env * 0.44
		"colossus_ambush":
			var n: int = int(SAMPLE_RATE * 0.72)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = minf(1.0, t * 8.0) * exp(-t * 2.8)
				var horn: float = sin(TAU * 98.0 * t) * 0.48 + sin(TAU * 146.83 * t) * 0.32 + sin(TAU * 196.0 * t) * 0.16
				samples[i] = horn * env * 0.46
		"crit":
			var n: int = int(SAMPLE_RATE * 0.24)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 15.0)
				var punch: float = sin(TAU * (160.0 - t * 320.0) * t) * 0.50 + sin(TAU * 1240.0 * t) * exp(-t * 22.0) * 0.32
				var snap: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 36.0) * 0.42
				samples[i] = (punch + snap) * env * 0.48
		"level_up":
			var n: int = int(SAMPLE_RATE * 0.52)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var f: float = 523.25 if t < 0.12 else (659.25 if t < 0.24 else 783.99)
				var env: float = exp(-fmod(t, 0.12) * 9.0) if t < 0.24 else exp(-(t - 0.24) * 5.0)
				samples[i] = (sin(TAU * f * t) * 0.45 + sin(TAU * f * 2.0 * t) * 0.22) * env * 0.36
		"xp_tick":
			var n: int = int(SAMPLE_RATE * 0.03)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				samples[i] = sin(TAU * 740.0 * t) * exp(-t * 110.0) * 0.22
		_:
			var n: int = int(SAMPLE_RATE * 0.08)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				samples[i] = sin(TAU * 300.0 * t) * exp(-t * 30.0) * 0.25

	var wav: AudioStreamWAV = _make_wav(samples)
	_cache[sfx_name] = wav
	return wav


static func play(host: Node, sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.06) -> void:
	load_settings()
	if master_volume <= 0.01:
		return
	if host == null or not host.is_inside_tree():
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = _get_stream(sfx_name)
	p.volume_db = volume_db + linear_to_db(master_volume)
	p.pitch_scale = 1.0 + _rng().randf_range(-pitch_jitter, pitch_jitter)
	host.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Subtle Android/iOS tactile pulse on heavy hits, crits, and spells (no-op on desktop/headless).
static func haptic(duration_ms: int = 24) -> void:
	if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		Input.vibrate_handheld(duration_ms)
