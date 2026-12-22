## How big the interface is on each kind of screen: the pure maths behind the
## [code]UiScale[/code] autoload (node-free, tested in tests/test_ui_scale.gd).
##
## All UI is laid out in "logical units" (a theme button is about 67 units
## tall, no touch target is under 48). The whole canvas is stretched so the
## window's shorter side is a chosen number of units: more units = smaller,
## denser UI and more room for the game.
##
## Screens are measured in CSS pixels ("points"): real pixels divided by the
## device pixel ratio. Those have a roughly known physical size per kind of
## device ([constant MM_PER_CSS_PIXEL]), so the shorter side in CSS pixels
## tells a phone in the hand from a tablet or a monitor. [constant CURVE]
## maps that to logical units with straight lines between the points, so
## there are no jumps when a window is resized.
##
## [b]This file is the one place to tune interface size.[/b]
class_name UiScaleRules
extends RefCounted

## Mini-games lay their columns out at most this many times wider than the
## screen is tall, so score and pieces stay near the board on ultrawides.
const MAX_PLAY_ASPECT: float = 2.0

## Rough kind of device: a label for the debug panel and for estimating
## millimetres. It never changes the scale itself.
enum DeviceClass { PHONE, TABLET, DESKTOP }

const DEVICE_NAMES: Dictionary = {
	DeviceClass.PHONE: "phone", DeviceClass.TABLET: "tablet", DeviceClass.DESKTOP: "desktop",
}

## Touch screens with a shorter side under this many CSS pixels are phones.
const TABLET_MIN_SHORT_SIDE: float = 600.0

## Shorter window side in CSS pixels -> the same side in logical units, at
## the "Medium" interface size. Both columns must rise; so must their ratio,
## so that a bigger screen never gets physically smaller controls.
const CURVE: Array[Vector2] = [
	Vector2(430.0, 720.0),  # phones: the size every screen was designed for
	Vector2(744.0, 900.0),  # iPad mini, small windows
	Vector2(1024.0, 1100.0),  # iPad Pro 12.9"
	Vector2(1440.0, 1300.0),  # large monitors
	Vector2(2160.0, 1700.0),  # 4K without system scaling
]

## Settings > Interface size: multiplies the automatic size of everything.
const SIZE_FACTORS: Array[float] = [0.75, 0.87, 1.0, 1.15, 1.3]
const SIZE_NAMES: Array[String] = ["Extra small", "Small", "Medium", "Large", "Extra large"]
## Index of the size recommended for every device.
const RECOMMENDED_SIZE: int = 2

## Smallest change of scale worth a step of the Interface size setting.
const MIN_STEP: float = 0.02

## Never draw a logical unit smaller than this many CSS pixels: the 48-unit
## minimum target then stays at least 24 CSS pixels (WCAG 2.2's minimum) and
## an ordinary button about 34 (5.5 mm on a phone).
const MIN_CSS_PER_UNIT: float = 0.5

## Never leave fewer logical units than this on the shorter side, or the main
## screens stop fitting. Wins over [constant MIN_CSS_PER_UNIT].
const MIN_SHORT_UNITS: float = 640.0

## Height of an ordinary theme button (28 px text plus padding), in units.
const BUTTON_UNITS: float = 67.0

## Physical size of one CSS pixel, for the debug panel's estimates only
## (phones about 155 per inch, tablets 132, laptops and monitors 100).
const MM_PER_CSS_PIXEL: Dictionary = {
	DeviceClass.PHONE: 0.164, DeviceClass.TABLET: 0.192, DeviceClass.DESKTOP: 0.254,
}


## Kind of device for a window whose shorter side is [param css_short] CSS
## pixels; [param touch] = its main pointer is a finger.
static func classify(css_short: float, touch: bool) -> DeviceClass:
	if not touch:
		return DeviceClass.DESKTOP
	return DeviceClass.PHONE if css_short < TABLET_MIN_SHORT_SIDE else DeviceClass.TABLET


## Logical units for the shorter side at the Medium size: [constant CURVE],
## flat below its first point and following its last slope beyond the end.
static func auto_short_units(css_short: float) -> float:
	if css_short <= CURVE[0].x:
		return CURVE[0].y
	var segment: int = 1
	while segment < CURVE.size() - 1 and css_short > CURVE[segment].x:
		segment += 1
	var from: Vector2 = CURVE[segment - 1]
	var to: Vector2 = CURVE[segment]
	return from.y + (css_short - from.x) * (to.y - from.y) / (to.x - from.x)


## Logical units for the shorter side after the player's [param size_factor]
## (see [constant SIZE_FACTORS]) and the readability / overflow limits.
static func short_units(css_short: float, size_factor: float) -> float:
	var wanted: float = auto_short_units(css_short) / maxf(size_factor, 0.01)
	return maxf(minf(wanted, css_short / MIN_CSS_PER_UNIT), MIN_SHORT_UNITS)


## The canvas size in logical units for a window of [param css_size] CSS
## pixels: the same shape as the window, with its shorter side from
## [method short_units].
static func logical_size(css_size: Vector2, size_factor: float) -> Vector2:
	var css_short: float = maxf(minf(css_size.x, css_size.y), 1.0)
	return css_size * (short_units(css_short, size_factor) / css_short)


## Side margin that keeps a mini-game on a [param screen]-sized canvas within
## [constant MAX_PLAY_ASPECT], and never under [param margin].
static func play_side_margin(screen: Vector2, margin: int) -> int:
	return maxi(margin, roundi((screen.x - screen.y * MAX_PLAY_ASPECT) / 2.0))


## Estimated height in millimetres of an ordinary button.
static func button_millimetres(css_short: float, size_factor: float, device: DeviceClass) -> float:
	return BUTTON_UNITS * css_short / short_units(css_short, size_factor) * float(MM_PER_CSS_PIXEL[device])


## The next Interface size step from [param current] in [param direction]
## (-1 or 1) that changes the scale by at least [constant MIN_STEP] on this
## screen, or [param current] if there is none. Steps that the limits make
## equal are skipped, so no press of the button seems to do nothing.
static func next_size(css_short: float, current: int, direction: int) -> int:
	var now: float = short_units(css_short, size_factor(current))
	var index: int = current + direction
	while index >= 0 and index < SIZE_FACTORS.size():
		if absf(short_units(css_short, size_factor(index)) - now) >= now * MIN_STEP:
			return index
		index += direction
	return current


## Factor for a stored Interface size index (out-of-range = recommended).
static func size_factor(index: int) -> float:
	return SIZE_FACTORS[index] if index >= 0 and index < SIZE_FACTORS.size() else SIZE_FACTORS[RECOMMENDED_SIZE]
