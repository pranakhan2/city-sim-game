## Brief messages that slide in near the top of the screen and fade out
## ("Level 2! New: Cottage, Grocer", "Not enough coins").
##
## Messages queue up so several in a row are each readable. Add one
## [Toast] node to a scene and call [method show_message].
class_name Toast
extends CanvasLayer

## Above the HUD and build panels, below scene fades.
const TOAST_LAYER: int = 20

## Distance from the top of the screen until [method set_area] is called
## (points; clears a HUD row that wrapped).
const TOP_OFFSET: float = 100.0

## Seconds a message stays fully visible, and fade in/out time.
const HOLD_SECONDS: float = 2.2
const FADE_SECONDS: float = 0.25

## Messages longer than this many points (or than the space there is) wrap.
const MAX_WIDTH: float = 420.0

## Gap kept on both sides of a message, including the panel's padding (points).
const SIDE_ROOM: float = 48.0

## Padding of the paper strip around the text (points).
const PADDING: Vector2 = Vector2(16.0, 9.0)

## Most messages kept waiting; older extras are dropped so a burst of
## failures never backs up for ages.
const MAX_QUEUE: int = 4

var _column: VBoxContainer
var _panel: PanelContainer
var _label: Label
var _queue: PackedStringArray = []
var _showing: bool = false


func _ready() -> void:
	layer = TOAST_LAYER
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_TOP_WIDE)
	column.offset_top = UiStyle.px(TOP_OFFSET)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_column = column
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", ThemeBuilder.chip_box(PADDING))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.modulate.a = 0.0
	column.add_child(_panel)
	_label = UiKit.centred("", &"Strong")
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_label)


## Shows messages below [param top], centred in the space right of
## [param left] and clear of [param right_inset] at the right edge, e.g. under
## the HUD, beside the onboarding hint and an open list.
func set_area(top: float, left: float = 0.0, right_inset: float = 0.0) -> void:
	_column.offset_top = top
	_column.offset_left = left
	_column.offset_right = -right_inset


## Queues [param text] to be shown for a couple of seconds.
func show_message(text: String) -> void:
	if _queue.size() >= MAX_QUEUE:
		_queue.remove_at(0)
	_queue.append(text)
	if not _showing:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	_label.text = _queue[0]
	_queue.remove_at(0)
	# Width: as wide as the text needs, but wrap long messages.
	var text_width: float = 1.0 + _label.get_theme_font("font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label.get_theme_font_size("font_size")).x
	_label.custom_minimum_size.x = minf(text_width, minf(UiStyle.px(MAX_WIDTH), _column.size.x - UiStyle.px(SIDE_ROOM)))
	var tween: Tween = create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(_panel, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_show_next)
