## Panel listing the whole household (1 to 6 residents): overall
## happiness and, per resident, their life stage, mood and lowest need.
## Opened from the HUD's happiness indicator; tapping a resident's row
## opens their member card. Buttons lead on to the People panel, the
## family tree and "Grow the family" (adoption / a baby).
##
## Display only: [FamilyController] fills it ([method show_family]) and
## reacts to [signal member_chosen]. Bottom of the screen, same layer as
## the other cards (never shown together with them).
class_name FamilyPanel
extends CanvasLayer

## The row of the member with [param member_id] was pressed.
signal member_chosen(member_id: String)
## The panel was closed.
signal closed
## "People" was pressed.
signal people_pressed
## "Family tree" was pressed.
signal tree_pressed
## "Grow the family" was pressed.
signal child_pressed

## Same layer as the building info card and member card.
const PANEL_LAYER: int = 11

const SCREEN_MARGIN: int = 10
const MIN_WIDTH: float = 560.0
const MAX_WIDTH: float = 760.0

## Colour dot at the start of each row.
const DOT_SIZE: Vector2 = Vector2(28, 28)

const CLOSE_TEXT: String = "Close"
const PEOPLE_TEXT: String = "People"
const TREE_TEXT: String = "Family tree"
const CHILD_TEXT: String = "Grow the family"
## "Ada - Content - lowest: Hunger 41"
const ROW_FORMAT: String = "%s  -  %s  -  lowest: %s %d"

var _panel: PanelContainer
var _title: Label
var _summary: Label
var _rows: VBoxContainer


func _ready() -> void:
	layer = PANEL_LAYER
	var root: MarginContainer = MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(root)
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	_panel.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderMedium"
	column.add_child(_title)
	_summary = Label.new()
	column.add_child(_summary)
	_rows = VBoxContainer.new()
	column.add_child(_rows)
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.alignment = FlowContainer.ALIGNMENT_END
	column.add_child(buttons)
	for entry: Array in [[PEOPLE_TEXT, people_pressed], [TREE_TEXT, tree_pressed], [CHILD_TEXT, child_pressed]]:
		var button: Button = Button.new()
		button.text = String(entry[0])
		button.pressed.connect((entry[1] as Signal).emit)
		buttons.add_child(button)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	buttons.add_child(close_button)
	hide()


## Shows (or refreshes) the panel. [param summary] is e.g.
## "Happiness 78% - Content". Each entry of [param members] is
## {"id", "name" (e.g. "Maya, 34"), "colour": Color, "mood", "lowest_need_name", "lowest_value"}.
func show_family(title: String, summary: String, members: Array[Dictionary]) -> void:
	_title.text = title
	_summary.text = summary
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for member: Dictionary in members:
		_rows.add_child(_member_row(member))
	var screen: Vector2 = _panel.get_viewport().get_visible_rect().size
	_panel.custom_minimum_size.x = clampf(screen.x - SCREEN_MARGIN * 2.0, minf(MIN_WIDTH, screen.x - SCREEN_MARGIN * 2.0), MAX_WIDTH)
	if not visible: AudioManager.play("panel_open")
	show()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the panel covers at the bottom of the screen (0 when
## hidden), so the camera can keep what it is about visible above it.
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


func _member_row(member: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.bg_color = member.get("colour", Color.GRAY)
	circle.set_corner_radius_all(int(DOT_SIZE.x / 2.0))
	dot.add_theme_stylebox_override("panel", circle)
	row.add_child(dot)
	var button: Button = Button.new()
	button.text = ROW_FORMAT % [member.get("name", ""), member.get("mood", ""), member.get("lowest_need_name", ""), int(member.get("lowest_value", 0))]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(member_chosen.emit.bind(String(member.get("id", ""))))
	row.add_child(button)
	return row
