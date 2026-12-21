## The recipe for every sound effect: how each one is layered from the
## [code]synth.gd[/code] voices. Used only by [code]tools/audio/generate_audio.gd[/code].
##
## Design brief: soft, warm and cohesive - gentle pops, plucks, chimes and
## soft clicks, all pitched in C major pentatonic (the key of the music) so
## overlapping effects never clash. Nothing square-wave or "beepy"; every
## voice is sine-based or low-passed noise.
##
## To change a sound: edit its function, re-run the generator, listen.
## To add one: write a function, list it in [method build_all], and add its
## id to [code]data/audio.json[/code].
extends RefCounted

const Synth: GDScript = preload("res://tools/audio/synth.gd")

## Seed for the noise generator, so renders are identical every run.
const NOISE_SEED: int = 20261219

## Handy MIDI note numbers (C4 = middle C).
const C3: int = 48
const F3: int = 53
const G3: int = 55
const A3: int = 57
const C4: int = 60
const E4: int = 64
const F4: int = 65
const G4: int = 67
const A4: int = 69
const C5: int = 72
const D5: int = 74
const E5: int = 76
const G5: int = 79
const A5: int = 81
const C6: int = 84
const D6: int = 86
const E6: int = 88
const G6: int = 91

const RATE: int = Synth.SFX_RATE

static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Renders every effect. Returns {file_stem: PackedFloat32Array} (raw
## levels) - the generator then normalises, fades and saves each one.
static func build_all() -> Dictionary:
	_rng.seed = NOISE_SEED
	return {
		"ui_tap": ui_tap(),
		"ui_back": ui_back(),
		"panel_open": panel_open(),
		"purchase": purchase(),
		"purchase_failed": purchase_failed(),
		"place_building": place_building(),
		"bulldoze": bulldoze(),
		"level_up": level_up(),
		"coins": coins(),
		"star_earned": star_earned(),
		"round_start": round_start(),
		"round_end": round_end(),
		"swap": swap(),
		"match_pop": match_pop(),
		"invalid_move": invalid_move(),
		"card_flip": card_flip(),
		"pair_matched": pair_matched(),
		"mismatch": mismatch(),
		"merge": merge(),
		"item_spawn": item_spawn(),
		"order_delivered": order_delivered(),
		"order_expired": order_expired(),
		"sort_correct": sort_correct(),
		"sort_wrong": sort_wrong(),
		"piece_pickup": piece_pickup(),
		"piece_placed": piece_placed(),
		"line_clear": line_clear(),
		"board_cleared": board_cleared(),
		"timer_tick": timer_tick(),
		"need_restored": need_restored(),
		"member_selected": member_selected(),
	}


# --- Interface ---------------------------------------------------------------------

## A soft wooden "tok": a quick downward sine glide over a rounder body.
static func ui_tap() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.11, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.07, 1100.0, 700.0, 0.02, 0.6, 0.001, 0.016)
	Synth.add_blip(b, RATE, 0.0, 0.11, 540.0, 500.0, 0.03, 0.5, 0.002, 0.025)
	return b


## Like the tap but lower and falling: "going back".
static func ui_back() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.14, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.1, 760.0, 470.0, 0.06, 0.6, 0.001, 0.028)
	Synth.add_blip(b, RATE, 0.0, 0.14, 380.0, 330.0, 0.08, 0.45, 0.002, 0.04)
	return b


## A soft "fwip": low-passed noise opening up, with a quiet pluck on top.
static func panel_open() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.32, RATE)
	Synth.add_noise(b, RATE, 0.0, 0.26, 0.5, 350.0, 2200.0, 0.11, 0.08, _rng)
	Synth.add_pluck(b, RATE, 0.07, Synth.midi_to_hz(G5), 0.25, 0.25, 0.08, 0.3)
	return b


## Two quick bell notes rising a sixth: a gentle "ka-ching".
static func purchase() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.6, RATE)
	Synth.add_bell(b, RATE, 0.0, Synth.midi_to_hz(E5), 0.5, 0.45, 0.12)
	Synth.add_bell(b, RATE, 0.075, Synth.midi_to_hz(C6), 0.52, 0.5, 0.15)
	Synth.add_noise(b, RATE, 0.07, 0.12, 0.08, 3000.0, 1500.0, 0.003, 0.03, _rng, 1500.0)
	return b


## Two soft, muted, falling "bonks" - a friendly "not quite". Pitched in
## the middle register (A4 -> F4) with a little brightness so phone
## speakers, which barely reproduce anything under ~300 Hz, still carry it.
static func purchase_failed() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.38, RATE)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(A4), 0.2, 0.6, 0.07, 0.55)
	Synth.add_pluck(b, RATE, 0.12, Synth.midi_to_hz(F4), 0.26, 0.6, 0.09, 0.55)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(A3), 0.2, 0.25, 0.07, 0.2)
	return b


# --- City -----------------------------------------------------------------------

## A woody "thunk" as a building lands: low thump, short knock and a pluck.
static func place_building() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.5, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.3, 170.0, 70.0, 0.12, 0.55, 0.002, 0.07)
	# The knock and plucks carry the sound on small speakers; the thump is body.
	Synth.add_noise(b, RATE, 0.0, 0.08, 0.45, 1800.0, 700.0, 0.001, 0.02, _rng, 400.0)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(C5), 0.35, 0.35, 0.12, 0.6)
	Synth.add_pluck(b, RATE, 0.07, Synth.midi_to_hz(G5), 0.4, 0.25, 0.14, 0.5)
	return b


## A soft crumble: many tiny low-passed noise grains thinning out, over a thump.
static func bulldoze() -> PackedFloat32Array:
	const GRAINS: int = 26
	const LENGTH: float = 0.7
	var b: PackedFloat32Array = Synth.make_buffer(LENGTH, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.35, 130.0, 50.0, 0.25, 0.4, 0.002, 0.09)
	for grain: int in GRAINS:
		# Grains bunch up near the start (squared spread), like falling rubble.
		# High-passed so the crumble itself is audible on phone speakers.
		var at: float = pow(_rng.randf(), 2.0) * (LENGTH - 0.12)
		var gain: float = 0.5 * (1.0 - at / LENGTH)
		Synth.add_noise(b, RATE, at, 0.07, gain, 2200.0, 900.0, 0.002, 0.015, _rng, 350.0)
	return b


## Rising C-major arpeggio of bells over a soft pad: "your town grew!".
static func level_up() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(1.8, RATE)
	var notes: Array[int] = [C5, E5, G5, C6]
	for i: int in notes.size():
		Synth.add_bell(b, RATE, i * 0.1, Synth.midi_to_hz(notes[i]), 1.4 - i * 0.1, 0.4, 0.3)
	for note: int in [C4, E4, G4]:
		Synth.add_pad(b, RATE, 0.3, Synth.midi_to_hz(note), 1.4, 0.12, 0.25, 0.9)
	Synth.apply_reverb(b, RATE, 0.3, 0.5)
	return b


## A little sparkle of three quick bells: coins coming in.
static func coins() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.6, RATE)
	var notes: Array[int] = [E6, G5, C6]
	for i: int in notes.size():
		Synth.add_bell(b, RATE, i * 0.055, Synth.midi_to_hz(notes[i]), 0.45, 0.35, 0.1)
	return b


## One round chime (played up to three times, rising, on the results screen).
static func star_earned() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.9, RATE)
	Synth.add_bell(b, RATE, 0.0, Synth.midi_to_hz(C6), 0.85, 0.5, 0.25)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(C5), 0.6, 0.35, 0.2, 0.3)
	Synth.apply_reverb(b, RATE, 0.25, 0.4)
	return b


# --- Mini-game frame ----------------------------------------------------------------

## Three rising plucks: "ready, go".
static func round_start() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.75, RATE)
	var notes: Array[int] = [G4, C5, E5]
	for i: int in notes.size():
		Synth.add_pluck(b, RATE, i * 0.09, Synth.midi_to_hz(notes[i]), 0.55, 0.45, 0.18, 0.5)
	Synth.add_noise(b, RATE, 0.0, 0.3, 0.08, 400.0, 1800.0, 0.2, 0.08, _rng)
	return b


## A gentle falling cadence settling on a soft C chord.
static func round_end() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(1.6, RATE)
	var notes: Array[int] = [E5, D5, C5]
	for i: int in notes.size():
		Synth.add_pluck(b, RATE, i * 0.14, Synth.midi_to_hz(notes[i]), 0.9, 0.45, 0.25, 0.5)
	for note: int in [C4, E4, G4]:
		Synth.add_pad(b, RATE, 0.28, Synth.midi_to_hz(note), 1.2, 0.13, 0.15, 0.8)
	Synth.apply_reverb(b, RATE, 0.3, 0.5)
	return b


# --- Match-3 ------------------------------------------------------------------------

## A short swish as two treats trade places.
static func swap() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.2, RATE)
	Synth.add_noise(b, RATE, 0.0, 0.18, 0.5, 600.0, 2000.0, 0.05, 0.05, _rng)
	Synth.add_blip(b, RATE, 0.02, 0.12, 420.0, 640.0, 0.08, 0.2, 0.01, 0.04)
	return b


## A bubble pop (fast upward sine glide). Pitched up the combo ladder at run time.
static func match_pop() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.22, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.2, 420.0, 1000.0, 0.06, 0.7, 0.002, 0.05)
	Synth.add_blip(b, RATE, 0.0, 0.12, 840.0, 2000.0, 0.06, 0.12, 0.002, 0.03)
	return b


## Two soft, muted bumps: "that doesn't fit". A low body plus a quiet
## octave above, so it is still heard on phone speakers.
static func invalid_move() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.3, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.12, 270.0, 235.0, 0.1, 0.45, 0.004, 0.045)
	Synth.add_blip(b, RATE, 0.12, 0.16, 250.0, 210.0, 0.1, 0.45, 0.004, 0.05)
	Synth.add_blip(b, RATE, 0.0, 0.1, 540.0, 470.0, 0.1, 0.3, 0.004, 0.035)
	Synth.add_blip(b, RATE, 0.12, 0.13, 500.0, 420.0, 0.1, 0.3, 0.004, 0.04)
	return b


# --- Memory -------------------------------------------------------------------------

## A papery flick as a card turns.
static func card_flip() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.12, RATE)
	Synth.add_noise(b, RATE, 0.0, 0.1, 0.6, 2200.0, 1000.0, 0.004, 0.022, _rng, 300.0)
	Synth.add_blip(b, RATE, 0.0, 0.08, 700.0, 1000.0, 0.04, 0.35, 0.002, 0.02)
	return b


## Two bells a fifth apart: a found pair. Pitched up for streaks.
static func pair_matched() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.85, RATE)
	Synth.add_bell(b, RATE, 0.0, Synth.midi_to_hz(G5), 0.7, 0.45, 0.2)
	Synth.add_bell(b, RATE, 0.06, Synth.midi_to_hz(D6), 0.75, 0.4, 0.22)
	Synth.apply_reverb(b, RATE, 0.2, 0.4)
	return b


## Two soft falling tones: "aww, not a pair".
static func mismatch() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.45, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.2, 530.0, 440.0, 0.15, 0.5, 0.006, 0.07)
	Synth.add_blip(b, RATE, 0.14, 0.3, 430.0, 330.0, 0.22, 0.5, 0.006, 0.09)
	return b


# --- Merge -------------------------------------------------------------------------

## A rising "bloop" into a chime. Pitched by the new item's tier at run time.
static func merge() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.6, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.14, 300.0, 720.0, 0.08, 0.5, 0.003, 0.05)
	Synth.add_bell(b, RATE, 0.05, Synth.midi_to_hz(C6), 0.55, 0.35, 0.14)
	return b


## A soft low pop as a new part drops out of the crate.
static func item_spawn() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.2, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.18, 300.0, 650.0, 0.05, 0.6, 0.002, 0.04)
	return b


## Bright little arpeggio: an order (merge) or rush order (sorting) filled.
static func order_delivered() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.95, RATE)
	var notes: Array[int] = [C5, E5, G5, C6]
	for i: int in notes.size():
		Synth.add_pluck(b, RATE, i * 0.06, Synth.midi_to_hz(notes[i]), 0.6, 0.4, 0.17, 0.6)
	Synth.add_bell(b, RATE, 0.24, Synth.midi_to_hz(E6), 0.65, 0.25, 0.18)
	Synth.apply_reverb(b, RATE, 0.2, 0.4)
	return b


## A slow, soft downward glide: a customer gave up waiting.
static func order_expired() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.5, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.48, 600.0, 380.0, 0.35, 0.5, 0.02, 0.16)
	return b


# --- Sorting -------------------------------------------------------------------------

## A bright marimba note with a hint of bell. Pitched up with the streak.
static func sort_correct() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.4, RATE)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(A5), 0.38, 0.5, 0.11, 0.6)
	Synth.add_bell(b, RATE, 0.0, Synth.midi_to_hz(E6), 0.3, 0.15, 0.07)
	return b


## A muffled low "thup": wrong crate (or an item fell off the belt).
static func sort_wrong() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.3, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.28, 210.0, 140.0, 0.12, 0.3, 0.003, 0.07)
	Synth.add_blip(b, RATE, 0.0, 0.12, 420.0, 300.0, 0.08, 0.45, 0.003, 0.035)
	Synth.add_noise(b, RATE, 0.0, 0.08, 0.35, 1100.0, 450.0, 0.002, 0.02, _rng, 300.0)
	return b


# --- Blocks ------------------------------------------------------------------------

## A tiny high tick as a piece is lifted from the tray.
static func piece_pickup() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.1, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.08, 700.0, 950.0, 0.03, 0.5, 0.002, 0.02)
	return b


## A small wooden "clack" as a piece snaps onto the board.
static func piece_placed() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.24, RATE)
	Synth.add_pluck(b, RATE, 0.0, Synth.midi_to_hz(G4), 0.22, 0.45, 0.07, 0.6)
	Synth.add_noise(b, RATE, 0.0, 0.04, 0.5, 2200.0, 1000.0, 0.001, 0.01, _rng, 500.0)
	Synth.add_blip(b, RATE, 0.0, 0.12, 230.0, 120.0, 0.06, 0.3, 0.002, 0.035)
	return b


## A quick rising run of pentatonic plucks with a shimmer: a line cleared.
## Pitched up for bigger clears / streaks.
static func line_clear() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.85, RATE)
	var notes: Array[int] = [C5, D5, E5, G5, A5, C6]
	for i: int in notes.size():
		Synth.add_pluck(b, RATE, i * 0.035, Synth.midi_to_hz(notes[i]), 0.55, 0.3, 0.15, 0.5)
	Synth.add_noise(b, RATE, 0.0, 0.4, 0.06, 1000.0, 3500.0, 0.15, 0.1, _rng, 800.0)
	Synth.apply_reverb(b, RATE, 0.25, 0.45)
	return b


## A bigger celebration: arpeggio of plucks and bells over a pad
## (memory shelf cleared, merge masterpiece shipped).
static func board_cleared() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(1.7, RATE)
	var notes: Array[int] = [C5, E5, G5, C6, E6]
	for i: int in notes.size():
		Synth.add_pluck(b, RATE, i * 0.07, Synth.midi_to_hz(notes[i]), 0.8, 0.35, 0.22, 0.5)
		Synth.add_bell(b, RATE, i * 0.07 + 0.02, Synth.midi_to_hz(notes[i]), 0.9, 0.15, 0.25)
	for note: int in [C4, G4, E5]:
		Synth.add_pad(b, RATE, 0.3, Synth.midi_to_hz(note), 1.3, 0.1, 0.25, 0.8)
	Synth.apply_reverb(b, RATE, 0.3, 0.55)
	return b


## A soft woodblock tick for the last seconds of a timer: urgent, not alarming.
static func timer_tick() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.09, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.08, 1050.0, 980.0, 0.05, 0.6, 0.001, 0.014)
	Synth.add_blip(b, RATE, 0.0, 0.04, 2700.0, 2600.0, 0.03, 0.12, 0.001, 0.006)
	return b


# --- Family -------------------------------------------------------------------------

## A warm three-bell chime: a need was looked after.
static func need_restored() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(1.25, RATE)
	var notes: Array[int] = [G5, C6, E6]
	for i: int in notes.size():
		Synth.add_bell(b, RATE, i * 0.1, Synth.midi_to_hz(notes[i]), 1.0, 0.33, 0.3)
	Synth.apply_reverb(b, RATE, 0.3, 0.5)
	return b


## A friendly "boop" with a little wobble: a family member was picked.
static func member_selected() -> PackedFloat32Array:
	var b: PackedFloat32Array = Synth.make_buffer(0.3, RATE)
	Synth.add_blip(b, RATE, 0.0, 0.26, 500.0, 780.0, 0.09, 0.6, 0.008, 0.08)
	Synth.add_blip(b, RATE, 0.05, 0.2, 1000.0, 1180.0, 0.08, 0.12, 0.01, 0.05)
	return b
