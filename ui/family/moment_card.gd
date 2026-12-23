## A gentle full-screen moment for the household's milestones: a wedding,
## a new child, someone growing up, a newcomer arriving, and a quiet
## farewell when someone passes away.
##
## Display only: [FamilyController] queues moments with [method show_moment]
## and they play one after another. Each is a centred card over a soft dim,
## with a short drawn animation ([MomentArt]) - hearts rising for a
## wedding, sparkles for a child, slowly drifting petals in muted colours
## for a farewell - a title, a few warm lines and one button. The button
## acts once (it disables itself) and closes the card. The world keeps
## going underneath; taps outside the card are blocked while it is up so
## nothing is pressed by accident.
class_name MomentCard
extends CanvasLayer

## The player closed the moment of [param kind].
signal moment_closed(kind: String)

## Moment kinds (also pick the animation).
const KIND_WEDDING: String = "wedding"
const KIND_CHILD: String = "child"
const KIND_FAREWELL: String = "farewell"
const KIND_NEWCOMER: String = "newcomer"
const KIND_GREW_UP: String = "grew_up"
const KIND_MOVED_IN: String = "moved_in"

## Above cards (11), the guide (12) and household panels (13); below toasts (20).
const MOMENT_LAYER: int = 14

## Veil behind the card for a farewell (darker; others use the usual one).
const FAREWELL_DIM_COLOUR: Color = Color(0.1, 0.08, 0.16, 0.68)

## Card width (shrinks on narrow screens) and art height (points).
const CARD_WIDTH: float = 360.0
const ART_HEIGHT: float = 116.0

## Seconds for the card to appear / go.
const APPEAR_SECONDS: float = 0.45
const CLOSE_SECONDS: float = 0.25
const APPEAR_START_SCALE: float = 0.88

## Default button label.
const DEFAULT_BUTTON: String = "Lovely"

var _dialog: PaperDialog
var _art: MomentArt
var _text: Label
var _button: Button
## Moments waiting: {"kind", "title", "text", "button", "portraits"}.
var _queue: Array[Dictionary] = []
var _current: Dictionary = {}


func _ready() -> void:
	layer = MOMENT_LAYER
	_build()
	hide()


## Queues a moment. [param portraits] show the people it is
## about. Shown at once if nothing else is showing.
func show_moment(kind: String, title: String, text: String, button_text: String = DEFAULT_BUTTON, portraits: Array[Texture2D] = []) -> void:
	_queue.append({"kind": kind, "title": title, "text": text, "button": button_text, "portraits": portraits})
	if _current.is_empty():
		_show_next()


## True while a moment is on screen (or waiting).
func is_showing() -> bool:
	return not _current.is_empty()


## The kind on screen now ("" if none) - for tools and tests.
func get_current_kind() -> String:
	return String(_current.get("kind", ""))


## Closes the current moment as if its button was pressed (tools/tests).
func dismiss() -> void:
	if not _current.is_empty():
		_on_button_pressed()


func _show_next() -> void:
	if _queue.is_empty():
		_current = {}
		hide()
		return
	_current = _queue.pop_front()
	var kind: String = String(_current["kind"])
	_dialog.dim.color = FAREWELL_DIM_COLOUR if kind == KIND_FAREWELL else UiStyle.DIM
	_dialog.set_title(String(_current["title"]))
	_text.text = String(_current["text"])
	_button.text = String(_current["button"])
	_button.disabled = false
	_art.play(kind, _current["portraits"])
	show()
	_dialog.panel.pivot_offset = _dialog.panel.size / 2.0
	_dialog.panel.scale = Vector2.ONE * APPEAR_START_SCALE
	_dialog.panel.modulate.a = 0.0
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(_dialog.panel, "scale", Vector2.ONE, APPEAR_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_dialog.panel, "modulate:a", 1.0, APPEAR_SECONDS)


func _on_button_pressed() -> void:
	if _button.disabled:
		return
	_button.disabled = true
	var kind: String = String(_current.get("kind", ""))
	var tween: Tween = create_tween()
	tween.tween_property(_dialog.panel, "modulate:a", 0.0, CLOSE_SECONDS)
	tween.tween_callback(func() -> void:
		moment_closed.emit(kind)
		_show_next())


func _build() -> void:
	_dialog = PaperDialog.new("", CARD_WIDTH)
	add_child(_dialog)
	_art = MomentArt.new()
	_art.custom_minimum_size.y = UiStyle.px(ART_HEIGHT)
	_dialog.body.add_child(_art)
	_text = UiKit.centred("")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog.body.add_child(_text)
	_button = UiKit.button("", &"AccentButton")
	_button.pressed.connect(_on_button_pressed)
	_dialog.footer.add_child(_button)
