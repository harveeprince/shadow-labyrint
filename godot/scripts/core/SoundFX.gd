class_name SoundFX
extends RefCounted

## Zero-dependency procedural HoMM3/Arcanum-style combat SFX + seamless dark-fantasy ambient music loop.
## Supports independent SFX & Music volume sliders persisted to user://audio.cfg.

const SAMPLE_RATE: int = 22050
const AUDIO_CFG_PATH: String = "user://audio.cfg"

static var _cache: Dictionary = {}
static var _loaded_cfg: bool = false
static var master_volume: float = 0.85 # SFX volume (kept name for full compatibility)
static var music_volume: float = 0.45  # Ambient music volume
static var _music_player: AudioStreamPlayer = null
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
	if music_volume <= 0.01:
		_music_player.volume_db = -80.0
		if _music_player.playing:
			_music_player.stream_paused = true
	else:
		_music_player.volume_db = linear_to_db(music_volume) - 10.0
		_music_player.stream_paused = false
		if not _music_player.playing:
			_music_player.play()


static func pause_ambient_music() -> void:
	if _music_player != null and is_instance_valid(_music_player):
		_music_player.stream_paused = true


static func ensure_ambient_music(host: Node) -> void:
	load_settings()
	if DisplayServer.get_name() == "headless":
		return
	if host == null or not host.is_inside_tree():
		return
	var root_node: Window = host.get_tree().root
	if _music_player != null and is_instance_valid(_music_player):
		_apply_music_volume()
		return
	var existing: AudioStreamPlayer = root_node.get_node_or_null("FatehexAmbientMusic") as AudioStreamPlayer
	if existing != null:
		_music_player = existing
		_apply_music_volume()
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = "FatehexAmbientMusic"
	p.stream = _get_ambient_music_stream()
	_music_player = p
	# The root is still busy adding the first scene's children while MainMenu._ready runs,
	# so a direct add_child fails and play() errors out (no menu music). Defer it and
	# start playback once the player is actually in the tree.
	p.tree_entered.connect(func() -> void: _apply_music_volume(), CONNECT_ONE_SHOT)
	root_node.add_child.call_deferred(p)


static func _get_ambient_music_stream() -> AudioStreamWAV:
	if _cache.has("__ambient_music__"):
		return _cache["__ambient_music__"] as AudioStreamWAV
	# 12-second seamless D-minor HoMM3/Arcanum-inspired dark-fantasy drone + harp/lute arpeggio
	var dur: float = 12.0
	var n: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(n)
	# D-minor atmospheric arpeggio frequencies (16 steps of 0.75s)
	var notes: Array[float] = [
		146.83, 220.00, 293.66, 349.23,
		293.66, 220.00, 261.63, 329.63,
		174.61, 220.00, 261.63, 349.23,
		196.00, 293.66, 261.63, 220.00
	]
	var step_sec: float = dur / float(notes.size())
	for i in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		# Soft warm cello/pad drone in D2 + A2 (slow breathing LFO)
		var lfo: float = 0.78 + 0.22 * sin(TAU * (t / dur) * 2.0)
		var drone: float = (
			sin(TAU * 73.42 * t) * 0.24
			+ sin(TAU * 110.00 * t) * 0.16
			+ sin(TAU * 146.83 * t) * 0.10
		) * lfo

		# Gentle plucked lute/harp arpeggio
		var step_idx: int = mini(notes.size() - 1, int(t / step_sec))
		var local_t: float = t - float(step_idx) * step_sec
		var f: float = notes[step_idx]
		var pluck_env: float = minf(1.0, local_t * 32.0) * exp(-local_t * 3.4)
		var harp: float = (sin(TAU * f * t) * 0.65 + sin(TAU * f * 2.0 * t) * 0.22 + sin(TAU * f * 3.0 * t) * 0.08) * pluck_env * 0.22

		# Seamless edge crossfade window (first/last 0.15s) to prevent loop click
		var edge: float = 1.0
		if t < 0.15:
			edge = t / 0.15
		elif t > dur - 0.15:
			edge = (dur - t) / 0.15
		samples[i] = clampf((drone + harp) * edge * 0.55, -0.95, 0.95)

	var wav: AudioStreamWAV = _make_wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	_cache["__ambient_music__"] = wav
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
			var n: int = int(SAMPLE_RATE * 0.065)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 55.0)
				var noise: float = (_rng().randf() * 2.0 - 1.0) * 0.55
				samples[i] = (sin(TAU * (115.0 - t * 600.0) * t) * 0.5 + noise * 0.4) * env * 0.32
		"melee":
			var n: int = int(SAMPLE_RATE * 0.19)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 22.0)
				var clang: float = sin(TAU * 880.0 * t) * 0.30 + sin(TAU * 1340.0 * t) * 0.22 + sin(TAU * 195.0 * t) * 0.45
				var burst: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 42.0) * 0.45
				samples[i] = (clang + burst) * env * 0.42
		"ranged":
			var n: int = int(SAMPLE_RATE * 0.16)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 24.0)
				var twang: float = sin(TAU * (360.0 + t * 900.0) * t) * 0.35
				var whoosh: float = (_rng().randf() * 2.0 - 1.0) * 0.30
				samples[i] = (twang + whoosh) * env * 0.36
		"death":
			var n: int = int(SAMPLE_RATE * 0.36)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 8.5)
				var fall: float = sin(TAU * (180.0 * exp(-t * 3.8)) * t) * 0.55
				var thud: float = (_rng().randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.45
				samples[i] = (fall + thud) * env * 0.44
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
