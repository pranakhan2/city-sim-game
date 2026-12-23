## One customer order card on the Tinker Bench order board (visual + taps).
##
## Shows the wanted item (picture, name), the points it pays and a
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

## Smallest card size (points; taller than a touch target).
const MIN_CARD_SIZE: Vector2 = Vector2(104.0, 62.0)
const ROOMY_CARD_SIZE: Vector2 = Vector2(104.0, 84.0)

## Inner padding (points).
const PADDING: float = 7.0

## Card colours.
const CARD_COLOUR: Color = UiStyle.SURFACE
const CARD_BORDER_COLOUR: Color = UiStyle.INK
const EMPTY_CARD_COLOUR: Color = UiStyle.SURFACE_ALT

## Border while a matching item hovers over the card or the hint pulses it.
const GLOW_COLOUR: Color = UiStyle.POSITIVE

## Extra border thickness when glowing (points).
const GLOW_EXTRA: float = 2.0

## Colour of the reward line.
const POINTS_COLOUR: Color = UiStyle.GAIN_TEXT

## Widest the picture gets, as a share of the card, and half the gap
## between the two lines of text (points).
const MAX_ICON_SHARE: float = 0.38
const TEXT_LINE_GAP: float = 1.0

## Patience bar height (points) and its colours (full -> nearly gone).
const PATIENCE_BAR_HEIGHT: float = 9.0
const PATIENCE_FULL_COLOUR: Color = UiStyle.POSITIVE
const PATIENCE_LOW_COLOUR: Color = UiStyle.NEGATIVE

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
var _card_style: StyleBoxFlat = ThemeBuilder.outlined(CARD_COLOUR, UiStyle.BUTTON_RADIUS, UiStyle.SHADOW)
var _track_style: StyleBoxFlat = ThemeBuilder.bar_box(UiStyle.TRACK)
var _patience_style: StyleBoxFlat = ThemeBuilder.bar_box(PATIENCE_FULL_COLOUR)


func _init() -> void:
	custom_minimum_size = UiStyle.size(ROOMY_CARD_SIZE if UiScale.is_roomy() else MIN_CARD_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	_card_style.set_border_width_all(UiStyle.pxi(UiStyle.BORDER + (GLOW_EXTRA if glowing else 0.0)))
	draw_style_box(_card_style, rect)
	if _flash_left > 0.0:
		_draw_centred_text(_flash_text, UiStyle.BODY, UiStyle.INK)
		return
	if _tier == 0:
		_draw_centred_text(WAITING_TEXT, UiStyle.SMALL, UiStyle.MUTED)
		return
	var padding: float = UiStyle.px(PADDING)
	var content_height: float = size.y - padding * 3.0 - UiStyle.px(PATIENCE_BAR_HEIGHT)
	# On narrow cards the picture gives way so the name still fits.
	var icon_radius: float = minf(content_height, size.x * MAX_ICON_SHARE) / 2.0
	MergeItemArt.draw_item(self, _tier, Vector2(padding + icon_radius, padding + content_height / 2.0), icon_radius)
	var text_left: float = padding * 1.5 + icon_radius * 2.0
	var text_width: float = size.x - text_left - padding / 2.0
	var middle: float = padding + content_height / 2.0
	_draw_line(MergeTuning.TIER_NAMES[_tier], Vector2(text_left, middle - UiStyle.px(TEXT_LINE_GAP)), text_width, UiStyle.SMALL, UiStyle.INK)
	_draw_line("+%d" % _points, Vector2(text_left, middle + UiStyle.px(UiStyle.NUMBER)), text_width, UiStyle.NUMBER, POINTS_COLOUR)
	_draw_patience_bar()


## One line of text from [param at] (its baseline), shrunk to fit [param width].
func _draw_line(text: String, at: Vector2, width: float, points: int, colour: Color) -> void:
	var font: Font = UiStyle.font(UiStyle.Cut.STRONG)
	var font_size: int = UiStyle.pxi(points)
	var wanted: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	if wanted > width:
		font_size = floori(font_size * width / wanted)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, colour)


func _draw_patience_bar() -> void:
	var padding: float = UiStyle.px(PADDING)
	var height: float = UiStyle.px(PATIENCE_BAR_HEIGHT)
	var bar: Rect2 = Rect2(padding, size.y - padding - height, size.x - padding * 2.0, height)
	draw_style_box(_track_style, bar)
	_patience_style.bg_color = PATIENCE_LOW_COLOUR if _patience < LOW_PATIENCE_RATIO else PATIENCE_FULL_COLOUR
	draw_style_box(_patience_style, Rect2(bar.position, Vector2(maxf(bar.size.x * _patience, height), height)))


func _draw_centred_text(text: String, points: int, colour: Color) -> void:
	var font: Font = UiStyle.font(UiStyle.Cut.STRONG)
	var font_size: int = UiStyle.pxi(points)
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var baseline: float = (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2((size.x - text_width) / 2.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, colour)


func _flash(text: String) -> void:
	_flash_text = text
	_flash_left = FLASH_TIME
	queue_redraw()
