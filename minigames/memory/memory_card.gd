## One card of the "Library Memory" board.
##
## Emits [signal tapped] the moment it is pressed (mouse click or touch).
## The card only *shows* state - the scene tells it to
## flip, celebrate or shake after asking [MemoryRules] what happened.
##
## Animations:
## - flip: [member Control.scale].x squashes to 0, the drawn side swaps, then
##   it springs back (pivot is kept at the centre);
## - celebrate: a pulse plus sparkles flying out, drawn in [method _draw] so it
##   never fights the flip tween;
## - shake: a short horizontal wobble for a mismatch.
class_name MemoryCard
extends Control

## The player pressed this card (fires on press, not release, so play feels snappy).
signal tapped(card_index: int)

## Seconds for a full flip (half to squash, half to open).
const FLIP_SECONDS: float = 0.24

## Seconds for the match pulse and sparkles.
const CELEBRATE_SECONDS: float = 0.6

## Extra scale at the peak of the match pulse.
const PULSE_SCALE: float = 0.14

## Draw order while celebrating, so sparkles show over neighbouring cards.
const CELEBRATE_Z_INDEX: int = 1

## Seconds for the mismatch wobble.
const SHAKE_SECONDS: float = 0.32

## Wobble distance as a fraction of the card width.
const SHAKE_WIDTH_RATIO: float = 0.06

## Wobble oscillations during [constant SHAKE_SECONDS].
const SHAKE_CYCLES: float = 3.0

## Seconds for the card to pop in when a board is dealt.
const DEAL_SECONDS: float = 0.28

## Number of sparkles thrown out on a match.
const SPARKLE_COUNT: int = 8

## How far sparkles travel, as a fraction of the card height.
const SPARKLE_DISTANCE_RATIO: float = 0.75

## Sparkle size as a fraction of the card width.
const SPARKLE_SIZE_RATIO: float = 0.09

## Sparkles smaller than this (in pixels) are not drawn.
const MIN_SPARKLE_RADIUS: float = 1.0

## Corner radius as a fraction of the card width.
const CORNER_RATIO: float = 0.12

## Border width as a fraction of the card width (min 2 px).
const BORDER_RATIO: float = 0.035

## Icon size as a fraction of the card's shorter side.
const ICON_SIZE_RATIO: float = 0.78

## Size of the decorative diamond on the back, as a fraction of the width.
const BACK_EMBLEM_RATIO: float = 0.26

## Colours of the card back (a deep blue library-binding look).
const BACK_COLOUR: Color = Color(0.17, 0.27, 0.47)
const BACK_TRIM_COLOUR: Color = Color(0.88, 0.73, 0.36)

## Card face colours.
const FACE_COLOUR: Color = Color(1.0, 0.97, 0.9)
const FACE_BORDER_COLOUR: Color = Color(0.72, 0.62, 0.48)

## Border and tint of a matched card.
const MATCHED_BORDER_COLOUR: Color = Color(0.95, 0.72, 0.15)
const MATCHED_FACE_COLOUR: Color = Color(1.0, 0.94, 0.74)

## Sparkle colour.
const SPARKLE_COLOUR: Color = Color(1.0, 0.86, 0.3)

## Drop shadow under every card.
const SHADOW_COLOUR: Color = Color(0, 0, 0, 0.3)
const SHADOW_SIZE: int = 4

## Card index on the board (set by the scene, passed back in signals).
var card_index: int = 0

## Icon on the card face; see [MemoryIcons].
var icon_id: int = 0:
	set(value):
		icon_id = value
		queue_redraw()

## When true the card is drawn with the gold "matched" look.
var matched: bool = false:
	set(value):
		matched = value
		queue_redraw()

## Which side is currently drawn (swaps half-way through a flip).
var _showing_face: bool = false
## The side the card is flipping towards.
var _target_face_up: bool = false
var _flip_tween: Tween
var _fx_tween: Tween
## 0..1..0 strength of the match pulse.
var _pulse: float = 0.0
## 0..1 progress of the sparkles (0 or 1 = not drawn).
var _sparkle_progress: float = 0.0
## Horizontal wobble offset in pixels.
var _shake_offset: float = 0.0
var _face_style: StyleBoxFlat = StyleBoxFlat.new()
var _back_style: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)


func _draw() -> void:
	draw_set_transform(_drawing_centre(), 0.0, Vector2.ONE * _drawing_scale())
	# Drawn around the centre so the pulse grows the card evenly.
	var local_rect: Rect2 = Rect2(-size / 2.0, size)
	if _showing_face:
		_draw_face(local_rect)
	else:
		_draw_back(local_rect)
	draw_set_transform(Vector2.ZERO)
	_draw_sparkles(size / 2.0)


func _gui_input(event: InputEvent) -> void:
	# Only mouse buttons: touches arrive here too, as emulated mouse presses
	# (Input's default "emulate mouse from touch"). Listening to
	# InputEventScreenTouch as well would count every tap twice - which is
	# what BaseButton does in ACTION_MODE_BUTTON_PRESS.
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(card_index)


## Turns the card to [param face_up] with the flip animation (no-op if it is
## already showing that side).
func flip_to(face_up: bool) -> void:
	if face_up == _target_face_up and _flip_tween == null:
		return
	_target_face_up = face_up
	_kill(_flip_tween)
	scale.y = 1.0  # In case a deal-in pop was interrupted.
	_flip_tween = create_tween()
	if _showing_face != face_up:
		# Squash for the share of the half-flip still remaining, then swap sides.
		_flip_tween.tween_property(self, "scale:x", 0.0, FLIP_SECONDS * 0.5 * scale.x) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_flip_tween.tween_callback(_show_target_side)
	_flip_tween.tween_property(self, "scale:x", 1.0, FLIP_SECONDS * 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_callback(func() -> void: _flip_tween = null)


## Shows the card face up immediately (no animation).
func set_face_up_instantly(face_up: bool) -> void:
	_kill(_flip_tween)
	_flip_tween = null
	_target_face_up = face_up
	_showing_face = face_up
	scale.x = 1.0
	queue_redraw()


## Plays the match pulse and sparkles, starting after [param delay] seconds
## (so it can wait for the flip to finish).
func celebrate(delay: float = 0.0) -> void:
	_kill(_fx_tween)
	_fx_tween = create_tween().set_parallel()
	_fx_tween.tween_method(_set_pulse, 0.0, 1.0, CELEBRATE_SECONDS * 0.35).set_delay(delay) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_method(_set_pulse, 1.0, 0.0, CELEBRATE_SECONDS * 0.65).set_delay(delay + CELEBRATE_SECONDS * 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fx_tween.tween_method(_set_sparkle_progress, 0.0, 1.0, CELEBRATE_SECONDS).set_delay(delay)
	# Turn gold at the peak of the pulse rather than at the very end.
	_fx_tween.tween_callback(func() -> void: matched = true).set_delay(delay + CELEBRATE_SECONDS * 0.35)
	# Draw above the neighbouring cards while the pulse and sparkles overlap them.
	z_index = CELEBRATE_Z_INDEX
	_fx_tween.chain().tween_callback(func() -> void: z_index = 0)


## Plays the "wrong pair" wobble after [param delay] seconds.
func shake(delay: float = 0.0) -> void:
	_kill(_fx_tween)
	_fx_tween = create_tween()
	_fx_tween.tween_method(_set_shake_progress, 0.0, 1.0, SHAKE_SECONDS).set_delay(delay)


## Pops the card in from nothing after [param delay] seconds (board deal).
func deal_in(delay: float) -> void:
	set_face_up_instantly(false)
	scale = Vector2.ZERO
	_flip_tween = create_tween()
	_flip_tween.tween_property(self, "scale", Vector2.ONE, DEAL_SECONDS).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_callback(func() -> void: _flip_tween = null)


# --- Internals ---------------------------------------------------------------

func _draw_face(rect: Rect2) -> void:
	_face_style.bg_color = MATCHED_FACE_COLOUR if matched else FACE_COLOUR
	_face_style.border_color = MATCHED_BORDER_COLOUR if matched else FACE_BORDER_COLOUR
	draw_style_box(_face_style, rect)
	# draw_icon sets its own transform, so give it card-space values.
	var icon_size: float = minf(rect.size.x, rect.size.y) * ICON_SIZE_RATIO * _drawing_scale()
	MemoryIcons.draw_icon(self, icon_id, _drawing_centre(), icon_size)


func _draw_back(rect: Rect2) -> void:
	draw_style_box(_back_style, rect)
	# A gold diamond with a smaller blue one inside: a simple book-plate emblem.
	var centre: Vector2 = rect.get_center()
	var radius: float = rect.size.x * BACK_EMBLEM_RATIO
	draw_colored_polygon(_diamond(centre, radius), BACK_TRIM_COLOUR)
	draw_colored_polygon(_diamond(centre, radius * 0.55), BACK_COLOUR)
	var inset: float = rect.size.x * CORNER_RATIO
	var inner: Rect2 = rect.grow(-inset)
	draw_rect(inner, BACK_TRIM_COLOUR.darkened(0.2), false, maxf(1.0, rect.size.x * BORDER_RATIO * 0.5), true)


func _draw_sparkles(centre: Vector2) -> void:
	if _sparkle_progress <= 0.0 or _sparkle_progress >= 1.0:
		return
	var distance: float = size.y * SPARKLE_DISTANCE_RATIO * _sparkle_progress
	var sparkle_radius: float = size.x * SPARKLE_SIZE_RATIO * (1.0 - _sparkle_progress)
	if sparkle_radius < MIN_SPARKLE_RADIUS:
		return  # Too small to see, and degenerate polygons fail to triangulate.
	var colour: Color = SPARKLE_COLOUR
	colour.a = 1.0 - _sparkle_progress
	for i: int in SPARKLE_COUNT:
		var angle: float = TAU * i / SPARKLE_COUNT
		var position_on_ring: Vector2 = centre + Vector2.from_angle(angle) * distance
		draw_colored_polygon(_four_point_star(position_on_ring, sparkle_radius), colour)


## A diamond (square rotated 45 degrees) of [param radius] around [param centre].
func _diamond(centre: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([
		centre + Vector2(0, -radius), centre + Vector2(radius, 0),
		centre + Vector2(0, radius), centre + Vector2(-radius, 0)])


## A four-pointed twinkle shape.
func _four_point_star(centre: Vector2, radius: float) -> PackedVector2Array:
	var waist: float = radius * 0.3
	return PackedVector2Array([
		centre + Vector2(0, -radius), centre + Vector2(waist, -waist),
		centre + Vector2(radius, 0), centre + Vector2(waist, waist),
		centre + Vector2(0, radius), centre + Vector2(-waist, waist),
		centre + Vector2(-radius, 0), centre + Vector2(-waist, -waist)])


## Where the card is drawn around: its centre, nudged by the mismatch wobble.
func _drawing_centre() -> Vector2:
	return size / 2.0 + Vector2(_shake_offset, 0.0)


## Current draw scale: 1 normally, larger during the match pulse.
func _drawing_scale() -> float:
	return 1.0 + PULSE_SCALE * _pulse


func _show_target_side() -> void:
	_showing_face = _target_face_up
	queue_redraw()


func _set_pulse(value: float) -> void:
	_pulse = value
	queue_redraw()


func _set_sparkle_progress(value: float) -> void:
	_sparkle_progress = value
	queue_redraw()


func _set_shake_progress(progress: float) -> void:
	# A sine wobble that dies away towards the end.
	_shake_offset = sin(progress * TAU * SHAKE_CYCLES) * (1.0 - progress) * size.x * SHAKE_WIDTH_RATIO
	queue_redraw()


func _on_resized() -> void:
	pivot_offset = size / 2.0
	var corner: int = roundi(size.x * CORNER_RATIO)
	var border: int = maxi(2, roundi(size.x * BORDER_RATIO))
	for style: StyleBoxFlat in [_face_style, _back_style]:
		style.set_corner_radius_all(corner)
		style.set_border_width_all(border)
		style.shadow_color = SHADOW_COLOUR
		style.shadow_size = SHADOW_SIZE
		style.anti_aliasing = true
	_back_style.bg_color = BACK_COLOUR
	_back_style.border_color = BACK_TRIM_COLOUR
	queue_redraw()


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
