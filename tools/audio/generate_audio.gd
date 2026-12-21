## Renders every sound effect, music layer and ambience sound to WAV files.
##
## Usage (from the project folder):
##   godot --headless --path . -s tools/audio/generate_audio.gd               # everything
##   godot --headless --path . -s tools/audio/generate_audio.gd -- sfx        # effects only (~seconds)
##   godot --headless --path . -s tools/audio/generate_audio.gd -- music      # music instruments only
##   godot --headless --path . -s tools/audio/generate_audio.gd -- ambience   # ambience only
## then run [code]godot --headless --path . --import[/code] so Godot picks up the new files.
##
## Why offline files instead of synthesising at start-up: the web build is
## single-threaded, so rendering samples in GDScript at launch would freeze
## the loading screen; files load instantly, can be inspected and analysed,
## and any one of them can later be replaced by a real recording with the
## same name without touching code. (The music is still composed live:
## these are only its instruments - see music_composer.gd and MusicDeck.)
##
## Output: [code]core/audio/sfx/<id>.wav[/code] (44.1 kHz),
## [code]core/audio/music/<instrument>.wav[/code] and
## [code]core/audio/ambience/<id>.wav[/code] (22.05 kHz). Nothing loops on
## its own: the ambience beds are seamless files that AmbiencePlayer
## crossfades into themselves (Godot's web loop restarts proved gappy). All files
## import with Godot's default QOA compression to keep the web download small.
## The output is deterministic (seeded), so re-running only changes files
## whose recipe changed.
extends SceneTree

const Synth: GDScript = preload("res://tools/audio/synth.gd")
const SfxRecipes: GDScript = preload("res://tools/audio/sfx_recipes.gd")
const MusicComposer: GDScript = preload("res://tools/audio/music_composer.gd")
const AmbienceRecipes: GDScript = preload("res://tools/audio/ambience_recipes.gd")

const SFX_DIR: String = "res://core/audio/sfx/"
const MUSIC_DIR: String = "res://core/audio/music/"
const AMBIENCE_DIR: String = "res://core/audio/ambience/"

## Effects: the loudest 50 ms window is brought to this RMS level...
const SFX_TARGET_RMS_DB: float = -16.0
const SFX_LOUDNESS_WINDOW: float = 0.05
## ...as long as no sample peaks above this (headroom for overlapping sounds).
const SFX_PEAK_CEILING_DB: float = -1.0
## Music instrument samples: like effects, the loudest 50 ms window is
## brought to this level; each voice's mix level is set in data/audio.json.
const MUSIC_TARGET_RMS_DB: float = -16.0
const MUSIC_PEAK_CEILING_DB: float = -3.0
## Ambience: beds (seamless files AmbiencePlayer repeats with a crossfade)
## by whole-file RMS, one-shots like effects. The
## mix level of each is then set in data/audio.json ("ambience").
const AMBIENCE_BED_RMS_DB: float = -22.0
const AMBIENCE_ONE_SHOT_RMS_DB: float = -18.0
const AMBIENCE_PEAK_CEILING_DB: float = -3.0



func _init() -> void:
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	var do_sfx: bool = parts.is_empty() or parts.has("sfx")
	var do_music: bool = parts.is_empty() or parts.has("music")
	var do_ambience: bool = parts.is_empty() or parts.has("ambience")
	if do_sfx:
		_render_sfx()
	if do_music:
		_render_music()
	if do_ambience:
		_render_ambience()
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


## Music instruments: short one-shot samples that MusicDeck plays live.
func _render_music() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR))
	var started: int = Time.get_ticks_msec()
	var samples: Dictionary = MusicComposer.build_all()
	for sample_id: String in samples:
		var buffer: PackedFloat32Array = samples[sample_id]
		Synth.remove_dc(buffer)
		Synth.normalise(buffer, Synth.MUSIC_RATE, MUSIC_TARGET_RMS_DB, MUSIC_PEAK_CEILING_DB, SFX_LOUDNESS_WINDOW)
		Synth.fade_edges(buffer, Synth.MUSIC_RATE)
		_save(buffer, Synth.MUSIC_RATE, MUSIC_DIR + sample_id + ".wav")
	print("generate_audio: %d music samples in %.1f s" % [samples.size(), (Time.get_ticks_msec() - started) / 1000.0])


func _render_ambience() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AMBIENCE_DIR))
	var started: int = Time.get_ticks_msec()
	var sounds: Dictionary = AmbienceRecipes.build_all()
	for sound_id: String in sounds:
		var entry: Dictionary = sounds[sound_id]
		var buffer: PackedFloat32Array = entry["buffer"]
		var path: String = AMBIENCE_DIR + sound_id + ".wav"
		Synth.remove_dc(buffer)
		if bool(entry["loop"]):
			# Beds: seamless end-to-start, so no edge fades (AmbiencePlayer
			# crossfades each pass into the next).
			Synth.normalise(buffer, Synth.MUSIC_RATE, AMBIENCE_BED_RMS_DB, AMBIENCE_PEAK_CEILING_DB, float(buffer.size()) / Synth.MUSIC_RATE)
			_save(buffer, Synth.MUSIC_RATE, path)
		else:
			Synth.normalise(buffer, Synth.MUSIC_RATE, AMBIENCE_ONE_SHOT_RMS_DB, AMBIENCE_PEAK_CEILING_DB, SFX_LOUDNESS_WINDOW)
			Synth.fade_edges(buffer, Synth.MUSIC_RATE)
			_save(buffer, Synth.MUSIC_RATE, path)
	print("generate_audio: %d ambience sounds in %.1f s" % [sounds.size(), (Time.get_ticks_msec() - started) / 1000.0])


func _save(buffer: PackedFloat32Array, rate: int, path: String) -> void:
	var error: Error = Synth.save_wav(buffer, rate, path)
	if error != OK:
		push_error("generate_audio: could not write %s (%s)" % [path, error_string(error)])
	else:
		print("  %s  %.2f s" % [path, float(buffer.size()) / rate])
