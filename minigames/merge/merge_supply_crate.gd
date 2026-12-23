## The supply crate beside the Tinker Bench: tap it to put a new part
## (a nail, sometimes a nut) on a free bench cell.
##
## Purely presentation + input: it reports presses via [signal pressed] and
## the game decides what happens, then calls [method play_dispense] (bounce)
## or [method play_refused] (shake, when the bench is full).
## Input: only mouse events are handled - touches arrive as emulated mouse
## events, so each tap is handled exactly once.
class_name MergeSupplyCrate
extends Control

## The player tapped the crate.
signal pressed

## Smallest size (points; well above a touch target).
const MIN_CRATE_SIZE: Vector2 = Vector2(104.0, 64.0)

## Crate drawing colours.
const WOOD_COLOUR: Color = Color(0.86, 0.6, 0.3)
const WOOD_DARK_COLOUR: Color = Color(0.55, 0.35, 0.16)

## Border while the idle hint points at the crate.
const HINT_COLOUR: Color = UiStyle.POSITIVE

## Crate occupies this much of the control (leaves room to bounce).
const CRATE_FILL_RATIO: float = 0.92

## Plank lines across the crate.
const PLANK_COUNT: int = 3

## Outline thickness and corner radius (points).
const HINT_OUTLINE_WIDTH: float = 4.0
const CORNER_RADIUS: float = 5.0

## Caption on the crate.
const CAPTION_TEXT: String = "Tap for parts"
## Space around the caption on its label (points).
const CAPTION_PADDING: Vector2 = Vector2(9.0, 3.0)

## Tap bounce and "bench full" shake.
const BOUNCE_SCALE: Vector2 = Vector2(1.1, 0.9)
const BOUNCE_TIME: float = 0.07
const SHAKE_DISTANCE: float = 10.0
const SHAKE_TIME: float = 0.05
const SHAKE_COUNT: int = 3

## True while the idle hint points at the crate.
var hint_glow: bool = false:
	set(value):
		if hint_glow != value:
			hint_glow = value
			queue_redraw()

var _tween: Tween
var _crate_box: StyleBoxFlat = ThemeBuilder.outlined(WOOD_COLOUR, CORNER_RADIUS, UiStyle.SHADOW)
var _label_box: StyleBoxFlat = ThemeBuilder.outlined(UiStyle.SURFACE, CORNER_RADIUS)
## Sideways offset of the drawing while shaking (tweened).
var _shake: float = 0.0:
	set(value):
		_shake = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = UiStyle.size(MIN_CRATE_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func() -> void: pivot_offset = size / 2.0)


## Centre of the crate in canvas coordinates (new parts fly out from here).
func get_global_centre() -> Vector2:
	return get_global_rect().get_center()


## A part was handed out: a quick squash-and-stretch.
func play_dispense() -> void:
	_restart_tween()
	_tween.tween_property(self, "scale", BOUNCE_SCALE, BOUNCE_TIME).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, "scale", Vector2.ONE, BOUNCE_TIME * 2.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The bench is full: shake "no".
func play_refused() -> void:
	_restart_tween()
	for i: int in SHAKE_COUNT:
		_tween.tween_property(self, "_shake", SHAKE_DISTANCE, SHAKE_TIME)
		_tween.tween_property(self, "_shake", -SHAKE_DISTANCE, SHAKE_TIME)
	_tween.tween_property(self, "_shake", 0.0, SHAKE_TIME)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		pressed.emit()
		accept_event()


func _draw() -> void:
	var shake: Vector2 = Vector2(_shake, 0.0)
	var crate_size: Vector2 = size * CRATE_FILL_RATIO
	var crate: Rect2 = Rect2((size - crate_size) / 2.0 + shake, crate_size)
	var line_width: float = UiStyle.px(UiStyle.BORDER)
	_crate_box.border_color = HINT_COLOUR if hint_glow else UiStyle.INK
	_crate_box.set_border_width_all(UiStyle.pxi(HINT_OUTLINE_WIDTH if hint_glow else UiStyle.BORDER))
	draw_style_box(_crate_box, crate)
	# Planks and a diagonal brace, like a real shipping crate.
	var inside: Rect2 = crate.grow(-line_width)
	for plank: int in range(1, PLANK_COUNT):
		var y: float = inside.position.y + inside.size.y * plank / PLANK_COUNT
		draw_line(Vector2(inside.position.x, y), Vector2(inside.end.x, y), WOOD_DARK_COLOUR, line_width / 2.0)
	draw_line(inside.position, inside.end, WOOD_DARK_COLOUR, line_width, true)
	_draw_caption(crate)


func _draw_caption(crate: Rect2) -> void:
	var font: Font = UiStyle.font(UiStyle.Cut.STRONG)
	var font_size: int = UiStyle.pxi(UiStyle.SMALL)
	var words: Vector2 = font.get_string_size(CAPTION_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var label_size: Vector2 = words + UiStyle.size(CAPTION_PADDING) * 2.0
	draw_style_box(_label_box, Rect2(crate.get_center() - label_size / 2.0, label_size))
	var baseline: float = crate.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(crate.get_center().x - words.x / 2.0, baseline), CAPTION_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, UiStyle.INK)


func _restart_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	scale = Vector2.ONE
	_shake = 0.0
	_tween = create_tween()
