## Brief messages that slide in near the top of the screen and fade out
## ("Level 2! New: Cottage, Grocer", "Not enough coins").
##
## Messages queue up so several in a row are each readable. Add one
## [Toast] node to a scene and call [method show_message].
class_name Toast
extends CanvasLayer

## Above the HUD and build panels, below scene fades.
const TOAST_LAYER: int = 20

## Distance from the top of the screen (clears the HUD bar, which wraps
## onto two rows in portrait).
const TOP_OFFSET: float = 185.0

## Seconds a message stays fully visible, and fade in/out time.
const HOLD_SECONDS: float = 2.2
const FADE_SECONDS: float = 0.25

## Messages longer than this many pixels wrap.
const MAX_WIDTH: float = 620.0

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
	column.offset_top = TOP_OFFSET
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_column = column
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.modulate.a = 0.0
	column.add_child(_panel)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = MAX_WIDTH / 2.0
	_panel.add_child(_label)


## Moves messages down to start at [param top] pixels (never above the
## default [constant TOP_OFFSET]), e.g. below the onboarding hint.
func set_top_offset(top: float) -> void:
	_column.offset_top = maxf(TOP_OFFSET, top)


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
	var text_width: float = _label.get_theme_font("font").get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _label.get_theme_font_size("font_size")).x
	_label.custom_minimum_size.x = minf(text_width, MAX_WIDTH)
	var tween: Tween = create_tween()
	tween.tween_property(_panel, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(_panel, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_show_next)
