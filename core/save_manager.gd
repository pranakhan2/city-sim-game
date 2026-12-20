## Persists GameState as versioned JSON (autoload "SaveManager").
##
## - Loads [code]user://save.json[/code] once at startup (if present).
## - Autosaves a short while after any [signal EventBus.state_changed]
##   (debounced, so a burst of changes produces one write).
## - Saves when the window is closed and when a mobile app is backgrounded.
## - A missing file means "new game"; a corrupt file is moved aside to
##   [code]save.corrupt.json[/code] and the game starts fresh instead of crashing.
##
## File format: [code]{"version": SAVE_VERSION, "saved_at": unix_time, "state": GameState.to_save_dict()}[/code]
## When the format changes, bump SAVE_VERSION and add a step to [method _migrate].
extends Node

## Current save format version. Bump when the saved shape changes incompatibly.
## History: 1 = first release; 2 = residents (family entries gained life
## stages, gender, attraction... and the "household" system section was
## added - see family/household_migration.gd).
const SAVE_VERSION: int = 2

## Default save location.
const DEFAULT_SAVE_PATH: String = "user://save.json"

## Seconds to wait after the last change before autosaving.
const AUTOSAVE_DELAY_SECONDS: float = 2.0

## Where saves are read and written. Tests point this at a scratch file.
var save_path: String = DEFAULT_SAVE_PATH

## When false, state changes do not schedule autosaves (used by tests).
var autosave_enabled: bool = true

## True when the startup load found and loaded an existing save.
var loaded_existing_save: bool = false

var _autosave_timer: Timer


func _ready() -> void:
	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = AUTOSAVE_DELAY_SECONDS
	_autosave_timer.timeout.connect(save_game)
	add_child(_autosave_timer)
	loaded_existing_save = load_game()
	# Connect after loading so the load itself does not schedule a write.
	EventBus.state_changed.connect(_on_state_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


## True if a save file exists at [member save_path].
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Writes GameState to disk now. Returns true on success.
## Writes to a temporary file first so a crash mid-write cannot corrupt the save.
func save_game() -> bool:
	_autosave_timer.stop()
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"state": GameState.to_save_dict(),
	}
	var temp_path: String = save_path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot write %s (%s)" % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var rename_error: Error = DirAccess.rename_absolute(temp_path, save_path)
	if rename_error != OK:
		push_error("SaveManager: cannot replace %s (%s)" % [save_path, error_string(rename_error)])
		return false
	EventBus.game_saved.emit()
	return true


## Loads the save into GameState. Returns false (leaving a fresh game) when
## there is no save or it is unreadable; corrupt files are moved aside.
func load_game() -> bool:
	if not has_save():
		return false
	# JSON.new().parse (unlike JSON.parse_string) reports failure quietly,
	# because a corrupt save is an expected situation, not an engine error.
	var json: JSON = JSON.new()
	var parse_error: Error = json.parse(FileAccess.get_file_as_string(save_path))
	var parsed: Variant = json.data if parse_error == OK else null
	if not (parsed is Dictionary) or not (parsed.get("state") is Dictionary):
		_quarantine_corrupt_save()
		GameState.reset_to_new_game()
		return false
	var payload: Dictionary = _migrate(parsed)
	GameState.load_from_save_dict(payload["state"])
	return true


## Deletes the save file (e.g. before starting a new game). Returns true if
## nothing is left on disk afterwards.
func delete_save() -> bool:
	if not has_save():
		return true
	return DirAccess.remove_absolute(save_path) == OK


## Starts a brand-new game and saves it immediately.
func start_new_game() -> void:
	GameState.reset_to_new_game()
	save_game()


func _on_state_changed() -> void:
	if autosave_enabled:
		_autosave_timer.start()


## Upgrades older save payloads to SAVE_VERSION, one version at a time.
func _migrate(payload: Dictionary) -> Dictionary:
	var version: int = int(payload.get("version", 0))
	if version > SAVE_VERSION:
		push_warning("SaveManager: save is from a newer version (%d); loading what we understand." % version)
	if version < 2 and payload.get("state") is Dictionary:
		# The fixed starting family becomes a household of residents.
		payload["state"] = HouseholdMigration.migrate_state(payload["state"], GameData.get_table(Resident.FAMILY_TABLE))
		version = 2
	payload["version"] = SAVE_VERSION
	return payload


func _quarantine_corrupt_save() -> void:
	var backup_path: String = save_path.get_basename() + ".corrupt.json"
	push_warning("SaveManager: %s is corrupt; moved to %s and starting fresh." % [save_path, backup_path])
	DirAccess.rename_absolute(save_path, backup_path)
