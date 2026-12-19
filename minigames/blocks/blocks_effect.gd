## Short-lived visual effects on the "Foundation Fit" board.
##
## One Node2D class covers the three effects the board needs, each drawn from
## a single [member progress] value that a tween runs from 0 to 1 before the
## node frees itself:
## - VANISH: a cleared block swells, spins a little and shrinks away.
## - SWEEP: a bright band runs along a cleared row or column.
## - FLASH: a white flash over a freshly placed block ("thunk").
## Positions and sizes are in the board view's local pixels.
class_name BlocksEffect
extends Node2D

## Which effect this node draws.
enum Kind { VANISH, SWEEP, FLASH }

## How long each kind runs, in seconds (index = [enum Kind]).
const DURATIONS: Array[float] = [0.36, 0.3, 0.22]

## Peak scale of a vanishing block before it shrinks.
const VANISH_SWELL: float = 1.18

## Share of the vanish spent swelling (the rest is shrinking).
const VANISH_SWELL_SHARE: float = 0.3

## Spin of a vanishing block over its life, in radians.
const VANISH_SPIN: float = 0.5

## Colour of the sweep band and the placement flash.
const LIGHT_COLOUR: Color = Color(1.0, 0.97, 0.8)

## Peak opacity of the sweep band.
const SWEEP_ALPHA: float = 0.85

## Length of the sweep band's bright head, relative to the line length.
const SWEEP_HEAD_RATIO: float = 0.35

## Peak opacity of the placement flash.
const FLASH_ALPHA: float = 0.75

## 0 at the start of the effect, 1 at the end. Driven by a tween.
var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()

var _kind: Kind = Kind.FLASH
var _rect: Rect2 = Rect2()
var _material: int = 0
var _horizontal: bool = true


## A cleared block of [param material] in [param rect] that pops away after
## [param delay] seconds (staggered along the line for the sweep look).
static func make_vanish(rect: Rect2, material: int, delay: float) -> BlocksEffect:
	var effect: BlocksEffect = _create(Kind.VANISH, rect)
	effect._material = material
	effect._start(delay)
	return effect


## A light band running along [param line_rect] ([param horizontal] = a row).
static func make_sweep(line_rect: Rect2, horizontal: bool) -> BlocksEffect:
	var effect: BlocksEffect = _create(Kind.SWEEP, line_rect)
	effect._horizontal = horizontal
	effect._start(0.0)
	return effect


## A quick white flash over a just-placed block in [param rect].
static func make_flash(rect: Rect2) -> BlocksEffect:
	var effect: BlocksEffect = _create(Kind.FLASH, rect)
	effect._start(0.0)
	return effect


static func _create(kind: Kind, rect: Rect2) -> BlocksEffect:
	var effect: BlocksEffect = BlocksEffect.new()
	effect._kind = kind
	# Draw around the node's position so scale and rotation pivot on the centre.
	effect.position = rect.get_center()
	effect._rect = Rect2(-rect.size / 2.0, rect.size)
	return effect


func _start(delay: float) -> void:
	# The tween is created once the node is in the tree (it needs a SceneTree).
	ready.connect(func() -> void:
		var tween: Tween = create_tween()
		tween.tween_interval(delay)
		tween.tween_property(self, "progress", 1.0, DURATIONS[_kind])
		tween.tween_callback(queue_free))


func _draw() -> void:
	match _kind:
		Kind.VANISH:
			_draw_vanish()
		Kind.SWEEP:
			_draw_sweep()
		Kind.FLASH:
			var flash: Color = LIGHT_COLOUR
			flash.a = FLASH_ALPHA * (1.0 - progress)
			draw_rect(_rect, flash)


func _draw_vanish() -> void:
	var block_scale: float
	if progress < VANISH_SWELL_SHARE:
		block_scale = lerpf(1.0, VANISH_SWELL, progress / VANISH_SWELL_SHARE)
	else:
		block_scale = lerpf(VANISH_SWELL, 0.0, (progress - VANISH_SWELL_SHARE) / (1.0 - VANISH_SWELL_SHARE))
	if block_scale <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, progress * VANISH_SPIN, Vector2.ONE * block_scale)
	BlocksMaterialArt.draw_block(self, _rect, _material, true, 1.0 - progress * 0.5)
	draw_set_transform(Vector2.ZERO)


func _draw_sweep() -> void:
	var length: float = _rect.size.x if _horizontal else _rect.size.y
	var head_length: float = length * SWEEP_HEAD_RATIO
	# The head travels from before the start to past the end of the line.
	var head_start: float = lerpf(-head_length, length, progress)
	var band: Color = LIGHT_COLOUR
	band.a = SWEEP_ALPHA * (1.0 - progress * 0.5)
	var start: float = clampf(head_start, 0.0, length)
	var end: float = clampf(head_start + head_length, 0.0, length)
	if end <= start:
		return
	var band_rect: Rect2
	if _horizontal:
		band_rect = Rect2(_rect.position + Vector2(start, 0.0), Vector2(end - start, _rect.size.y))
	else:
		band_rect = Rect2(_rect.position + Vector2(0.0, start), Vector2(_rect.size.x, end - start))
	draw_rect(band_rect, band)
