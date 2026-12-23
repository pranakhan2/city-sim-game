## A yes / no question on a small [PaperDialog], above everything else.
##
## Add it once, connect [signal confirmed], and call [method open]. Escape
## and the cancel button both answer "no", which is also what gets the
## focus, so nothing is thrown away by accident.
class_name ConfirmDialog
extends CanvasLayer

signal confirmed
signal cancelled

## Above every card, menu and hint.
const DIALOG_LAYER: int = 90
const WIDTH: float = 290.0

var _dialog: PaperDialog
var _no_button: Button


## [param dangerous] paints the "yes" button red (something is lost).
func _init(title: String, text: String, yes_text: String, no_text: String, dangerous: bool = true) -> void:
	layer = DIALOG_LAYER
	_dialog = PaperDialog.new(title, WIDTH)
	add_child(_dialog)
	var words: Label = UiKit.paragraph(text)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog.body.add_child(words)
	_no_button = UiKit.button(no_text)
	_no_button.pressed.connect(_answer.bind(cancelled))
	_dialog.footer.add_child(_no_button)
	var yes_button: Button = UiKit.button(yes_text, &"DangerButton" if dangerous else &"AccentButton")
	yes_button.pressed.connect(_answer.bind(confirmed))
	_dialog.footer.add_child(yes_button)
	for button: Button in [_no_button, yes_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hide()


## Asks the question.
func open() -> void:
	AudioManager.play("panel_open")
	show()
	_dialog.fit()
	UiKit.focus(_no_button)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_answer(cancelled)


func _answer(result: Signal) -> void:
	hide()
	result.emit()
