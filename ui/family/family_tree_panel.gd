## The family tree / history: every generation of the household, the
## people living at home now, those who moved to their own place, and a
## gentle "in loving memory" entry for each resident who passed away.
##
## Display only: [FamilyController] fills it with [method show_tree].
## Generations run top to bottom (the first newcomer first); each person
## has a coloured dot and a line ("Partner of Sam - parent of Lumi").
## A centred overlay that scrolls on small screens.
class_name FamilyTreePanel
extends CanvasLayer

## The panel was closed.
signal closed

## With the other household overlays.
const PANEL_LAYER: int = 13

const DIM_COLOUR: Color = Color(0, 0, 0, 0.35)
const COLUMN_WIDTH: float = 620.0
## Most of the screen height the tree may take before it scrolls.
const MAX_HEIGHT_SHARE: float = 0.6
const SCREEN_MARGIN: float = 24.0
const DOT_SIZE: Vector2 = Vector2(22, 22)
## Memorial entries are drawn softer.
const MEMORIAL_ALPHA: float = 0.7
const GENERATION_TEXT: String = "Generation %d"
const CLOSE_TEXT: String = "Close"

var _title: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer


func _ready() -> void:
	layer = PANEL_LAYER
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOUR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	centre.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	panel.add_child(column)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderMedium"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	column.add_child(close_button)
	get_viewport().size_changed.connect(_fit_to_screen)
	hide()


## Shows the tree. [param generations]: [code][{"number": int, "people":
## [{"name", "colour": Color, "line", "memorial": bool}]}][/code], oldest first.
func show_tree(title: String, generations: Array[Dictionary]) -> void:
	_title.text = title
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for generation: Dictionary in generations:
		var heading: Label = Label.new()
		heading.text = GENERATION_TEXT % int(generation.get("number", 1))
		heading.theme_type_variation = &"Caption"
		_rows.add_child(heading)
		for person: Dictionary in generation.get("people", []):
			_rows.add_child(_person_row(person))
	_fit_to_screen()
	AudioManager.play("panel_open")
	show()
	# Wrapped labels settle a frame later; size the scroll area again then.
	_fit_to_screen.call_deferred()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _fit_to_screen() -> void:
	var screen: Vector2 = _scroll.get_viewport_rect().size
	var width: float = minf(COLUMN_WIDTH, screen.x - SCREEN_MARGIN * 2.0)
	_title.custom_minimum_size.x = width
	_scroll.custom_minimum_size = Vector2(width, minf(_rows.get_combined_minimum_size().y, screen.y * MAX_HEIGHT_SHARE))


func _person_row(person: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var memorial: bool = bool(person.get("memorial", false))
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = DOT_SIZE
	dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.bg_color = person.get("colour", Color.GRAY)
	circle.set_corner_radius_all(int(DOT_SIZE.x / 2.0))
	if memorial:
		# A ring instead of a filled dot: present in the story, gently.
		circle.draw_center = false
		circle.set_border_width_all(3)
		circle.border_color = person.get("colour", Color.GRAY)
	dot.add_theme_stylebox_override("panel", circle)
	row.add_child(dot)
	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_label: Label = Label.new()
	name_label.text = String(person.get("name", ""))
	text.add_child(name_label)
	var line: Label = Label.new()
	line.text = String(person.get("line", ""))
	line.theme_type_variation = &"Caption"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(line)
	if memorial:
		row.modulate.a = MEMORIAL_ALPHA
	return row
