## Smoke tests for the shared Paper Town widgets (ui/style, ui/widgets and
## minigames/common): the pieces every screen relies on.
extends TestCase


func test_every_theme_button_has_every_state() -> void:
	for variation: StringName in ThemeBuilder.BUTTON_VARIATIONS:
		for state: StringName in ThemeBuilder.BUTTON_STATES:
			assert_true(ThemeBuilder.button_box(variation, state) != null, "%s %s" % [variation, state])


func test_text_colours_are_readable() -> void:
	const MIN_CONTRAST: float = 4.5
	for pair: Array in [
		[UiStyle.INK, UiStyle.SURFACE], [UiStyle.INK, UiStyle.PRIMARY], [UiStyle.INK, UiStyle.PLAY],
		[UiStyle.MUTED, UiStyle.SURFACE], [UiStyle.MUTED, UiStyle.SURFACE_ALT],
		[UiStyle.NEGATIVE, UiStyle.SURFACE], [UiStyle.GAIN_TEXT, UiStyle.SURFACE],
	]:
		var contrast: float = _contrast(pair[0], pair[1])
		assert_true(contrast >= MIN_CONTRAST, "%s on %s is %.2f" % [pair[0].to_html(false), pair[1].to_html(false), contrast])


func test_data_only_names_icons_that_exist() -> void:
	for resource: Dictionary in GameData.get_table("resources").get("resources", []):
		assert_true(UiIcons.has_icon(String(resource.get("id", ""))), "icon for %s" % resource)
	for need: Dictionary in GameData.get_table("needs").get("needs", []):
		assert_true(UiIcons.has_icon(String(need.get("id", ""))), "icon for %s" % need)


func test_star_meter_reaches_the_score_and_resets() -> void:
	const FRAME: float = 1.0 / 60.0
	const FRAMES: int = 240
	var meter: MinigameStarMeter = MinigameStarMeter.new()
	var thresholds: Array[int] = [0, 100, 200]
	meter.setup(thresholds)
	meter.set_score(150)
	for _frame: int in FRAMES:
		meter._process(FRAME)
	assert_eq(meter._shown_score, 150.0)
	meter.setup(thresholds)
	assert_eq(meter._shown_score, 0.0)
	meter.free()


## WCAG contrast ratio of two opaque colours.
func _contrast(a: Color, b: Color) -> float:
	var light: float = maxf(_luminance(a), _luminance(b))
	var dark: float = minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


func _luminance(colour: Color) -> float:
	var linear: Color = colour.srgb_to_linear()
	return linear.r * 0.2126 + linear.g * 0.7152 + linear.b * 0.0722
