## Score bar with three stars showing progress towards the star rating.
##
## The bar fills from 0 to the 3-star score; a star sits at each threshold
## (the first at the start, since finishing always earns one star) and lights
## up with a little pop when the score reaches it. Purely visual: the
## mini-game sets [member thresholds] once and [member score] as it changes.
class_name MemoryStarMeter
extends Control

## Height the meter asks for in a container.
const METER_HEIGHT: float = 48.0

## Height of the bar itself (stars overhang it).
const BAR_HEIGHT: float = 18.0

## Outer radius of each star.
const STAR_RADIUS: float = 20.0

## Inner (waist) radius as a fraction of [constant STAR_RADIUS].
const STAR_INNER_RATIO: float = 0.45

## Width of the star outline.
const STAR_OUTLINE_WIDTH: float = 2.0

## Points on a star.
const STAR_POINTS: int = 5

## Extra scale at the peak of the "star earned" pop.
const POP_SCALE: float = 0.6

## Seconds for the pop.
const POP_SECONDS: float = 0.45

## Seconds for the fill to catch up with the score.
const FILL_SECONDS: float = 0.3

const BAR_BACKGROUND_COLOUR: Color = Color(1.0, 0.95, 0.85, 0.3)
const BAR_BORDER_COLOUR: Color = Color(1.0, 0.95, 0.85, 0.7)
const BAR_FILL_COLOUR: Color = Color(0.95, 0.72, 0.2)
const STAR_LIT_COLOUR: Color = Color(1.0, 0.82, 0.22)
const STAR_UNLIT_COLOUR: Color = Color(0.5, 0.47, 0.45)
const STAR_OUTLINE_COLOUR: Color = Color(0.2, 0.14, 0.1)

## Minimum scores for 1, 2 and 3 stars (see [method MinigameBase.get_star_thresholds]).
var thresholds: Array[int] = [0, 1, 2]:
	set(value):
		thresholds = value
		queue_redraw()

## Current score; animates the fill and pops newly earned stars.
var score: int = 0:
	set(value):
		var stars_before: int = _stars_reached(score)
		score = value
		_animate_fill()
		var stars_now: int = _stars_reached(score)
		if stars_now > stars_before:
			_pop_star(stars_now - 1)

## Displayed fill 0..1 (lags [member score] a little for a smooth bar).
var _fill: float = 0.0
## Per-star pop strength 0..1.
var _pops: Array[float] = [0.0, 0.0, 0.0]
var _fill_tween: Tween


func _init() -> void:
	custom_minimum_size.y = METER_HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var bar_left: float = STAR_RADIUS
	var bar_width: float = size.x - STAR_RADIUS * 2.0
	var bar_rect: Rect2 = Rect2(bar_left, (size.y - BAR_HEIGHT) / 2.0, bar_width, BAR_HEIGHT)
	draw_rect(bar_rect, BAR_BACKGROUND_COLOUR)
	draw_rect(Rect2(bar_rect.position, Vector2(bar_width * _fill, BAR_HEIGHT)), BAR_FILL_COLOUR)
	draw_rect(bar_rect, BAR_BORDER_COLOUR, false, STAR_OUTLINE_WIDTH)
	for star_index: int in thresholds.size():
		var centre: Vector2 = Vector2(bar_left + bar_width * _fraction_of(thresholds[star_index]), size.y / 2.0)
		var lit: bool = score >= thresholds[star_index]
		var radius: float = STAR_RADIUS * (1.0 + POP_SCALE * _pops[star_index])
		var points: PackedVector2Array = _star_points(centre, radius)
		draw_colored_polygon(points, STAR_LIT_COLOUR if lit else STAR_UNLIT_COLOUR)
		points.append(points[0])
		draw_polyline(points, STAR_OUTLINE_COLOUR, STAR_OUTLINE_WIDTH, true)


## Jumps the meter to [param new_score] with no animation (round start).
func reset_to(new_score: int) -> void:
	if _fill_tween != null:
		_fill_tween.kill()
	score = new_score
	_fill = _fraction_of(new_score)
	_pops = [0.0, 0.0, 0.0]
	queue_redraw()


func _fraction_of(value: int) -> float:
	var top: int = thresholds[thresholds.size() - 1]
	return clampf(float(value) / top, 0.0, 1.0) if top > 0 else 1.0


func _stars_reached(value: int) -> int:
	return thresholds.filter(func(threshold: int) -> bool: return value >= threshold).size()


func _animate_fill() -> void:
	if not is_inside_tree():
		_fill = _fraction_of(score)
		return
	if _fill_tween != null:
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.tween_method(_set_fill, _fill, _fraction_of(score), FILL_SECONDS)


func _pop_star(star_index: int) -> void:
	if not is_inside_tree() or star_index >= _pops.size():
		return
	var tween: Tween = create_tween()
	tween.tween_method(_set_pop.bind(star_index), 1.0, 0.0, POP_SECONDS) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _set_fill(value: float) -> void:
	_fill = value
	queue_redraw()


func _set_pop(value: float, star_index: int) -> void:
	_pops[star_index] = value
	queue_redraw()


func _star_points(centre: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in STAR_POINTS * 2:
		var point_radius: float = radius if i % 2 == 0 else radius * STAR_INNER_RATIO
		# Start at the top (-90 degrees) so the star stands upright.
		var angle: float = -PI / 2.0 + PI * i / STAR_POINTS
		points.append(centre + Vector2.from_angle(angle) * point_radius)
	return points
