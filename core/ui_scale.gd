## Keeps the interface a sensible physical size on every screen (autoload
## "UiScale"): measures the window, asks [UiScaleRules] how many logical units
## it should be, and sets the root window's stretch size to exactly that.
##
## Re-evaluated whenever the window is resized or rotated, its pixel ratio
## changes, or the player picks another Interface size. It is connected to
## the root's size_changed before any scene, so scenes that lay themselves
## out in their own size_changed handler already see the new canvas size.
## One mechanism covers portrait and landscape: the canvas always has the
## window's shape.
##
## Layout code needs none of this: read [method Viewport.get_visible_rect]
## for the canvas size, and [method is_roomy] to choose between a phone
## layout and one with space to spare.
##
## It also decides how many logical units one design point is
## ([member UiStyle.density]) from the kind of screen, and rebuilds the theme
## to match. That normally happens once, at start-up. When a desktop window
## is resized across a [constant UiStyle.DENSITY_STEPS] border, the menu,
## city or home is reopened with the new sizes; a mini-game round is never
## interrupted (the change waits for the next scene).
##
## Testing without the device: run with [code]-- --ui-dpr=2 --ui-touch[/code]
## to pretend the window has that pixel ratio / a touch screen, e.g.
## [code]godot --resolution 2732x2048 -- --ui-dpr=2 --ui-touch[/code] is an
## iPad Pro.
extends Node

## The logical canvas size changed (after the root window was updated).
signal changed

## Shorter canvas sides from this many units have room for tablet / desktop
## layouts (phones have 720).
const ROOMY_SHORT_UNITS: float = 850.0

## Seconds a new window size must last before screens are reopened for it.
const RESTYLE_DELAY: float = 0.5

## Android reports dots per inch; this many make one CSS-style pixel.
const ANDROID_DPI_PER_UNIT: float = 160.0
const WINDOWS_DPI_PER_UNIT: float = 96.0

## Extra multiplier range offered by the debug panel (not saved).
const DEBUG_FACTOR_MIN: float = 0.6
const DEBUG_FACTOR_MAX: float = 1.6

## Command-line overrides (after "--") for emulating devices.
const ARG_DPR: String = "--ui-dpr="
const ARG_TOUCH: String = "--ui-touch"

const DEBUG_TAB: String = "Screen"
const DEBUG_TAB_ORDER: int = 58

## The page's own pixel ratio, viewport and pointer. In an iframe these are
## the iframe's, which is what the canvas fills. iPads call themselves Macs
## but have touch points; "coarse" = the main pointer is a finger.
const WEB_METRICS_JS: String = "JSON.stringify({dpr: window.devicePixelRatio || 1, w: window.innerWidth, h: window.innerHeight, touch: matchMedia('(pointer: coarse)').matches || (/Macintosh/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)})"

var _dpr_override: float = 0.0
var _touch_override: bool = false
## Debug panel's temporary extra multiplier.
var _debug_factor: float = 1.0
## Last measured window: pixel ratio, size in CSS pixels, finger or mouse.
var _dpr: float = 1.0
var _css_size: Vector2 = Vector2.ONE
var _touch: bool = false
## Density the theme was last built for (0 = still the saved theme file).
var _themed_density: float = 0.0
## Runs while a resize waits to settle, see [method _update_density].
var _restyle_timer: Timer
## The browser's own numbers, for the debug panel ("" off the web).
var _web_report: String = ""


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ARG_DPR):
			_dpr_override = maxf(argument.trim_prefix(ARG_DPR).to_float(), 0.0)
		elif argument == ARG_TOUCH:
			_touch_override = true
	_restyle_timer = Timer.new()
	_restyle_timer.one_shot = true
	_restyle_timer.wait_time = RESTYLE_DELAY
	_restyle_timer.timeout.connect(_restyle_current_scene)
	add_child(_restyle_timer)
	var root: Window = get_tree().root
	root.size_changed.connect(refresh)
	root.dpi_changed.connect(refresh)
	refresh()
	# DebugMode loads after this autoload.
	register_debug_controls.call_deferred()


## Measures the window again and applies the scale. Normally automatic.
func refresh() -> void:
	var root: Window = get_tree().root
	if root.size.x <= 0 or root.size.y <= 0:
		return
	_measure()
	_update_density()
	var canvas: Vector2i = Vector2i(UiScaleRules.logical_size(_css_size, _get_factor()).round())
	# Setting the size emits size_changed again; stop once it is right.
	if root.content_scale_size == canvas:
		return
	root.content_scale_size = canvas
	changed.emit()


## True when the canvas has room for tablet / desktop layouts.
func is_roomy() -> bool:
	var canvas: Vector2 = get_logical_size()
	return minf(canvas.x, canvas.y) >= ROOMY_SHORT_UNITS


## The canvas size in logical units (what layouts see).
func get_logical_size() -> Vector2:
	return get_tree().root.get_visible_rect().size


## Kind of device the window appears to be on.
func get_device_class() -> UiScaleRules.DeviceClass:
	return UiScaleRules.classify(_css_short(), _touch)


## The Interface size chosen in Settings (index into UiScaleRules.SIZE_NAMES).
func get_interface_size() -> int:
	return GameSettings.get_interface_size()


## Saves and applies a new Interface size at once.
func set_interface_size(index: int) -> void:
	GameSettings.set_interface_size(index)
	refresh()


## The next Interface size step from the current one in [param direction]
## (-1 smaller, 1 larger), or the current step if going that way would not
## visibly change anything on this screen.
func get_next_size(direction: int) -> int:
	var current: int = get_interface_size()
	return UiScaleRules.next_size(_css_short(), current, direction)


## Adds the "Screen" tab to the debug panel (accepted even while debug mode is off).
func register_debug_controls() -> void:
	DebugMode.register_section(DEBUG_TAB, Callable(), DEBUG_TAB_ORDER)
	DebugMode.register_info(DEBUG_TAB, "", describe)
	DebugMode.register_slider(DEBUG_TAB, "Extra UI scale (until restart)", DEBUG_FACTOR_MIN, DEBUG_FACTOR_MAX, 0.05,
		func() -> float: return _debug_factor,
		func(value: float) -> void:
			_debug_factor = value
			refresh())


## Everything that went into the current scale, for playtest reports.
func describe() -> String:
	var css_short: float = _css_short()
	var device: UiScaleRules.DeviceClass = get_device_class()
	var units: float = UiScaleRules.short_units(css_short, _get_factor())
	var lines: PackedStringArray = [
		"Viewport: %d x %d CSS px at pixel ratio %.2f" % [roundi(_css_size.x), roundi(_css_size.y), _dpr],
		"Window: %d x %d real px" % [get_tree().root.size.x, get_tree().root.size.y],
		"Device: %s (%s)" % [UiScaleRules.DEVICE_NAMES[device], "touch" if _touch else "mouse"],
		"Automatic scale: %.3f CSS px per unit" % (css_short / UiScaleRules.auto_short_units(css_short)),
		"Interface size: %s (x%.2f), debug x%.2f" % [UiScaleRules.SIZE_NAMES[get_interface_size()],
			UiScaleRules.size_factor(get_interface_size()), _debug_factor],
		"Final scale: %.3f CSS px per unit" % (css_short / units),
		"Logical size: %d x %d units (%s layout)" % [roundi(get_logical_size().x), roundi(get_logical_size().y),
			"roomy" if is_roomy() else "compact"],
		"Style: %.3f units per point" % UiStyle.density,
		"Button height: about %.1f mm" % UiScaleRules.button_millimetres(css_short, _get_factor(), device),
	]
	if not _web_report.is_empty():
		lines.append("Browser: %s" % _web_report)
	return "\n".join(lines)


# --- Style density ------------------------------------------------------------

## Applies a waiting change of [member UiStyle.density], just before a new
## scene is built (called by SceneRouter).
func apply_density() -> void:
	_restyle_timer.stop()
	var wanted: float = UiStyle.density_for(_css_short())
	if not is_equal_approx(wanted, _themed_density):
		_themed_density = wanted
		ThemeBuilder.apply(wanted)


func _update_density() -> void:
	if get_tree().current_scene == null:
		# Start-up: the first scene has not been built yet.
		apply_density()
	elif is_equal_approx(UiStyle.density_for(_css_short()), UiStyle.density):
		_restyle_timer.stop()
	else:
		_restyle_timer.start()


func _restyle_current_scene() -> void:
	# Never while someone is typing (an on-screen keyboard can shrink the window).
	if get_viewport().gui_get_focus_owner() is LineEdit:
		_restyle_timer.start()
	else:
		SceneRouter.reopen_current_scene()


func _css_short() -> float:
	return minf(_css_size.x, _css_size.y)


# --- Measuring ----------------------------------------------------------------

func _get_factor() -> float:
	return UiScaleRules.size_factor(get_interface_size()) * _debug_factor


func _measure() -> void:
	_dpr = 1.0
	_touch = OS.has_feature("mobile")
	if OS.has_feature("web"):
		_measure_web()
	else:
		_dpr = _native_pixel_ratio()
	if _dpr_override > 0.0:
		_dpr = _dpr_override
	_touch = _touch or _touch_override
	# From the real canvas rather than innerWidth: the two can differ for a
	# moment while a browser rotates, and the canvas is what gets drawn.
	_css_size = Vector2(get_tree().root.size) / _dpr


func _measure_web() -> void:
	_web_report = str(JavaScriptBridge.eval(WEB_METRICS_JS, true))
	var metrics: Variant = JSON.parse_string(_web_report)
	if metrics is Dictionary:
		_dpr = maxf(float((metrics as Dictionary).get("dpr", 1.0)), 0.1)
		_touch = bool((metrics as Dictionary).get("touch", false))


## Real pixels per CSS-style pixel on native builds. macOS, iOS and Wayland
## report it directly; Android and Windows through dots per inch. X11's DPI
## is unreliable, so it counts as 1 there.
func _native_pixel_ratio() -> float:
	var screen: int = get_tree().root.current_screen
	match OS.get_name():
		"Android":
			return maxf(DisplayServer.screen_get_dpi(screen) / ANDROID_DPI_PER_UNIT, 1.0)
		"Windows":
			return maxf(DisplayServer.screen_get_dpi(screen) / WINDOWS_DPI_PER_UNIT, 1.0)
	return maxf(DisplayServer.screen_get_scale(screen), 1.0)
