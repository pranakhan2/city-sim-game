## Debug panel tab "Misc": screenshots (hide UI), sound, onboarding,
## build / platform info, the captured warnings and errors, and switching
## debug mode off.
class_name DebugMiscSection
extends RefCounted

const TITLE: String = "Misc"
const ORDER: int = 60

## Seconds the debug UI hides for a clean screenshot.
const HIDE_DEBUG_SECONDS: float = 5.0

const HIDE_UI_TEXT: String = "Hide game UI (HUD, panels - for screenshots)"
const HIDE_DEBUG_TEXT: String = "Hide debug UI for %d s"
const MUTE_TEXT: String = "Mute all audio"
const SKIP_ONBOARDING_TEXT: String = "Skip the first-time guide"
const RESTART_ONBOARDING_TEXT: String = "Restart the first-time guide"
const ONBOARDING_INFO: String = "Guide: %s"
const ONBOARDING_ACTIVE: String = "step %d of %d"
const ONBOARDING_OVER: String = "finished or skipped"
const ONBOARDING_RESTARTED: String = "First-time guide restarted"
const INFO_HEADING: String = "Build and device"
const LOG_HEADING: String = "Warnings and errors (last %d)"
const LOG_EMPTY: String = "Nothing logged since debug mode turned on."
const CLEAR_LOG_TEXT: String = "Clear"
const PRINT_LOG_TEXT: String = "Print to console"
const TURN_OFF_TEXT: String = "Turn debug mode off"

## Onboarding saved section that starts the guide from the beginning.
const ONBOARDING_FRESH: Dictionary = {"step": 0, "finished": false, "skipped": false}


## Registers the tab (called by DebugMode when debug mode first turns on).
static func register_debug_controls() -> void:
	DebugMode.register_section(TITLE, _build, ORDER)
	DebugMode.register_toggle(TITLE, HIDE_UI_TEXT, DebugMode.is_game_ui_hidden, DebugMode.set_game_ui_hidden)
	DebugMode.register_action(TITLE, HIDE_DEBUG_TEXT % roundi(HIDE_DEBUG_SECONDS),
		DebugMode.hide_overlay_for.bind(HIDE_DEBUG_SECONDS))
	DebugMode.register_toggle(TITLE, MUTE_TEXT, DebugMode.is_audio_muted, DebugMode.set_audio_muted)
	DebugMode.register_info(TITLE, "", func() -> String:
		return ONBOARDING_INFO % (ONBOARDING_ACTIVE % [Onboarding.get_step_number(), Onboarding.get_step_count()]
			if Onboarding.is_active() else ONBOARDING_OVER))
	DebugMode.register_action(TITLE, SKIP_ONBOARDING_TEXT, Onboarding.skip)
	DebugMode.register_action(TITLE, RESTART_ONBOARDING_TEXT, restart_onboarding)


## Starts the first-time guide again from its first step.
static func restart_onboarding() -> void:
	GameState.set_system_data(Onboarding.SYSTEM_KEY, ONBOARDING_FRESH.duplicate())
	DebugMode.reload_state_in_place()
	DebugMode.show_message(ONBOARDING_RESTARTED)


## Lines describing the build, engine, platform, renderer and screen.
static func build_info_lines() -> PackedStringArray:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var viewport: Viewport = tree.root if tree != null else null
	var lines: PackedStringArray = [
		"%s %s" % [GameInfo.get_title(), GameInfo.get_version_label()],
		"Godot %s" % Engine.get_version_info().get("string", "?"),
		DebugPerfMonitors.platform_summary(),
		DebugPerfMonitors.renderer_summary(),
	]
	if viewport != null:
		lines.append("Canvas %s, window %s, screen %s, scale %.2f" % [str(Vector2i(viewport.get_visible_rect().size)),
			str(DisplayServer.window_get_size()), str(DisplayServer.screen_get_size()), DisplayServer.screen_get_scale()])
		lines.append("Safe-area insets %s" % str(SafeArea.get_insets(viewport)))
	return lines


static func _build(container: VBoxContainer) -> void:
	container.add_child(DebugPanel.make_heading(INFO_HEADING))
	container.add_child(DebugPanel.make_label("\n".join(build_info_lines())))
	container.add_child(DebugPanel.make_heading(LOG_HEADING % DebugLogCapture.MAX_ENTRIES))
	var log_label: Label = DebugPanel.add_live_label(container, func() -> String:
		var entries: PackedStringArray = DebugMode.get_log_entries()
		return LOG_EMPTY if entries.is_empty() else "\n".join(entries))
	log_label.add_theme_font_size_override(&"font_size", UiStyle.pxi(UiStyle.SMALL))
	container.add_child(DebugPanel.make_button_row([
		[CLEAR_LOG_TEXT, DebugMode.clear_log],
		[PRINT_LOG_TEXT, func() -> void: print("\n".join(DebugMode.get_log_entries()))],
	]))
	container.add_child(HSeparator.new())
	container.add_child(DebugPanel.make_confirm_button(TURN_OFF_TEXT, DebugMode.set_enabled.bind(false, true)))
