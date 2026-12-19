## One piece of produce on the "Market Sort" belt.
##
## Display only: [SortingPlayfield] positions it every frame (riding the belt,
## following a finger, or easing back after a wrong drop) and handles all
## input. This control draws the produce on a small round tray and plays its
## own little animations - popping in, the "selected" glow, being lifted
## while dragged, flying into a crate and dropping off the end of the belt.
class_name SortingItemView
extends Control

## Seconds for the pop-in when the item appears on the belt.
const POP_IN_SECONDS: float = 0.25

## Seconds for the flight into a crate.
const FLY_SECONDS: float = 0.22

## Scale the item shrinks to as it drops into a crate.
const FLY_END_SCALE: float = 0.45

## Seconds for the fall off the end of the belt.
const FALL_SECONDS: float = 0.5

## How far (in item heights) the item drops when it falls off the belt.
const FALL_DISTANCE_RATIO: float = 1.2

## Turn (radians) while falling off the belt.
const FALL_SPIN: float = 1.2

## Extra scale while the item is held by a finger or the mouse.
const LIFT_SCALE: float = 0.18

## Seconds for the lift / set-down scale change.
const LIFT_SECONDS: float = 0.1

## Picture size as a fraction of the item's size.
const ICON_SIZE_RATIO: float = 0.82

## Tray under the produce, as a fraction of the item's size.
const TRAY_RADIUS_RATIO: float = 0.46

## Selection ring: radius (fraction of size), width and pulse speed.
const RING_RADIUS_RATIO: float = 0.52
const RING_WIDTH: float = 5.0
const RING_PULSE_SPEED: float = 7.0
const RING_PULSE_AMOUNT: float = 0.06

## Shadow offset while lifted (fraction of size).
const LIFT_SHADOW_OFFSET_RATIO: float = 0.12

## Shadow offset while resting on the belt, in pixels.
const RESTING_SHADOW_OFFSET: float = 3.0

## Width of the tray's rim.
const TRAY_BORDER_WIDTH: float = 2.0

## Dark edge drawn around the white selection ring so it shows on any colour.
const RING_OUTLINE_EXTRA: float = 4.0

const TRAY_COLOUR: Color = Color(1.0, 0.96, 0.86, 0.85)
const TRAY_BORDER_COLOUR: Color = Color(0.55, 0.4, 0.25, 0.9)
const SHADOW_COLOUR: Color = Color(0, 0, 0, 0.28)
const RING_COLOUR: Color = Color(1.0, 1.0, 1.0)
const RING_OUTLINE_COLOUR: Color = Color(0.1, 0.06, 0.04)
const CURVE_SEGMENTS: int = 40

## Id of the [SortingRules.Item] this view shows.
var item_id: int = 0

## [enum SortingRules.Produce] kind drawn.
var kind: int = 0

## Whether the rotten look is drawn.
var spoiled: bool = false

## True while tapped-and-waiting for a crate tap (draws a pulsing ring).
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

## True once the item has been sorted or missed; it only finishes its
## animation and frees itself (the playfield stops moving it).
var leaving: bool = false

var _lift: float = 0.0
var _lift_tween: Tween
var _ring_phase: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_centre_pivot)


func _ready() -> void:
	# "resized" is not sent for a size set before entering the tree.
	_centre_pivot()


func _process(delta: float) -> void:
	if selected:
		_ring_phase += delta * RING_PULSE_SPEED
		queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size / 2.0
	var shadow_offset: Vector2 = Vector2(0, size.y * LIFT_SHADOW_OFFSET_RATIO * _lift)
	var tray_radius: float = size.x * TRAY_RADIUS_RATIO
	draw_circle(centre + shadow_offset + Vector2(0, RESTING_SHADOW_OFFSET), tray_radius, SHADOW_COLOUR, true, -1.0, true)
	draw_circle(centre, tray_radius, TRAY_COLOUR, true, -1.0, true)
	draw_arc(centre, tray_radius, 0.0, TAU, CURVE_SEGMENTS, TRAY_BORDER_COLOUR, TRAY_BORDER_WIDTH, true)
	SortingIcons.draw_produce(self, kind, centre, size.x * ICON_SIZE_RATIO, spoiled)
	if selected:
		var ring_radius: float = size.x * RING_RADIUS_RATIO * (1.0 + sin(_ring_phase) * RING_PULSE_AMOUNT)
		draw_arc(centre, ring_radius, 0.0, TAU, CURVE_SEGMENTS, RING_OUTLINE_COLOUR, RING_WIDTH + RING_OUTLINE_EXTRA, true)
		draw_arc(centre, ring_radius, 0.0, TAU, CURVE_SEGMENTS, RING_COLOUR, RING_WIDTH, true)


## Centre of the item in its parent's coordinates.
func get_centre() -> Vector2:
	return position + size / 2.0


## Moves the item so its centre is at [param centre] (parent coordinates).
func set_centre(centre: Vector2) -> void:
	position = centre - size / 2.0


## Pops the item in from nothing (it just appeared on the belt).
func pop_in() -> void:
	scale = Vector2.ZERO
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, POP_IN_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Lifts the item (held) or sets it back down.
func set_lifted(lifted: bool) -> void:
	if _lift_tween != null and _lift_tween.is_valid():
		_lift_tween.kill()
	_lift_tween = create_tween()
	var target_scale: Vector2 = Vector2.ONE * (1.0 + LIFT_SCALE if lifted else 1.0)
	_lift_tween.set_parallel()
	_lift_tween.tween_property(self, "scale", target_scale, LIFT_SECONDS)
	_lift_tween.tween_method(_set_lift, _lift, 1.0 if lifted else 0.0, LIFT_SECONDS)


## Flies into a crate whose opening is at [param target_centre] (parent
## coordinates), shrinking as it drops in, then calls [param on_landed] and
## frees itself.
func fly_into(target_centre: Vector2, on_landed: Callable) -> void:
	leaving = true
	selected = false
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(self, "position", target_centre - size / 2.0, FLY_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "scale", Vector2.ONE * FLY_END_SCALE, FLY_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(on_landed)
	tween.chain().tween_callback(queue_free)


## Tumbles off the end of the belt and fades away.
func fall_off() -> void:
	leaving = true
	selected = false
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y + size.y * FALL_DISTANCE_RATIO, FALL_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "rotation", FALL_SPIN, FALL_SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, FALL_SECONDS)
	tween.chain().tween_callback(queue_free)


## Scale and spin around the middle of the item.
func _centre_pivot() -> void:
	pivot_offset = size / 2.0


func _set_lift(value: float) -> void:
	_lift = value
	queue_redraw()
