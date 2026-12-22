## Smoke test for the interface size maths (core/ui_scale_rules.gd): the
## device classes, the range each device lands in, and the limits.
extends TestCase

const MEDIUM: int = UiScaleRules.RECOMMENDED_SIZE


func test_devices_get_their_class_and_density() -> void:
	var phone: UiScaleRules.DeviceClass = UiScaleRules.DeviceClass.PHONE
	var tablet: UiScaleRules.DeviceClass = UiScaleRules.DeviceClass.TABLET
	var desktop: UiScaleRules.DeviceClass = UiScaleRules.DeviceClass.DESKTOP
	# Shorter side in CSS pixels, touch, expected class, logical unit range.
	for row: Array in [
		[375.0, true, phone, 720.0, 720.0], [390.0, true, phone, 720.0, 720.0],
		[744.0, true, tablet, 850.0, 950.0], [1024.0, true, tablet, 1000.0, 1100.0],
		[900.0, false, desktop, 950.0, 1080.0], [1080.0, false, desktop, 1080.0, 1150.0],
	]:
		assert_eq(UiScaleRules.classify(row[0], row[1]), row[2])
		var units: float = UiScaleRules.auto_short_units(row[0])
		assert_true(units >= float(row[3]) and units <= float(row[4]))


func test_scale_is_monotonic_and_clamped() -> void:
	for index: int in UiScaleRules.SIZE_FACTORS.size():
		var factor: float = UiScaleRules.size_factor(index)
		var last_units: float = 0.0
		for css_short: int in range(320, 2400, 20):
			var units: float = UiScaleRules.short_units(css_short, factor)
			assert_true(units >= last_units, "a bigger screen never has less room")
			assert_true(units >= UiScaleRules.MIN_SHORT_UNITS)
			assert_true(units <= maxf(css_short / UiScaleRules.MIN_CSS_PER_UNIT, UiScaleRules.MIN_SHORT_UNITS))
			last_units = units


func test_canvas_keeps_the_window_shape() -> void:
	var landscape: Vector2 = UiScaleRules.logical_size(Vector2(1366, 1024), UiScaleRules.size_factor(MEDIUM))
	var portrait: Vector2 = UiScaleRules.logical_size(Vector2(1024, 1366), UiScaleRules.size_factor(MEDIUM))
	assert_true(landscape.is_equal_approx(Vector2(portrait.y, portrait.x)))


func test_every_size_can_be_left_again() -> void:
	# On a phone the two largest steps are equal: "Smaller" must skip one.
	for css_short: float in [375.0, 390.0, 1024.0]:
		var largest: int = UiScaleRules.SIZE_FACTORS.size() - 1
		assert_true(UiScaleRules.next_size(css_short, largest, -1) < largest)
		assert_true(UiScaleRules.next_size(css_short, 0, 1) > 0)
