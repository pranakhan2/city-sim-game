## The family happiness indicator on the HUD: a heart plus "86%". The heart
## fades towards grey as happiness drops. Pressing it opens the family panel.
##
## Display only: [FamilyController] creates it, puts it on the HUD with
## [method Hud.add_status_control] and calls [method set_happiness].
class_name HappinessChip
extends Button

## Icon size in points, and how far (points) the touch area reaches past
## the slim chip on every side.
const HEART_SIZE: float = 22.0
const TOUCH_REACH: float = 7.0
## The heart's tint at zero happiness (untinted at full happiness).
const SAD_TINT: Color = Color(0.62, 0.66, 0.76)

const TEXT_FORMAT: String = "%d%%"
const TOOLTIP: String = "Family happiness - tap for the family"

var _happiness: float = 100.0


func _init() -> void:
	tooltip_text = TOOLTIP
	icon = UiIcons.get_icon("heart")
	add_theme_font_override(&"font", UiStyle.font(UiStyle.Cut.NUMBER))
	add_theme_font_size_override(&"font_size", UiStyle.pxi(UiStyle.NUMBER))
	add_theme_constant_override(&"icon_max_width", UiStyle.pxi(HEART_SIZE))
	add_theme_constant_override(&"h_separation", UiStyle.pxi(UiStyle.TIGHT_GAP))
	# The HUD puts it in a chip, which is its visible frame.
	for state: StringName in ThemeBuilder.BUTTON_STATES:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	set_happiness(_happiness)


## Shows [param happiness] (0..100).
func set_happiness(happiness: float) -> void:
	_happiness = clampf(happiness, 0.0, 100.0)
	text = TEXT_FORMAT % roundi(_happiness)
	var tint: Color = SAD_TINT.lerp(Color.WHITE, _happiness / 100.0)
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_focus_color", &"icon_hover_pressed_color"]:
		add_theme_color_override(state, tint)


## The chip is slimmer than a comfortable touch target, so taps close
## around it count too.
func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(UiStyle.px(TOUCH_REACH)).has_point(point)
