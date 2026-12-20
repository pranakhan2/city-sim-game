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

const SCREEN_MARGIN: int = 10
const MIN_WIDTH: float = 560.0
const MAX_WIDTH: float = 820.0
## Most of the screen height the list may take before it scrolls.
const MAX_HEIGHT_SHARE: float = 0.42
const DOT_SIZE: Vector2 = Vector2(26, 26)
const BAR_SIZE: Vector2 = Vector2(120, 14)

const CLOSE_TEXT: String = "Close"
const HELLO_TEXT: String = "Say hello"
const KNOWN_HEADING: String = "Known in town"
const NEW_HEADING: String = "New faces"
const NOBODY_YET: String = "Nobody yet - neighbours gather at cafés and parks."
const ROW_FORMAT: String = "%s  -  %s"

var _panel: PanelContainer
var _title: Label
var _actor_button: Button
var _scroll: ScrollContainer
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
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderMedium"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_actor_button = Button.new()
	_actor_button.pressed.connect(actor_pressed.emit)
	header.add_child(_actor_button)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	hide()


## Shows (or refreshes) the panel. [param known]: rows
## {"id", "name", "colour", "stage_name", "progress", "hint"};
## [param new_faces]: {"id", "name", "colour", "where"}. [param actor_text]
## "Who: Maya" ("" hides it), [param switchable] whether it can change.
func show_people(title: String, actor_text: String, switchable: bool, known: Array[Dictionary], new_faces: Array[Dictionary]) -> void:
	_title.text = title
	_actor_button.text = actor_text
	_actor_button.visible = not actor_text.is_empty()
	_actor_button.disabled = not switchable
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_add_heading(KNOWN_HEADING)
	if known.is_empty():
		_add_caption(NOBODY_YET)
	for person: Dictionary in known:
		_rows.add_child(_known_row(person))
	if not new_faces.is_empty():
		_add_heading(NEW_HEADING)
		for person: Dictionary in new_faces:
			_rows.add_child(_new_face_row(person))
	var screen: Vector2 = _panel.get_viewport().get_visible_rect().size
	var width: float = clampf(screen.x - SCREEN_MARGIN * 2.0, minf(MIN_WIDTH, screen.x - SCREEN_MARGIN * 2.0), MAX_WIDTH)
	_panel.custom_minimum_size.x = width
	_scroll.custom_minimum_size = Vector2(width - SCREEN_MARGIN * 2.0, minf(_rows.get_combined_minimum_size().y, screen.y * MAX_HEIGHT_SHARE))
	if not visible:
		AudioManager.play("panel_open")
	show()
	# Wrapped labels settle a frame later; size the scroll area again then.
	_resize_scroll.call_deferred(screen.y)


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


func _resize_scroll(screen_height: float) -> void:
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y, screen_height * MAX_HEIGHT_SHARE)


func _known_row(person: Dictionary) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	var row: HBoxContainer = HBoxContainer.new()
	block.add_child(row)
	row.add_child(_dot(person.get("colour", Color.GRAY)))
	var button: Button = Button.new()
	button.text = ROW_FORMAT % [person.get("name", ""), person.get("stage_name", "")]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(person_chosen.emit.bind(String(person.get("id", ""))))
	row.add_child(button)
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = float(person.get("progress", 0.0))
	bar.show_percentage = false
	bar.custom_minimum_size = BAR_SIZE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var hint: Label = Label.new()
	hint.text = String(person.get("hint", ""))
	hint.theme_type_variation = &"Caption"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	block.add_child(hint)
	return block


func _new_face_row(person: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_child(_dot(person.get("colour", Color.GRAY)))
	var label: Label = Label.new()
	label.text = ROW_FORMAT % [person.get("name", ""), person.get("where", "")]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button: Button = Button.new()
	button.text = HELLO_TEXT
	button.pressed.connect(func() -> void:
		button.disabled = true
		hello_pressed.emit(String(person.get("id", ""))))
	row.add_child(button)
	return row


func _dot(colour: Color) -> Panel:
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.bg_color = colour
	circle.set_corner_radius_all(int(DOT_SIZE.x / 2.0))
	dot.add_theme_stylebox_override("panel", circle)
	return dot


func _add_heading(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = &"Caption"
	_rows.add_child(label)


func _add_caption(text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.add_child(label)
