## Player preferences that belong to the device, not the save game
## (static helpers; stored in [code]user://settings.cfg[/code]).
##
## Kept apart from SaveManager's save on purpose: resetting the save never
## resets someone's camera preferences. Today it holds camera options; add
## audio volumes here once the game has sound.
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


## Copies the camera preferences onto [param camera_rig].
static func apply_to_camera(camera_rig: CameraRig) -> void:
	camera_rig.rotate_sensitivity = get_rotate_sensitivity()
	camera_rig.invert_rotation = get_invert_rotation()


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
