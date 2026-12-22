## The family happiness indicator on the HUD: a heart plus "86%". Pressing
## it opens the family panel.
##
## Display only: [FamilyController] creates it, puts it on the HUD with
## [method Hud.add_status_control] and calls [method set_happiness].
class_name HappinessChip
extends Button

const TEXT_FORMAT: String = "%d%%"
const TOOLTIP: String = "Family happiness - tap for the family"


func _init() -> void:
	tooltip_text = TOOLTIP
	icon = UiIcons.get_icon("heart")
	for state: StringName in ThemeBuilder.BUTTON_STATES + [&"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	custom_minimum_size.y = 28.0
	add_theme_constant_override(&"icon_max_width", 22)
	add_theme_constant_override(&"h_separation", 5)
	add_theme_font_override(&"font", UiStyle.font("number"))
	add_theme_font_size_override(&"font_size", UiStyle.text_size("number"))
	set_happiness(100.0)


## Shows [param happiness] (0..100).
func set_happiness(happiness: float) -> void:
	text = TEXT_FORMAT % roundi(clampf(happiness, 0.0, 100.0))


## The whole chip around the text takes taps, not just the lettering.
func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(8.0).has_point(point)
