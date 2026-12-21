## Recipes for the ambient soundscape: looping beds (breeze, distant town,
## room tone) and the short one-shots that [code]AmbiencePlayer[/code]
## scatters over them at run time (birds, a clock, cars passing). Used only
## by [code]tools/audio/generate_audio.gd[/code].
##
## Design brief: barely-there. Everything is soft filtered noise or a few
## sine partials, kept in the 300 Hz - 4 kHz band small speakers can play,
## with no hiss on top. The beds are seamless loops (the tail is crossfaded
## into the head, and every slow swell completes a whole number of cycles
## per loop). The variety comes from the run-time scattering, not from
## long files, so the downloads stay tiny.
extends RefCounted

const Synth: GDScript = preload("res://tools/audio/synth.gd")

const RATE: int = Synth.MUSIC_RATE

## Seed for all the noise and random choices, so renders are repeatable.
const AMBIENCE_SEED: int = 20261221

## Seconds of each bed's own tail crossfaded into its head to hide the loop.
const LOOP_CROSSFADE_SECONDS: float = 1.5

## Bed lengths (seconds). Different lengths so layered beds rarely line up.
const BREEZE_SECONDS: float = 17.0
const TOWN_SECONDS: float = 13.0
const ROOM_SECONDS: float = 11.0

static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Renders every ambience file. Returns {file_stem: {"buffer":
## PackedFloat32Array, "loop": bool}}; the generator normalises and saves.
static func build_all() -> Dictionary:
	_rng.seed = AMBIENCE_SEED
	return {
		"amb_breeze": {"buffer": breeze(), "loop": true},
		"amb_town": {"buffer": distant_town(), "loop": true},
		"amb_room": {"buffer": room_tone(), "loop": true},
		"amb_bird_1": {"buffer": bird([2600.0, 3300.0, 2900.0], 0.075), "loop": false},
		"amb_bird_2": {"buffer": bird([3100.0, 2500.0], 0.11), "loop": false},
		"amb_bird_3": {"buffer": bird([2300.0, 2800.0, 3400.0, 3000.0], 0.06), "loop": false},
		"amb_clock_tick": {"buffer": clock_click(1900.0), "loop": false},
		"amb_clock_tock": {"buffer": clock_click(1500.0), "loop": false},
		"amb_car_pass": {"buffer": car_pass(), "loop": false},
	}


# --- Beds ----------------------------------------------------------------------------

## Soft wind in leaves: band-passed noise that swells and settles slowly.
static func breeze() -> PackedFloat32Array:
	var buffer: PackedFloat32Array = _noise_bed(BREEZE_SECONDS, 350.0, 1400.0)
	# Two slow swells (2 and 3 cycles per loop) so the wind "breathes".
	_apply_swell(buffer, [2, 3], [0.35, 0.2])
	return buffer


## A far-off town: a low-mid murmur with an occasional faint knock or
## voice-like hum, all very blurred.
static func distant_town() -> PackedFloat32Array:
	var buffer: PackedFloat32Array = _noise_bed(TOWN_SECONDS, 220.0, 900.0)
	_apply_swell(buffer, [1, 4], [0.15, 0.1])
	const MURMURS: int = 9
	for i: int in MURMURS:
		var at: float = _rng.randf() * TOWN_SECONDS
		var pitch: float = _rng.randf_range(180.0, 320.0)
		# A wordless "hm" far away: a soft pad note with a quick fade.
		Synth.add_pad(buffer, RATE, at, pitch, _rng.randf_range(0.4, 0.8), 0.05, 0.12, 0.25, 12.0, true)
	Synth.apply_reverb(buffer, RATE, 0.4, 0.8, true)
	Synth.remove_dc(buffer)
	return buffer


## The quiet "air" of a room: very soft, warm noise with no features.
static func room_tone() -> PackedFloat32Array:
	var buffer: PackedFloat32Array = _noise_bed(ROOM_SECONDS, 300.0, 1100.0)
	_apply_swell(buffer, [1], [0.08])
	return buffer


# --- One-shots ---------------------------------------------------------------------------

## A small songbird: quick chirps gliding between [param pitches] (Hz),
## each [param syllable] seconds long, with a soft second harmonic.
static func bird(pitches: Array[float], syllable: float) -> PackedFloat32Array:
	const GAP_SHARE: float = 0.45
	var length: float = pitches.size() * syllable * (1.0 + GAP_SHARE) + 0.1
	var buffer: PackedFloat32Array = Synth.make_buffer(length, RATE)
	for i: int in pitches.size():
		var at: float = i * syllable * (1.0 + GAP_SHARE)
		var from_hz: float = pitches[i] * 0.85
		Synth.add_blip(buffer, RATE, at, syllable, from_hz, pitches[i], syllable * 0.6, 0.5, 0.006, syllable * 0.4)
		Synth.add_blip(buffer, RATE, at, syllable * 0.8, from_hz * 2.0, pitches[i] * 2.0, syllable * 0.6, 0.06, 0.006, syllable * 0.25)
	Synth.apply_lowpass(buffer, RATE, 5000.0)
	return buffer


## One soft wooden clock click at [param pitch] Hz (tick and tock differ).
static func clock_click(pitch: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(0.08, RATE)
	Synth.add_blip(buffer, RATE, 0.0, 0.05, pitch, pitch * 0.92, 0.02, 0.5, 0.0005, 0.008)
	Synth.add_noise(buffer, RATE, 0.0, 0.03, 0.3, 3000.0, 1500.0, 0.0005, 0.005, _rng, 800.0)
	Synth.add_blip(buffer, RATE, 0.0, 0.07, pitch * 0.5, pitch * 0.45, 0.03, 0.2, 0.001, 0.015)
	return buffer


## A car passing a little way off: tyre "whoosh" rising then falling, over
## a soft engine note that drops in pitch as it goes by (Doppler).
static func car_pass() -> PackedFloat32Array:
	const LENGTH: float = 2.8
	const HALF: float = LENGTH * 0.5
	var buffer: PackedFloat32Array = Synth.make_buffer(LENGTH, RATE)
	Synth.add_noise(buffer, RATE, 0.0, HALF + 0.2, 0.5, 400.0, 1500.0, HALF, 2.0, _rng, 250.0)
	Synth.add_noise(buffer, RATE, HALF - 0.2, HALF + 0.2, 0.5, 1500.0, 400.0, 0.2, 0.45, _rng, 250.0)
	_add_engine(buffer, LENGTH)
	return buffer


# --- Helpers -------------------------------------------------------------------------------

## A seamless loop of band-passed noise ([param low_hz]..[param high_hz])
## [param seconds] long. Rendered with extra length whose tail is
## crossfaded (equal power) into the head.
static func _noise_bed(seconds: float, low_hz: float, high_hz: float) -> PackedFloat32Array:
	var size: int = int(seconds * RATE)
	var fade: int = int(LOOP_CROSSFADE_SECONDS * RATE)
	var raw: PackedFloat32Array = Synth.make_buffer(seconds + LOOP_CROSSFADE_SECONDS, RATE)
	var low_coefficient: float = 1.0 - exp(-TAU * high_hz / RATE)
	var high_coefficient: float = 1.0 - exp(-TAU * low_hz / RATE)
	var low_a: float = 0.0
	var low_b: float = 0.0
	var high_state: float = 0.0
	for i: int in raw.size():
		low_a += (_rng.randf_range(-1.0, 1.0) - low_a) * low_coefficient
		low_b += (low_a - low_b) * low_coefficient
		high_state += (low_b - high_state) * high_coefficient
		raw[i] = low_b - high_state
	var buffer: PackedFloat32Array = Synth.make_buffer(seconds, RATE)
	for i: int in size:
		buffer[i] = raw[i]
	for i: int in fade:
		var t: float = float(i) / fade
		buffer[i] = raw[i] * sin(t * PI * 0.5) + raw[size + i] * cos(t * PI * 0.5)
	return buffer


## Multiplies the buffer by 1 + sum(depth * sin) with whole numbers of
## [param cycles] per loop, so the swell is continuous across the loop point.
static func _apply_swell(buffer: PackedFloat32Array, cycles: Array[int], depths: Array[float]) -> void:
	var size: int = buffer.size()
	var phases: Array[float] = []
	for c: int in cycles.size():
		phases.append(_rng.randf() * TAU)
	for i: int in size:
		var gain: float = 1.0
		for c: int in cycles.size():
			gain += depths[c] * sin(TAU * cycles[c] * float(i) / size + phases[c])
		buffer[i] *= maxf(gain, 0.0)


## The engine part of [method car_pass]: a buzzy-soft low note with a few
## harmonics (so it is audible on small speakers), louder in the middle.
static func _add_engine(buffer: PackedFloat32Array, length: float) -> void:
	const START_HZ: float = 150.0
	const END_HZ: float = 118.0
	const HARMONICS: Array[float] = [1.0, 0.6, 0.4, 0.25]
	const GAIN: float = 0.06
	var count: int = buffer.size()
	var phase: float = 0.0
	for i: int in count:
		var progress: float = float(i) / count
		# Pitch falls smoothly around the moment of passing (the middle).
		var freq: float = lerpf(START_HZ, END_HZ, smoothstep(0.4, 0.6, progress))
		phase += TAU * freq / RATE
		var value: float = 0.0
		for h: int in HARMONICS.size():
			value += sin(phase * (h + 1)) * HARMONICS[h]
		var envelope: float = pow(sin(PI * progress), 2.0)
		buffer[i] += value * GAIN * envelope
	# Distance smooths the edges.
	Synth.apply_lowpass(buffer, RATE, 2200.0)
