## One need of a resident: icon, name and how full it is. A labelled bar in
## the paper and lantern looks, a ring around the icon in the toybox look.
class_name NeedMeter
extends Control

## Need id -> icon name (they are the same; unknown ids use "info").
const ROW_HEIGHT: float = 24.0
const RING_SIZE: float = 58.0
const NAME_WIDTH: float = 66.0
const VALUE_WIDTH: float = 26.0

var _icon: Texture2D
var _need_name: String
var _colour: Color
var _value: float = 0.0
var _low: bool = false


func _init(need_id: String, need_name: String, colour: Color) -> void:
	_icon = UiIcons.get_icon(need_id)
	_need_name = need_name
	_colour = colour
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(RING_SIZE + 8.0, RING_SIZE + 19.0) if UiStyle.is_toybox() else Vector2(170.0, ROW_HEIGHT)


## Shows [param value] (0..100); [param low] marks a need that wants attention.
func set_value(value: float, low: bool) -> void:
	_value = clampf(value, 0.0, 100.0)
	_low = low
	tooltip_text = "%s %d" % [_need_name, roundi(_value)]
	queue_redraw()


func _draw() -> void:
	if UiStyle.is_toybox():
		_draw_ring()
	else:
		_draw_row()


func _draw_row() -> void:
	var middle: float = size.y / 2.0
	draw_texture_rect(_icon, Rect2(0, middle - 10.0, 20, 20), false)
	var font: Font = UiStyle.font("body")
	var points: int = UiStyle.text_size("small")
	draw_string(font, Vector2(27, middle + 5.0), _need_name, HORIZONTAL_ALIGNMENT_LEFT, NAME_WIDTH, points, UiStyle.colour("ink"))
	var bar: float = float(UiStyle.metric("bar"))
	var track: Rect2 = Rect2(27.0 + NAME_WIDTH, middle - bar / 2.0, size.x - 27.0 - NAME_WIDTH - VALUE_WIDTH - 6.0, bar)
	draw_style_box(ThemeBuilder.bar_box(true, UiStyle.colour("track")), track)
	var colour: Color = UiStyle.colour("negative") if _low else (_colour.lightened(0.12) if UiStyle.is_paper() else UiStyle.colour("positive"))
	if UiStyle.is_lantern() and not _low:
		colour = UiStyle.colour("ink")
	var fill: Rect2 = track
	fill.size.x = maxf(bar, track.size.x * _value / 100.0)
	draw_style_box(ThemeBuilder.bar_box(false, colour), fill)
	var number_colour: Color = UiStyle.colour("negative") if _low else UiStyle.colour("muted")
	draw_string(UiStyle.font("strong"), Vector2(size.x - VALUE_WIDTH, middle + 5.0), str(roundi(_value)), HORIZONTAL_ALIGNMENT_RIGHT, VALUE_WIDTH, points, number_colour)


func _draw_ring() -> void:
	var centre: Vector2 = Vector2(size.x / 2.0, RING_SIZE / 2.0 + 1.0)
	var colour: Color = UiStyle.colour("negative") if _low else _colour
	RingMeter.draw_ring(self, centre, RING_SIZE / 2.0 - 3.0, _value / 100.0, colour)
	draw_texture_rect(_icon, Rect2(centre - Vector2.ONE * 12.0, Vector2.ONE * 24.0), false)
	draw_string(UiStyle.font("strong"), Vector2(0, RING_SIZE + 15.0), _need_name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, UiStyle.colour("negative") if _low else UiStyle.colour("ink"))
