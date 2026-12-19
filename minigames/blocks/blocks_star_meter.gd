## Score progress bar with three star markers for the "Foundation Fit" HUD.
##
## Drawn as a measuring tape: the yellow tape fills towards the 3-star score.
## Star 1 sits at the start (every finished round earns it); stars 2 and 3
## sit at their thresholds and light up (with a little pop) once reached,
## so the player always sees the next goal.
class_name BlocksStarMeter
extends Control

## Height of the tape.
const BAR_HEIGHT: float = 22.0

## Outer radius of a star marker.
const STAR_RADIUS: float = 22.0

## How far the inner points of a star sit, relative to its outer radius.
const STAR_INNER_RATIO: float = 0.48

## Number of points on a star.
const STAR_POINTS: int = 5

## Unfilled tape.
const TRACK_COLOUR: Color = Color(0.8, 0.76, 0.68)

## Filled tape (measuring-tape yellow).
const FILL_COLOUR: Color = Color(0.96, 0.76, 0.2)

## Tick marks along the tape.
const TICK_COLOUR: Color = Color(0.35, 0.28, 0.18, 0.5)

## Tick marks drawn along the tape.
const TICK_COUNT: int = 20

## Earned / not yet earned star, and the star outline.
const STAR_LIT_COLOUR: Color = Color(1.0, 0.8, 0.2)
const STAR_DIM_COLOUR: Color = Color(0.78, 0.76, 0.74)
const STAR_OUTLINE_COLOUR: Color = Color(0.45, 0.32, 0.15)
const STAR_OUTLINE_WIDTH: float = 3.0

## How quickly the shown fill catches up with the score (blend rate per second).
const FILL_CATCH_UP_RATE: float = 6.0

## Scale bump of a star the moment it lights up, and how fast it settles.
const STAR_POP_SCALE: float = 1.5
const STAR_POP_DECAY: float = 3.0

var _thresholds: Array[int] = [0, 1, 2]
var _score: int = 0
var _shown_score: float = 0.0
var _star_pop: Array[float] = [0.0, 0.0, 0.0]


func _init() -> void:
	custom_minimum_size = Vector2(0.0, STAR_RADIUS * 2.0 + STAR_OUTLINE_WIDTH * 2.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the star thresholds ([0, two_star, three_star]) and resets the bar.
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
	draw_rect(track, TRACK_COLOUR)
	var fill_ratio: float = clampf(_shown_score / full_score, 0.0, 1.0)
	draw_rect(Rect2(track.position, Vector2(track.size.x * fill_ratio, track.size.y)), FILL_COLOUR)
	for tick: int in range(1, TICK_COUNT):
		var x: float = lerpf(track.position.x, track.end.x, float(tick) / float(TICK_COUNT))
		var tick_height: float = BAR_HEIGHT * (0.5 if tick % 5 == 0 else 0.3)
		draw_line(Vector2(x, track.position.y), Vector2(x, track.position.y + tick_height), TICK_COLOUR, 2.0)
	for star_index: int in _thresholds.size():
		var ratio: float = float(_thresholds[star_index]) / full_score
		var lit: bool = star_index == 0 or _shown_score >= float(_thresholds[star_index])
		var radius: float = STAR_RADIUS * (1.0 + (STAR_POP_SCALE - 1.0) * _star_pop[star_index])
		_draw_star(Vector2(lerpf(left, right, ratio), centre_y), radius, STAR_LIT_COLOUR if lit else STAR_DIM_COLOUR)


func _draw_star(centre: Vector2, outer_radius: float, colour: Color) -> void:
	var points: PackedVector2Array = []
	var corner_count: int = STAR_POINTS * 2
	for i: int in corner_count:
		var angle: float = -PI / 2.0 + TAU * float(i) / float(corner_count)
		var radius: float = outer_radius if i % 2 == 0 else outer_radius * STAR_INNER_RATIO
		points.append(centre + Vector2.from_angle(angle) * radius)
	draw_colored_polygon(points, colour)
	points.append(points[0])
	draw_polyline(points, STAR_OUTLINE_COLOUR, STAR_OUTLINE_WIDTH)
