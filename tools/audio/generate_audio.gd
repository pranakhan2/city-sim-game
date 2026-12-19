## Renders every sound effect and music layer to WAV files.
##
## Usage (from the project folder):
##   godot --headless --path . -s tools/audio/generate_audio.gd            # everything
##   godot --headless --path . -s tools/audio/generate_audio.gd -- sfx     # effects only (~seconds)
##   godot --headless --path . -s tools/audio/generate_audio.gd -- music   # music only (~minutes)
## then run [code]godot --headless --path . --import[/code] so Godot picks up the new files.
##
## Why offline files instead of synthesising at start-up: the web build is
## single-threaded, so rendering ~3 minutes of music in GDScript at launch
## would freeze the loading screen; files load instantly, can be inspected
## and analysed, and any one of them can later be replaced by a real
## recording with the same name without touching code.
##
## Output: [code]core/audio/sfx/<id>.wav[/code] (44.1 kHz) and
## [code]core/audio/music/<layer>.wav[/code] (22.05 kHz). Music layers also
## get a [code].import[/code] file with a forward loop over the whole file
## (Godot's importer does not read loop points from these WAVs). All files
## import with Godot's default QOA compression to keep the web download small.
## The output is deterministic (seeded), so re-running only changes files
## whose recipe changed.
extends SceneTree

const Synth: GDScript = preload("res://tools/audio/synth.gd")
const SfxRecipes: GDScript = preload("res://tools/audio/sfx_recipes.gd")
const MusicComposer: GDScript = preload("res://tools/audio/music_composer.gd")

const AUDIO_DATA_PATH: String = "res://data/audio.json"
const SFX_DIR: String = "res://core/audio/sfx/"
const MUSIC_DIR: String = "res://core/audio/music/"

## Effects: the loudest 50 ms window is brought to this RMS level...
const SFX_TARGET_RMS_DB: float = -16.0
const SFX_LOUDNESS_WINDOW: float = 0.05
## ...as long as no sample peaks above this (headroom for overlapping sounds).
const SFX_PEAK_CEILING_DB: float = -1.0
## Music layers: whole-file RMS target and peak ceiling. Relative layer
## balance is then set by the volumes in data/audio.json.
const MUSIC_TARGET_RMS_DB: float = -20.0
const MUSIC_PEAK_CEILING_DB: float = -3.0

## Import settings written for each music layer.
const MUSIC_IMPORT_TEMPLATE: String = """[remap]

importer="wav"
type="AudioStreamWAV"

[params]

edit/loop_mode=2
edit/loop_begin=0
edit/loop_end=%d
compress/mode=2
"""


func _init() -> void:
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	var do_sfx: bool = parts.is_empty() or parts.has("sfx")
	var do_music: bool = parts.is_empty() or parts.has("music")
	var data: Dictionary = _load_audio_data()
	if do_sfx:
		_render_sfx()
	if do_music:
		_render_music(data.get("music", {}).get("tracks", {}))
	print("generate_audio: done. Now run: godot --headless --path . --import")
	quit()


func _render_sfx() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SFX_DIR))
	var started: int = Time.get_ticks_msec()
	var sounds: Dictionary = SfxRecipes.build_all()
	for sound_id: String in sounds:
		var buffer: PackedFloat32Array = sounds[sound_id]
		Synth.remove_dc(buffer)
		Synth.normalise(buffer, Synth.SFX_RATE, SFX_TARGET_RMS_DB, SFX_PEAK_CEILING_DB, SFX_LOUDNESS_WINDOW)
		Synth.fade_edges(buffer, Synth.SFX_RATE)
		_save(buffer, Synth.SFX_RATE, SFX_DIR + sound_id + ".wav")
	print("generate_audio: %d effects in %.1f s" % [sounds.size(), (Time.get_ticks_msec() - started) / 1000.0])


func _render_music(tracks: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR))
	var town: Dictionary = tracks.get("town", {})
	var games: Dictionary = tracks.get("games", {})
	var layers: Dictionary = {}
	var started: int = Time.get_ticks_msec()
	layers.merge(MusicComposer.compose_town(float(town.get("bpm", 72.0)), int(town.get("beats_per_bar", 4))))
	print("generate_audio: town track composed in %.1f s" % [(Time.get_ticks_msec() - started) / 1000.0])
	started = Time.get_ticks_msec()
	layers.merge(MusicComposer.compose_games(float(games.get("bpm", 100.0)), int(games.get("beats_per_bar", 4))))
	print("generate_audio: games track composed in %.1f s" % [(Time.get_ticks_msec() - started) / 1000.0])
	for layer_name: String in layers:
		var buffer: PackedFloat32Array = layers[layer_name]
		# Whole-file window: music loudness is about the average, not a peak moment.
		Synth.normalise(buffer, Synth.MUSIC_RATE, MUSIC_TARGET_RMS_DB, MUSIC_PEAK_CEILING_DB, float(buffer.size()) / Synth.MUSIC_RATE)
		var path: String = MUSIC_DIR + layer_name + ".wav"
		_save(buffer, Synth.MUSIC_RATE, path)
		_write_loop_import(path, buffer.size())


func _save(buffer: PackedFloat32Array, rate: int, path: String) -> void:
	var error: Error = Synth.save_wav(buffer, rate, path)
	if error != OK:
		push_error("generate_audio: could not write %s (%s)" % [path, error_string(error)])
	else:
		print("  %s  %.2f s" % [path, float(buffer.size()) / rate])


## Writes (or updates) the .import next to [param wav_path] so it loops
## over exactly [param sample_count] samples. Keeps any uid Godot added.
func _write_loop_import(wav_path: String, sample_count: int) -> void:
	var import_path: String = wav_path + ".import"
	var text: String = MUSIC_IMPORT_TEMPLATE % sample_count
	if FileAccess.file_exists(import_path):
		var lines: PackedStringArray = FileAccess.get_file_as_string(import_path).split("\n")
		for i: int in lines.size():
			if lines[i].begins_with("edit/loop_mode="):
				lines[i] = "edit/loop_mode=2"
			elif lines[i].begins_with("edit/loop_begin="):
				lines[i] = "edit/loop_begin=0"
			elif lines[i].begins_with("edit/loop_end="):
				lines[i] = "edit/loop_end=%d" % sample_count
		text = "\n".join(lines)
	var file: FileAccess = FileAccess.open(import_path, FileAccess.WRITE)
	if file == null:
		push_error("generate_audio: could not write %s" % import_path)
		return
	file.store_string(text)


func _load_audio_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AUDIO_DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("generate_audio: could not read %s" % AUDIO_DATA_PATH)
	return {}
