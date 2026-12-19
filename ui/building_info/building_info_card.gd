## Info card shown when the player taps a placed building (outside build
## mode): its name, the needs it serves, any warning, and a
## "Play <mini-game>" button when it hosts one.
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

## Same layer as the build menu (they are never shown together).
const CARD_LAYER: int = 11

## Gap from the screen edges and the card's widest size.
const SCREEN_MARGIN: int = 10
const MAX_WIDTH: float = 700.0

## Colour of the warning line.
const WARNING_COLOUR: Color = Color(0.8, 0.35, 0.1)

const CLOSE_TEXT: String = "Close"

var _panel: PanelContainer
var _title: Label
var _details: Label
var _warning: Label
var _note: Label
var _play_button: Button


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
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(buttons)
	_play_button = Button.new()
	_play_button.theme_type_variation = &"AccentButton"
	_play_button.pressed.connect(play_pressed.emit)
	buttons.add_child(_play_button)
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
	show()


## Hides the card and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


func _wrapping_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = MAX_WIDTH / 1.5
	parent.add_child(label)
	return label
