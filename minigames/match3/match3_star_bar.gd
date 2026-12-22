## Score progress bar with three star markers for the Café Match HUD.
##
## The bar fills towards the 3-star score. Star 1 sits at the start (every
## finished round earns it), stars 2 and 3 sit at their thresholds and light
## up once reached, so the player always sees the next goal. The fill eases
## towards the real score so big combos visibly surge.
class_name Match3StarBar
extends Control

## Outer radius of a star marker.
const STAR_RADIUS: float = 13.0

## How quickly the displayed fill catches up with the score (per second, 0..1 blend rate).
const FILL_CATCH_UP_RATE: float = 6.0

## Scale bump of a star the moment it lights up.
const STAR_POP_SCALE: float = 1.5

## How fast that bump settles (per second).
const STAR_POP_DECAY: float = 3.0

var _thresholds: Array[int] = [0, 1, 2]
var _score: int = 0
var _shown_score: float = 0.0
var _star_pop: Array[float] = [0.0, 0.0, 0.0]
var _track_style: StyleBox = ThemeBuilder.bar_box(true, UiStyle.colour("track"))
var _fill_style: StyleBox = ThemeBuilder.bar_box(false, UiStyle.colour("play"))


func _init() -> void:
	custom_minimum_size = Vector2(0.0, STAR_RADIUS * 2.0 + 4.0)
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
		# Pop the star the moment the visible fill reaches it.
		var threshold: float = float(_thresholds[star_index])
		if star_index > 0 and previous < threshold and _shown_score >= threshold:
			_star_pop[star_index] = 1.0
	queue_redraw()


func _draw() -> void:
	var full_score: float = float(maxi(1, _thresholds[_thresholds.size() - 1]))
	var left: float = STAR_RADIUS
	var right: float = size.x - STAR_RADIUS
	var centre_y: float = size.y / 2.0
	var bar_height: float = float(UiStyle.metric("bar"))
	var track: Rect2 = Rect2(left, centre_y - bar_height / 2.0, right - left, bar_height)
	draw_style_box(_track_style, track)
	var fill_ratio: float = clampf(_shown_score / full_score, 0.0, 1.0)
	if fill_ratio > 0.0:
		draw_style_box(_fill_style, Rect2(track.position, Vector2(track.size.x * fill_ratio, track.size.y)))
	for star_index: int in _thresholds.size():
		var ratio: float = float(_thresholds[star_index]) / full_score
		var lit: bool = star_index == 0 or _shown_score >= float(_thresholds[star_index])
		var radius: float = STAR_RADIUS * (1.0 + (STAR_POP_SCALE - 1.0) * _star_pop[star_index])
		var centre: Vector2 = Vector2(lerpf(left, right, ratio), centre_y)
		draw_texture_rect(UiIcons.get_icon("star" if lit else "star_off"), Rect2(centre - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
