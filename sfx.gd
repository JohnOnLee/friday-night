extends RefCounted
## The small sounds are made here in code at start-up. Gunshots and footsteps are files in `sounds/`,
## built by `tools/bake_sounds.py`.

const RATE := 44100


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


## A gunshot: a noise tail, a low punch that drops in pitch, and a sharp first snap.
static func shot(length: float, thump: float, crack: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var low := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * crack
		phase += TAU * lerpf(thump * 2.4, thump * 0.6, minf(1.0, t / 0.07)) / RATE
		var body := low * exp(-t * 7.0 / length) * 1.3
		var punch := sin(phase) * exp(-t * 30.0) * 1.1
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 900.0) * 0.9
		out[i] = tanh((body + punch + snap) * 1.5) * 0.85
	return _wav(out)


## Decaying tones on top of each other: hit ticks, the kill chime, a steel plate.
static func tones(freqs: Array, length: float, decay: float, click := 0.0) -> AudioStreamWAV:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for j in freqs.size():
			s += sin(TAU * float(freqs[j]) * t) * exp(-t * decay * (1.0 + j * 0.35)) / (1.0 + j * 0.6)
		s += rng.randf_range(-1.0, 1.0) * exp(-t * 700.0) * click
		out[i] = tanh(s * 0.9) * 0.8
	return _wav(out)


## A dull thump of filtered noise: a round landing in a body.
static func thud(length: float, tone: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.12
		out[i] = tanh((low * 3.0 + sin(TAU * tone * t) * 0.8) * exp(-t * 9.0 / length) * 1.6) * 0.8
	return _wav(out)


## A blade through the air: a breath of noise that rises and falls.
static func swish() -> AudioStreamWAV:
	var n := int(0.16 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / n
		var noise := rng.randf_range(-1.0, 1.0)
		mid += (noise - mid) * lerpf(0.15, 0.5, sin(t * PI))
		low += (mid - low) * 0.1
		out[i] = (mid - low) * sin(t * PI) * sin(t * PI) * 1.6
	return _wav(out)


## Air rushing past: two seconds of soft noise that loops without a seam.
static func wind() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var low := 0.0
	var lower := 0.0
	for i in n:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.06
		lower += (low - lower) * 0.2
		out[i] = lower * 5.0 * (0.8 + 0.2 * sin(TAU * float(i) / n * 3.0))
	var seam := RATE / 4
	for i in seam:  # the end fades into the start
		var t := float(i) / seam
		out[n - seam + i] = out[n - seam + i] * (1.0 - t) + out[i] * t
	var wav := _wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav


## The sea on a beach: four seconds of surf that swells and falls back, looping.
static func surf() -> AudioStreamWAV:
	var n := RATE * 4
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / n
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.03
		mid += (noise - mid) * 0.25
		var swell := pow(0.5 - 0.5 * cos(TAU * t), 2.0)  # one wave in and out over the loop
		out[i] = (low * 3.0 + (mid - low) * 0.5 * swell) * (0.25 + 0.75 * swell)
	var wav := _wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav


## Night insects: thin chirps in a steady rhythm, looping.
static func crickets() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var chirp := fmod(t, 0.5)  # four chirps of three pulses each
		var pulse := fmod(chirp, 0.045)
		var on := float(chirp < 0.135) * exp(-pulse * 90.0)
		out[i] = (sin(TAU * 4300.0 * t) * 0.6 + sin(TAU * 4720.0 * t) * 0.4) * on * 0.5
	var wav := _wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav


## A heartbeat: two soft thumps, then quiet, looping.
static func heart() -> AudioStreamWAV:
	var n := int(RATE * 0.9)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var a := sin(TAU * 52.0 * t) * exp(-t * 26.0)
		var t2 := maxf(t - 0.26, 0.0)
		var b := sin(TAU * 46.0 * t2) * exp(-t2 * 30.0) * float(t > 0.26) * 0.7
		out[i] = (a + b) * 0.9
	var wav := _wav(out)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	return wav


## Recorded takes of one sound from `sounds/` (name_1.wav, name_2.wav, ...) as a single stream that
## picks a take each time it plays; null when there are none, so the caller can fall back.
static func recorded(name: String) -> AudioStream:
	var pick := AudioStreamRandomizer.new()
	pick.random_pitch = 1.03
	var n := 1
	while FileAccess.file_exists("res://sounds/%s_%d.wav" % [name, n]):
		var take := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://sounds/%s_%d.wav" % [name, n]))
		if take != null:
			pick.add_stream(-1, take)
		n += 1
	return pick if pick.streams_count > 0 else null


## One file from `sounds/`, or null when it is not there.
static func single(name: String) -> AudioStream:
	var path := "res://sounds/%s.wav" % name
	return AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null


static var _steps := {}


## The footfalls on one of Ground.SURFACES, at a "walk" or a "run". Everyone shares the same ones.
static func steps(surface: String, pace: String) -> AudioStream:
	var name := "step_%s_%s" % [surface, pace]
	if not _steps.has(name):
		_steps[name] = recorded(name)
	return _steps[name]


## "Muffled" is for what is heard through a wall. The limiter lets many shots at once be loud
## without breaking up.
static func setup_buses() -> void:
	if AudioServer.get_bus_index("Muffled") >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Muffled")
	AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, -3.0)
	var wall := AudioEffectLowPassFilter.new()
	wall.cutoff_hz = 750.0
	wall.resonance = 0.3
	AudioServer.add_bus_effect(i, wall)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limiter)
