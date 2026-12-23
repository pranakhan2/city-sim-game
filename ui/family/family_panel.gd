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

## Layout in points: widest the panel gets, portraits, row padding, the
## little bar of the lowest need, and gaps.
const MAX_WIDTH: float = 520.0
const PORTRAIT_SIZE: float = 38.0
const ROW_PADDING: Vector2 = Vector2(9.0, 5.0)
const ROW_GAP: float = 6.0
const NEED_BAR_WIDTH: float = 54.0

const CLOSE_TEXT: String = "Close"
const PEOPLE_TEXT: String = "People"
const TREE_TEXT: String = "Family tree"
const CHILD_TEXT: String = "Grow the family"
const LOWEST_FORMAT: String = "Lowest: %s %d"

var _sheet: BottomSheet
var _panel: PanelContainer
var _title: Label
var _summary: Label
var _rows: VBoxContainer


func _ready() -> void:
	layer = PANEL_LAYER
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_panel = PanelContainer.new()
	_sheet.add_panel(_panel, func() -> float: return UiStyle.px(MAX_WIDTH))
	var column: VBoxContainer = UiKit.column()
	_panel.add_child(column)
	var header: HBoxContainer = UiKit.row()
	column.add_child(header)
	var words: VBoxContainer = UiKit.column(0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(words)
	_title = UiKit.ellipsis("", &"HeaderMedium")
	words.add_child(_title)
	_summary = UiKit.paragraph("", &"Caption")
	words.add_child(_summary)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_rows = UiKit.column(ROW_GAP)
	column.add_child(_rows)
	var buttons: HFlowContainer = HFlowContainer.new()
	column.add_child(buttons)
	for entry: Array in [[PEOPLE_TEXT, "people", people_pressed], [TREE_TEXT, "tree", tree_pressed], [CHILD_TEXT, "gift", child_pressed]]:
		var button: Button = UiKit.action_button(String(entry[0]), String(entry[1]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect((entry[2] as Signal).emit)
		buttons.add_child(button)
	hide()


## Shows (or refreshes) the panel. [param summary] is e.g.
## "Happiness 78% - Content". Each entry of [param members] is
## {"id", "name" (e.g. "Maya, 34"), "portrait": Texture2D, "mood", "lowest_need", "lowest_need_name", "lowest_value"}.
func show_family(title: String, summary: String, members: Array[Dictionary]) -> void:
	_title.text = title
	_summary.text = summary
	UiKit.clear(_rows)
	for member: Dictionary in members:
		_rows.add_child(_member_row(member))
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


## A button for one resident: portrait, name and mood, and their lowest need.
func _member_row(member: Dictionary) -> Button:
	var row: HBoxContainer = UiKit.row()
	row.add_child(UiKit.portrait(member.get("portrait"), PORTRAIT_SIZE))
	var words: VBoxContainer = UiKit.column(0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(UiKit.ellipsis(String(member.get("name", "")), &"Strong"))
	words.add_child(UiKit.ellipsis(String(member.get("mood", "")), &"Caption"))
	var lowest: float = float(member.get("lowest_value", 0.0))
	var need: VBoxContainer = UiKit.column(UiStyle.TIGHT_GAP)
	need.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(need)
	need.add_child(UiKit.label(LOWEST_FORMAT % [member.get("lowest_need_name", ""), int(lowest)], &"Caption"))
	var bar: ProgressBar = UiKit.progress_bar(NEED_BAR_WIDTH, UiStyle.PRIMARY)
	bar.value = lowest / NeedsLogic.MAX_VALUE
	need.add_child(bar)
	row.add_child(UiIcons.create_rect(String(member.get("lowest_need", "")), UiStyle.ICON_LARGE))
	var button: Button = UiKit.content_button(row, &"", ROW_PADDING)
	button.pressed.connect(member_chosen.emit.bind(String(member.get("id", ""))))
	return button
