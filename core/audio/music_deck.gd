## One playing music track, composed live: a small sequencer that plays
## short instrument samples (pad notes, plucks, bass, bells, soft
## percussion) at the pitches and times its recipe asks for. Owned and
## created by [code]AudioManager[/code]; nothing else should need it.
##
## A recipe ("music" > "tracks" in [code]data/audio.json[/code]) has a
## tempo, a chord progression and a list of voices. Each bar, every voice
## decides what it plays in that bar:
## - "chord": every chord tone, at the given beats of each chord (pads, stabs);
## - "roll": the chord tones one after another, like a gently rolled chord;
## - "bass": the chord's bass note (plus optional intervals, e.g. a fifth);
## - "melody": a random walk over a scale, using rhythm cells (or a chance
##   per slot), resting now and then, with an occasional echo;
## - "bells": a chance of a bell on each beat, wandering over a scale;
## - "pattern": fixed hits per bar, cycling (percussion).
## So the music follows the same harmony every time but never repeats.
##
## Why live and not long looping files: on the web build every sound is a
## plain Web Audio buffer (Godot's "Sample" playback). Measured in the real
## browser build, a looping file started part-way through restarts from
## that same point, and every loop restart waits for the main thread
## (an audible gap). One-shot notes avoid loops entirely, and use far less
## browser memory. Timing is checked every frame, so a note can be up to a
## frame late - inaudible in this soft, unhurried music; notes that would
## be very late after a long hitch are skipped instead of bunching up.
##
## Crossfading = fading one deck out while a new deck fades in; the fade
## also follows notes that are still ringing.
class_name MusicDeck
extends Node

## Gain used for "silent" while fading (linear_to_db(0) would be -inf).
const SILENT_GAIN: float = 0.0001
## Players shared by all voices (pads ring for several seconds and overlap).
const POOL_SIZE: int = 24
const SEMITONES_PER_OCTAVE: float = 12.0
const SECONDS_PER_MINUTE: float = 60.0
## Notes due more than this many beats ago are skipped (after a hitch).
const LATE_DROP_BEATS: float = 0.5
## Biggest step (in scale degrees) a melody or bell line takes by default.
const DEFAULT_MAX_STEP: int = 2
## An echo is this much quieter than its note.
const ECHO_DROP_DB: float = 7.0
## Bell echoes follow this many beats after their bell.
const BELL_ECHO_BEATS: float = 0.5

## The track id this deck plays (a key of "tracks" in data/audio.json).
var track_id: String = ""

## Linear 0..1 master gain of the whole deck; the fades tween this.
var gain: float = SILENT_GAIN:
	set(value):
		gain = maxf(value, SILENT_GAIN)
		_apply_gain()

var _track: Dictionary = {}
var _voices: Array[Dictionary] = []
## Per voice: [{"stream": AudioStream, "note": float}].
var _voice_samples: Array[Array] = []
## Per voice: current scale degree of its melodic walk.
var _voice_degrees: PackedInt32Array = PackedInt32Array()
var _players: Array[AudioStreamPlayer] = []
## Per player: its note's own volume (dB, before the deck gain).
var _player_volumes: PackedFloat32Array = PackedFloat32Array()
var _player_started: PackedInt64Array = PackedInt64Array()
var _fade_tween: Tween
var _rng: RandomNumberGenerator = null
var _playing: bool = false

var _beat_seconds: float = 1.0
var _beats_per_bar: int = 4
var _bars_per_chord: int = 2
## Song position in beats since start, and the next bar to plan.
var _position: float = 0.0
var _next_bar: int = 0
## Planned notes, sorted by "at" (beats): {"at", "voice", "note",
## "volume_db"} plus "sample" (an index) for pattern hits.
var _queue: Array[Dictionary] = []


## Loads the samples of [param track] (its data dictionary) from
## [param folder] and makes the player pool on [param bus]. Voices whose
## samples are missing are skipped with a warning.
func setup(id: String, track: Dictionary, folder: String, bus: StringName) -> void:
	track_id = id
	name = "Music_" + id
	process_mode = Node.PROCESS_MODE_ALWAYS
	_track = track
	_beats_per_bar = maxi(1, int(track.get("beats_per_bar", 4)))
	_bars_per_chord = maxi(1, int(track.get("bars_per_chord", 2)))
	_beat_seconds = SECONDS_PER_MINUTE / maxf(1.0, float(track.get("bpm", 80.0)))
	for voice: Variant in track.get("voices", []):
		var voice_data: Dictionary = voice
		var samples: Array = _load_samples(voice_data, folder)
		if samples.is_empty():
			continue
		_voices.append(voice_data)
		_voice_samples.append(samples)
		var scale: Array = voice_data.get("scale", voice_data.get("notes", [0]))
		_voice_degrees.append(scale.size() / 2)
	for i: int in POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)
		_player_volumes.append(0.0)
		_player_started.append(0)


## Starts composing from the first bar. [param rng] makes the choices.
func start(rng: RandomNumberGenerator) -> void:
	_rng = rng
	_position = 0.0
	_next_bar = 0
	_queue.clear()
	_playing = true
	_plan_bar()


## Fades the deck's gain to [param target] over [param seconds]. When
## [param free_after] is true the deck stops and frees itself at the end.
func fade_to(target: float, seconds: float, free_after: bool = false) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "gain", target, maxf(seconds, 0.01))
	if free_after:
		_fade_tween.tween_callback(queue_free)


## Stops every note at once (used on quit).
func stop() -> void:
	_playing = false
	_queue.clear()
	for player: AudioStreamPlayer in _players:
		player.stop()


## Number of voices whose samples loaded (tests).
func get_voice_count() -> int:
	return _voices.size()


## Plans [param bars] bars without playing them and returns the planned
## notes (tests: check the composition rules without an audio device).
func plan_bars_for_test(bars: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	_rng = rng
	_next_bar = 0
	_queue.clear()
	for i: int in bars:
		_plan_bar()
	var planned: Array[Dictionary] = _queue.duplicate()
	_queue.clear()
	return planned


func _process(delta: float) -> void:
	if not _playing:
		return
	_position += delta / _beat_seconds
	# Plan a bar ahead so notes on a bar's first beat are never missed.
	while float(_next_bar * _beats_per_bar) <= _position + _beats_per_bar:
		_plan_bar()
	while not _queue.is_empty() and float(_queue[0]["at"]) <= _position:
		var event: Dictionary = _queue.pop_front()
		if _position - float(event["at"]) <= LATE_DROP_BEATS:
			_play_note(event)


func _apply_gain() -> void:
	var gain_db: float = linear_to_db(gain)
	for i: int in _players.size():
		if _players[i].playing:
			_players[i].volume_db = _player_volumes[i] + gain_db


# --- Planning ------------------------------------------------------------------------------

## Adds every voice's notes for the next bar to the queue.
func _plan_bar() -> void:
	var bar: int = _next_bar
	_next_bar += 1
	var chords: Array = _track.get("chords", [{}])
	var chord: Dictionary = chords[(bar / _bars_per_chord) % chords.size()]
	var bar_start: float = float(bar * _beats_per_bar)
	# Where this bar sits inside its chord (in beats), for "at_beats" lists.
	var chord_offset: float = float((bar % _bars_per_chord) * _beats_per_bar)
	for v: int in _voices.size():
		var voice: Dictionary = _voices[v]
		match String(voice.get("mode", "")):
			"chord":
				_plan_chord(v, voice, chord, bar_start, chord_offset, false)
			"roll":
				_plan_chord(v, voice, chord, bar_start, chord_offset, true)
			"bass":
				_plan_bass(v, voice, chord, bar_start, chord_offset)
			"melody":
				_plan_melody(v, voice, bar, bar_start)
			"bells":
				_plan_bells(v, voice, bar_start)
			"pattern":
				_plan_pattern(v, voice, bar, bar_start)
			_:
				push_warning("MusicDeck: unknown voice mode '%s'" % voice.get("mode", ""))
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))


## Chord tones at each of the voice's "at_beats" that fall in this bar
## (rolled one after another, "step_beats" apart, when [param rolled]).
## "chance" (default 1) lets a voice sit out some chords.
func _plan_chord(v: int, voice: Dictionary, chord: Dictionary, bar_start: float, chord_offset: float, rolled: bool) -> void:
	var tones: Array = chord.get("tones", [])
	for at: float in _beats_in_bar(voice, chord_offset):
		if _rng.randf() >= float(voice.get("chance", 1.0)):
			continue
		for n: int in tones.size():
			var delay: float = n * float(voice.get("step_beats", 0.0)) if rolled else 0.0
			_queue_note(v, voice, bar_start + at + delay, float(tones[n]))


## The chord's bass note at each "at_beats" in this bar, shifted by the
## matching entry of "intervals" (semitones; e.g. [0, 7] = root, fifth).
func _plan_bass(v: int, voice: Dictionary, chord: Dictionary, bar_start: float, chord_offset: float) -> void:
	var all_beats: Array = voice.get("at_beats", [0.0])
	var intervals: Array = voice.get("intervals", [])
	for i: int in all_beats.size():
		var at: float = float(all_beats[i]) - chord_offset
		if at < 0.0 or at >= _beats_per_bar:
			continue
		var interval: float = float(intervals[i]) if i < intervals.size() else 0.0
		_queue_note(v, voice, bar_start + at, float(chord.get("bass", 48)) + interval)


## A melodic random walk over "scale". With "rhythms" each bar picks one
## rhythm cell (beat offsets); otherwise each of "slots_per_bar" slots
## gets a note with "note_chance" (weighted towards downbeats).
func _plan_melody(v: int, voice: Dictionary, bar: int, bar_start: float) -> void:
	if _rng.randf() < float(voice.get("rest_bar_chance", 0.0)):
		return
	var scale: Array = voice.get("scale", [72])
	for offset: float in _melody_offsets(voice, bar):
		_voice_degrees[v] = _walk(_voice_degrees[v], scale.size(), int(voice.get("max_step", DEFAULT_MAX_STEP)))
		var note: float = float(scale[_voice_degrees[v]])
		_queue_note(v, voice, bar_start + offset, note)
		if _rng.randf() < float(voice.get("echo_chance", 0.0)):
			_queue_note(v, voice, bar_start + offset + float(voice.get("echo_beats", 1.0)),
				note + float(voice.get("echo_semitones", -12.0)), ECHO_DROP_DB)


func _melody_offsets(voice: Dictionary, bar: int) -> Array[float]:
	var offsets: Array[float] = []
	if voice.has("rhythms"):
		var rhythms: Array = voice["rhythms"]
		for beat: Variant in rhythms[_rng.randi() % rhythms.size()]:
			offsets.append(float(beat))
		return offsets
	var slots: int = maxi(1, int(voice.get("slots_per_bar", 8)))
	var chance: float = float(voice.get("note_chance", 0.4))
	var sparse_every: int = int(voice.get("sparse_every_bars", 0))
	if sparse_every > 0 and bar % sparse_every == sparse_every - 1:
		chance *= float(voice.get("sparse_factor", 0.5))
	for s: int in slots:
		var weight_key: String = "downbeat_weight" if s % 2 == 0 else "offbeat_weight"
		if _rng.randf() < chance * float(voice.get(weight_key, 1.0)):
			offsets.append(float(s) * _beats_per_bar / slots)
	return offsets


## A chance of a bell on every beat, wandering over "notes", sometimes
## with a softer echo half a beat later.
func _plan_bells(v: int, voice: Dictionary, bar_start: float) -> void:
	var notes: Array = voice.get("notes", [84])
	for beat: int in _beats_per_bar:
		if _rng.randf() >= float(voice.get("chance_per_beat", 0.0)):
			continue
		_voice_degrees[v] = _walk(_voice_degrees[v], notes.size(), DEFAULT_MAX_STEP)
		_queue_note(v, voice, bar_start + beat, float(notes[_voice_degrees[v]]))
		if _rng.randf() < float(voice.get("echo_chance", 0.0)):
			var echo_degree: int = _walk(_voice_degrees[v], notes.size(), DEFAULT_MAX_STEP)
			_queue_note(v, voice, bar_start + beat + BELL_ECHO_BEATS, float(notes[echo_degree]), ECHO_DROP_DB)


## Fixed hits from "bars" (a list of bars, cycling); each hit is
## [beat, sample index, volume dB offset], played at the sample's own pitch.
func _plan_pattern(v: int, voice: Dictionary, bar: int, bar_start: float) -> void:
	var bars: Array = voice.get("bars", [])
	if bars.is_empty():
		return
	var samples: Array = _voice_samples[v]
	for hit: Variant in bars[bar % bars.size()]:
		var hit_data: Array = hit
		var index: int = clampi(int(hit_data[1]), 0, samples.size() - 1)
		_queue.append({"at": bar_start + float(hit_data[0]), "voice": v, "note": float(samples[index]["note"]),
			"volume_db": _voice_volume(voice) + float(hit_data[2]), "sample": index})


## The voice's "at_beats" (beats within the chord) that fall inside this
## bar, as offsets from the bar start.
func _beats_in_bar(voice: Dictionary, chord_offset: float) -> Array[float]:
	var result: Array[float] = []
	for beat: Variant in voice.get("at_beats", [0.0]):
		var at: float = float(beat) - chord_offset
		if at >= 0.0 and at < _beats_per_bar:
			result.append(at)
	return result


func _queue_note(v: int, voice: Dictionary, at: float, note: float, drop_db: float = 0.0) -> void:
	_queue.append({"at": at, "voice": v, "note": note, "volume_db": _voice_volume(voice) - drop_db})


## The voice's volume with its random variation (never above "volume_db").
func _voice_volume(voice: Dictionary) -> float:
	return float(voice.get("volume_db", 0.0)) - _rng.randf_range(0.0, float(voice.get("volume_variance_db", 0.0)))


## One step of a gentle random walk over scale degrees, staying in range.
func _walk(degree: int, size: int, max_step: int) -> int:
	var next: int = degree + _rng.randi_range(-max_step, max_step)
	# Bounce off the ends instead of sticking to them.
	if next < 0 or next >= size:
		next = degree - signi(next - degree)
	return clampi(next, 0, size - 1)


# --- Playing --------------------------------------------------------------------------------

## Plays one planned note: the voice's sample nearest in pitch (or the
## pattern hit's own sample), re-pitched to the note.
func _play_note(event: Dictionary) -> void:
	var samples: Array = _voice_samples[int(event["voice"])]
	var note: float = float(event["note"])
	var sample: Dictionary = samples[int(event["sample"])] if event.has("sample") else _nearest_sample(samples, note)
	var index: int = _pick_player()
	var player: AudioStreamPlayer = _players[index]
	player.stream = sample["stream"]
	player.pitch_scale = pow(2.0, (note - float(sample["note"])) / SEMITONES_PER_OCTAVE)
	_player_volumes[index] = float(event["volume_db"])
	_player_started[index] = Time.get_ticks_msec()
	player.volume_db = _player_volumes[index] + linear_to_db(gain)
	player.play()


## An idle player, or else the one that started longest ago.
func _pick_player() -> int:
	var oldest: int = 0
	for i: int in _players.size():
		if not _players[i].playing:
			return i
		if _player_started[i] < _player_started[oldest]:
			oldest = i
	return oldest


static func _nearest_sample(samples: Array, note: float) -> Dictionary:
	var best: Dictionary = samples[0]
	for sample: Variant in samples:
		if absf(float(sample["note"]) - note) < absf(float(best["note"]) - note):
			best = sample
	return best


## Loads a voice's samples as [{"stream", "note"}].
static func _load_samples(voice: Dictionary, folder: String) -> Array:
	var result: Array = []
	for entry: Variant in voice.get("samples", []):
		var path: String = folder + String(entry.get("file", ""))
		if not ResourceLoader.exists(path):
			push_warning("MusicDeck: missing music sample %s" % path)
			continue
		result.append({"stream": load(path), "note": float(entry.get("note", 60))})
	return result
