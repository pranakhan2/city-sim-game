## The compact always-on-screen performance readout (debug mode).
##
## A small see-through box with FPS, frame time (average and worst over the
## last few seconds), draw calls, objects, primitives, node count and
## memory, plus a frame-time graph. It never takes input: taps go straight
## through to the game. Shown and hidden from the Performance tab
## independently of the panel; it can sit in any corner.
class_name DebugPerfReadout
extends PanelContainer

## Corners the readout can sit in (cycled from the Performance tab).
enum Corner { BOTTOM_LEFT, TOP_LEFT, TOP_RIGHT, BOTTOM_RIGHT }

## Refresh the text this often (real time); the graph redraws every frame.
const REFRESH_MSEC: int = 250

## See-through ink, so the game stays visible behind it. Text and padding in
## points; smaller than any text in the game itself.
const BACKGROUND_COLOUR: Color = Color(UiStyle.INK, 0.78)
const FONT_SIZE: float = 11.0
const PADDING: Vector2 = Vector2(6.0, 5.0)

## Where the readout sits (a [enum Corner] value).
var corner: int = Corner.BOTTOM_LEFT:
	set(value):
		corner = value
		_place()

var _label: Label
var _graph: DebugFrameGraph
var _next_refresh_msec: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override(&"panel", _make_style())
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", UiStyle.pxi(FONT_SIZE))
	_label.add_theme_color_override(&"font_color", UiStyle.SURFACE)
	column.add_child(_label)
	_graph = DebugFrameGraph.new()
	_graph.stats = DebugMode.frame_stats
	column.add_child(_graph)
	get_viewport().size_changed.connect(_place)
	resized.connect(_place)
	_refresh_text()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	_graph.queue_redraw()
	var now: int = Time.get_ticks_msec()
	if now >= _next_refresh_msec:
		_next_refresh_msec = now + REFRESH_MSEC
		_refresh_text()


func _refresh_text() -> void:
	var values: Dictionary = DebugPerfMonitors.read(DebugMode.frame_stats)
	var lines: PackedStringArray = []
	for key: Variant in values:
		lines.append("%s  %s" % [key, values[key]])
	_label.text = "\n".join(lines)


func _place() -> void:
	if not is_inside_tree():
		return
	var margin: float = UiStyle.px(UiStyle.GAP)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	size = get_combined_minimum_size()
	var left: float = float(insets["left"]) + margin
	var right: float = screen.x - float(insets["right"]) - margin - size.x
	var top: float = float(insets["top"]) + margin
	var bottom: float = screen.y - float(insets["bottom"]) - margin - size.y
	match corner:
		Corner.TOP_LEFT:
			position = Vector2(left, top)
		Corner.TOP_RIGHT:
			position = Vector2(right, top)
		Corner.BOTTOM_RIGHT:
			position = Vector2(right, bottom)
		_:
			position = Vector2(left, bottom)


func _make_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = ThemeBuilder.flat(BACKGROUND_COLOUR, UiStyle.INSET_RADIUS)
	ThemeBuilder.set_padding(style, PADDING)
	return style
