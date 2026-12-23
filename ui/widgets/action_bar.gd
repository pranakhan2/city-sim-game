## The one-line panel shown while the player is placing or has selected
## something: what it is, amounts (a price or refund), a hint, and the
## actions as icon-over-caption buttons that wrap below on narrow screens.
class_name ActionBar
extends PanelContainer

## Layout in points: narrowest text column before the buttons wrap below
## it, button size and icon, gap between buttons.
const TEXT_MIN_WIDTH: float = 200.0
const BUTTON_SIZE: Vector2 = Vector2(70.0, 52.0)
const BUTTON_ICON: float = 24.0

## What is being placed / selected; hidden while empty.
var title: Label
## Price or refund.
var amounts: CostRow
## An extra line, e.g. what the change does to home comfort (hidden unless used).
var detail: Label
## What to do, or why it can't be done.
var hint: Label

var _buttons: HBoxContainer


func _init() -> void:
	var layout: HFlowContainer = HFlowContainer.new()
	add_child(layout)
	var info: VBoxContainer = UiKit.column(1.0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.custom_minimum_size.x = UiStyle.px(TEXT_MIN_WIDTH)
	layout.add_child(info)
	var title_row: HBoxContainer = UiKit.row()
	info.add_child(title_row)
	title = UiKit.label("", &"Strong")
	title_row.add_child(title)
	amounts = CostRow.new()
	title_row.add_child(amounts)
	detail = UiKit.paragraph("", &"SmallStrong")
	detail.hide()
	info.add_child(detail)
	hint = UiKit.paragraph("", &"Caption")
	info.add_child(hint)
	_buttons = UiKit.row()
	_buttons.size_flags_horizontal = Control.SIZE_SHRINK_END
	layout.add_child(_buttons)


## Adds an action at the right end and returns its button.
func add_action(text: String, icon_name: String, on_pressed: Callable, variation: StringName = &"") -> Button:
	var button: Button = UiKit.stacked_button(text, icon_name, variation, BUTTON_SIZE, BUTTON_ICON)
	button.pressed.connect(on_pressed)
	_buttons.add_child(button)
	return button
