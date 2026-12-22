## Holds the panels that sit along the bottom of the screen (build menu,
## furniture menu, resident and building cards...).
##
## It spans the bottom edge, grows upwards with its content and keeps clear
## of the screen's safe area (rounded corners, home indicator). Panels added
## with [method add_panel] are centred and only as wide as they need to be:
## a phone gives them the full width, a tablet or desktop leaves the map
## visible on both sides instead of stretching them.
class_name BottomSheet
extends MarginContainer

## Gap between the panels and the screen edges.
const SCREEN_MARGIN: float = 10.0

## Widest a one-line bar (placing, bulldozing, selling) gets.
const BAR_MAX_WIDTH: float = 1000.0

var _stack: VBoxContainer
## Panel -> widest it may get (Callable returning float).
var _max_widths: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack = VBoxContainer.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stack)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	get_viewport().size_changed.connect(refit)
	refit()


## Adds [param panel], as wide as the screen allows up to
## [param max_width]() units (asked again whenever the screen changes).
func add_panel(panel: Control, max_width: Callable) -> void:
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_max_widths[panel] = max_width
	_stack.add_child(panel)
	if is_node_ready():
		refit()


## Width available to a panel on the current screen.
func get_available_width() -> float:
	return get_viewport_rect().size.x - get_theme_constant("margin_left") - get_theme_constant("margin_right")


## Applies the safe area and the panel widths again (automatic on resize;
## call it if a panel's wanted width changes).
func refit() -> void:
	var insets: Dictionary = SafeArea.get_insets(get_viewport())
	for side: String in ["left", "right", "bottom"]:
		add_theme_constant_override("margin_" + side, roundi(SCREEN_MARGIN + float(insets[side])))
	add_theme_constant_override("margin_top", roundi(SCREEN_MARGIN))
	for panel: Control in _max_widths:
		panel.custom_minimum_size.x = minf(get_available_width(), float((_max_widths[panel] as Callable).call()))


## Units a catalogue needs to show [param card_count] cards side by side.
static func width_for_cards(card_count: int, card_width: float) -> float:
	return card_count * card_width + (card_count - 1) * ThemeBuilder.CONTAINER_SEPARATION + ThemeBuilder.PANEL_PADDING * 2.0
