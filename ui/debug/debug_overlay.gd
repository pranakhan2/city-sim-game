## Everything debug mode draws: the bug button, the panel, the compact
## performance readout and short messages, on one CanvasLayer above every
## other layer (HUD 10, toasts 20, mini-game overlays 50, scene fades 100).
##
## Created by DebugMode when debug mode turns on and freed when it turns
## off; it lives under the autoload, so it survives scene changes and shows
## in every scene. Processes while the tree is paused, and its animations
## ignore Engine.time_scale, so it stays usable at any game speed.
class_name DebugOverlay
extends CanvasLayer

## Above SceneRouter's fade (100) so the panel works even mid-transition.
const OVERLAY_LAYER: int = 128

## Settings key for the readout's corner.
const SETTING_PERF_CORNER: String = "perf_corner"

## Message look and timing (real seconds).
const MESSAGE_TOP_MARGIN: float = 96.0
const MESSAGE_HOLD_SECONDS: float = 1.8
const MESSAGE_FADE_SECONDS: float = 0.3
const MESSAGE_FONT_SIZE: int = 22
const MESSAGE_BACKGROUND: Color = Color(0.1, 0.11, 0.16, 0.92)
const MESSAGE_PADDING: float = 14.0

var _bug_button: DebugBugButton
var _panel: DebugPanel
var _readout: DebugPerfReadout
var _message: PanelContainer
var _message_label: Label
var _message_tween: Tween
var _readout_wanted: bool = false


func _ready() -> void:
	layer = OVERLAY_LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_readout = DebugPerfReadout.new()
	_readout.corner = int(GameSettings.get_debug_setting(SETTING_PERF_CORNER, DebugPerfReadout.Corner.BOTTOM_LEFT))
	_readout.visible = _readout_wanted
	add_child(_readout)
	_panel = DebugPanel.new()
	_panel.hide()
	_panel.close_requested.connect(close_panel)
	add_child(_panel)
	_bug_button = DebugBugButton.new()
	_bug_button.tapped.connect(toggle_panel)
	add_child(_bug_button)
	_build_message()


## Opens the panel if closed, closes it if open.
func toggle_panel() -> void:
	if is_panel_open():
		close_panel()
	else:
		open_panel()


## Opens the panel on the last tab used.
func open_panel() -> void:
	_panel.open()
	# The panel has its own Close button; the bug would only cover its content.
	_bug_button.hide()


## Closes the panel.
func close_panel() -> void:
	_panel.hide()
	_bug_button.show()


## True while the panel is on screen.
func is_panel_open() -> bool:
	return _panel.visible


## Shows or hides the compact performance readout.
func set_perf_readout_visible(readout_visible: bool) -> void:
	_readout_wanted = readout_visible
	if _readout != null:
		_readout.visible = readout_visible


## Moves the readout to the next screen corner (remembered).
func cycle_perf_corner() -> void:
	_readout.corner = (_readout.corner + 1) % DebugPerfReadout.Corner.size()
	GameSettings.set_debug_setting(SETTING_PERF_CORNER, _readout.corner)


## Hides all debug UI for [param seconds] of real time, then restores it.
func hide_for(seconds: float) -> void:
	visible = false
	var timer: SceneTreeTimer = get_tree().create_timer(seconds, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(self):
			visible = true)


## A short message near the top of the screen (real-time fade).
func show_message(text: String) -> void:
	_message_label.text = text
	_message.reset_size()
	_place_message()
	if _message_tween != null and _message_tween.is_valid():
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message.show()
	_message_tween = create_tween().set_ignore_time_scale(true)
	_message_tween.tween_interval(MESSAGE_HOLD_SECONDS)
	_message_tween.tween_property(_message, "modulate:a", 0.0, MESSAGE_FADE_SECONDS)
	_message_tween.tween_callback(_message.hide)


func _build_message() -> void:
	_message = PanelContainer.new()
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = MESSAGE_BACKGROUND
	style.set_corner_radius_all(int(MESSAGE_PADDING))
	style.set_content_margin_all(MESSAGE_PADDING)
	_message.add_theme_stylebox_override(&"panel", style)
	_message_label = Label.new()
	_message_label.add_theme_font_size_override(&"font_size", MESSAGE_FONT_SIZE)
	_message_label.add_theme_color_override(&"font_color", Color.WHITE)
	_message.add_child(_message_label)
	_message.hide()
	add_child(_message)


func _place_message() -> void:
	var screen: Vector2 = _message.get_viewport().get_visible_rect().size
	var message_size: Vector2 = _message.get_combined_minimum_size()
	_message.size = message_size
	_message.position = Vector2((screen.x - message_size.x) / 2.0, MESSAGE_TOP_MARGIN)


## The readout, for the Performance tab's corner button and tests.
func get_perf_readout() -> DebugPerfReadout:
	return _readout
