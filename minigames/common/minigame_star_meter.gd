## Score bar with three stars, shared by every mini-game's HUD.
##
## The bar fills towards the 3-star score. The first star sits at the start
## (finishing always earns it), the others at their thresholds; each lights
## up with a pop when the bar reaches it, so the next goal is always in
## sight. The fill eases towards the real score, so big moves visibly surge.
class_name MinigameStarMeter
extends Control

## Star radius in points.
const STAR_RADIUS: float = 13.0
## Shortest useful meter in points (it stretches in containers).
const MIN_WIDTH: float = 120.0
## How quickly the fill catches up with the score (blend rate per second),
## and the gap in points of score at which it simply arrives.
const CATCH_UP_RATE: float = 6.0
const ARRIVE_GAP: float = 1.0
## Extra size of a star as it lights up, and how fast that settles (per second).
const POP_SCALE: float = 0.5
const POP_DECAY: float = 3.0

var _thresholds: Array[int] = [0, 1, 2]
var _score: int = 0
var _shown_score: float = 0.0
var _pops: Array[float] = [0.0, 0.0, 0.0]
var _track_box: StyleBoxFlat = ThemeBuilder.bar_box(UiStyle.TRACK)
var _fill_box: StyleBoxFlat = ThemeBuilder.bar_box(UiStyle.PLAY)


func _init() -> void:
	custom_minimum_size = UiStyle.size(Vector2(MIN_WIDTH, STAR_RADIUS * 2.0 + UiStyle.TIGHT_GAP))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the scores for 1, 2 and 3 stars and empties the bar (round start).
func setup(thresholds: Array[int]) -> void:
	_thresholds = thresholds
	_score = 0
	_shown_score = 0.0
	_pops.fill(0.0)
	queue_redraw()


## The score the bar should head for.
func set_score(score: int) -> void:
	_score = score


func _process(delta: float) -> void:
	var is_settled: bool = _shown_score == float(_score) and _pops.max() == 0.0
	if is_settled:
		return
	var previous: float = _shown_score
	_shown_score = lerpf(_shown_score, float(_score), clampf(CATCH_UP_RATE * delta, 0.0, 1.0))
	if absf(_shown_score - float(_score)) < ARRIVE_GAP:
		_shown_score = float(_score)
	for index: int in _pops.size():
		_pops[index] = maxf(0.0, _pops[index] - POP_DECAY * delta)
		if index > 0 and previous < _thresholds[index] and _shown_score >= _thresholds[index]:
			_pops[index] = 1.0
	queue_redraw()


func _draw() -> void:
	var full_score: float = float(maxi(1, _thresholds[-1]))
	var radius: float = UiStyle.px(STAR_RADIUS)
	var track: Rect2 = Rect2(radius, (size.y - UiStyle.px(UiStyle.BAR)) / 2.0, size.x - radius * 2.0, UiStyle.px(UiStyle.BAR))
	draw_style_box(_track_box, track)
	var filled: float = clampf(_shown_score / full_score, 0.0, 1.0)
	if filled > 0.0:
		draw_style_box(_fill_box, Rect2(track.position, Vector2(track.size.x * filled, track.size.y)))
	for index: int in _thresholds.size():
		var is_lit: bool = index == 0 or _shown_score >= _thresholds[index]
		var star_radius: float = radius * (1.0 + POP_SCALE * _pops[index])
		var centre: Vector2 = Vector2(track.position.x + track.size.x * _thresholds[index] / full_score, size.y / 2.0)
		draw_texture_rect(UiIcons.get_icon("star" if is_lit else "star_off"), Rect2(centre - Vector2.ONE * star_radius, Vector2.ONE * star_radius * 2.0), false)
