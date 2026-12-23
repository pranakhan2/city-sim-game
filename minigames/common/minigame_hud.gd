## The paper sign with a mini-game's title, counters and star meter, shared
## by all mini-games so they read as one family. Two shapes:
##
## - [constant Shape.SIGN]: title, counters, meter and star goals stacked -
##   beside the board in landscape, across the top in portrait. Put it in the
##   game's layout and call [method fit] when the screen changes.
## - [constant Shape.STRIP]: one row along the top, left of the pause button
##   (two rows on upright phones), for games that need all the width.
##
## Also home to the small things every game's layout shares: room for the
## pause button, outer margins and the outlined score texts that fly about
## over the board.
class_name MinigameHud
extends PanelContainer

enum Shape { SIGN, STRIP }

## Width of the sign beside the board (points).
const SIGN_WIDTH: float = 220.0
## Gaps between counters, and between a counter's caption and number.
const COUNTER_GAP: float = 28.0
const STRIP_COUNTER_GAP: float = 18.0
const CAPTION_GAP: float = -4.0
const STRIP_PADDING: Vector2 = Vector2(12.0, 5.0)
const STAR_GOAL_GAP: float = 14.0
const STAR_GOAL_SIZE: float = 14.0
## Outline of the texts drawn over the playfield, as a share of their size.
const OUTLINE_RATIO: float = 0.26
## Bump of a counter: size and seconds.
const BUMP_SCALE: float = 1.25
const BUMP_SECONDS: float = 0.18

## Extra lines (rules, streaks) go here, under the meter.
var rows: BoxContainer
var meter: MinigameStarMeter

var _shape: Shape
var _title: Label
var _counters: HBoxContainer
var _goals: HBoxContainer


## [param thresholds]: scores for 1, 2 and 3 stars.
func _init(shape: Shape, title: String, thresholds: Array[int]) -> void:
	_shape = shape
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows = BoxContainer.new()
	rows.vertical = true
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(rows)
	_title = UiKit.centred(UiStyle.heading(title), &"HeaderMedium")
	_counters = UiKit.row(COUNTER_GAP if shape == Shape.SIGN else STRIP_COUNTER_GAP)
	_counters.alignment = BoxContainer.ALIGNMENT_CENTER
	meter = MinigameStarMeter.new()
	meter.setup(thresholds)
	if shape == Shape.SIGN:
		rows.add_theme_constant_override(&"separation", UiStyle.pxi(UiStyle.GAP))
		rows.add_child(_title)
		_goals = _build_goals(thresholds)
	else:
		add_theme_stylebox_override(&"panel", ThemeBuilder.panel_box(STRIP_PADDING))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rows.add_child(_counters)
	rows.add_child(meter)
	if _goals != null:
		rows.add_child(_goals)


## Adds a number with a small caption and returns the number's label.
## [param widest] is a sample of the longest text it will show, so the
## layout never shifts while it counts.
func add_counter(caption: String, widest: String) -> Label:
	var column: VBoxContainer = UiKit.column(CAPTION_GAP)
	_counters.add_child(column)
	column.add_child(UiKit.centred(caption, &"Overline"))
	var number: Label = UiKit.centred("0", &"BigNumber" if _shape == Shape.SIGN else &"HeaderMedium")
	var cut: UiStyle.Cut = UiStyle.Cut.NUMBER if _shape == Shape.SIGN else UiStyle.Cut.TITLE
	var points: int = UiStyle.DISPLAY if _shape == Shape.SIGN else UiStyle.TITLE
	number.custom_minimum_size.x = ceilf(UiStyle.font(cut).get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.pxi(points)).x)
	column.add_child(number)
	return number


## Adds a quiet, centred, wrapping line at the bottom of a sign.
func add_line(text: String, variation: StringName = &"Caption") -> Label:
	var line: Label = UiKit.paragraph(text, variation)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(line)
	return line


## Adapts to the screen: [param portrait] = across the top, else beside the
## board (sign) or in one row (strip).
func fit(portrait: bool) -> void:
	if _shape == Shape.SIGN:
		custom_minimum_size.x = 0.0 if portrait else UiStyle.px(SIGN_WIDTH)
		size_flags_vertical = Control.SIZE_FILL if portrait else Control.SIZE_SHRINK_CENTER
		# Upright phones need the height for the board; the title is on the
		# pause menu and the results too.
		_title.visible = UiScale.is_roomy() or not portrait
	else:
		rows.vertical = portrait and not UiScale.is_roomy()
		rows.add_theme_constant_override(&"separation", UiStyle.pxi(0.0 if rows.vertical else STRIP_COUNTER_GAP))


## "2 stars at 1,800, 3 stars at 3,200", in pictures.
func _build_goals(thresholds: Array[int]) -> HBoxContainer:
	var goals: HBoxContainer = UiKit.row(STAR_GOAL_GAP)
	goals.alignment = BoxContainer.ALIGNMENT_CENTER
	for star_count: int in range(2, thresholds.size() + 1):
		var goal: HBoxContainer = UiKit.row(1.0)
		goals.add_child(goal)
		for _star: int in star_count:
			goal.add_child(UiIcons.create_rect("star", STAR_GOAL_SIZE))
		goal.add_child(UiKit.label(" " + Hud.format_amount(thresholds[star_count - 1]), &"Caption"))
	return goals


# --- Shared layout helpers -----------------------------------------------------------

## Room (logical units) the pause button takes in its corner, with a gap.
static func pause_room() -> float:
	return UiStyle.px(UiStyle.SCREEN_MARGIN + UiStyle.GAP) + UiStyle.touch()


## Sets a full-screen [param margin] for a playfield on a [param screen]-sized
## canvas: clear of the pause button at the top in portrait and - with
## [param beside_pause] - at the right in landscape.
static func fit_margins(margin: MarginContainer, screen: Vector2, beside_pause: bool) -> void:
	var portrait: bool = screen.y > screen.x
	var edge: int = UiStyle.pxi(UiStyle.SCREEN_MARGIN)
	var right: int = roundi(pause_room()) if beside_pause and not portrait else edge
	margin.add_theme_constant_override(&"margin_left", UiScaleRules.play_side_margin(screen, edge))
	margin.add_theme_constant_override(&"margin_right", UiScaleRules.play_side_margin(screen, right))
	margin.add_theme_constant_override(&"margin_bottom", edge)
	margin.add_theme_constant_override(&"margin_top", roundi(pause_room()) if portrait else edge)


## Text with a thick ink outline, readable over any playfield.
## [param font_size] is in the canvas units of whatever it is added to.
static func outlined_label(text: String, font_size: int, colour: Color = UiStyle.SURFACE) -> Label:
	var made: Label = UiKit.centred(text)
	made.add_theme_font_override(&"font", UiStyle.font(UiStyle.Cut.TITLE))
	made.add_theme_font_size_override(&"font_size", font_size)
	made.add_theme_color_override(&"font_color", colour)
	made.add_theme_color_override(&"font_outline_color", UiStyle.INK)
	made.add_theme_constant_override(&"outline_size", ceili(font_size * OUTLINE_RATIO))
	return made


## "1:05".
static func format_time(seconds: int) -> String:
	const SECONDS_PER_MINUTE: int = 60
	return "%d:%02d" % [seconds / SECONDS_PER_MINUTE, seconds % SECONDS_PER_MINUTE]


## Paints a counter normally, or red when it is running [param low].
static func set_low(number: Label, low: bool) -> void:
	number.add_theme_color_override(&"font_color", UiStyle.NEGATIVE if low else UiStyle.INK)


## A quick grow-and-settle on a counter that just changed.
static func bump(number: Label) -> void:
	number.pivot_offset = number.size / 2.0
	number.scale = Vector2.ONE * BUMP_SCALE
	number.create_tween().tween_property(number, ^"scale", Vector2.ONE, BUMP_SECONDS).set_trans(Tween.TRANS_BACK)
