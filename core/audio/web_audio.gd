## Bridge to the web page's audio helper (a script in the web export's
## head include, see export_presets.cfg). Static helpers; everything is a
## harmless no-op on desktop and mobile builds.
##
## Why it exists: browsers only start sound from inside a real tap / click /
## key handler, and Godot's own resume runs on touchstart, which iPhone and
## iPad WebKit do not accept as a gesture for audio. The page helper
## resumes the engine's AudioContext synchronously on every tap, asks iOS
## for "playback" audio (so the silent switch does not mute the game) and
## reports what the browser says. This class reads that report for the
## "Tap to enable sound" chip ([SoundUnlockChip]) and the debug panel.
class_name WebAudio
extends RefCounted

## Context states reported by the browser.
const STATE_RUNNING: String = "running"
## Reported when the page helper is missing (not a web build, or an export
## without the head include).
const STATE_NO_HELPER: String = "no helper"

const STATUS_JS: String = "window.gameAudioStatus ? window.gameAudioStatus() : ''"
const UNLOCK_JS: String = "window.gameAudioUnlock && window.gameAudioUnlock()"
const TEST_TONE_JS: String = "window.gameAudioTestTone ? window.gameAudioTestTone() : false"


## True on the web build (the only place the helper exists).
static func is_web() -> bool:
	return OS.has_feature("web")


## The helper's report: {"state", "rate", "unlockAttempts", "refusals",
## "lastGesture", "session", "silentElement", "hidden", "worklet", ...}.
## Empty off the web; {"state": "no helper"} if the page lacks the helper.
static func get_status() -> Dictionary:
	if not is_web():
		return {}
	var raw: Variant = JavaScriptBridge.eval(STATUS_JS, true)
	var parsed: Variant = JSON.parse_string(String(raw)) if raw is String and not String(raw).is_empty() else null
	return parsed if parsed is Dictionary else {"state": STATE_NO_HELPER}


## The AudioContext state ("running", "suspended", "interrupted"...), or ""
## off the web.
static func get_context_state() -> String:
	return String(get_status().get("state", ""))


## True when the browser is actually playing our audio (always true off the web).
static func is_running() -> bool:
	if not is_web():
		return true
	var state: String = get_context_state()
	# Without the helper we cannot know; assume Godot's own resume worked.
	return state == STATE_RUNNING or state == STATE_NO_HELPER


## True while the page is in a background tab / the app is hidden.
static func is_page_hidden() -> bool:
	return is_web() and bool(get_status().get("hidden", false))


## Best-effort resume from game code. Note: this runs a frame after the tap,
## outside the browser's gesture handler, so strict browsers may refuse it;
## the page helper already resumed audio inside the tap itself.
static func try_unlock() -> void:
	if is_web():
		JavaScriptBridge.eval(UNLOCK_JS, true)


## Plays a short tone directly through the browser, bypassing the engine's
## mixer. Returns false if there is no audio context to play it on.
static func play_test_tone() -> bool:
	if not is_web():
		return false
	return bool(JavaScriptBridge.eval(TEST_TONE_JS, true))


## One line for the debug panel, e.g. "running, 48000 Hz, session playback".
static func describe() -> String:
	if not is_web():
		return "not a web build (%s driver)" % AudioServer.get_driver_name()
	var status: Dictionary = get_status()
	if String(status.get("state", "")) == STATE_NO_HELPER:
		return "context state unknown (page helper missing)"
	return "%s, %d Hz, unlock tries %d (refused %d), last gesture '%s', session %s, silent element %s, worklet %s" % [
		status.get("state", "?"), int(status.get("rate", 0)), int(status.get("unlockAttempts", 0)),
		int(status.get("refusals", 0)), status.get("lastGesture", ""), status.get("session", "?"),
		status.get("silentElement", "?"), "yes" if bool(status.get("worklet", false)) else "no"]
