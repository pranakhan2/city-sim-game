## Composes and renders the game's two music tracks as sets of seamlessly
## looping layers. Used only by [code]tools/audio/generate_audio.gd[/code].
##
## How the music stays fresh for a long session without big files: each
## track is a few layers (pad + bass, melody, chimes / percussion) whose
## loop lengths are different numbers of bars (e.g. 8, 13 and 19). They all
## share one tempo and start on a bar line, so they always stay in time,
## but the combination only repeats after the least common multiple of the
## lengths (8 x 13 x 19 bars = about 110 minutes for the town track). The
## AudioManager also starts each layer at a random bar, so every session
## begins somewhere different.
##
## Harmony: the pad cycles C - Am - F - G type chords while melodies and
## chimes only use the C major pentatonic scale (C D E G A), which sits
## comfortably over every one of those chords - so the layers can be
## offset against each other in any way and still sound consonant.
##
## Every layer is rendered into a circular buffer (note tails and reverb
## wrap from the end back to the start), so the loop point is inaudible.
extends RefCounted

const Synth: GDScript = preload("res://tools/audio/synth.gd")

const RATE: int = Synth.MUSIC_RATE

## Seeds for the generative parts, fixed so every render is identical.
const TOWN_SEED: int = 7311
const GAMES_SEED: int = 5120

## C major pentatonic as MIDI notes across the melody ranges.
const TOWN_MELODY_SCALE: Array[int] = [67, 69, 72, 74, 76, 79, 81, 84, 86, 88]
const TOWN_CHIME_SCALE: Array[int] = [84, 86, 88, 91, 93]
const GAMES_MELODY_SCALE: Array[int] = [72, 74, 76, 79, 81, 84, 86, 88]

## Chords: bass note, then pad voices (MIDI). Two bars each in both tracks.
const TOWN_CHORDS: Array[Dictionary] = [
	{"bass": 36, "pad": [55, 60, 62, 64]},  # C add9
	{"bass": 45, "pad": [55, 57, 60, 64]},  # A minor 7
	{"bass": 41, "pad": [53, 57, 60, 64]},  # F major 7
	{"bass": 43, "pad": [55, 59, 62, 64]},  # G6
]
const GAMES_CHORDS: Array[Dictionary] = [
	{"bass": 48, "pad": [60, 64, 67]},  # C
	{"bass": 45, "pad": [57, 60, 64]},  # A minor
	{"bass": 41, "pad": [57, 60, 65]},  # F
	{"bass": 43, "pad": [55, 59, 62]},  # G
]
const BARS_PER_CHORD: int = 2

## Loop lengths in bars. Chosen to share no common factors (see header).
const TOWN_PAD_BARS: int = 8
const TOWN_MELODY_BARS: int = 13
const TOWN_CHIME_BARS: int = 19
const GAMES_PAD_BARS: int = 8
const GAMES_MELODY_BARS: int = 11
const GAMES_PERC_BARS: int = 4

## Gentle rhythm cells for the town melody (beat offsets within a bar).
## Empty cells are rests, so the melody breathes.
const TOWN_RHYTHMS: Array = [
	[0.0, 1.5, 2.0], [0.0, 2.0], [0.5, 1.0, 3.0], [], [0.0, 3.0],
	[0.0, 1.0, 2.0, 3.5], [1.0, 2.5], [],
]


## Renders the calm town / home track. Returns {layer_name: buffer}.
static func compose_town(bpm: float, beats_per_bar: int) -> Dictionary:
	var beat: float = 60.0 / bpm
	var bar: float = beat * beats_per_bar
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = TOWN_SEED
	return {
		"town_pad": _town_pad(bar),
		"town_melody": _town_melody(beat, bar, rng),
		"town_chimes": _town_chimes(beat, bar, beats_per_bar, rng),
	}


## Renders the livelier mini-game track. Returns {layer_name: buffer}.
static func compose_games(bpm: float, beats_per_bar: int) -> Dictionary:
	var beat: float = 60.0 / bpm
	var bar: float = beat * beats_per_bar
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GAMES_SEED
	return {
		"games_pad": _games_pad(beat, bar),
		"games_melody": _games_melody(beat, bar, rng),
		"games_perc": _games_perc(beat, bar, rng),
	}


# --- Town ----------------------------------------------------------------------------

## Slow pad chords with a soft sine-ish bass note at each chord change.
static func _town_pad(bar: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * TOWN_PAD_BARS, RATE)
	var chord_length: float = bar * BARS_PER_CHORD
	for i: int in TOWN_PAD_BARS / BARS_PER_CHORD:
		var chord: Dictionary = TOWN_CHORDS[i % TOWN_CHORDS.size()]
		var start: float = i * chord_length
		# Each chord swells in and overlaps the next one by its release.
		for note: int in chord["pad"]:
			Synth.add_pad(buffer, RATE, start, Synth.midi_to_hz(note), chord_length + 1.6, 0.16, 1.6, 2.2, 6.0, true)
		Synth.add_pluck(buffer, RATE, start, Synth.midi_to_hz(chord["bass"]), chord_length, 0.45, 2.2, 0.15, true)
	Synth.apply_lowpass(buffer, RATE, 2400.0, true)
	Synth.apply_reverb(buffer, RATE, 0.35, 0.8, true)
	Synth.remove_dc(buffer)
	return buffer


## Sparse kalimba-like plucks wandering over the pentatonic scale.
static func _town_melody(beat: float, bar: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * TOWN_MELODY_BARS, RATE)
	var degree: int = 2
	for bar_index: int in TOWN_MELODY_BARS:
		var rhythm: Array = TOWN_RHYTHMS[rng.randi() % TOWN_RHYTHMS.size()]
		for offset: float in rhythm:
			degree = _wander(degree, TOWN_MELODY_SCALE.size(), rng)
			var at: float = bar_index * bar + offset * beat
			var velocity: float = rng.randf_range(0.55, 1.0)
			var freq: float = Synth.midi_to_hz(TOWN_MELODY_SCALE[degree])
			Synth.add_pluck(buffer, RATE, at, freq, 2.6, 0.4 * velocity, 0.75, 0.45, true)
			# Now and then a quiet echo an octave down, a beat later.
			if rng.randf() < 0.2:
				Synth.add_pluck(buffer, RATE, at + beat, freq * 0.5, 2.2, 0.18 * velocity, 0.7, 0.3, true)
	Synth.apply_reverb(buffer, RATE, 0.4, 0.75, true)
	Synth.remove_dc(buffer)
	return buffer


## Occasional high bells, far apart, with plenty of reverb.
static func _town_chimes(beat: float, bar: float, beats_per_bar: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * TOWN_CHIME_BARS, RATE)
	for bar_index: int in TOWN_CHIME_BARS:
		if rng.randf() > 0.45:
			continue
		var at: float = bar_index * bar + rng.randi_range(0, beats_per_bar - 1) * beat
		var note: int = TOWN_CHIME_SCALE[rng.randi() % TOWN_CHIME_SCALE.size()]
		Synth.add_bell(buffer, RATE, at, Synth.midi_to_hz(note), 3.5, 0.3, 0.9, true)
		if rng.randf() < 0.35:
			var second: int = TOWN_CHIME_SCALE[rng.randi() % TOWN_CHIME_SCALE.size()]
			Synth.add_bell(buffer, RATE, at + beat * 0.5, Synth.midi_to_hz(second), 3.0, 0.2, 0.8, true)
	Synth.apply_reverb(buffer, RATE, 0.55, 0.9, true)
	Synth.remove_dc(buffer)
	return buffer


# --- Mini-games ---------------------------------------------------------------------

## Soft chord stabs on a bouncy pattern over a quiet sustained pad, with a
## root-fifth bass.
static func _games_pad(beat: float, bar: float) -> PackedFloat32Array:
	const STAB_BEATS: Array[float] = [0.0, 1.5, 2.5]
	const BASS_BEATS: Array[float] = [0.0, 2.0]
	const FIFTH_SEMITONES: int = 7
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * GAMES_PAD_BARS, RATE)
	for bar_index: int in GAMES_PAD_BARS:
		var chord: Dictionary = GAMES_CHORDS[(bar_index / BARS_PER_CHORD) % GAMES_CHORDS.size()]
		var bar_start: float = bar_index * bar
		if bar_index % BARS_PER_CHORD == 0:
			for note: int in chord["pad"]:
				Synth.add_pad(buffer, RATE, bar_start, Synth.midi_to_hz(note), bar * BARS_PER_CHORD + 0.8, 0.07, 0.6, 1.0, 5.0, true)
		for stab: float in STAB_BEATS:
			for note: int in chord["pad"]:
				Synth.add_pluck(buffer, RATE, bar_start + stab * beat, Synth.midi_to_hz(note), 0.7, 0.16, 0.22, 0.4, true)
		for i: int in BASS_BEATS.size():
			var bass_note: int = int(chord["bass"]) + (FIFTH_SEMITONES if i == 1 else 0)
			Synth.add_pluck(buffer, RATE, bar_start + BASS_BEATS[i] * beat, Synth.midi_to_hz(bass_note), beat * 2.0, 0.42, 0.35, 0.25, true)
	Synth.apply_lowpass(buffer, RATE, 3200.0, true)
	Synth.apply_reverb(buffer, RATE, 0.22, 0.55, true)
	Synth.remove_dc(buffer)
	return buffer


## A playful eighth-note melody; denser than the town's but still with gaps.
static func _games_melody(beat: float, bar: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	const SLOTS_PER_BAR: int = 8
	const NOTE_CHANCE: float = 0.42
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * GAMES_MELODY_BARS, RATE)
	var slot: float = bar / SLOTS_PER_BAR
	var degree: int = 2
	for bar_index: int in GAMES_MELODY_BARS:
		# Every fourth bar rests a little more, giving phrases a shape.
		var chance: float = NOTE_CHANCE * (0.5 if bar_index % 4 == 3 else 1.0)
		for s: int in SLOTS_PER_BAR:
			# Downbeats are likelier than off-beats.
			var weight: float = 1.4 if s % 2 == 0 else 0.7
			if rng.randf() > chance * weight:
				continue
			degree = _wander(degree, GAMES_MELODY_SCALE.size(), rng)
			var velocity: float = rng.randf_range(0.6, 1.0) * (1.0 if s % 2 == 0 else 0.8)
			Synth.add_pluck(buffer, RATE, bar_index * bar + s * slot, Synth.midi_to_hz(GAMES_MELODY_SCALE[degree]), 1.0, 0.36 * velocity, 0.3, 0.55, true)
	Synth.apply_reverb(buffer, RATE, 0.28, 0.5, true)
	Synth.remove_dc(buffer)
	return buffer


## Light percussion: a soft thump on 1 and 3, shaker on the off-beats, a
## woodblock now and then and a little fill in the last bar.
static func _games_perc(beat: float, bar: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(bar * GAMES_PERC_BARS, RATE)
	var eighth: float = beat / 2.0
	for bar_index: int in GAMES_PERC_BARS:
		var bar_start: float = bar_index * bar
		for kick_beat: float in [0.0, 2.0]:
			Synth.add_blip(buffer, RATE, bar_start + kick_beat * beat, 0.3, 120.0, 55.0, 0.08, 0.55, 0.002, 0.09, true)
		var last_bar: bool = bar_index == GAMES_PERC_BARS - 1
		var shaker_steps: int = 16 if last_bar else 8
		var step: float = bar / shaker_steps
		var steps_per_eighth: int = int(round(eighth / step))
		for s: int in shaker_steps:
			# Accent the off-beat eighths ("and"s); everything else is a ghost note.
			var off_beat: bool = (s / steps_per_eighth) % 2 == 1 and s % steps_per_eighth == 0
			var gain: float = (0.2 if off_beat else 0.09) * rng.randf_range(0.8, 1.1)
			Synth.add_noise(buffer, RATE, bar_start + s * step, 0.06, gain, 5000.0, 3800.0, 0.004, 0.015, rng, 2000.0, true)
		if bar_index % 2 == 1:
			Synth.add_blip(buffer, RATE, bar_start + 3.5 * beat, 0.08, 1150.0, 1050.0, 0.04, 0.3, 0.001, 0.016, true)
	Synth.apply_reverb(buffer, RATE, 0.15, 0.35, true)
	Synth.remove_dc(buffer)
	return buffer


# --- Helpers ------------------------------------------------------------------------

## One step of a gentle random walk over scale degrees: mostly steps of one,
## sometimes a small leap or a repeat, always inside the scale's range.
static func _wander(degree: int, scale_size: int, rng: RandomNumberGenerator) -> int:
	const STEPS: Array[int] = [-2, -1, -1, 0, 1, 1, 2]
	var next: int = degree + STEPS[rng.randi() % STEPS.size()]
	# Bounce off the ends instead of sticking to them.
	if next < 0 or next >= scale_size:
		next = degree - signi(next - degree)
	return clampi(next, 0, scale_size - 1)
