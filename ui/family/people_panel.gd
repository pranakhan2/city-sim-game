## The People panel: everyone one household member knows in town, how
## close they are and the next concrete step with each, plus the new
## faces they haven't met yet (with a "Say hello" button each).
##
## Display only: [FamilyController] fills it with [method show_people] and
## reacts to its signals. Opened from the family panel or a member card.
## Bottom of the screen like the other household cards; scrolls when the
## list is long (portrait phones).
class_name PeoplePanel
extends CanvasLayer

## A known person's row was pressed (open their card).
signal person_chosen(person_id: String)
## "Say hello" on a new face was pressed.
signal hello_pressed(person_id: String)
## "Who: Maya" was pressed (switch whose people are shown).
signal actor_pressed
## The panel was closed.
signal closed

## Same layer as the other cards.
const PANEL_LAYER: int = 11

## Widest the panel gets (points).
const MAX_WIDTH: float = 520.0
## Most of the screen height the list may take before it scrolls.
const MAX_HEIGHT_SHARE: float = 0.42
## Big screens show enough rows in a smaller share, keeping the map in view.
const ROOMY_HEIGHT_SHARE: float = 0.32
## Row layout in points.
const PORTRAIT_SIZE: float = 38.0
const ROW_PADDING: Vector2 = Vector2(9.0, 6.0)
const ROW_GAP: float = 6.0
const BAR_WIDTH: float = 72.0

const CLOSE_TEXT: String = "Close"
const HELLO_TEXT: String = "Say hello"
const KNOWN_HEADING: String = "Known in town"
const NEW_HEADING: String = "New faces"
const NOBODY_YET: String = "Nobody yet - neighbours gather at cafés and parks."

var _sheet: BottomSheet
var _panel: PanelContainer
var _title: Label
var _actor_button: Button
var _scroll: ScrollContainer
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
	header.add_child(UiIcons.create_rect("people", UiStyle.ICON_LARGE))
	_title = UiKit.ellipsis("", &"HeaderMedium")
	header.add_child(_title)
	_actor_button = UiKit.button("")
	_actor_button.pressed.connect(actor_pressed.emit)
	header.add_child(_actor_button)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Keep the scroll bar beside the "Say hello" buttons, not on top of them.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	column.add_child(_scroll)
	_rows = UiKit.column(ROW_GAP)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(UiKit.shadow_room(_rows))
	get_viewport().size_changed.connect(_resize_scroll)
	# Wrapped labels settle a moment later; size the list again when they do.
	_rows.minimum_size_changed.connect(_resize_scroll, CONNECT_DEFERRED)
	hide()


## Shows (or refreshes) the panel. [param known]: rows
## {"id", "name", "portrait", "stage_name", "closeness", "progress", "hint"};
## [param new_faces]: {"id", "name", "portrait", "where"}. [param actor_text]
## "Who: Maya" ("" hides it), [param switchable] whether it can change.
func show_people(title: String, actor_text: String, switchable: bool, known: Array[Dictionary], new_faces: Array[Dictionary]) -> void:
	_title.text = title
	_actor_button.text = actor_text
	_actor_button.visible = switchable
	UiKit.clear(_rows)
	_rows.add_child(UiKit.section(KNOWN_HEADING))
	if known.is_empty():
		_rows.add_child(UiKit.paragraph(NOBODY_YET))
	for person: Dictionary in known:
		_rows.add_child(_known_row(person))
	if not new_faces.is_empty():
		_rows.add_child(UiKit.section(NEW_HEADING))
		for person: Dictionary in new_faces:
			_rows.add_child(_new_face_row(person))
	_resize_scroll()
	if not visible:
		AudioManager.play("panel_open")
	show()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the panel covers at the bottom (0 when hidden).
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


func _resize_scroll() -> void:
	var share: float = ROOMY_HEIGHT_SHARE if UiScale.is_roomy() else MAX_HEIGHT_SHARE
	_scroll.custom_minimum_size.y = minf((_rows.get_parent() as Control).get_combined_minimum_size().y, _panel.get_viewport_rect().size.y * share)


## A button for one person: who, the next step with them, and how close.
func _known_row(person: Dictionary) -> Button:
	var row: HBoxContainer = _person_line(person, String(person.get("hint", "")))
	var closeness: VBoxContainer = UiKit.column(UiStyle.TIGHT_GAP)
	closeness.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(closeness)
	closeness.add_child(UiKit.label(String(person.get("stage_name", "")), &"Caption"))
	closeness.add_child(UiKit.hearts(int(person.get("closeness", 0))))
	var bar: ProgressBar = UiKit.progress_bar(BAR_WIDTH, UiStyle.HEART)
	bar.value = float(person.get("progress", 0.0))
	closeness.add_child(bar)
	var button: Button = UiKit.content_button(row, &"", ROW_PADDING)
	button.pressed.connect(person_chosen.emit.bind(String(person.get("id", ""))))
	return button


func _new_face_row(person: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = _person_line(person, String(person.get("where", "")))
	var button: Button = UiKit.button(HELLO_TEXT, &"AccentButton")
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void:
		button.disabled = true
		hello_pressed.emit(String(person.get("id", ""))))
	row.add_child(button)
	return row


## Portrait, name and a quiet wrapping line under it.
func _person_line(person: Dictionary, line: String) -> HBoxContainer:
	var row: HBoxContainer = UiKit.row()
	row.add_child(UiKit.portrait(person.get("portrait"), PORTRAIT_SIZE))
	var words: VBoxContainer = UiKit.column(0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(UiKit.label(String(person.get("name", "")), &"Strong"))
	words.add_child(UiKit.paragraph(line, &"Caption"))
	return row
