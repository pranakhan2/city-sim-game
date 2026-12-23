## A dialog on its own sheet of paper, centred over a dark veil: the tilted
## title label, a column of content that scrolls when the screen is short,
## and a footer for the main buttons that always stays in view.
##
## Fill [member body] and [member footer]; the dialog keeps itself on the
## screen, and shrinks or grows with its content.
class_name PaperDialog
extends Control

## Default width of the content, and least room kept around the sheet (points).
const DEFAULT_WIDTH: float = 330.0
const EDGE_ROOM: float = 14.0
## Gap between the footer's buttons and to the content above.
const COLUMN_GAP: float = 6.0

## The veil behind the sheet (recolour it for a special mood).
var dim: ColorRect
## The sheet itself (for appear animations).
var panel: PanelContainer
## The dialog's content.
var body: VBoxContainer
## Main buttons, centred under the content.
var footer: HFlowContainer

var _title: UiKit.TitlePlate
var _scroll: ScrollContainer
## Keeps the content's shadows inside the scroll area.
var _frame: MarginContainer
var _width: float


## [param title_text] "" leaves the label out; [param width] in points.
func _init(title_text: String = "", width: float = DEFAULT_WIDTH) -> void:
	_width = width
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim = UiKit.dim()
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	panel = PanelContainer.new()
	panel.theme_type_variation = &"DialogPanel"
	centre.add_child(panel)
	var column: VBoxContainer = UiKit.column(COLUMN_GAP)
	panel.add_child(column)
	_title = UiKit.title_plate(title_text)
	_title.visible = not title_text.is_empty()
	column.add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	body = UiKit.column()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame = UiKit.shadow_room(body)
	_scroll.add_child(_frame)
	footer = HFlowContainer.new()
	footer.alignment = FlowContainer.ALIGNMENT_CENTER
	column.add_child(UiKit.shadow_room(footer))


func _ready() -> void:
	_frame.minimum_size_changed.connect(fit)
	footer.minimum_size_changed.connect(fit)
	get_viewport().size_changed.connect(fit)
	visibility_changed.connect(fit)
	fit()


## Changes the title label.
func set_title(title_text: String) -> void:
	_title.text = title_text
	_title.visible = not title_text.is_empty()


## Back to the start of the content.
func scroll_to_top() -> void:
	_scroll.scroll_vertical = 0


## Fits the sheet to the screen: the wanted width if there is room, and the
## content's height or - when that is too tall - what is left, scrolling.
## Automatic whenever the content or the screen changes.
func fit() -> void:
	if not is_inside_tree():
		return
	var screen: Vector2 = get_viewport_rect().size
	var room: Vector2 = screen - UiStyle.size(Vector2.ONE * EDGE_ROOM) * 2.0 - panel.get_theme_stylebox(&"panel").get_minimum_size()
	# The title label sticks out above the sheet.
	room.y -= UiStyle.px(UiKit.TitlePlate.LIFT * 2.0)
	if footer.get_child_count() > 0:
		room.y -= (footer.get_parent() as Control).get_combined_minimum_size().y + UiStyle.px(COLUMN_GAP)
	if _title.visible:
		room.y -= _title.custom_minimum_size.y + UiStyle.px(COLUMN_GAP)
	var wanted: float = _frame.get_combined_minimum_size().y
	var scrolls: bool = wanted > room.y
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE if scrolls else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(minf(UiStyle.px(_width), room.x), minf(wanted, room.y) if scrolls else 0.0)
	(footer.get_parent() as Control).visible = footer.get_child_count() > 0
	footer.custom_minimum_size.x = _scroll.custom_minimum_size.x - UiStyle.px(ThemeBuilder.FOCUS_GAP) * 2.0
