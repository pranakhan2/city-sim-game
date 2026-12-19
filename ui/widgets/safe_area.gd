## Screen safe-area helper: how much of each window edge is covered by a
## phone's notch, rounded corners or system bars (static helpers).
##
## [method DisplayServer.get_display_safe_area] reports the safe area in
## physical screen pixels; UI works in the stretched canvas units of the
## viewport, so this converts. Only phones/tablets and full-screen windows
## are checked: a desktop window can sit anywhere (even on another
## monitor), and there the insets are always 0.
class_name SafeArea
extends RefCounted

## No inset is ever more than this share of the screen (guards against odd
## platform reports hiding the whole HUD).
const MAX_INSET_RATIO: float = 0.25


## Insets in canvas units for the window showing [param viewport]:
## [code]{"left": float, "top": float, "right": float, "bottom": float}[/code].
static func get_insets(viewport: Viewport) -> Dictionary:
	var insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var window: Window = viewport.get_window()
	if window == null or window.size.x <= 0 or window.size.y <= 0:
		return insets
	var full_screen: bool = window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	if not (OS.has_feature("mobile") or full_screen):
		return insets
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return insets
	var window_rect: Rect2i = Rect2i(window.position, window.size)
	# Canvas units per physical pixel (the stretch scale, per axis).
	var scale: Vector2 = viewport.get_visible_rect().size / Vector2(window_rect.size)
	insets["left"] = maxf(0.0, float(safe.position.x - window_rect.position.x)) * scale.x
	insets["top"] = maxf(0.0, float(safe.position.y - window_rect.position.y)) * scale.y
	insets["right"] = maxf(0.0, float(window_rect.end.x - safe.end.x)) * scale.x
	insets["bottom"] = maxf(0.0, float(window_rect.end.y - safe.end.y)) * scale.y
	var screen: Vector2 = viewport.get_visible_rect().size
	for side: String in ["left", "right"]:
		insets[side] = minf(float(insets[side]), screen.x * MAX_INSET_RATIO)
	for side: String in ["top", "bottom"]:
		insets[side] = minf(float(insets[side]), screen.y * MAX_INSET_RATIO)
	return insets
