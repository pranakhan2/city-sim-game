## Smoke tests for AudioManager: every sound id in data/audio.json has a
## file and plays, unknown ids are harmless, rate limiting works, and the
## music layers import as loops. Runs on the dummy audio driver (silent).
extends TestCase


func test_every_sound_id_plays() -> void:
	var ids: PackedStringArray = AudioManager.get_sound_ids()
	assert_true(ids.size() > 0, "data/audio.json defines sounds")
	for sfx_id: String in ids:
		# Each id is used once here, so no rate limit can refuse it.
		assert_true(AudioManager.play(sfx_id), "sound '%s' plays (file present)" % sfx_id)


func test_unknown_id_is_ignored() -> void:
	assert_false(AudioManager.play("no_such_sound"), "unknown ids are refused")
	assert_false(AudioManager.play("no_such_sound"), "...every time, without crashing")


func test_rapid_repeats_are_rate_limited() -> void:
	await Engine.get_main_loop().create_timer(0.5).timeout
	assert_true(AudioManager.play("ui_tap"), "first tap plays")
	assert_false(AudioManager.play("ui_tap"), "an immediate repeat is dropped")


func test_combo_pitch_rises_and_clamps() -> void:
	assert_eq(AudioManager.combo_pitch(0), 1.0, "step 0 is the file's pitch")
	assert_true(AudioManager.combo_pitch(1) > AudioManager.combo_pitch(0), "pitch rises with the combo")
	assert_eq(AudioManager.combo_pitch(999), AudioManager.combo_pitch(100), "long combos stay on the top rung")


func test_music_layers_loop() -> void:
	var music: Dictionary = GameData.get_table("audio").get("music", {})
	var folder: String = String(GameData.get_table("audio").get("music_folder", ""))
	for track_id: String in music.get("tracks", {}):
		for layer: Variant in music["tracks"][track_id].get("layers", []):
			var path: String = folder + String(layer.get("file", ""))
			assert_true(ResourceLoader.exists(path), "music layer %s exists" % path)
			var stream: AudioStreamWAV = load(path)
			assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s loops" % path)
