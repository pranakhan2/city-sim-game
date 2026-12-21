## Smoke tests for AudioManager: every sound id in data/audio.json has a
## file and plays, unknown ids are harmless, rate limiting works, and the
## music tracks compose, the buses route to Master, the ambience files
## exist and scatter, and the speaker mute works. Runs on the dummy
## audio driver (silent).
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


func test_music_tracks_compose() -> void:
	var audio: Dictionary = GameData.get_table("audio")
	var folder: String = String(audio.get("music_folder", ""))
	for track_id: String in audio["music"]["tracks"]:
		var track: Dictionary = audio["music"]["tracks"][track_id]
		var deck: MusicDeck = MusicDeck.new()
		deck.setup(track_id, track, folder, &"Music")
		assert_eq(deck.get_voice_count(), (track["voices"] as Array).size(), "%s: every voice's samples load" % track_id)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 1
		var notes: Array[Dictionary] = deck.plan_bars_for_test(16, rng)
		assert_true(notes.size() > 16, "%s: 16 bars plan plenty of notes" % track_id)
		var ordered: bool = true
		for i: int in range(1, notes.size()):
			ordered = ordered and float(notes[i]["at"]) >= float(notes[i - 1]["at"])
		assert_true(ordered, "%s: notes are planned in time order" % track_id)
		deck.free()


## Regression for the silent web build: every game bus must send to Master
## and Master must stay bus 0 (a bus created in front of Master wired a
## feedback loop into Godot's web mixer, which Web Audio silences).
func test_buses_send_to_master() -> void:
	assert_eq(AudioServer.get_bus_name(0), "Master", "Master is bus 0")
	for bus_name: StringName in [&"Music", &"SFX", &"Ambience"]:
		var index: int = AudioServer.get_bus_index(bus_name)
		assert_true(index > 0, "bus %s exists after Master" % bus_name)
		assert_eq(AudioServer.get_bus_send(index), &"Master", "bus %s sends to Master" % bus_name)


func test_ambience_files_exist() -> void:
	var ambience: Dictionary = GameData.get_table("audio").get("ambience", {})
	var folder: String = String(ambience.get("folder", ""))
	assert_true(not ambience.get("soundscapes", {}).is_empty(), "soundscapes are defined")
	for scape_id: String in ambience["soundscapes"]:
		var scape: Dictionary = ambience["soundscapes"][scape_id]
		for bed: Variant in scape.get("beds", []):
			# Beds are crossfaded pass by pass, not engine loops (see AmbiencePlayer).
			assert_true(ResourceLoader.exists(folder + String(bed["file"])), "%s bed %s exists" % [scape_id, bed["file"]])
		for event: Variant in scape.get("events", []):
			for file: Variant in event.get("files", []):
				assert_true(ResourceLoader.exists(folder + String(file)), "%s event file %s exists" % [scape_id, file])
		if scape.has("traffic"):
			assert_true(ResourceLoader.exists(folder + String(scape["traffic"]["file"])), "%s traffic file exists" % scape_id)


func test_ambience_scatters_events() -> void:
	var player: AmbiencePlayer = AudioManager.get_ambience()
	var previous: String = player.soundscape_id
	var played: Array[String] = []
	var on_played: Callable = func(file: String) -> void: played.append(file)
	player.event_played.connect(on_played)
	player.set_soundscape("home")
	# Run the scattering clock well past the longest interval.
	for i: int in 120:
		player._process(1.0)
	player.event_played.disconnect(on_played)
	player.set_soundscape(previous)
	assert_true(played.size() > 0, "home ambience scattered some one-shots")


func test_speaker_mute_silences_game_buses_only() -> void:
	var was_muted: bool = AudioManager.is_muted()
	AudioManager.set_muted(true)
	for bus_name: StringName in [&"Music", &"SFX", &"Ambience"]:
		assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus_name)), "%s muted" % bus_name)
	assert_false(AudioServer.is_bus_mute(0), "Master is left alone (debug / background mutes use it)")
	AudioManager.set_muted(false)
	assert_false(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "SFX back on")
	AudioManager.set_muted(was_muted)
