## Info card shown when the player taps a placed building (outside build
## mode): its name, the needs it serves, any warning, who is inside (each
## name is a button that opens that member's card), a "Play <mini-game>"
## button when it hosts one, and "Enter home" on the family house.
##
## Display only: the city decides the content (see city.gd) and reacts to
## [signal play_pressed]. Sits at the bottom of the screen like the build
## panels so it never covers the HUD.
class_name BuildingInfoCard
extends CanvasLayer

## The Play button was pressed.
signal play_pressed
## The card was closed (Close button).
signal closed
## "Enter home" was pressed (only shown on the family house).
signal home_pressed
## The name of a member inside the building was pressed.
signal visitor_pressed(member_id: String)

## Same layer as the build menu (they are never shown together).
const CARD_LAYER: int = 11

## Width of the card, its picture of the building, icons beside lines and
## the gap between lines (points).
const WIDTH: float = 420.0
const PICTURE_SIZE: Vector2 = Vector2(76.0, 58.0)
const LINE_ICON: float = 18.0
const LINE_GAP: float = 3.0

const CLOSE_TEXT: String = "Close"
const ENTER_HOME_TEXT: String = "Enter home"
const VISITORS_CAPTION: String = "Inside now:"

var _panel: PanelContainer
var _picture_slot: CenterContainer
var _picture_id: String = ""
var _title: Label
var _details: Label
var _warning: Label
var _warning_row: HBoxContainer
var _note: Label
var _play_button: Button
var _home_button: Button
var _visitors_row: HFlowContainer


func _ready() -> void:
	layer = CARD_LAYER
	var sheet: BottomSheet = BottomSheet.new()
	add_child(sheet)
	_panel = PanelContainer.new()
	sheet.add_panel(_panel, func() -> float: return UiStyle.px(WIDTH))
	var rows: VBoxContainer = UiKit.column()
	_panel.add_child(rows)
	rows.add_child(_build_header())
	_visitors_row = HFlowContainer.new()
	rows.add_child(_visitors_row)
	var buttons: HBoxContainer = UiKit.row()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(buttons)
	_home_button = UiKit.action_button(ENTER_HOME_TEXT, "door", &"AccentButton")
	_home_button.pressed.connect(home_pressed.emit)
	buttons.add_child(_home_button)
	_play_button = UiKit.action_button("", "play", &"PlayButton")
	_play_button.pressed.connect(play_pressed.emit)
	buttons.add_child(_play_button)
	hide()


## Picture on the left, name and facts beside it, close at the right.
func _build_header() -> HBoxContainer:
	var header: HBoxContainer = UiKit.row()
	_picture_slot = CenterContainer.new()
	_picture_slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(_picture_slot)
	var words: VBoxContainer = UiKit.column(LINE_GAP)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(words)
	_title = UiKit.paragraph("", &"HeaderMedium")
	words.add_child(_title)
	_details = UiKit.paragraph("")
	words.add_child(_details)
	_warning_row = UiKit.row(LINE_GAP)
	words.add_child(_warning_row)
	_warning_row.add_child(UiIcons.create_rect("warning", LINE_ICON))
	_warning = UiKit.paragraph("", &"SmallStrong")
	_warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warning_row.add_child(_warning)
	_note = UiKit.paragraph("", &"Caption")
	words.add_child(_note)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)
	return header


## Shows the picture of the building the card is about.
func set_building(definition: Dictionary) -> void:
	var building_id: String = String(definition.get("id", ""))
	if building_id == _picture_id:
		return
	_picture_id = building_id
	for child: Node in _picture_slot.get_children():
		child.queue_free()
	_picture_slot.add_child(BuildMenu.create_picture(definition, PICTURE_SIZE))


## Shows the card. Empty strings hide their line; an empty
## [param play_text] hides the Play button.
func show_info(title: String, details: String, warning: String, note: String, play_text: String, play_enabled: bool) -> void:
	_title.text = title
	_set_line(_details, details)
	_warning.text = warning
	_warning_row.visible = not warning.is_empty()
	_set_line(_note, note)
	_play_button.visible = not play_text.is_empty()
	UiKit.set_cost_button_text(_play_button, play_text)
	UiKit.set_cost_button_enabled(_play_button, play_enabled)
	if not visible: AudioManager.play("panel_open")
	show()


## Shows or hides the "Enter home" button (call after [method show_info]).
func set_home_button_visible(shown: bool) -> void:
	_home_button.visible = shown


## Lists who is inside: [param visitors] holds {"id", "name"} per member
## (empty hides the line). Each name is a button emitting [signal visitor_pressed].
func set_visitors(visitors: Array[Dictionary]) -> void:
	for child: Node in _visitors_row.get_children():
		_visitors_row.remove_child(child)
		child.queue_free()
	_visitors_row.visible = not visitors.is_empty()
	if visitors.is_empty():
		return
	var caption: Label = UiKit.label(VISITORS_CAPTION, &"Caption")
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_visitors_row.add_child(caption)
	for visitor: Dictionary in visitors:
		var button: Button = Button.new()
		button.text = String(visitor.get("name", ""))
		if visitor.has("portrait"):
			button.icon = visitor["portrait"]
		button.pressed.connect(visitor_pressed.emit.bind(String(visitor.get("id", ""))))
		_visitors_row.add_child(button)


## Hides the card and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the card covers at the bottom of the screen (0 when
## hidden), so the camera can keep what it is about visible above it.
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()

