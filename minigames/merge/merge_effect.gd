## Short-lived flourish on the Tinker Bench (purely cosmetic): a ring of
## sawdust sparks and an expanding shock ring, used for merges, deliveries
## and masterpieces. Animates itself in [method _process], frees itself when
## done (fire and forget) and pauses with the game.
class_name MergeEffect
extends Node2D

## Lifetime in seconds.
const DURATION: float = 0.5

## Sparks per burst.
const SPARK_COUNT: int = 10

## How far sparks fly, relative to the effect size.
const SPARK_SPREAD: float = 1.5

## Random jitter of each spark's angle (radians) and speed (fraction).
const SPARK_ANGLE_JITTER: float = 0.25
const SPARK_SPEED_MIN: float = 0.6

## Spark dot size, relative to the effect size.
const SPARK_SIZE_RATIO: float = 0.13

## Ring starts at this fraction of its final size.
const RING_START_RATIO: float = 0.3

## Ring edge thickness relative to the effect size.
const RING_THICKNESS_RATIO: float = 0.1

## Bright core colour of the ring.
const RING_COLOUR: Color = Color(1.0, 1.0, 0.92)

var _colour: Color = Color.WHITE
var _size: float = 40.0
var _elapsed: float = 0.0
var _directions: Array[Vector2] = []


## A burst in [param colour] reaching about [param size] board units out.
static func make_burst(colour: Color, size: float) -> MergeEffect:
	var effect: MergeEffect = MergeEffect.new()
	effect._colour = colour
	effect._size = size
	for i: int in SPARK_COUNT:
		var angle: float = TAU * float(i) / float(SPARK_COUNT) + randf_range(-SPARK_ANGLE_JITTER, SPARK_ANGLE_JITTER)
		effect._directions.append(Vector2.from_angle(angle) * randf_range(SPARK_SPEED_MIN, 1.0))
	return effect


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	var fade: float = 1.0 - progress
	# Ease-out so sparks shoot out fast then drift.
	var travel: float = 1.0 - pow(1.0 - progress, 3.0)
	for direction: Vector2 in _directions:
		draw_circle(direction * _size * SPARK_SPREAD * travel, _size * SPARK_SIZE_RATIO * fade + 1.0, Color(_colour, fade))
	var ring_radius: float = _size * lerpf(RING_START_RATIO, 1.0, travel)
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, MergeItemArt.ROUND_SEGMENTS, Color(RING_COLOUR, fade), _size * RING_THICKNESS_RATIO * fade + 1.0, true)
