## One drop target of the "Market Sort" stall: a produce crate or the bin.
##
## Display only: [SortingPlayfield] positions it, hit-tests it and tells it
## what to show. A crate is a wooden box with a painted label (the produce
## picture plus its name, so it never relies on colour alone); the bin is a
## grey can with a rotten-core emblem. Animations: a pop-in when the crate
## opens, a happy squash-and-bounce when an item lands, a wobble when the
## wrong item is dropped on it, and a glow while a dragged item hovers over it.
## A rush order shows as a ribbon above the crate with a count and a
## shrinking countdown bar.
class_name SortingCrateView
extends Control

## Seconds for the pop-in when the crate opens.
const POP_IN_SECONDS: float = 0.45

## Squash on a correct drop: how far it squashes and for how long.
const BOUNCE_SQUASH: float = 0.16
const BOUNCE_SECONDS: float = 0.32

## Wobble on a wrong drop: peak angle (radians), length and swings.
const WOBBLE_ANGLE: float = 0.14
const WOBBLE_SECONDS: float = 0.4
const WOBBLE_CYCLES: float = 3.0

## Seconds for the hover glow to fade in or out.
const GLOW_SECONDS: float = 0.1

## Height of the dark opening at the top of the crate (fraction of height).
const OPENING_RATIO: float = 0.16

## Plank lines across the crate front.
const PLANK_COUNT: int = 3

## Label plate: size as a fraction of the crate, and the picture inside it.
const LABEL_WIDTH_RATIO: float = 0.78
const LABEL_HEIGHT_RATIO: float = 0.66
const LABEL_ICON_RATIO: float = 0.72

## Font size of the produce name, as a fraction of the crate height (min size).
const NAME_FONT_RATIO: float = 0.13
const MIN_NAME_FONT_SIZE: int = 14

## Text placement helpers, as fractions of the font size: room under the
## baseline, how far the picture sits above the label's middle (to clear the
## name), and the height of capital letters (to centre text vertically).
const TEXT_DESCENT_RATIO: float = 0.3
const ICON_LIFT_RATIO: float = 0.4
const CAP_HEIGHT_RATIO: float = 0.7

## Rush ribbon above the crate: height as a fraction of the crate height.
const RUSH_RIBBON_RATIO: float = 0.3

## Height of the rush countdown bar, as a fraction of the ribbon.
const RUSH_BAR_RATIO: float = 0.18

## Font size of the rush text, as a fraction of the ribbon height.
const RUSH_FONT_RATIO: float = 0.55

## Corner rounding and line widths.
const CORNER_RADIUS: int = 10
const BORDER_WIDTH: int = 4
const LINE_WIDTH: float = 3.0
const SHADOW_SIZE: int = 6

## How far the hover glow reaches outside the crate.
const GLOW_GROW: float = 10.0

const CRATE_COLOUR: Color = Color(0.72, 0.5, 0.3)
const CRATE_DARK_COLOUR: Color = Color(0.45, 0.3, 0.17)
const OPENING_COLOUR: Color = Color(0.18, 0.11, 0.06)
const LABEL_COLOUR: Color = Color(1.0, 0.96, 0.86)
const BIN_COLOUR: Color = Color(0.42, 0.47, 0.5)
const BIN_DARK_COLOUR: Color = Color(0.26, 0.3, 0.33)
const TEXT_COLOUR: Color = Color(0.16, 0.12, 0.1)
const GLOW_COLOUR: Color = Color(1.0, 0.95, 0.55, 0.55)
const SHADOW_COLOUR: Color = Color(0, 0, 0, 0.3)
const RUSH_COLOUR: Color = Color(0.85, 0.2, 0.35)
const RUSH_TEXT_COLOUR: Color = Color(1.0, 1.0, 1.0)
const RUSH_BAR_COLOUR: Color = Color(1.0, 0.85, 0.3)

## Name shown on the bin.
const BIN_NAME: String = "Spoiled"

## Rush ribbon text: delivered / needed.
const RUSH_TEXT: String = "RUSH %d/%d"

## The target id this view stands for: a crate index or [constant SortingRules.BIN].
var target: int = 0

## True while a dragged item hovers over this target (draws a glow).
var hovered: bool = false:
	set(value):
		if hovered == value:
			return
		hovered = value
		_animate_glow()

## The rush order for this crate, or null (draws the ribbon while set).
var rush: SortingRules.RushOrder = null:
	set(value):
		rush = value
		queue_redraw()

var _glow: float = 0.0
var _squash: float = 0.0
var _wobble_tween: Tween
var _bounce_tween: Tween
var _glow_tween: Tween
var _body_style: StyleBoxFlat = StyleBoxFlat.new()
var _label_style: StyleBoxFlat = StyleBoxFlat.new()
var _glow_style: StyleBoxFlat = StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _ready() -> void:
	# "resized" is not sent for a size set before entering the tree.
	_on_resized()


func _process(_delta: float) -> void:
	# The rush countdown bar shrinks every frame.
	if rush != null:
		queue_redraw()


func _draw() -> void:
	# Squash from the bottom: wider and lower, as if something landed in it.
	var squash_scale: Vector2 = Vector2(1.0 + _squash, 1.0 - _squash)
	draw_set_transform(Vector2(size.x / 2.0, size.y), 0.0, squash_scale)
	var body: Rect2 = Rect2(-size.x / 2.0, -size.y, size.x, size.y)
	if _glow > 0.0:
		_glow_style.bg_color = Color(GLOW_COLOUR, GLOW_COLOUR.a * _glow)
		draw_style_box(_glow_style, body.grow(GLOW_GROW * _glow))
	if is_bin():
		_draw_bin(body)
	else:
		_draw_crate(body)
	draw_set_transform(Vector2.ZERO)
	if rush != null:
		_draw_rush_ribbon()


## True if this view is the bin rather than a crate.
func is_bin() -> bool:
	return target == SortingRules.BIN


## Where an item should fly to when it drops in (parent coordinates).
func get_opening_centre() -> Vector2:
	return position + Vector2(size.x / 2.0, size.y * OPENING_RATIO)


## Extra room this view draws above itself while a rush order runs, so the
## playfield can leave space for it.
func rush_ribbon_height() -> float:
	return size.y * RUSH_RIBBON_RATIO


## Pops the crate in (it has just opened mid-round).
func pop_in() -> void:
	scale = Vector2.ZERO
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, POP_IN_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Squash-and-bounce for an item landing correctly.
func bounce() -> void:
	_kill(_bounce_tween)
	_bounce_tween = create_tween()
	_bounce_tween.tween_method(_set_squash, BOUNCE_SQUASH, 0.0, BOUNCE_SECONDS) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Side-to-side wobble for a wrong item.
func wobble() -> void:
	_kill(_wobble_tween)
	_wobble_tween = create_tween()
	_wobble_tween.tween_method(_set_wobble_progress, 0.0, 1.0, WOBBLE_SECONDS)


# --- Drawing -----------------------------------------------------------------

func _draw_crate(body: Rect2) -> void:
	_body_style.bg_color = CRATE_COLOUR
	_body_style.border_color = CRATE_DARK_COLOUR
	draw_style_box(_body_style, body)
	var opening: Rect2 = Rect2(body.position + Vector2(BORDER_WIDTH, BORDER_WIDTH),
		Vector2(body.size.x - BORDER_WIDTH * 2, body.size.y * OPENING_RATIO))
	draw_rect(opening, OPENING_COLOUR, true)
	for plank: int in range(1, PLANK_COUNT + 1):
		var y: float = opening.end.y + (body.end.y - opening.end.y) * plank / (PLANK_COUNT + 1)
		draw_line(Vector2(body.position.x, y), Vector2(body.end.x, y), CRATE_DARK_COLOUR, LINE_WIDTH)
	_draw_label(body, opening, SortingIcons.name_of(target))
	var label_rect: Rect2 = _label_rect(body, opening)
	var icon_size: float = minf(label_rect.size.x, label_rect.size.y) * LABEL_ICON_RATIO
	SortingIcons.draw_produce(self, target, _icon_centre(label_rect), icon_size)


func _draw_bin(body: Rect2) -> void:
	_body_style.bg_color = BIN_COLOUR
	_body_style.border_color = BIN_DARK_COLOUR
	draw_style_box(_body_style, body)
	var opening: Rect2 = Rect2(body.position + Vector2(BORDER_WIDTH, BORDER_WIDTH),
		Vector2(body.size.x - BORDER_WIDTH * 2, body.size.y * OPENING_RATIO))
	draw_rect(opening, OPENING_COLOUR, true)
	# Vertical ribs make the bin read as a metal can, not a crate.
	for rib: int in range(1, PLANK_COUNT + 1):
		var x: float = body.position.x + body.size.x * rib / (PLANK_COUNT + 1)
		draw_line(Vector2(x, opening.end.y), Vector2(x, body.end.y), BIN_DARK_COLOUR, LINE_WIDTH)
	_draw_label(body, opening, BIN_NAME)
	var label_rect: Rect2 = _label_rect(body, opening)
	var icon_size: float = minf(label_rect.size.x, label_rect.size.y) * LABEL_ICON_RATIO
	SortingIcons.draw_bin_emblem(self, _icon_centre(label_rect), icon_size)


## The painted label plate with [param text] along its bottom edge. The
## picture is drawn afterwards by the caller, because SortingIcons sets its
## own transform (which would drop the squash).
func _draw_label(body: Rect2, opening: Rect2, text: String) -> void:
	var label_rect: Rect2 = _label_rect(body, opening)
	draw_style_box(_label_style, label_rect)
	var font: Font = get_theme_default_font()
	var font_size: int = maxi(MIN_NAME_FONT_SIZE, roundi(size.y * NAME_FONT_RATIO))
	var baseline: float = label_rect.end.y - font_size * TEXT_DESCENT_RATIO
	draw_string(font, Vector2(label_rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER,
		label_rect.size.x, font_size, TEXT_COLOUR)


func _label_rect(body: Rect2, opening: Rect2) -> Rect2:
	var below_opening: float = body.end.y - opening.end.y
	var label_size: Vector2 = Vector2(body.size.x * LABEL_WIDTH_RATIO, below_opening * LABEL_HEIGHT_RATIO)
	var label_top: float = opening.end.y + (below_opening - label_size.y) / 2.0
	return Rect2(Vector2(body.get_center().x - label_size.x / 2.0, label_top), label_size)


## Where the picture goes inside the label: above the name text. Returned in
## this control's own coordinates, with the current squash applied.
func _icon_centre(label_rect: Rect2) -> Vector2:
	var font_size: int = maxi(MIN_NAME_FONT_SIZE, roundi(size.y * NAME_FONT_RATIO))
	var local_centre: Vector2 = Vector2(label_rect.get_center().x, label_rect.get_center().y - font_size * ICON_LIFT_RATIO)
	var squash_scale: Vector2 = Vector2(1.0 + _squash, 1.0 - _squash)
	return Vector2(size.x / 2.0, size.y) + local_centre * squash_scale


func _draw_rush_ribbon() -> void:
	var ribbon_height: float = rush_ribbon_height()
	var ribbon: Rect2 = Rect2(0, -ribbon_height, size.x, ribbon_height)
	draw_rect(ribbon, RUSH_COLOUR, true)
	var bar_height: float = ribbon_height * RUSH_BAR_RATIO
	draw_rect(Rect2(ribbon.position.x, ribbon.end.y - bar_height, ribbon.size.x * rush.time_fraction(), bar_height),
		RUSH_BAR_COLOUR, true)
	var font_size: int = roundi(ribbon_height * RUSH_FONT_RATIO)
	var text: String = RUSH_TEXT % [rush.delivered, rush.needed]
	var baseline: float = ribbon.position.y + (ribbon_height - bar_height + font_size * CAP_HEIGHT_RATIO) / 2.0
	draw_string(get_theme_default_font(), Vector2(0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER,
		size.x, font_size, RUSH_TEXT_COLOUR)


# --- Animation ---------------------------------------------------------------

func _animate_glow() -> void:
	_kill(_glow_tween)
	_glow_tween = create_tween()
	_glow_tween.tween_method(_set_glow, _glow, 1.0 if hovered else 0.0, GLOW_SECONDS)


func _set_glow(value: float) -> void:
	_glow = value
	queue_redraw()


func _set_squash(value: float) -> void:
	_squash = value
	queue_redraw()


func _set_wobble_progress(progress: float) -> void:
	rotation = sin(progress * TAU * WOBBLE_CYCLES) * (1.0 - progress) * WOBBLE_ANGLE


func _on_resized() -> void:
	# Wobble and pop around the bottom centre, like a box sitting on a table.
	pivot_offset = Vector2(size.x / 2.0, size.y)
	for style: StyleBoxFlat in [_body_style, _label_style]:
		style.set_corner_radius_all(CORNER_RADIUS)
		style.anti_aliasing = true
	_glow_style.set_corner_radius_all(roundi(CORNER_RADIUS + GLOW_GROW))
	_glow_style.anti_aliasing = true
	_body_style.set_border_width_all(BORDER_WIDTH)
	_body_style.shadow_color = SHADOW_COLOUR
	_body_style.shadow_size = SHADOW_SIZE
	_label_style.bg_color = LABEL_COLOUR
	_label_style.set_border_width_all(BORDER_WIDTH / 2)
	_label_style.border_color = CRATE_DARK_COLOUR
	queue_redraw()


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
