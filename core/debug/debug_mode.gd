## Debug / playtest mode (autoload "DebugMode").
##
## Gives testers a floating bug button and a panel of tools (performance,
## game speed, resources, mini-game shortcuts, test saves, family needs...)
## in every scene, including release and web builds - but only once it has
## been switched on, so normal players never see it.
##
## Ways to switch it on:
## - automatically in debug (editor) builds when the game's own main scene
##   boots (not tool / test scenes, so screenshots and tests stay clean);
## - tap the version label on the main menu 7 times quickly
##   ([method attach_unlock_gesture]) - the main path on phones and in the
##   hosted web build;
## - web: open the page with [code]?debug=1[/code] ([code]?debug=0[/code] forces it off);
## - command line: [code]-- --debug-mode[/code] ([code]-- --no-debug-mode[/code] forces it off).
## The gesture and the panel's "Turn debug mode off" button are remembered in
## user://settings.cfg ([GameSettings]); the URL and command-line switches
## only last for that run. While off, nothing is created, nothing is
## processed and nothing is drawn.
##
## Any system can add its own controls through the registry - see
## [method register_section], [method register_action], [method register_toggle],
## [method register_slider] and [method register_info] (docs/ARCHITECTURE.md,
## "Debug mode"). Registering costs nothing while debug mode is off.
extends Node

## Debug mode was switched on or off.
signal enabled_changed(enabled: bool)

## Settings keys (section "debug" of user://settings.cfg).
const SETTING_ENABLED: String = "enabled"
const SETTING_PERF_READOUT: String = "perf_readout"
const SETTING_BUTTON_POSITION: String = "button_position"

## Command-line user arguments (after "--").
const ARG_ON: String = "--debug-mode"
const ARG_OFF: String = "--no-debug-mode"

## Web URL query parameter, and the values meaning on / off.
const URL_PARAMETER: String = "debug"
const URL_ON_VALUES: PackedStringArray = ["1", "true", "on", "yes"]
const URL_OFF_VALUES: PackedStringArray = ["0", "false", "off", "no"]

## Boot scenes under these folders never auto-enable debug mode (tests,
## screenshot runner) unless the command line asks for it.
const QUIET_SCENE_PREFIXES: PackedStringArray = ["res://tools/", "res://tests/"]

## Hidden gesture: this many taps, each within the gap of the previous one.
const UNLOCK_TAP_COUNT: int = 7
const UNLOCK_TAP_GAP_MSEC: int = 700
## The tap area added over the (small) version label is at least this big.
const UNLOCK_HIT_MIN_SIZE: Vector2 = Vector2(96, 64)

## Game speeds offered by the panel (Engine.time_scale values).
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 5.0, 20.0]

## Scripts that add the built-in sections (and other systems' sections),
## loaded the first time debug mode turns on. Each has
## [code]static func register_debug_controls() -> void[/code]. Systems may
## instead call the register_* functions from their own code at any time.
const PROVIDER_SCRIPTS: PackedStringArray = [
	"res://ui/debug/sections/performance_section.gd",
	"res://ui/debug/sections/time_section.gd",
	"res://ui/debug/sections/economy_section.gd",
	"res://ui/debug/sections/minigame_section.gd",
	"res://ui/debug/sections/save_section.gd",
	"res://ui/debug/sections/misc_section.gd",
	"res://family/family_debug.gd",
]

## Messages.
const MESSAGE_ON: String = "Debug mode on"
const MESSAGE_ALREADY_ON: String = "Debug mode is already on"
const MESSAGE_OFF: String = "Debug mode off - tap the version 7 times to bring it back"

## The registered sections and controls (see [DebugRegistry]).
var registry: DebugRegistry = DebugRegistry.new()

## Frame times over the last few seconds (fed only while enabled).
var frame_stats: DebugFrameStats = DebugFrameStats.new()

var _enabled: bool = false
var _providers_loaded: bool = false
var _overlay: DebugOverlay = null
var _log_capture: DebugLogCapture = null
var _last_frame_usec: int = 0

## Requested game speed (0 = paused). Applied to Engine.time_scale.
var _speed: float = 1.0
## Frames left to run at normal speed while paused ("Step a frame").
var _step_frames_left: int = 0

var _audio_muted: bool = false
var _game_ui_hidden: bool = false
## CanvasLayers this mode hid, so only those are shown again.
var _hidden_layers: Array[CanvasLayer] = []

## Hidden-gesture progress.
var _unlock_taps: int = 0
var _last_unlock_tap_msec: int = -UNLOCK_TAP_GAP_MSEC


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_unhandled_input(false)
	# The boot scene is only known once the autoloads are ready.
	_apply_startup_state.call_deferred()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	if _last_frame_usec > 0:
		frame_stats.add_sample(float(now_usec - _last_frame_usec) / 1000.0, now_usec / 1000)
	_last_frame_usec = now_usec
	if _step_frames_left > 0:
		_step_frames_left -= 1
	_apply_speed()


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3 or key.keycode == KEY_QUOTELEFT:
		toggle_panel()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# AudioManager unmutes the master bus when the window regains focus;
	# keep the debug mute on top of that.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _audio_muted:
		_apply_mute.call_deferred()


# --- Switching on and off ------------------------------------------------------------

## True while debug mode is on.
func is_enabled() -> bool:
	return _enabled


## Switches debug mode on or off. [param remember] stores the choice in the
## settings file so it survives a restart (the gesture and the panel do;
## URL / command-line switches do not).
func set_enabled(enabled: bool, remember: bool = true) -> void:
	if remember:
		GameSettings.set_debug_setting(SETTING_ENABLED, enabled)
	if enabled == _enabled:
		return
	_enabled = enabled
	if enabled:
		_switch_on()
	else:
		_switch_off()
	enabled_changed.emit(enabled)


## Makes [param control] (the main menu's version label) the hidden switch:
## tapping it [constant UNLOCK_TAP_COUNT] times quickly turns debug mode on.
## Adds a transparent, finger-sized tap area centred on it; the label itself
## and its layout are left alone.
func attach_unlock_gesture(control: Control) -> void:
	var hit_area: Control = Control.new()
	hit_area.name = "DebugUnlockArea"
	hit_area.mouse_filter = Control.MOUSE_FILTER_STOP
	hit_area.set_anchors_preset(Control.PRESET_CENTER)
	hit_area.offset_left = -UNLOCK_HIT_MIN_SIZE.x / 2.0
	hit_area.offset_right = UNLOCK_HIT_MIN_SIZE.x / 2.0
	hit_area.offset_top = -UNLOCK_HIT_MIN_SIZE.y / 2.0
	hit_area.offset_bottom = UNLOCK_HIT_MIN_SIZE.y / 2.0
	var pointer: MinigamePointer = MinigamePointer.new()
	hit_area.gui_input.connect(func(event: InputEvent) -> void:
		if MinigamePointer.is_pointer_event(event):
			hit_area.accept_event()
		if pointer.read(event) == MinigamePointer.Phase.PRESS:
			_on_unlock_tap())
	control.add_child(hit_area)


# --- Registry (see DebugRegistry; docs/ARCHITECTURE.md "Debug mode") ------------------

## Creates or updates a panel tab. [param builder](container: VBoxContainer)
## may add custom controls after the tab's registered entries each time it
## is shown. Lower [param order] comes first. [param visible_when]() -> bool
## hides the tab when it does not apply.
func register_section(title: String, builder: Callable = Callable(), order: int = DebugRegistry.DEFAULT_ORDER,
		visible_when: Callable = Callable()) -> void:
	registry.register_section(title, builder, order, visible_when)


## Adds a button to [param section] that calls [param on_pressed]().
func register_action(section: String, label: String, on_pressed: Callable) -> void:
	registry.register_action(section, label, on_pressed)


## Adds an on/off switch: [param getter]() -> bool, [param setter](bool).
func register_toggle(section: String, label: String, getter: Callable, setter: Callable) -> void:
	registry.register_toggle(section, label, getter, setter)


## Adds a slider: [param getter]() -> float, [param setter](float).
func register_slider(section: String, label: String, min_value: float, max_value: float, step: float,
		getter: Callable, setter: Callable) -> void:
	registry.register_slider(section, label, min_value, max_value, step, getter, setter)


## Adds a live read-only line: [param getter]() -> String.
func register_info(section: String, label: String, getter: Callable) -> void:
	registry.register_info(section, label, getter)


## Removes a whole tab.
func unregister_section(title: String) -> void:
	registry.unregister_section(title)


# --- Overlay ------------------------------------------------------------------------

## Opens or closes the debug panel (F3 / backquote, or the bug button).
func toggle_panel() -> void:
	if _overlay != null:
		_overlay.toggle_panel()


## True while the panel is open.
func is_panel_open() -> bool:
	return _overlay != null and _overlay.is_panel_open()


## Shows a short message on the debug layer (works in every scene).
func show_message(text: String) -> void:
	if _overlay != null:
		_overlay.show_message(text)


## True if the compact performance readout is on screen.
func is_perf_readout_visible() -> bool:
	return bool(GameSettings.get_debug_setting(SETTING_PERF_READOUT, false))


## Shows or hides the compact performance readout (remembered).
func set_perf_readout_visible(readout_visible: bool) -> void:
	GameSettings.set_debug_setting(SETTING_PERF_READOUT, readout_visible)
	if _overlay != null:
		_overlay.set_perf_readout_visible(readout_visible)


## Moves the performance readout to the next screen corner (remembered).
func cycle_perf_readout_corner() -> void:
	if _overlay != null:
		_overlay.cycle_perf_corner()


## Prints [param text] to the console (the browser console on the web) and
## tries to put it on the clipboard. Returns true only when the copy surely
## worked: on the web the browser may refuse without telling Godot (no
## recent user gesture, or an iframe without clipboard permission), so it
## returns false there even though it tried - which is why the text is
## always printed too. Call it from a button press.
func share_text(text: String) -> bool:
	print(text)
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return false
	DisplayServer.clipboard_set(text)
	return not OS.has_feature("web")


## Replaces the whole game with [param state] (a GameState.to_save_dict()
## dictionary: a preset, an imported save...), saves it and opens the city
## so every view starts from the new state.
func replace_game_state(state: Dictionary) -> void:
	GameState.load_from_save_dict(state)
	SaveManager.save_game()
	SceneRouter.go_to_city()


## Re-applies the current state in place (every system reloads from
## GameState, as after a load) without changing scene - after debug edits
## to saved data such as the level or the onboarding section.
func reload_state_in_place() -> void:
	GameState.load_from_save_dict(GameState.to_save_dict())


## Hides every piece of debug UI for [param seconds] of real time (for clean
## screenshots), then brings it back.
func hide_overlay_for(seconds: float) -> void:
	if _overlay != null:
		_overlay.hide_for(seconds)


## Saved bug-button position as a share of the screen (x, y in 0..1), or
## [param fallback] if it was never moved.
func get_button_position(fallback: Vector2) -> Vector2:
	var stored: Variant = GameSettings.get_debug_setting(SETTING_BUTTON_POSITION, fallback)
	return stored if stored is Vector2 else fallback


## Remembers where the tester dragged the bug button.
func set_button_position(share_of_screen: Vector2) -> void:
	GameSettings.set_debug_setting(SETTING_BUTTON_POSITION, share_of_screen)


## The captured warnings and errors (empty before debug mode was on).
func get_log_entries() -> PackedStringArray:
	return _log_capture.get_entries() if _log_capture != null else PackedStringArray()


## Forgets the captured warnings and errors.
func clear_log() -> void:
	if _log_capture != null:
		_log_capture.clear()


# --- Game speed ---------------------------------------------------------------------

## Sets the game speed: 0 pauses game time, 1 is normal, up to 20x.
## Uses Engine.time_scale, so UI input keeps working; the debug panel's own
## animations ignore the scale.
func set_game_speed(scale: float) -> void:
	_speed = maxf(scale, 0.0)
	_step_frames_left = 0
	_apply_speed()


## The requested game speed (0 = paused).
func get_game_speed() -> float:
	return _speed


## While paused, runs exactly one frame at normal speed.
func step_frame() -> void:
	if _speed > 0.0:
		return
	_step_frames_left = 1
	Engine.time_scale = 1.0


## Applies the requested speed. While paused, a scene fade still runs at
## normal speed: SceneRouter waits for its fade tween, which would otherwise
## never finish and leave the screen black.
func _apply_speed() -> void:
	var running: bool = _step_frames_left > 0 or (_speed == 0.0 and SceneRouter.is_transitioning())
	Engine.time_scale = 1.0 if running else _speed


# --- Screenshots and sound ----------------------------------------------------------

## True while the game's own UI layers are hidden.
func is_game_ui_hidden() -> bool:
	return _game_ui_hidden


## Hides (or shows again) every CanvasLayer of the current scene - HUD,
## menus, toasts, mini-game overlays - for screenshots. Stays on across
## scene changes until switched off.
func set_game_ui_hidden(hidden: bool) -> void:
	_game_ui_hidden = hidden
	if hidden:
		_hide_scene_layers()
	else:
		_show_hidden_layers()


## True while all game audio is muted by debug mode.
func is_audio_muted() -> bool:
	return _audio_muted


## Mutes or unmutes all game audio (the master bus) without touching the
## player's volume settings.
func set_audio_muted(muted: bool) -> void:
	_audio_muted = muted
	_apply_mute()


func _apply_mute() -> void:
	AudioServer.set_bus_mute(0, _audio_muted)


func _hide_scene_layers() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	for node: Node in scene.find_children("*", "CanvasLayer", true, false):
		var layer: CanvasLayer = node as CanvasLayer
		if layer.visible:
			layer.visible = false
			_hidden_layers.append(layer)


func _show_hidden_layers() -> void:
	for layer: CanvasLayer in _hidden_layers:
		if is_instance_valid(layer):
			layer.visible = true
	_hidden_layers.clear()


func _on_scene_changed(_scene_path: String) -> void:
	_hidden_layers.clear()
	if _game_ui_hidden:
		# The new scene builds some layers in its own _ready / deferred calls.
		get_tree().process_frame.connect(_hide_scene_layers, CONNECT_ONE_SHOT)


# --- Internals ----------------------------------------------------------------------

func _apply_startup_state() -> void:
	var choice: Array = _startup_choice()
	if bool(choice[0]):
		set_enabled(true, false)
		print("DebugMode: on (%s)" % choice[1])


## [on: bool, reason: String]: the command line, then the URL, then the
## remembered choice, then the build default.
func _startup_choice() -> Array:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has(ARG_OFF):
		return [false, ARG_OFF]
	if args.has(ARG_ON):
		return [true, ARG_ON]
	if _is_quiet_boot_scene():
		return [false, "tool or test scene"]
	var url_choice: Variant = _url_choice()
	if url_choice != null:
		return [bool(url_choice), "?%s= in the page URL" % URL_PARAMETER]
	if GameSettings.has_debug_setting(SETTING_ENABLED):
		return [bool(GameSettings.get_debug_setting(SETTING_ENABLED, false)), "remembered in settings"]
	return [OS.is_debug_build() and DisplayServer.get_name() != "headless", "debug build"]


## true / false from the page's ?debug= parameter, or null if absent (or not web).
func _url_choice() -> Variant:
	if not OS.has_feature("web"):
		return null
	var script: String = "(function(){try{return new URLSearchParams(window.location.search).get('%s')||'';}catch(e){return '';}})()" % URL_PARAMETER
	var value: String = String(JavaScriptBridge.eval(script, true)).to_lower()
	if URL_ON_VALUES.has(value):
		return true
	if URL_OFF_VALUES.has(value):
		return false
	return null


func _is_quiet_boot_scene() -> bool:
	var scene: Node = get_tree().current_scene
	var path: String = scene.scene_file_path if scene != null else ""
	for prefix: String in QUIET_SCENE_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false


func _switch_on() -> void:
	_load_providers()
	_log_capture = DebugLogCapture.new()
	OS.add_logger(_log_capture)
	frame_stats.clear()
	_last_frame_usec = 0
	_overlay = DebugOverlay.new()
	add_child(_overlay)
	_overlay.set_perf_readout_visible(is_perf_readout_visible())
	if not SceneRouter.scene_changed.is_connected(_on_scene_changed):
		SceneRouter.scene_changed.connect(_on_scene_changed)
	set_process(true)
	set_process_unhandled_input(true)


func _switch_off() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	set_game_speed(1.0)
	Engine.time_scale = 1.0
	set_game_ui_hidden(false)
	set_audio_muted(false)
	DebugCheats.reset()
	if SceneRouter.scene_changed.is_connected(_on_scene_changed):
		SceneRouter.scene_changed.disconnect(_on_scene_changed)
	if _log_capture != null:
		OS.remove_logger(_log_capture)
		_log_capture = null
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	frame_stats.clear()
	print(MESSAGE_OFF)


func _load_providers() -> void:
	if _providers_loaded:
		return
	_providers_loaded = true
	for path: String in PROVIDER_SCRIPTS:
		var script: Script = load(path)
		if script == null:
			push_warning("DebugMode: cannot load debug provider %s" % path)
			continue
		script.call(&"register_debug_controls")


func _on_unlock_tap() -> void:
	var now: int = Time.get_ticks_msec()
	_unlock_taps = _unlock_taps + 1 if now - _last_unlock_tap_msec <= UNLOCK_TAP_GAP_MSEC else 1
	_last_unlock_tap_msec = now
	if _unlock_taps < UNLOCK_TAP_COUNT:
		return
	_unlock_taps = 0
	if _enabled:
		show_message(MESSAGE_ALREADY_ON)
		return
	set_enabled(true)
	show_message(MESSAGE_ON)
	print("DebugMode: on (version label tapped %d times)" % UNLOCK_TAP_COUNT)
