## Player preferences that belong to the device, not the save game
## (static helpers; stored in [code]user://settings.cfg[/code]).
##
## Kept apart from SaveManager's save on purpose: resetting the save never
## resets someone's camera preferences. It holds camera options, the
## music / sound-effect volumes (applied by AudioManager), the interface
## size (applied by UiScale), the household's
## "Pause aging" choice and the debug
## mode's preferences (owned by DebugMode).
##
## Usage: [code]GameSettings.apply_to_camera(camera_rig)[/code] in any scene
## with a [CameraRig]; the settings panel calls the setters.
class_name GameSettings
extends RefCounted

## Where the preferences are stored.
const SETTINGS_PATH: String = "user://settings.cfg"

## ConfigFile section and keys.
const SECTION_CAMERA: String = "camera"
const KEY_ROTATE_SENSITIVITY: String = "rotate_sensitivity"
const KEY_INVERT_ROTATION: String = "invert_rotation"

## Defaults and the range offered by the settings slider.
const DEFAULT_ROTATE_SENSITIVITY: float = 1.0
const MIN_ROTATE_SENSITIVITY: float = 0.25
const MAX_ROTATE_SENSITIVITY: float = 2.5
const DEFAULT_INVERT_ROTATION: bool = false

## Audio section and keys. Volumes are linear 0..1 (0 = off).
const SECTION_AUDIO: String = "audio"
const KEY_MUSIC_VOLUME: String = "music_volume"
const KEY_SFX_VOLUME: String = "sfx_volume"
const DEFAULT_MUSIC_VOLUME: float = 0.6
const DEFAULT_SFX_VOLUME: float = 0.8
## The speaker button's "all sound off" switch (volumes are kept as they are).
const KEY_MUTED: String = "muted"
const DEFAULT_MUTED: bool = false

## Household section: "Pause aging" stops residents growing older (for
## players who don't want anyone to pass away).
const SECTION_FAMILY: String = "family"
const KEY_PAUSE_AGING: String = "pause_aging"
const DEFAULT_PAUSE_AGING: bool = false

## Display section: the Interface size step (index into
## UiScaleRules.SIZE_FACTORS).
const SECTION_DISPLAY: String = "display"
const KEY_INTERFACE_SIZE: String = "interface_size"

## Debug-mode section (see core/debug/debug_mode.gd). Keys are owned by
## DebugMode; values are read and written through the two helpers below.
const SECTION_DEBUG: String = "debug"

## Loaded once and kept, so scenes can read it cheaply.
static var _config: ConfigFile = null


## How strongly twist / right-drag / Q-E rotate the camera (1 = normal).
static func get_rotate_sensitivity() -> float:
	return clampf(float(_load().get_value(SECTION_CAMERA, KEY_ROTATE_SENSITIVITY, DEFAULT_ROTATE_SENSITIVITY)),
		MIN_ROTATE_SENSITIVITY, MAX_ROTATE_SENSITIVITY)


## Saves a new rotate sensitivity (clamped to the slider range).
static func set_rotate_sensitivity(value: float) -> void:
	_store(SECTION_CAMERA, KEY_ROTATE_SENSITIVITY, clampf(value, MIN_ROTATE_SENSITIVITY, MAX_ROTATE_SENSITIVITY))


## True if the two-finger twist (and right-drag) rotates the other way.
static func get_invert_rotation() -> bool:
	return bool(_load().get_value(SECTION_CAMERA, KEY_INVERT_ROTATION, DEFAULT_INVERT_ROTATION))


## Saves the invert-rotation choice.
static func set_invert_rotation(value: bool) -> void:
	_store(SECTION_CAMERA, KEY_INVERT_ROTATION, value)


## Music volume, linear 0..1. Use AudioManager.set_music_volume to change
## it (that also applies it to the mixer).
static func get_music_volume() -> float:
	return clampf(float(_load().get_value(SECTION_AUDIO, KEY_MUSIC_VOLUME, DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)


## Saves the music volume (clamped to 0..1).
static func set_music_volume(value: float) -> void:
	_store(SECTION_AUDIO, KEY_MUSIC_VOLUME, clampf(value, 0.0, 1.0))


## Sound-effects volume, linear 0..1 (see [method get_music_volume]).
static func get_sfx_volume() -> float:
	return clampf(float(_load().get_value(SECTION_AUDIO, KEY_SFX_VOLUME, DEFAULT_SFX_VOLUME)), 0.0, 1.0)


## Saves the sound-effects volume (clamped to 0..1).
static func set_sfx_volume(value: float) -> void:
	_store(SECTION_AUDIO, KEY_SFX_VOLUME, clampf(value, 0.0, 1.0))


## True if the player switched all sound off with the speaker button. Use
## AudioManager.set_muted to change it (that also applies it to the mixer).
static func get_muted() -> bool:
	return bool(_load().get_value(SECTION_AUDIO, KEY_MUTED, DEFAULT_MUTED))


## Saves the speaker button's on/off choice.
static func set_muted(muted: bool) -> void:
	_store(SECTION_AUDIO, KEY_MUTED, muted)


## True when residents should not age (Settings > Pause aging).
static func is_aging_paused() -> bool:
	return bool(_load().get_value(SECTION_FAMILY, KEY_PAUSE_AGING, DEFAULT_PAUSE_AGING))


## Saves the Pause aging choice.
static func set_aging_paused(paused: bool) -> void:
	_store(SECTION_FAMILY, KEY_PAUSE_AGING, paused)


## The chosen Interface size step (see [UiScaleRules]). Use
## UiScale.set_interface_size to change it (that also applies it).
static func get_interface_size() -> int:
	return clampi(int(_load().get_value(SECTION_DISPLAY, KEY_INTERFACE_SIZE, UiScaleRules.RECOMMENDED_SIZE)),
		0, UiScaleRules.SIZE_FACTORS.size() - 1)


## Saves the Interface size step.
static func set_interface_size(index: int) -> void:
	_store(SECTION_DISPLAY, KEY_INTERFACE_SIZE, clampi(index, 0, UiScaleRules.SIZE_FACTORS.size() - 1))


## Copies the camera preferences onto [param camera_rig].
static func apply_to_camera(camera_rig: CameraRig) -> void:
	camera_rig.rotate_sensitivity = get_rotate_sensitivity()
	camera_rig.invert_rotation = get_invert_rotation()


## A debug-mode preference ([param fallback] if it was never stored).
## Debug preferences live here, not in the save, so loading a test save or
## resetting the game never switches debug mode off.
static func get_debug_setting(key: String, fallback: Variant) -> Variant:
	return _load().get_value(SECTION_DEBUG, key, fallback)


## True if the debug-mode preference [param key] was ever stored.
static func has_debug_setting(key: String) -> bool:
	return _load().has_section_key(SECTION_DEBUG, key)


## Saves a debug-mode preference.
static func set_debug_setting(key: String, value: Variant) -> void:
	_store(SECTION_DEBUG, key, value)


static func _load() -> ConfigFile:
	if _config == null:
		_config = ConfigFile.new()
		# A missing file just means "all defaults".
		_config.load(SETTINGS_PATH)
	return _config


static func _store(section: String, key: String, value: Variant) -> void:
	var config: ConfigFile = _load()
	config.set_value(section, key, value)
	var error: Error = config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("GameSettings: could not save %s (%s)" % [SETTINGS_PATH, error_string(error)])
