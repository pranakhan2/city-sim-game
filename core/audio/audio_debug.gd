## Debug panel tab "Sound": what the audio system is doing right now, so a
## playtester on any device (e.g. an iPad web build that stays silent) can
## read out exactly what the browser and the mixer report, and test each
## part on its own. Registered by AudioManager at start-up (the registry
## accepts sections before debug mode is switched on).
class_name AudioDebug
extends RefCounted

const TITLE: String = "Sound"
const ORDER: int = 55

const TEST_TONE_TEXT: String = "Play test tone (browser, bypasses the game mixer)"
const TEST_SFX_TEXT: String = "Play a game sound (SFX bus)"
const TEST_BELL_TEXT: String = "Play a music bell (Music bus)"
const UNLOCK_TEXT: String = "Try to resume audio now"
const MUTE_TEXT: String = "Sound off (speaker button)"
const TEST_TONE_DONE: String = "Test tone sent - heard it?"
const TEST_TONE_FAILED: String = "No audio context to play on"
const NOT_WEB: String = "Test tone is web-only; desktop audio uses the %s driver"

## Sound the "Play a game sound" button plays.
const TEST_SFX_ID: String = "level_up"
const TEST_BELL_ID: String = "star_earned"

## Values of the project setting below (the web build overrides it to Sample).
const PLAYBACK_TYPE_NAMES: PackedStringArray = ["Stream", "Sample"]
const PLAYBACK_SETTING: String = "audio/general/default_playback_type"


## Adds the tab and its lines.
static func register() -> void:
	DebugMode.register_section(TITLE, Callable(), ORDER)
	DebugMode.register_info(TITLE, "Browser audio", WebAudio.describe)
	DebugMode.register_info(TITLE, "Engine", describe_engine)
	DebugMode.register_info(TITLE, "Mixer", describe_buses)
	DebugMode.register_info(TITLE, "Playing", describe_playing)
	DebugMode.register_toggle(TITLE, MUTE_TEXT, AudioManager.is_muted, AudioManager.set_muted)
	DebugMode.register_action(TITLE, TEST_TONE_TEXT, play_test_tone)
	DebugMode.register_action(TITLE, TEST_SFX_TEXT, func() -> void: AudioManager.play(TEST_SFX_ID))
	DebugMode.register_action(TITLE, TEST_BELL_TEXT, func() -> void: AudioManager.play(TEST_BELL_ID))
	DebugMode.register_action(TITLE, UNLOCK_TEXT, WebAudio.try_unlock)


## Plays the browser-level tone and says whether it could.
static func play_test_tone() -> void:
	if not WebAudio.is_web():
		DebugMode.show_message(NOT_WEB % AudioServer.get_driver_name())
		return
	DebugMode.show_message(TEST_TONE_DONE if WebAudio.play_test_tone() else TEST_TONE_FAILED)


## Driver, mix rate, playback type and whether the game has seen a gesture.
static func describe_engine() -> String:
	var playback: int = int(ProjectSettings.get_setting(PLAYBACK_SETTING, 0))
	var playback_name: String = PLAYBACK_TYPE_NAMES[playback] if playback >= 0 and playback < PLAYBACK_TYPE_NAMES.size() else str(playback)
	return "%s driver, %d Hz mix, playback setting %s (web default: Sample), game unlocked: %s" % [
		AudioServer.get_driver_name(), roundi(AudioServer.get_mix_rate()), playback_name,
		"yes" if AudioManager.is_unlocked() else "waiting for first tap"]


## Every bus with its volume and mute state.
static func describe_buses() -> String:
	var parts: PackedStringArray = []
	for index: int in AudioServer.bus_count:
		parts.append("%s %.0f dB%s" % [AudioServer.get_bus_name(index), AudioServer.get_bus_volume_db(index),
			" (muted)" if AudioServer.is_bus_mute(index) else ""])
	return ", ".join(parts)


## Current music track and ambience soundscape.
static func describe_playing() -> String:
	var track: String = AudioManager.get_current_track()
	var soundscape: String = AudioManager.get_current_soundscape()
	return "music '%s', ambience '%s'" % [track if not track.is_empty() else "none",
		soundscape if not soundscape.is_empty() else "none"]
