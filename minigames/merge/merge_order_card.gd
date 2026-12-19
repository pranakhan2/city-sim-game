## One customer order card on the Tinker Bench order board (visual + taps).
##
## Shows the wanted item (icon, name, tier badge), the points it pays and a
## patience bar that drains; while empty it reads "Next customer...".
## The game (merge.gd) feeds it from [MergeRound] every frame via
## [method show_order]. Players deliver by dragging a matching item onto the
## card (the board view reports the drop) or by tapping a selected item and
## then the card, which is why the card reports presses via [signal pressed].
## Input: only mouse events are handled - touches arrive as emulated mouse
## events, so each tap is handled exactly once.
class_name MergeOrderCard
extends Control

## The card was pressed (tap-to-deliver).
signal pressed(slot: int)

## Smallest card size (comfortably above the 48 px touch minimum).
const MIN_CARD_SIZE: Vector2 = Vector2(190.0, 112.0)

## Inner padding.
const PADDING: float = 12.0

## Card colours.
const CARD_COLOUR: Color = Color(1.0, 0.97, 0.9)
const CARD_BORDER_COLOUR: Color = Color(0.55, 0.4, 0.28)
const EMPTY_CARD_COLOUR: Color = Color(0.93, 0.88, 0.8, 0.7)

## Border while a matching item hovers over the card or the hint pulses it.
const GLOW_COLOUR: Color = Color(0.0, 0.62, 0.45)

## Border thickness normally / when glowing, and the corner radius.
const BORDER_WIDTH: int = 3
const GLOW_BORDER_WIDTH: int = 7
const CORNER_RADIUS: int = 14

## Text colours and sizes.
const TEXT_COLOUR: Color = Color(0.3, 0.2, 0.13)
const POINTS_COLOUR: Color = Color(0.0, 0.45, 0.7)
const MUTED_TEXT_COLOUR: Color = Color(0.55, 0.48, 0.42)
const NAME_FONT_SIZE: int = 24
const POINTS_FONT_SIZE: int = 30

## Patience bar height and its colours (full -> nearly gone).
const PATIENCE_BAR_HEIGHT: float = 10.0
const PATIENCE_TRACK_COLOUR: Color = Color(0.85, 0.8, 0.72)
const PATIENCE_FULL_COLOUR: Color = Color(0.0, 0.62, 0.45)
const PATIENCE_LOW_COLOUR: Color = Color(0.84, 0.37, 0.0)

## Below this patience the bar turns to the low colour and the card wobbles.
const LOW_PATIENCE_RATIO: float = 0.25

## Wobble of an impatient card (radians) and its speed (radians per second).
const IMPATIENT_WOBBLE: float = 0.025
const IMPATIENT_WOBBLE_SPEED: float = 14.0

## Arrive / deliver / leave animation timings and sizes.
const ARRIVE_TIME: float = 0.3
const DELIVER_POP_SCALE: float = 1.12
const DELIVER_POP_TIME: float = 0.12
const FLASH_TIME: float = 0.9

## Short messages shown on the card after something happens.
const DELIVERED_TEXT: String = "Thanks!"
const EXPIRED_TEXT: String = "Gone..."
const WAITING_TEXT: String = "Next customer..."

## Index of this card's order slot.
var slot: int = 0

## True while a matching item is dragged over the card (green border).
var drop_glow: bool = false:
	set(value):
		if drop_glow != value:
			drop_glow = value
			queue_redraw()

## True while the idle hint points at this card.
var hint_glow: bool = false:
	set(value):
		if hint_glow != value:
			hint_glow = value
			queue_redraw()

var _tier: int = 0
var _points: int = 0
var _patience: float = 0.0
var _flash_text: String = ""
var _flash_left: float = 0.0
var _wobble_time: float = 0.0
var _card_style: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	custom_minimum_size = MIN_CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_card_style.set_corner_radius_all(CORNER_RADIUS)
	resized.connect(func() -> void: pivot_offset = size / 2.0)


## Shows [param order] (or the waiting state for null). Called every frame.
func show_order(order: MergeRound.Order) -> void:
	var new_tier: int = order.tier if order != null else 0
	if new_tier != _tier:
		_tier = new_tier
		_points = MergeRound.points_for_order(_tier) if _tier > 0 else 0
	_patience = order.patience_ratio() if order != null else 0.0
	queue_redraw()


## Tier this card currently wants (0 = no order).
func get_wanted_tier() -> int:
	return _tier


## Centre of the card in canvas coordinates (where delivered items fly to).
func get_global_centre() -> Vector2:
	return get_global_rect().get_center()


## A new customer arrived: the card pops in.
func play_arrived() -> void:
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, ARRIVE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The order was filled: a happy bounce and "Thanks!".
func play_delivered() -> void:
	_flash(DELIVERED_TEXT)
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * DELIVER_POP_SCALE, DELIVER_POP_TIME).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "scale", Vector2.ONE, DELIVER_POP_TIME).set_trans(Tween.TRANS_SINE)


## The customer ran out of patience.
func play_expired() -> void:
	_flash(EXPIRED_TEXT)


func _process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	var impatient: bool = _tier > 0 and _patience < LOW_PATIENCE_RATIO
	if impatient:
		_wobble_time += delta
		rotation = sin(_wobble_time * IMPATIENT_WOBBLE_SPEED) * IMPATIENT_WOBBLE
	elif rotation != 0.0:
		rotation = 0.0


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		pressed.emit(slot)
		accept_event()


func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var glowing: bool = (drop_glow or hint_glow) and _tier > 0
	_card_style.bg_color = CARD_COLOUR if _tier > 0 else EMPTY_CARD_COLOUR
	_card_style.border_color = GLOW_COLOUR if glowing else CARD_BORDER_COLOUR
	_card_style.set_border_width_all(GLOW_BORDER_WIDTH if glowing else BORDER_WIDTH)
	draw_style_box(_card_style, rect)
	var font: Font = get_theme_default_font()
	if _flash_left > 0.0:
		_draw_centred_text(font, _flash_text, POINTS_FONT_SIZE, TEXT_COLOUR)
		return
	if _tier == 0:
		_draw_centred_text(font, WAITING_TEXT, NAME_FONT_SIZE, MUTED_TEXT_COLOUR)
		return
	var content_height: float = size.y - PADDING * 3.0 - PATIENCE_BAR_HEIGHT
	var icon_radius: float = content_height / 2.0
	var icon_centre: Vector2 = Vector2(PADDING + icon_radius, PADDING + icon_radius)
	MergeItemArt.draw_item(self, _tier, icon_centre, icon_radius)
	var text_left: float = PADDING * 2.0 + icon_radius * 2.0
	var text_width: float = size.x - text_left - PADDING
	draw_string(font, Vector2(text_left, PADDING + content_height * 0.4), MergeTuning.TIER_NAMES[_tier],
			HORIZONTAL_ALIGNMENT_LEFT, text_width, NAME_FONT_SIZE, TEXT_COLOUR)
	draw_string(font, Vector2(text_left, PADDING + content_height * 0.95), "+%d" % _points,
			HORIZONTAL_ALIGNMENT_LEFT, text_width, POINTS_FONT_SIZE, POINTS_COLOUR)
	_draw_patience_bar()


func _draw_patience_bar() -> void:
	var bar: Rect2 = Rect2(PADDING, size.y - PADDING - PATIENCE_BAR_HEIGHT, size.x - PADDING * 2.0, PATIENCE_BAR_HEIGHT)
	draw_rect(bar, PATIENCE_TRACK_COLOUR)
	var colour: Color = PATIENCE_LOW_COLOUR if _patience < LOW_PATIENCE_RATIO else PATIENCE_FULL_COLOUR
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _patience, bar.size.y)), colour)


func _draw_centred_text(font: Font, text: String, font_size: int, colour: Color) -> void:
	var baseline_y: float = size.y / 2.0 + font.get_ascent(font_size) / 2.0 - font.get_descent(font_size) / 2.0
	draw_string(font, Vector2(0.0, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, colour)


func _flash(text: String) -> void:
	_flash_text = text
	_flash_left = FLASH_TIME
	queue_redraw()
