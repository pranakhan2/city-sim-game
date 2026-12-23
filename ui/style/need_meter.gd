## One need of a resident on a single line: icon, name, bar and value.
## Used by the resident card and the home's comfort panel.
class_name NeedMeter
extends Control

## Row layout in points.
const ROW_HEIGHT: float = 24.0
const MIN_WIDTH: float = 170.0
const NAME_LEFT: float = 26.0
const NAME_WIDTH: float = 60.0
const VALUE_WIDTH: float = 28.0
const VALUE_GAP: float = 6.0
## Need colours are lightened by this much so the ink outline stays clear.
const FILL_LIGHTEN: float = 0.12

var _icon: Texture2D
var _need_name: String
var _colour: Color
var _fraction: float = 0.0
var _value_text: String = ""
var _low: bool = false
var _track_box: StyleBoxFlat = ThemeBuilder.bar_box(UiStyle.TRACK)
var _fill_box: StyleBoxFlat = ThemeBuilder.bar_box(UiStyle.POSITIVE)


func _init(need_id: String, need_name: String, colour: Color) -> void:
	_icon = UiIcons.get_icon(need_id)
	_need_name = need_name
	_colour = colour
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = UiStyle.size(Vector2(MIN_WIDTH, ROW_HEIGHT))


## Shows [param value] (0..100); [param low] marks a need that wants attention.
func set_value(value: float, low: bool) -> void:
	var clamped: float = clampf(value, 0.0, 100.0)
	_fraction = clamped / 100.0
	_value_text = str(roundi(clamped))
	_low = low
	queue_redraw()


func _draw() -> void:
	var middle: float = size.y / 2.0
	var icon_side: float = UiStyle.px(UiStyle.ICON)
	draw_texture_rect(_icon, Rect2(0.0, middle - icon_side / 2.0, icon_side, icon_side), false)
	var font_size: int = UiStyle.pxi(UiStyle.SMALL)
	var font: Font = UiStyle.font(UiStyle.Cut.BODY)
	var baseline: float = middle + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	var name_left: float = UiStyle.px(NAME_LEFT)
	var bar_left: float = name_left + UiStyle.px(NAME_WIDTH)
	draw_string(font, Vector2(name_left, baseline), _need_name, HORIZONTAL_ALIGNMENT_LEFT, UiStyle.px(NAME_WIDTH), font_size, UiStyle.INK)
	var value_width: float = UiStyle.px(VALUE_WIDTH)
	var bar: float = UiStyle.px(UiStyle.BAR)
	var track: Rect2 = Rect2(bar_left, middle - bar / 2.0, size.x - bar_left - value_width - UiStyle.px(VALUE_GAP), bar)
	draw_style_box(_track_box, track)
	_fill_box.bg_color = UiStyle.NEGATIVE if _low else _colour.lightened(FILL_LIGHTEN)
	draw_style_box(_fill_box, Rect2(track.position, Vector2(maxf(bar, track.size.x * _fraction), bar)))
	draw_string(UiStyle.font(UiStyle.Cut.STRONG), Vector2(size.x - value_width, baseline), _value_text,
		HORIZONTAL_ALIGNMENT_RIGHT, value_width, font_size, UiStyle.NEGATIVE if _low else UiStyle.MUTED)
