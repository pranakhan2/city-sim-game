## Card shown when the player taps a neighbour (or picks one in the
## People panel): who they are, how close they are to the household
## member doing the socialising, what the next step is, and the
## interaction choices (Say hello, Chat, Gift, Hang out, Date, and the
## milestone button such as "Ask Sam on a date").
##
## Display only: [FamilyController] fills it with [method show_person] (a
## dictionary, see there) and reacts to its signals. Every button acts
## once per refresh: pressing one disables the row until the controller
## refreshes the card, so a double tap can never spend twice. Sits at the
## bottom like the member card (same layer; never shown together).
class_name PersonCard
extends CanvasLayer

## "Say hello" (walk over and meet) was pressed.
signal hello_pressed
## An interaction button was pressed ([param interaction_id] from data).
signal interaction_pressed(interaction_id: String)
## The milestone button ("Ask Sam on a date") was pressed.
signal step_pressed
## "With: Maya" was pressed (switch who in the household is socialising).
signal actor_pressed
## Follow / Stop following was pressed.
signal follow_pressed
## The card was closed.
signal closed

## Same layer as the member card and building info card.
const CARD_LAYER: int = 11

const SCREEN_MARGIN: int = 10
const MAX_WIDTH: float = 1000.0
const MIN_WIDTH: float = 560.0
const SWATCH_SIZE: Vector2 = Vector2(32, 32)
const BAR_HEIGHT: float = 18.0
## Colour of requirement lines ("needs Cosy home comfort").
const MISSING_COLOUR: Color = Color(0.72, 0.38, 0.12)

const CLOSE_TEXT: String = "Close"
const HELLO_TEXT: String = "Say hello"
const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"
const MISSING_PREFIX: String = "- "

var _panel: PanelContainer
var _swatch: Panel
var _title: Label
var _subtitle: Label
var _actor_button: Button
var _stage: Label
var _bar: ProgressBar
var _hint: Label
var _missing: Label
var _buttons: HFlowContainer
var _follow_button: Button


func _ready() -> void:
	layer = CARD_LAYER
	_build()
	get_viewport().size_changed.connect(_fit_to_screen)
	hide()


## Shows (or refreshes) the card. [param data] keys:
## [codeblock]
## "title", "subtitle", "colour": Color, "actor_text", "actor_switchable": bool,
## "stage_name", "progress": 0..1, "hint", "missing": PackedStringArray,
## "hello": bool, "hello_enabled": bool,
## "interactions": [{"id", "name", "cost": Dictionary, "enabled": bool, "note"}],
## "action": String ("" = none), "action_enabled": bool, "following": bool
## [/codeblock]
func show_person(data: Dictionary) -> void:
	_title.text = String(data.get("title", ""))
	_subtitle.text = String(data.get("subtitle", ""))
	(_swatch.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = data.get("colour", Color.GRAY)
	_actor_button.text = String(data.get("actor_text", ""))
	_actor_button.visible = not _actor_button.text.is_empty()
	_actor_button.disabled = not bool(data.get("actor_switchable", false))
	_stage.text = String(data.get("stage_name", ""))
	_bar.value = float(data.get("progress", 0.0))
	_hint.text = String(data.get("hint", ""))
	var missing: PackedStringArray = data.get("missing", PackedStringArray())
	_missing.visible = not missing.is_empty()
	_missing.text = "\n".join(Array(missing).map(func(line: String) -> String: return MISSING_PREFIX + line))
	_fill_buttons(data)
	_fit_to_screen()
	show()


## Hides the card and emits [signal closed].
func close() -> void:
	if visible:
		hide()
		closed.emit()


## Height in pixels the card covers at the bottom (0 when hidden).
func get_covered_height() -> float:
	if not visible:
		return 0.0
	return maxf(0.0, _panel.get_viewport_rect().size.y - _panel.get_global_rect().position.y)


## Presses the button whose text is [param text] (tools / tests).
func press_button(text: String) -> bool:
	for child: Node in _buttons.get_children():
		var button: Button = _find_button(child)
		if button != null and button.text == text and not button.disabled:
			button.pressed.emit()
			return true
	return false


func _fill_buttons(data: Dictionary) -> void:
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	if bool(data.get("hello", false)):
		var hello: Button = _add_button(HELLO_TEXT, hello_pressed.emit, true)
		hello.disabled = not bool(data.get("hello_enabled", true))
	for interaction: Dictionary in data.get("interactions", []):
		var pair: HBoxContainer = HBoxContainer.new()
		_buttons.add_child(pair)
		var button: Button = Button.new()
		button.text = String(interaction.get("name", ""))
		button.disabled = not bool(interaction.get("enabled", true))
		button.tooltip_text = String(interaction.get("note", ""))
		var interaction_id: String = String(interaction.get("id", ""))
		button.pressed.connect(func() -> void:
			_lock_buttons()
			interaction_pressed.emit(interaction_id))
		pair.add_child(button)
		var cost: Dictionary = interaction.get("cost", {})
		if not cost.is_empty():
			var price: CostRow = CostRow.new()
			price.set_amounts(cost, true)
			price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pair.add_child(price)
		var note: String = String(interaction.get("note", ""))
		if not note.is_empty():
			var note_label: Label = Label.new()
			note_label.text = note
			note_label.theme_type_variation = &"Caption"
			note_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pair.add_child(note_label)
	var action: String = String(data.get("action", ""))
	if not action.is_empty():
		var step: Button = _add_button(action, step_pressed.emit, true)
		step.theme_type_variation = &"AccentButton"
		step.disabled = not bool(data.get("action_enabled", false))
	_follow_button = _add_button(STOP_FOLLOW_TEXT if bool(data.get("following", false)) else FOLLOW_TEXT, follow_pressed.emit, false)


func _add_button(text: String, on_pressed: Callable, locks: bool) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(func() -> void:
		if locks:
			_lock_buttons()
		on_pressed.call())
	_buttons.add_child(button)
	return button


## One press per refresh: the controller redraws the card afterwards.
func _lock_buttons() -> void:
	for child: Node in _buttons.get_children():
		var button: Button = _find_button(child)
		if button != null and button != _follow_button:
			button.disabled = true


func _find_button(node: Node) -> Button:
	if node is Button:
		return node
	for child: Node in node.get_children():
		if child is Button:
			return child
	return null


func _build() -> void:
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
	_swatch = Panel.new()
	_swatch.custom_minimum_size = SWATCH_SIZE
	_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var circle: StyleBoxFlat = StyleBoxFlat.new()
	circle.set_corner_radius_all(int(SWATCH_SIZE.x / 2.0))
	_swatch.add_theme_stylebox_override("panel", circle)
	header.add_child(_swatch)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderMedium"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_title)
	_actor_button = Button.new()
	_actor_button.pressed.connect(actor_pressed.emit)
	header.add_child(_actor_button)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_subtitle = _wrapping_label(column)
	_subtitle.theme_type_variation = &"Caption"
	var stage_row: HBoxContainer = HBoxContainer.new()
	column.add_child(stage_row)
	_stage = Label.new()
	_stage.custom_minimum_size.x = 170.0
	stage_row.add_child(_stage)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = BAR_HEIGHT
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_row.add_child(_bar)
	_hint = _wrapping_label(column)
	_missing = _wrapping_label(column)
	_missing.theme_type_variation = &"Caption"
	_missing.add_theme_color_override("font_color", MISSING_COLOUR)
	_buttons = HFlowContainer.new()
	column.add_child(_buttons)


func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var width: float = clampf(screen.x - SCREEN_MARGIN * 2.0, MIN_WIDTH, MAX_WIDTH)
	if screen.x < MIN_WIDTH + SCREEN_MARGIN * 2.0:
		width = screen.x - SCREEN_MARGIN * 2.0
	_panel.custom_minimum_size.x = width
	for label: Label in [_subtitle, _hint, _missing]:
		label.custom_minimum_size.x = width * 0.9


func _wrapping_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
