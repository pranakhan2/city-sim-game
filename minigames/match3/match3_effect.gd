## Short-lived visual flourish on the Café Match board (purely cosmetic).
##
## Three flavours, made with the static constructors:
## [method make_burst] (crumbs flying out of a popped treat),
## [method make_beam] (the flash of a line clearer) and
## [method make_ring] (the shock wave of an area / colour clearer).
## The node animates itself in [method _process] and frees itself when done,
## so the board view can fire and forget. It pauses with the game.
class_name Match3Effect
extends Node2D

## Which flourish this node draws.
enum Style { BURST, BEAM, RING }

## Lifetime of a crumb burst, in seconds.
const BURST_DURATION: float = 0.45

## Number of crumbs per burst.
const BURST_PARTICLES: int = 8

## How far crumbs travel, relative to the given size.
const BURST_SPREAD: float = 1.6

## Lifetime of a line-clearer beam, in seconds.
const BEAM_DURATION: float = 0.35

## Lifetime of an area / colour ring, in seconds.
const RING_DURATION: float = 0.5

## Thickest a ring's edge gets (board units), so huge rings stay airy.
const RING_MAX_THICKNESS: float = 18.0

## Colour of beams and rings (tinted by the treat colour).
const FLASH_COLOUR: Color = Color(1.0, 1.0, 0.92)

var _style: Style = Style.BURST
var _colour: Color = Color.WHITE
var _size: float = 40.0
var _length: float = 0.0
var _horizontal: bool = true
var _duration: float = BURST_DURATION
var _elapsed: float = 0.0
var _directions: Array[Vector2] = []


## Crumbs of [param colour] flying out from the node's position.
## [param size] is roughly the piece radius.
static func make_burst(colour: Color, size: float) -> Match3Effect:
	var effect: Match3Effect = Match3Effect.new()
	effect._style = Style.BURST
	effect._colour = colour
	effect._size = size
	effect._duration = BURST_DURATION
	for i: int in BURST_PARTICLES:
		var angle: float = TAU * float(i) / float(BURST_PARTICLES) + randf_range(-0.3, 0.3)
		effect._directions.append(Vector2.from_angle(angle) * randf_range(0.6, 1.0))
	return effect


## A bright beam [param length] long across a row ([param horizontal]) or
## column, centred on the node's position. [param thickness] is its width.
static func make_beam(horizontal: bool, length: float, thickness: float, colour: Color) -> Match3Effect:
	var effect: Match3Effect = Match3Effect.new()
	effect._style = Style.BEAM
	effect._horizontal = horizontal
	effect._length = length
	effect._size = thickness
	effect._colour = colour
	effect._duration = BEAM_DURATION
	return effect


## An expanding ring that grows to [param max_radius].
static func make_ring(max_radius: float, colour: Color) -> Match3Effect:
	var effect: Match3Effect = Match3Effect.new()
	effect._style = Style.RING
	effect._size = max_radius
	effect._colour = colour
	effect._duration = RING_DURATION
	return effect


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var fade: float = 1.0 - progress
	match _style:
		Style.BURST:
			_draw_burst(progress, fade)
		Style.BEAM:
			_draw_beam(progress, fade)
		Style.RING:
			_draw_ring(progress, fade)


func _draw_burst(progress: float, fade: float) -> void:
	# Ease-out so crumbs shoot out fast then drift.
	var travel: float = 1.0 - pow(1.0 - progress, 3.0)
	for direction: Vector2 in _directions:
		var at: Vector2 = direction * _size * BURST_SPREAD * travel
		draw_circle(at, _size * 0.16 * fade + 1.0, Color(_colour, fade))


func _draw_beam(progress: float, fade: float) -> void:
	var thickness: float = _size * (1.0 + progress)
	var extent: Vector2 = Vector2(_length, thickness) if _horizontal else Vector2(thickness, _length)
	var glow: Color = Color(_colour.lerp(FLASH_COLOUR, 0.5), 0.55 * fade)
	draw_rect(Rect2(-extent / 2.0, extent), glow)
	var core: Vector2 = Vector2(_length, thickness * 0.35) if _horizontal else Vector2(thickness * 0.35, _length)
	draw_rect(Rect2(-core / 2.0, core), Color(FLASH_COLOUR, fade))


func _draw_ring(progress: float, fade: float) -> void:
	var ring_radius: float = _size * (0.2 + 0.8 * progress)
	draw_circle(Vector2.ZERO, ring_radius, Color(_colour, 0.18 * fade))
	var thickness: float = minf(_size * 0.12, RING_MAX_THICKNESS) * fade + 1.0
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, Match3Shapes.ROUND_SEGMENTS * 2, Color(FLASH_COLOUR, fade), thickness, true)
