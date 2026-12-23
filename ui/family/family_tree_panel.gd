## The family tree / history: every generation of the household, the
## people living at home now, those who moved to their own place, and a
## gentle "in loving memory" entry for each resident who passed away.
##
## Display only: [FamilyController] fills it with [method show_tree].
## Generations run top to bottom (the first newcomer first); each person
## has a portrait and a line ("Partner of Sam - parent of Lumi").
## A centred overlay that scrolls on small screens.
class_name FamilyTreePanel
extends CanvasLayer

## The panel was closed.
signal closed

## With the other household overlays.
const PANEL_LAYER: int = 13

## Layout in points.
const WIDTH: float = 420.0
const PORTRAIT_SIZE: float = 36.0
## Memorial entries are drawn softer.
const MEMORIAL_ALPHA: float = 0.75
const GENERATION_TEXT: String = "Generation %d"
const CLOSE_TEXT: String = "Close"

var _dialog: PaperDialog


func _ready() -> void:
	layer = PANEL_LAYER
	_dialog = PaperDialog.new("", WIDTH)
	add_child(_dialog)
	var close_button: Button = UiKit.button(CLOSE_TEXT, &"AccentButton")
	close_button.pressed.connect(close)
	_dialog.footer.add_child(close_button)
	hide()


## Shows the tree. [param generations]: [code][{"number": int, "people":
## [{"name", "portrait": Texture2D, "line", "memorial": bool}]}][/code], oldest first.
func show_tree(title: String, generations: Array[Dictionary]) -> void:
	_dialog.set_title(title)
	UiKit.clear(_dialog.body)
	for generation: Dictionary in generations:
		_dialog.body.add_child(UiKit.section(GENERATION_TEXT % int(generation.get("number", 1))))
		for person: Dictionary in generation.get("people", []):
			_dialog.body.add_child(_person_row(person))
	AudioManager.play("panel_open")
	show()


## Hides the panel and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


func _person_row(person: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = UiKit.row()
	row.add_child(UiKit.portrait(person.get("portrait"), PORTRAIT_SIZE))
	var words: VBoxContainer = UiKit.column(0.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(UiKit.paragraph(String(person.get("name", "")), &"Strong"))
	words.add_child(UiKit.paragraph(String(person.get("line", "")), &"Caption"))
	if bool(person.get("memorial", false)):
		row.modulate.a = MEMORIAL_ALPHA
	return row
