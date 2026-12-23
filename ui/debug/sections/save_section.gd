## Debug panel tab "Save": save / reload / reset, ready-made test saves
## ([DebugPresets]) and export / import of the save as JSON text.
##
## Anything that replaces the game asks for a second tap first, then opens
## the city on the new state. Export prints the JSON to the console (the
## browser console on the web), tries the clipboard and also shows it in
## the text box so it can be selected by hand if the browser refused.
class_name DebugSaveSection
extends RefCounted

const TITLE: String = "Save"
const ORDER: int = 50

const SAVE_TEXT: String = "Save now"
const SAVED: String = "Saved"
const SAVE_FAILED: String = "Save failed - see the Log tab"
const RELOAD_TEXT: String = "Reload save from disk"
const NO_SAVE: String = "There is no save on disk yet"
const RESET_TEXT: String = "Reset save (new game)"
const PRESETS_HEADING: String = "Test saves (replace your game)"
const PRESET_TEXT: String = "Load: %s"
const LOADED: String = "Loaded: %s"
const EXPORT_HEADING: String = "Export / import JSON"
const EXPORT_TEXT: String = "Export save JSON"
const EXPORTED: String = "Save JSON copied and printed to the console"
const EXPORTED_PRINTED: String = "Save JSON printed to the console and shown below (clipboard only if allowed)"
const PASTE_TEXT: String = "Paste from clipboard"
const IMPORT_TEXT: String = "Import the JSON above"
const IMPORTED: String = "Save imported"
const IMPORT_INVALID: String = "That text is not a save (needs a JSON object with \"state\")"
const PLACEHOLDER: String = "Paste a save's JSON here (from Export)"

## Height of the JSON text box.
const TEXT_BOX_HEIGHT: float = 160.0


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)
	DebugMode.register_action(TITLE, SAVE_TEXT, save_now)


## Writes the save now.
static func save_now() -> void:
	DebugMode.show_message(SAVED if SaveManager.save_game() else SAVE_FAILED)


## Throws away unsaved changes and loads the save file again.
static func reload_from_disk() -> void:
	if not SaveManager.has_save():
		DebugMode.show_message(NO_SAVE)
		return
	SaveManager.load_game()
	SceneRouter.go_to_city()


## Starts a brand-new game (like Settings > Reset save) and opens the city.
static func reset_save() -> void:
	SaveManager.start_new_game()
	SceneRouter.go_to_city()


## The save as pretty JSON text (same format SaveManager writes).
static func export_json() -> String:
	return JSON.stringify({
		"version": SaveManager.SAVE_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"state": GameState.to_save_dict(),
	}, "\t")


## Parses save JSON (a whole save file, or just its "state"); returns the
## state dictionary, or {} if the text is not a save.
static func parse_save_json(text: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(text.strip_edges()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if data.get("state") is Dictionary:
		return data["state"]
	# A bare state (e.g. pasted from GameState.to_save_dict()).
	if data.has("resources") or data.has("buildings"):
		return data
	return {}


static func _load_preset(preset_id: String) -> void:
	DebugMode.replace_game_state(DebugPresets.build_state(preset_id))
	DebugMode.show_message(LOADED % DebugPresets.get_preset_name(preset_id))


static func _build(container: VBoxContainer) -> void:
	container.add_child(DebugPanel.make_confirm_button(RELOAD_TEXT, reload_from_disk))
	container.add_child(DebugPanel.make_confirm_button(RESET_TEXT, reset_save))
	container.add_child(DebugPanel.make_heading(PRESETS_HEADING))
	for preset_id: String in DebugPresets.get_preset_ids():
		container.add_child(DebugPanel.make_confirm_button(PRESET_TEXT % DebugPresets.get_preset_name(preset_id),
			_load_preset.bind(preset_id)))
	container.add_child(DebugPanel.make_heading(EXPORT_HEADING))
	var text_box: TextEdit = TextEdit.new()
	text_box.custom_minimum_size.y = TEXT_BOX_HEIGHT
	text_box.placeholder_text = PLACEHOLDER
	text_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_box.add_theme_font_size_override(&"font_size", UiStyle.pxi(UiStyle.SMALL))
	container.add_child(DebugPanel.make_button(EXPORT_TEXT, func() -> void:
		var text: String = export_json()
		text_box.text = text
		DebugMode.show_message(EXPORTED if DebugMode.share_text(text) else EXPORTED_PRINTED)))
	container.add_child(text_box)
	container.add_child(DebugPanel.make_button_row([
		[PASTE_TEXT, func() -> void:
			if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
				text_box.text = DisplayServer.clipboard_get()],
	]))
	container.add_child(DebugPanel.make_confirm_button(IMPORT_TEXT, func() -> void:
		var state: Dictionary = parse_save_json(text_box.text)
		if state.is_empty():
			DebugMode.show_message(IMPORT_INVALID)
			return
		DebugMode.replace_game_state(state)
		DebugMode.show_message(IMPORTED)))
