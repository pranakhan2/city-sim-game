## One item on the Tinker Bench workbench (purely visual).
##
## Drawn by [MergeItemArt]; origin is the item centre. [MergeBoardView]
## creates, moves and frees these. Each view owns one movement tween and one
## scale tween so a new animation (or the player grabbing the item mid-way)
## always cleanly replaces the previous one instead of fighting it.
class_name MergeItemView
extends Node2D

## Soft shadow under the item.
const SHADOW_COLOUR: Color = Color(0.0, 0.0, 0.0, 0.16)

## Shadow ellipse offset and size, as fractions of the radius.
const SHADOW_OFFSET_RATIO: float = 0.82
const SHADOW_RADII_RATIO: Vector2 = Vector2(0.7, 0.16)

## Extra shadow offset while the item is lifted (being dragged).
const LIFTED_SHADOW_OFFSET_RATIO: float = 0.25

## Tier shown (1..MergeTuning.MAX_TIER).
var tier: int = 1:
	set(value):
		tier = value
		queue_redraw()

## Half-size of the drawing (board units).
var radius: float = 40.0

## While true the shadow drops further, selling the "picked up" look.
var lifted: bool = false:
	set(value):
		lifted = value
		queue_redraw()

var _move_tween: Tween
var _scale_tween: Tween


## Glides to [param target] over [param duration] seconds, replacing any
## earlier movement. Returns the tween so callers may await it.
func move_to(target: Vector2, duration: float, transition: Tween.TransitionType = Tween.TRANS_QUAD) -> Tween:
	stop_moving()
	_move_tween = create_tween()
	_move_tween.tween_property(self, "position", target, duration).set_trans(transition).set_ease(Tween.EASE_OUT)
	return _move_tween


## Cancels any running movement (e.g. the player grabbed the item).
func stop_moving() -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()


## Starts a fresh scale tween, replacing any earlier one. Callers chain
## steps onto the returned tween.
func new_scale_tween() -> Tween:
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	_scale_tween = create_tween()
	return _scale_tween


func _draw() -> void:
	var shadow_offset: float = SHADOW_OFFSET_RATIO + (LIFTED_SHADOW_OFFSET_RATIO if lifted else 0.0)
	var shadow: PackedVector2Array = []
	var segments: int = MergeItemArt.ROUND_SEGMENTS
	for i: int in segments:
		var angle: float = TAU * float(i) / float(segments)
		shadow.append(Vector2(cos(angle) * SHADOW_RADII_RATIO.x, sin(angle) * SHADOW_RADII_RATIO.y + shadow_offset) * radius)
	draw_colored_polygon(shadow, SHADOW_COLOUR)
	MergeItemArt.draw_item(self, tier, Vector2.ZERO, radius)
