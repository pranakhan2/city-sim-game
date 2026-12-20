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

## Gap from the screen edge (plus the safe-area inset).
const EDGE_MARGIN: float = 8.0

## Look: text size, background, padding.
const FONT_SIZE: int = 15
const BACKGROUND_COLOUR: Color = Color(0.05, 0.06, 0.1, 0.72)
const TEXT_COLOUR: Color = Color(0.95, 0.97, 1.0)
const PADDING: float = 8.0
const CORNER_RADIUS: int = 8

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
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.add_theme_color_override(&"font_color", TEXT_COLOUR)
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
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	size = get_combined_minimum_size()
	var left: float = float(insets["left"]) + EDGE_MARGIN
	var right: float = screen.x - float(insets["right"]) - EDGE_MARGIN - size.x
	var top: float = float(insets["top"]) + EDGE_MARGIN
	var bottom: float = screen.y - float(insets["bottom"]) - EDGE_MARGIN - size.y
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
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = BACKGROUND_COLOUR
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(PADDING)
	return style
