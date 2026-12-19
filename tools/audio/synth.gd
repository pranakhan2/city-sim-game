## Tiny offline synthesiser used by [code]tools/audio/generate_audio.gd[/code]
## to render the game's original sound effects and music into WAV files.
##
## Everything works on mono [PackedFloat32Array] buffers of samples in the
## -1..1 range. Each "add_*" function MIXES a sound into an existing buffer
## (so recipes layer several simple voices into one effect). When
## [code]circular[/code] is true, writes past the end wrap round to the start:
## music is rendered that way so note tails and reverb flow across the loop
## point and the loop is seamless.
##
## The palette is deliberately soft: sine-based tones, plucks whose upper
## harmonics die quickly, inharmonic bells, low-passed noise, and envelopes
## that always fade fully to zero (no clicks). Not used by the game at run
## time - only by the generator - so it favours clarity over speed.
extends RefCounted

## Sample rate of every sound effect (crisp transients).
const SFX_RATE: int = 44100
## Sample rate of the music loops (soft material; halves file size).
const MUSIC_RATE: int = 22050

## Fade-in at the very start of a one-shot effect (removes any start click
## without softening the attack noticeably)...
const EDGE_FADE_SECONDS: float = 0.004
## ...and the fade-out at its end (long enough to round off a reverb tail).
const END_FADE_SECONDS: float = 0.03
## Partials above this fraction of the sample rate are skipped (no aliasing).
const MAX_PARTIAL_FRACTION: float = 0.45
## Share of a note's duration spent on the final taper to silence.
const TAIL_TAPER_SHARE: float = 0.2
## Wavetable resolution for pad oscillators.
const WAVETABLE_SIZE: int = 2048
## Harmonics in the mellow pad wavetable (amplitude 1/n^2).
const PAD_HARMONICS: int = 6
## Bell partials: frequency ratios, relative amplitudes and decay speed-ups.
## A classic "struck bar" spectrum - slightly inharmonic, so it reads as a bell.
const BELL_RATIOS: Array[float] = [1.0, 2.0, 2.76, 4.07, 5.4]
const BELL_AMPS: Array[float] = [1.0, 0.45, 0.22, 0.09, 0.05]
const BELL_DECAY_SPEED: Array[float] = [1.0, 1.6, 2.3, 3.2, 4.0]

## Schroeder reverb comb delays (seconds) and the two all-pass stages.
const COMB_DELAYS: Array[float] = [0.0297, 0.0371, 0.0411, 0.0437]
const ALLPASS_DELAYS: Array[float] = [0.005, 0.0017]
const ALLPASS_GAIN: float = 0.7

## Shared pad wavetable (built on first use).
static var _pad_table: PackedFloat32Array = PackedFloat32Array()


# --- Buffers and notes -----------------------------------------------------------

## A silent buffer [param seconds] long at [param rate].
static func make_buffer(seconds: float, rate: int) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	buffer.resize(int(ceil(seconds * rate)))
	buffer.fill(0.0)
	return buffer


## Frequency in Hz of MIDI note [param midi] (60 = middle C, 69 = A 440).
static func midi_to_hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## A soft-attack, exponential-decay envelope that is exactly 0 at
## [param duration] (the last [constant TAIL_TAPER_SHARE] tapers smoothly).
static func pluck_envelope(t: float, duration: float, attack: float, decay: float) -> float:
	if t < 0.0 or t >= duration:
		return 0.0
	var rise: float = 1.0 if t >= attack else smoothstep(0.0, 1.0, t / attack)
	var taper_start: float = duration * (1.0 - TAIL_TAPER_SHARE)
	var taper: float = 1.0
	if t > taper_start:
		taper = 1.0 - smoothstep(0.0, 1.0, (t - taper_start) / (duration - taper_start))
	return rise * exp(-t / decay) * taper


## Attack - sustain - release envelope with raised-cosine ramps (pads).
static func pad_envelope(t: float, duration: float, attack: float, release: float) -> float:
	if t < 0.0 or t >= duration:
		return 0.0
	if t < attack:
		return 0.5 - 0.5 * cos(PI * t / attack)
	var release_start: float = duration - release
	if t > release_start:
		return 0.5 + 0.5 * cos(PI * (t - release_start) / release)
	return 1.0


# --- Voices ------------------------------------------------------------------------

## A sine "blip" whose pitch glides exponentially from [param freq_from] to
## [param freq_to] over [param glide] seconds - the base of pops, taps and
## thumps. [param decay] is the exponential decay time constant.
static func add_blip(buffer: PackedFloat32Array, rate: int, start: float, duration: float,
		freq_from: float, freq_to: float, glide: float, gain: float,
		attack: float = 0.002, decay: float = 0.05, circular: bool = false) -> void:
	var first: int = int(start * rate)
	var count: int = int(duration * rate)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / rate
		var glide_amount: float = clampf(t / maxf(glide, 0.0001), 0.0, 1.0)
		var freq: float = freq_from * pow(freq_to / freq_from, glide_amount)
		phase += TAU * freq / rate
		var value: float = sin(phase) * gain * pluck_envelope(t, duration, attack, decay)
		_mix(buffer, first + i, value, circular)


## A plucked note (kalimba / soft marimba): harmonics 1-3 where the upper
## ones are quieter and die faster, so the attack has a little sparkle and
## the tail is a pure, warm tone. [param brightness] 0..1 scales the upper
## harmonics.
static func add_pluck(buffer: PackedFloat32Array, rate: int, start: float, freq: float,
		duration: float, gain: float, decay: float = 0.4, brightness: float = 0.5,
		circular: bool = false) -> void:
	var first: int = int(start * rate)
	var count: int = int(duration * rate)
	var harmonic_amps: Array[float] = [1.0, 0.35 * brightness, 0.12 * brightness]
	var limit: float = rate * MAX_PARTIAL_FRACTION
	for i: int in count:
		var t: float = float(i) / rate
		var value: float = 0.0
		for h: int in harmonic_amps.size():
			var harmonic_freq: float = freq * (h + 1)
			if harmonic_freq > limit:
				break
			value += sin(TAU * harmonic_freq * t) * harmonic_amps[h] * exp(-t * h * 3.0 / decay)
		value *= gain * pluck_envelope(t, duration, 0.003, decay)
		_mix(buffer, first + i, value, circular)


## A struck bell / chime: a few slightly inharmonic partials, the higher ones
## decaying faster ([constant BELL_RATIOS]). Long, gentle tails.
static func add_bell(buffer: PackedFloat32Array, rate: int, start: float, freq: float,
		duration: float, gain: float, decay: float = 0.6, circular: bool = false) -> void:
	var first: int = int(start * rate)
	var count: int = int(duration * rate)
	var limit: float = rate * MAX_PARTIAL_FRACTION
	for i: int in count:
		var t: float = float(i) / rate
		var value: float = 0.0
		for p: int in BELL_RATIOS.size():
			var partial_freq: float = freq * BELL_RATIOS[p]
			if partial_freq > limit:
				break
			value += sin(TAU * partial_freq * t) * BELL_AMPS[p] * exp(-t * BELL_DECAY_SPEED[p] / decay)
		value *= gain * pluck_envelope(t, duration, 0.002, decay * 4.0)
		_mix(buffer, first + i, value, circular)


## Noise through a low-pass filter whose cutoff sweeps from
## [param cutoff_from] to [param cutoff_to] Hz: whooshes, swishes, paper
## flicks, crumbles. Uses a seeded generator so renders are repeatable.
static func add_noise(buffer: PackedFloat32Array, rate: int, start: float, duration: float,
		gain: float, cutoff_from: float, cutoff_to: float, attack: float, decay: float,
		rng: RandomNumberGenerator, highpass_hz: float = 0.0, circular: bool = false) -> void:
	var first: int = int(start * rate)
	var count: int = int(duration * rate)
	var low: float = 0.0
	var low2: float = 0.0
	var high_state: float = 0.0
	var high_coefficient: float = _one_pole_coefficient(highpass_hz, rate) if highpass_hz > 0.0 else 0.0
	for i: int in count:
		var t: float = float(i) / rate
		var progress: float = float(i) / maxf(1.0, count - 1)
		var cutoff: float = lerpf(cutoff_from, cutoff_to, progress)
		var coefficient: float = _one_pole_coefficient(cutoff, rate)
		# Two cascaded one-pole low-passes: a gentler, less hissy slope.
		low += (rng.randf_range(-1.0, 1.0) - low) * coefficient
		low2 += (low - low2) * coefficient
		var value: float = low2
		if highpass_hz > 0.0:
			high_state += (value - high_state) * high_coefficient
			value -= high_state
		value *= gain * pluck_envelope(t, duration, attack, decay)
		_mix(buffer, first + i, value, circular)


## A sustained pad note: two slightly detuned wavetable oscillators (a
## mellow 1/n^2 spectrum) with a slow attack and release and a gentle
## tremolo. [param detune_cents] spreads the pair for warmth.
static func add_pad(buffer: PackedFloat32Array, rate: int, start: float, freq: float,
		duration: float, gain: float, attack: float, release: float,
		detune_cents: float = 5.0, circular: bool = false) -> void:
	var table: PackedFloat32Array = _get_pad_table()
	var first: int = int(start * rate)
	var count: int = int(duration * rate)
	var detune: float = pow(2.0, detune_cents / 1200.0)
	var step_a: float = freq * detune * WAVETABLE_SIZE / rate
	var step_b: float = freq / detune * WAVETABLE_SIZE / rate
	var phase_a: float = 0.0
	var phase_b: float = WAVETABLE_SIZE * 0.37
	for i: int in count:
		var t: float = float(i) / rate
		var tremolo: float = 1.0 + 0.08 * sin(TAU * 0.23 * t)
		var value: float = (_table_lookup(table, phase_a) + _table_lookup(table, phase_b)) * 0.5
		value *= gain * tremolo * pad_envelope(t, duration, attack, release)
		_mix(buffer, first + i, value, circular)
		phase_a = fmod(phase_a + step_a, WAVETABLE_SIZE)
		phase_b = fmod(phase_b + step_b, WAVETABLE_SIZE)


# --- Processing -------------------------------------------------------------------

## A small Schroeder reverb (four combs, two all-passes) mixed in at
## [param wet]. [param room] 0..1 sets the tail length. With
## [param circular] the buffer is treated as a loop: it is processed twice
## and the second pass kept, so the tail from the end flows into the start.
static func apply_reverb(buffer: PackedFloat32Array, rate: int, wet: float, room: float,
		circular: bool = false) -> void:
	var size: int = buffer.size()
	var passes: int = 2 if circular else 1
	var feedback: float = lerpf(0.7, 0.88, room)
	var damping: float = 0.35
	var combs: Array[PackedFloat32Array] = []
	var comb_index: PackedInt32Array = PackedInt32Array()
	var comb_low: PackedFloat32Array = PackedFloat32Array()
	for delay: float in COMB_DELAYS:
		var line: PackedFloat32Array = PackedFloat32Array()
		line.resize(int(delay * rate))
		line.fill(0.0)
		combs.append(line)
		comb_index.append(0)
		comb_low.append(0.0)
	var allpasses: Array[PackedFloat32Array] = []
	var allpass_index: PackedInt32Array = PackedInt32Array()
	for delay: float in ALLPASS_DELAYS:
		var line: PackedFloat32Array = PackedFloat32Array()
		line.resize(int(delay * rate))
		line.fill(0.0)
		allpasses.append(line)
		allpass_index.append(0)
	var output: PackedFloat32Array = buffer.duplicate()
	for n: int in size * passes:
		var i: int = n % size
		var dry: float = buffer[i]
		var sum: float = 0.0
		for c: int in combs.size():
			var line: PackedFloat32Array = combs[c]
			var delayed: float = line[comb_index[c]]
			comb_low[c] = delayed + (comb_low[c] - delayed) * damping
			line[comb_index[c]] = dry + comb_low[c] * feedback
			combs[c] = line
			comb_index[c] = (comb_index[c] + 1) % line.size()
			sum += delayed
		var signal_value: float = sum / combs.size()
		for a: int in allpasses.size():
			var line: PackedFloat32Array = allpasses[a]
			var delayed: float = line[allpass_index[a]]
			var input: float = signal_value + delayed * ALLPASS_GAIN
			line[allpass_index[a]] = input
			allpasses[a] = line
			allpass_index[a] = (allpass_index[a] + 1) % line.size()
			signal_value = delayed - input * ALLPASS_GAIN
		if n >= size * (passes - 1):
			output[i] = dry * (1.0 - wet * 0.5) + signal_value * wet
	for i: int in size:
		buffer[i] = output[i]


## One-pole low-pass at [param cutoff] Hz (softens the top end). Circular
## buffers are run twice so the filter state is continuous across the loop.
static func apply_lowpass(buffer: PackedFloat32Array, rate: int, cutoff: float, circular: bool = false) -> void:
	var coefficient: float = _one_pole_coefficient(cutoff, rate)
	var size: int = buffer.size()
	var state: float = 0.0
	if circular:
		for i: int in size:
			state += (buffer[i] - state) * coefficient
	for i: int in size:
		state += (buffer[i] - state) * coefficient
		buffer[i] = state


## Subtracts the mean so the buffer has no DC offset (keeps loops continuous).
static func remove_dc(buffer: PackedFloat32Array) -> void:
	var total: float = 0.0
	for value: float in buffer:
		total += value
	var mean: float = total / maxf(1.0, buffer.size())
	for i: int in buffer.size():
		buffer[i] -= mean


## Short fades at both ends of a one-shot so it always starts and ends on 0.
static func fade_edges(buffer: PackedFloat32Array, rate: int) -> void:
	var fade_in: int = mini(int(EDGE_FADE_SECONDS * rate), buffer.size() / 2)
	for i: int in fade_in:
		buffer[i] *= float(i) / fade_in
	var fade_out: int = mini(int(END_FADE_SECONDS * rate), buffer.size() / 2)
	for i: int in fade_out:
		# Squared ramp: most of the reduction happens right at the end.
		var amount: float = float(i) / fade_out
		buffer[buffer.size() - 1 - i] *= amount * amount
	if buffer.size() > 0:
		buffer[0] = 0.0
		buffer[buffer.size() - 1] = 0.0


## Scales [param buffer] so its loudest [param window_seconds] window has an
## RMS of [param target_rms_db] dBFS, but never lets the peak exceed
## [param peak_ceiling_db]. Measuring the loudest window (not the whole
## file) makes short clicks and long chimes sound similarly loud.
static func normalise(buffer: PackedFloat32Array, rate: int, target_rms_db: float,
		peak_ceiling_db: float, window_seconds: float) -> float:
	var window: int = maxi(1, mini(int(window_seconds * rate), buffer.size()))
	var running: float = 0.0
	var loudest: float = 0.0
	var peak: float = 0.0
	for i: int in buffer.size():
		running += buffer[i] * buffer[i]
		if i >= window:
			running -= buffer[i - window] * buffer[i - window]
		loudest = maxf(loudest, running)
		peak = maxf(peak, absf(buffer[i]))
	if peak <= 0.0:
		return 1.0
	var rms: float = sqrt(maxf(loudest, 0.0) / window)
	var scale: float = db_to_linear(target_rms_db) / maxf(rms, 0.000001)
	scale = minf(scale, db_to_linear(peak_ceiling_db) / peak)
	for i: int in buffer.size():
		buffer[i] *= scale
	return scale


## Writes [param buffer] as a 16-bit mono WAV at [param path].
static func save_wav(buffer: PackedFloat32Array, rate: int, path: String) -> Error:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(buffer.size() * 2)
	for i: int in buffer.size():
		bytes.encode_s16(i * 2, int(round(clampf(buffer[i], -1.0, 1.0) * 32767.0)))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	return stream.save_to_wav(path)


# --- Internals -------------------------------------------------------------------

static func _mix(buffer: PackedFloat32Array, index: int, value: float, circular: bool) -> void:
	if circular:
		buffer[index % buffer.size()] += value
	elif index >= 0 and index < buffer.size():
		buffer[index] += value


static func _one_pole_coefficient(cutoff: float, rate: int) -> float:
	return 1.0 - exp(-TAU * clampf(cutoff, 10.0, rate * 0.49) / rate)


static func _get_pad_table() -> PackedFloat32Array:
	if _pad_table.is_empty():
		_pad_table.resize(WAVETABLE_SIZE)
		for i: int in WAVETABLE_SIZE:
			var value: float = 0.0
			for n: int in range(1, PAD_HARMONICS + 1):
				value += sin(TAU * n * i / WAVETABLE_SIZE) / float(n * n)
			_pad_table[i] = value * 0.7
	return _pad_table


static func _table_lookup(table: PackedFloat32Array, phase: float) -> float:
	var index: int = int(phase)
	var fraction: float = phase - index
	return lerpf(table[index % WAVETABLE_SIZE], table[(index + 1) % WAVETABLE_SIZE], fraction)
