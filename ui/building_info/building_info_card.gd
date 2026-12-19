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

## Gap from the screen edges and the card's widest size.
const SCREEN_MARGIN: int = 10
const MAX_WIDTH: float = 700.0

## Colour of the warning line.
const WARNING_COLOUR: Color = Color(0.8, 0.35, 0.1)

const CLOSE_TEXT: String = "Close"
const ENTER_HOME_TEXT: String = "Enter home"
const VISITORS_CAPTION: String = "Inside now:"

var _panel: PanelContainer
var _title: Label
var _details: Label
var _warning: Label
var _note: Label
var _play_button: Button
var _home_button: Button
var _visitors_row: HFlowContainer


func _ready() -> void:
	layer = CARD_LAYER
	var root: MarginContainer = MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(root)
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_panel.custom_minimum_size.x = MAX_WIDTH / 1.5
	root.add_child(_panel)
	var rows: VBoxContainer = VBoxContainer.new()
	_panel.add_child(rows)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderMedium"
	rows.add_child(_title)
	_details = _wrapping_label(rows)
	_warning = _wrapping_label(rows)
	_warning.add_theme_color_override("font_color", WARNING_COLOUR)
	_note = _wrapping_label(rows)
	_note.theme_type_variation = &"Caption"
	_visitors_row = HFlowContainer.new()
	rows.add_child(_visitors_row)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(buttons)
	_play_button = Button.new()
	_play_button.theme_type_variation = &"AccentButton"
	_play_button.pressed.connect(play_pressed.emit)
	buttons.add_child(_play_button)
	_home_button = Button.new()
	_home_button.text = ENTER_HOME_TEXT
	_home_button.theme_type_variation = &"AccentButton"
	_home_button.pressed.connect(home_pressed.emit)
	buttons.add_child(_home_button)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	buttons.add_child(close_button)
	hide()


## Shows the card. Empty strings hide their line; an empty
## [param play_text] hides the Play button.
func show_info(title: String, details: String, warning: String, note: String, play_text: String, play_enabled: bool) -> void:
	_title.text = title
	_set_line(_details, details)
	_set_line(_warning, warning)
	_set_line(_note, note)
	_play_button.visible = not play_text.is_empty()
	_play_button.text = play_text
	_play_button.disabled = not play_enabled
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
	var caption: Label = Label.new()
	caption.text = VISITORS_CAPTION
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_visitors_row.add_child(caption)
	for visitor: Dictionary in visitors:
		var button: Button = Button.new()
		button.text = String(visitor.get("name", ""))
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


func _wrapping_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = MAX_WIDTH / 1.5
	parent.add_child(label)
	return label
