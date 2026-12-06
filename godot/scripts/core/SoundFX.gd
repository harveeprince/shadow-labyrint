class_name SoundFX
extends RefCounted

## Zero-dependency procedural HoMM3-style combat & UI sound effects (AudioStreamWAV in memory).

const SAMPLE_RATE: int = 22050
static var _cache: Dictionary = {}
static var master_volume: float = 0.85


static func set_master_volume(linear_val: float) -> void:
	master_volume = clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(0, master_volume <= 0.01)
	if master_volume > 0.01:
		AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))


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
				var noise: float = (randf() * 2.0 - 1.0) * 0.55
				samples[i] = (sin(TAU * (115.0 - t * 600.0) * t) * 0.5 + noise * 0.4) * env * 0.32
		"melee":
			var n: int = int(SAMPLE_RATE * 0.19)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 22.0)
				var clang: float = sin(TAU * 880.0 * t) * 0.30 + sin(TAU * 1340.0 * t) * 0.22 + sin(TAU * 195.0 * t) * 0.45
				var burst: float = (randf() * 2.0 - 1.0) * exp(-t * 42.0) * 0.45
				samples[i] = (clang + burst) * env * 0.42
		"ranged":
			var n: int = int(SAMPLE_RATE * 0.16)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 24.0)
				var twang: float = sin(TAU * (360.0 + t * 900.0) * t) * 0.35
				var whoosh: float = (randf() * 2.0 - 1.0) * 0.30
				samples[i] = (twang + whoosh) * env * 0.36
		"fireball":
			var n: int = int(SAMPLE_RATE * 0.42)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 7.5)
				var boom: float = sin(TAU * (85.0 * exp(-t * 3.0)) * t) * 0.55
				var roar: float = (randf() * 2.0 - 1.0) * 0.50
				samples[i] = (boom + roar) * env * 0.48
		"lightning":
			var n: int = int(SAMPLE_RATE * 0.28)
			samples.resize(n)
			for i in range(n):
				var t: float = float(i) / float(SAMPLE_RATE)
				var env: float = exp(-t * 14.0)
				var crack: float = (randf() * 2.0 - 1.0) * 0.65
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
	if host == null or not host.is_inside_tree():
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = _get_stream(sfx_name)
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	host.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
