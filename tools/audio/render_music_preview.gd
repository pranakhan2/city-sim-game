## Renders a few minutes of each live-composed music track to a WAV file,
## exactly as [code]MusicDeck[/code] would plan it, so the music can be
## listened to and analysed without running the game.
##
## Usage (from the project folder):
##   godot --headless --path . -s tools/audio/render_music_preview.gd -- <out_dir> [seconds]
## Writes <out_dir>/<track>_preview.wav (22.05 kHz mono) at the default
## Music slider level, without the master/bus processing (there is none).
extends SceneTree

const AUDIO_TABLE_PATH: String = "res://data/audio.json"
const RATE: int = 22050
const DEFAULT_SECONDS: float = 120.0
const SECONDS_PER_MINUTE: float = 60.0
const SEMITONES_PER_OCTAVE: float = 12.0
## The Music slider's default (GameSettings.DEFAULT_MUSIC_VOLUME).
const MUSIC_SLIDER: float = 0.6
const WAV_HEADER_BYTES: int = 44


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("render_music_preview: give an output folder")
		quit(1)
		return
	var seconds: float = float(args[1]) if args.size() > 1 else DEFAULT_SECONDS
	var audio: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AUDIO_TABLE_PATH))
	var folder: String = String(audio.get("music_folder", ""))
	for track_id: String in audio["music"]["tracks"]:
		var buffer: PackedFloat32Array = _render(audio["music"]["tracks"][track_id], folder, seconds)
		var path: String = args[0].path_join(track_id + "_preview.wav")
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(buffer.size() * 2)
		for i: int in buffer.size():
			bytes.encode_s16(i * 2, int(round(clampf(buffer[i], -1.0, 1.0) * 32767.0)))
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = bytes
		stream.save_to_wav(path)
		print("render_music_preview: %s (%.0f s)" % [path, seconds])
	quit()


func _render(track: Dictionary, folder: String, seconds: float) -> PackedFloat32Array:
	var deck: MusicDeck = MusicDeck.new()
	deck.setup("preview", track, folder, &"Master")
	var beat_seconds: float = SECONDS_PER_MINUTE / float(track.get("bpm", 80.0))
	var bars: int = ceili(seconds / (beat_seconds * int(track.get("beats_per_bar", 4))))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var notes: Array[Dictionary] = deck.plan_bars_for_test(bars, rng)
	var voices: Array = track.get("voices", [])
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	out.fill(0.0)
	var cache: Dictionary = {}
	var slider_gain: float = MUSIC_SLIDER
	for note: Dictionary in notes:
		var samples: Array = voices[int(note["voice"])]["samples"]
		var sample: Dictionary = samples[int(note["sample"])] if note.has("sample") else _nearest(samples, float(note["note"]))
		var path: String = folder + String(sample["file"])
		if not cache.has(path):
			cache[path] = _read_wav(path)
		var ratio: float = pow(2.0, (float(note["note"]) - float(sample["note"])) / SEMITONES_PER_OCTAVE)
		_mix(out, cache[path], int(float(note["at"]) * beat_seconds * RATE), ratio, db_to_linear(float(note["volume_db"])) * slider_gain)
	deck.free()
	return out


static func _nearest(samples: Array, note: float) -> Dictionary:
	var best: Dictionary = samples[0]
	for sample: Variant in samples:
		if absf(float(sample["note"]) - note) < absf(float(best["note"]) - note):
			best = sample
	return best


## Adds [param source] at [param start], resampled by [param ratio] (linear).
static func _mix(out: PackedFloat32Array, source: PackedFloat32Array, start: int, ratio: float, gain: float) -> void:
	var length: int = int(source.size() / ratio)
	for i: int in length:
		var at: int = start + i
		if at >= out.size():
			return
		var position: float = i * ratio
		var index: int = int(position)
		if index + 1 >= source.size():
			return
		out[at] += lerpf(source[index], source[index + 1], position - index) * gain


## Reads a 16-bit mono WAV written by the generator (22.05 kHz).
static func _read_wav(path: String) -> PackedFloat32Array:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var count: int = (bytes.size() - WAV_HEADER_BYTES) / 2
	var result: PackedFloat32Array = PackedFloat32Array()
	result.resize(count)
	for i: int in count:
		result[i] = bytes.decode_s16(WAV_HEADER_BYTES + i * 2) / 32768.0
	return result
