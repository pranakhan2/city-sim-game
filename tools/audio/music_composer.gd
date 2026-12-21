## Renders the music's instruments: one short sample per instrument (a pad
## note, a kalimba pluck, a bass pluck, a bell, soft percussion). The music
## itself is not a file: [code]MusicDeck[/code] composes it while the game
## runs, playing these samples at the pitches and times the track's recipe
## in [code]data/audio.json[/code] ("music") asks for. Used only by
## [code]tools/audio/generate_audio.gd[/code].
##
## Why a live sequencer instead of long looping music files: on the web
## build every sound is a plain Web Audio buffer (Godot's "Sample"
## playback), and there long loops proved fragile - measured in the real
## browser build, a loop started part-way through its file restarts from
## that same point (so only the tail repeats), and every restart waits for
## the browser's main thread, leaving a gap. Short one-shot notes have no
## loops at all, never repeat (the melody, bells and voicings are chosen at
## random as it plays), use far less memory in the browser and download in
## a few hundred kilobytes.
##
## Voicing for small speakers: phone and laptop speakers reproduce little
## below ~300 Hz, so the samples carry a few overtones (soft plucks and
## bells rather than pure sines) and the recipes keep the harmony in the
## middle register. Each sample has its reverb tail baked in.
extends RefCounted

const Synth: GDScript = preload("res://tools/audio/synth.gd")

const RATE: int = Synth.MUSIC_RATE

## Seconds of reverb tail added after each sample's note.
const TAIL_SECONDS: float = 1.2

## The pitch each sample is rendered at (MIDI); data/audio.json repeats
## these as each sample's "note", so MusicDeck can re-pitch it.
const PAD_LOW_NOTE: int = 60
const PAD_HIGH_NOTE: int = 69
const PLUCK_NOTE: int = 72
const BASS_NOTE: int = 48
const STAB_NOTE: int = 60
const BELL_NOTE: int = 84

## Pad lengths: the town's chords last 2 bars at 70 bpm (6.9 s); the
## samples are long enough for that even when pitched up 5 semitones.
const TOWN_PAD_SECONDS: float = 9.6
const GAMES_PAD_SECONDS: float = 6.4


## Every instrument sample: {file_stem: PackedFloat32Array}.
static func build_all() -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7311
	return {
		"music_pad_town_low": pad(PAD_LOW_NOTE, TOWN_PAD_SECONDS, 1.6, 2.4),
		"music_pad_town_high": pad(PAD_HIGH_NOTE, TOWN_PAD_SECONDS, 1.6, 2.4),
		"music_pad_games": pad(PAD_LOW_NOTE, GAMES_PAD_SECONDS, 0.6, 1.2),
		"music_pluck": pluck(PLUCK_NOTE, 2.6, 0.85, 0.6, 0.4),
		"music_pluck_short": pluck(PLUCK_NOTE, 1.0, 0.3, 0.55, 0.28),
		"music_stab": pluck(STAB_NOTE, 0.7, 0.22, 0.45, 0.2),
		"music_bass": pluck(BASS_NOTE, 4.0, 1.6, 0.9, 0.15),
		"music_bass_short": pluck(BASS_NOTE, 1.3, 0.35, 0.9, 0.12),
		"music_bell": bell(),
		"music_kick": kick(),
		"music_shaker": shaker(rng),
		"music_block": woodblock(),
	}


## A sustained pad note (two detuned soft oscillators) at MIDI [param note].
static func pad(note: int, seconds: float, attack: float, release: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(seconds + TAIL_SECONDS, RATE)
	Synth.add_pad(buffer, RATE, 0.0, Synth.midi_to_hz(note), seconds, 0.5, attack, release, 6.0)
	Synth.apply_lowpass(buffer, RATE, 3600.0)
	Synth.apply_reverb(buffer, RATE, 0.35, 0.8)
	return buffer


## A kalimba / soft marimba pluck with a few overtones ([param brightness]).
static func pluck(note: int, seconds: float, decay: float, brightness: float, reverb_wet: float) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(seconds + TAIL_SECONDS, RATE)
	Synth.add_pluck(buffer, RATE, 0.0, Synth.midi_to_hz(note), seconds, 0.6, decay, brightness)
	Synth.apply_reverb(buffer, RATE, reverb_wet, 0.7)
	return buffer


## A struck bell with a quiet pluck an octave below for body.
static func bell() -> PackedFloat32Array:
	const LENGTH: float = 3.2
	var buffer: PackedFloat32Array = Synth.make_buffer(LENGTH, RATE)
	Synth.add_bell(buffer, RATE, 0.0, Synth.midi_to_hz(BELL_NOTE), LENGTH - 0.4, 0.5, 0.8)
	Synth.add_pluck(buffer, RATE, 0.0, Synth.midi_to_hz(BELL_NOTE - 12), 1.6, 0.15, 0.5, 0.6)
	Synth.apply_reverb(buffer, RATE, 0.35, 0.7)
	return buffer


## A soft thump with a little "tok" on top so it reads on small speakers.
static func kick() -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(0.4, RATE)
	Synth.add_blip(buffer, RATE, 0.0, 0.3, 120.0, 55.0, 0.08, 0.45, 0.002, 0.09)
	Synth.add_blip(buffer, RATE, 0.0, 0.06, 520.0, 380.0, 0.03, 0.22, 0.001, 0.015)
	return buffer


## A short shaker grain (soft high-passed noise).
static func shaker(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(0.09, RATE)
	Synth.add_noise(buffer, RATE, 0.0, 0.06, 0.5, 5000.0, 3800.0, 0.004, 0.015, rng, 2000.0)
	return buffer


## A small woodblock knock.
static func woodblock() -> PackedFloat32Array:
	var buffer: PackedFloat32Array = Synth.make_buffer(0.1, RATE)
	Synth.add_blip(buffer, RATE, 0.0, 0.08, 1150.0, 1050.0, 0.04, 0.5, 0.001, 0.016)
	return buffer
