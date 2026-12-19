## Score progress bar with three star markers for the Tinker Bench HUD.
##
## Fills towards the 3-star score. Star 1 sits at the start (every finished
## round earns it); stars 2 and 3 sit at their thresholds and light up with a
## little pop once reached, so the next goal is always visible. The fill
## eases towards the real score so big deliveries visibly surge.
class_name MergeStarBar
extends Control

## Height of the bar.
const BAR_HEIGHT: float = 20.0

## Outer radius of a star marker.
const STAR_RADIUS: float = 20.0

## Outline width of the stars.
const STAR_OUTLINE_WIDTH: float = 3.0

## Bar background and fill colours.
const TRACK_COLOUR: Color = Color(0.8, 0.74, 0.66)
const FILL_COLOUR: Color = Color(0.9, 0.62, 0.0)

## Earned / not yet earned star colours.
const STAR_LIT_COLOUR: Color = Color(1.0, 0.82, 0.2)
const STAR_DIM_COLOUR: Color = Color(0.82, 0.8, 0.78)

## How quickly the shown fill catches up with the score (blend rate per second).
const FILL_CATCH_UP_RATE: float = 6.0

## Star scale bump when lit, and how fast it settles (per second).
const STAR_POP_SCALE: float = 1.5
const STAR_POP_DECAY: float = 3.0

var _thresholds: Array[int] = [0, 1, 2]
var _score: int = 0
var _shown_score: float = 0.0
var _star_pop: Array[float] = [0.0, 0.0, 0.0]
var _track_style: StyleBoxFlat = _make_bar_style(TRACK_COLOUR)
var _fill_style: StyleBoxFlat = _make_bar_style(FILL_COLOUR)


func _init() -> void:
	custom_minimum_size = Vector2(0.0, STAR_RADIUS * 2.0 + STAR_OUTLINE_WIDTH * 2.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the star thresholds ([0, two_star, three_star]) and empties the bar.
func setup(thresholds: Array[int]) -> void:
	_thresholds = thresholds
	_score = 0
	_shown_score = 0.0
	_star_pop = [0.0, 0.0, 0.0]
	queue_redraw()


## Updates the score the bar is heading towards.
func set_score(score: int) -> void:
	_score = score


func _process(delta: float) -> void:
	var previous: float = _shown_score
	_shown_score = lerpf(_shown_score, float(_score), clampf(FILL_CATCH_UP_RATE * delta, 0.0, 1.0))
	if absf(_shown_score - float(_score)) < 1.0:
		_shown_score = float(_score)
	for star_index: int in _star_pop.size():
		_star_pop[star_index] = maxf(0.0, _star_pop[star_index] - STAR_POP_DECAY * delta)
		var threshold: float = float(_thresholds[star_index])
		if star_index > 0 and previous < threshold and _shown_score >= threshold:
			_star_pop[star_index] = 1.0
	queue_redraw()


func _draw() -> void:
	var full_score: float = float(maxi(1, _thresholds[_thresholds.size() - 1]))
	var left: float = STAR_RADIUS
	var right: float = size.x - STAR_RADIUS
	var centre_y: float = size.y / 2.0
	var track: Rect2 = Rect2(left, centre_y - BAR_HEIGHT / 2.0, right - left, BAR_HEIGHT)
	draw_style_box(_track_style, track)
	var fill_ratio: float = clampf(_shown_score / full_score, 0.0, 1.0)
	if fill_ratio > 0.0:
		draw_style_box(_fill_style, Rect2(track.position, Vector2(track.size.x * fill_ratio, track.size.y)))
	for star_index: int in _thresholds.size():
		var ratio: float = float(_thresholds[star_index]) / full_score
		var lit: bool = star_index == 0 or _shown_score >= float(_thresholds[star_index])
		var radius: float = STAR_RADIUS * (1.0 + (STAR_POP_SCALE - 1.0) * _star_pop[star_index])
		var points: PackedVector2Array = MergeItemArt.star_points(Vector2(lerpf(left, right, ratio), centre_y), radius)
		MergeItemArt.draw_outlined_polygon(self, points, STAR_LIT_COLOUR if lit else STAR_DIM_COLOUR, STAR_OUTLINE_WIDTH)


static func _make_bar_style(colour: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(int(BAR_HEIGHT / 2.0))
	return style
