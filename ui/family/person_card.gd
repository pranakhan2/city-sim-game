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
const MAX_WIDTH: float = 560.0
const PORTRAIT_POINTS: float = 54.0
const BAR_WIDTH: float = 120.0
## Interaction id -> icon.
const INTERACTION_ICONS: Dictionary = {"chat": "social", "gift": "gift", "hang_out": "fun", "date": "heart"}

const CLOSE_TEXT: String = "Close"
const HELLO_TEXT: String = "Say hello"
const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"

var _panel: PanelContainer
var _portrait: TextureRect
var _hearts: HBoxContainer
var _title: Label
var _subtitle: Label
var _actor_button: Button
var _stage: Label
var _bar: ProgressBar
var _hint: Label
var _missing: VBoxContainer
var _buttons: HFlowContainer
var _step_box: VBoxContainer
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
	_portrait.texture = UiIcons.get_portrait(data.get("colour", Color.GRAY), data.get("hair", Color.BLACK), bool(data.get("long_hair", false)))
	_show_hearts(int(data.get("closeness", 0)))
	_actor_button.text = String(data.get("actor_text", ""))
	_actor_button.visible = not _actor_button.text.is_empty()
	_actor_button.disabled = not bool(data.get("actor_switchable", false))
	_stage.text = String(data.get("stage_name", ""))
	_bar.value = float(data.get("progress", 0.0))
	_hint.text = String(data.get("hint", ""))
	var missing: PackedStringArray = data.get("missing", PackedStringArray())
	_missing.visible = not missing.is_empty()
	for child: Node in _missing.get_children():
		_missing.remove_child(child)
		child.queue_free()
	for line: String in missing:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 5)
		row.add_child(UiIcons.create_rect("lock", 15))
		row.add_child(UiKit.label(line, &"Caption"))
		_missing.add_child(row)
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
		var interaction_id: String = String(interaction.get("id", ""))
		var note: String = String(interaction.get("note", ""))
		var button: Button = UiKit.cost_button(String(interaction.get("name", "")), INTERACTION_ICONS.get(interaction_id, "social"), interaction.get("cost", {}), note)
		UiKit.set_cost_button_enabled(button, bool(interaction.get("enabled", true)))
		button.pressed.connect(func() -> void:
			_lock_buttons()
			interaction_pressed.emit(interaction_id))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_buttons.add_child(button)
	for child: Node in _step_box.get_children():
		_step_box.remove_child(child)
		child.queue_free()
	var action: String = String(data.get("action", ""))
	if not action.is_empty():
		var step: Button = UiKit.action_button(action, "heart", &"AccentButton")
		step.pressed.connect(func() -> void:
			_lock_buttons()
			step_pressed.emit())
		UiKit.set_cost_button_enabled(step, bool(data.get("action_enabled", false)))
		_step_box.add_child(step)
	_follow_button.tooltip_text = STOP_FOLLOW_TEXT if bool(data.get("following", false)) else FOLLOW_TEXT


func _show_hearts(filled: int) -> void:
	for child: Node in _hearts.get_children():
		_hearts.remove_child(child)
		child.queue_free()
	_hearts.add_child(UiKit.hearts(filled, 18.0))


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
	column.add_theme_constant_override(&"separation", 10)
	_panel.add_child(column)
	_build_header(column)
	var group: PanelContainer = PanelContainer.new()
	group.theme_type_variation = &"InsetPanel"
	column.add_child(group)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 5)
	group.add_child(rows)
	var stage_row: HBoxContainer = HBoxContainer.new()
	rows.add_child(stage_row)
	_stage = UiKit.label("", &"Strong")
	stage_row.add_child(_stage)
	_hearts = HBoxContainer.new()
	stage_row.add_child(_hearts)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.add_child(spacer)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(BAR_WIDTH, UiStyle.metric("bar"))
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_row.add_child(_bar)
	_hint = UiKit.paragraph("")
	rows.add_child(_hint)
	_missing = VBoxContainer.new()
	_missing.add_theme_constant_override(&"separation", 2)
	rows.add_child(_missing)
	_buttons = HFlowContainer.new()
	column.add_child(_buttons)
	_step_box = VBoxContainer.new()
	column.add_child(_step_box)


func _build_header(parent: Control) -> void:
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 10)
	parent.add_child(header)
	_portrait = UiIcons.create_rect("star", PORTRAIT_POINTS)
	header.add_child(_portrait)
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(words)
	_title = UiKit.label("", &"HeaderMedium")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_title)
	_subtitle = UiKit.paragraph("", &"Caption")
	words.add_child(_subtitle)
	_actor_button = Button.new()
	_actor_button.theme_type_variation = &"GhostButton"
	_actor_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_actor_button.pressed.connect(actor_pressed.emit)
	header.add_child(_actor_button)
	_follow_button = UiKit.icon_button("follow", FOLLOW_TEXT)
	_follow_button.pressed.connect(follow_pressed.emit)
	header.add_child(_follow_button)
	var close_button: Button = UiKit.icon_button("close", CLOSE_TEXT)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	for button: Button in [_follow_button, close_button]:
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_panel.custom_minimum_size.x = minf(screen.x - SCREEN_MARGIN * 2.0, MAX_WIDTH)
	_step_box.visible = _step_box.get_child_count() > 0
	# On upright phones "With: ..." gets its own row, and only when it can be changed.
	var portrait: bool = screen.y > screen.x
	var header: Node = _follow_button.get_parent()
	(header as HBoxContainer).add_theme_constant_override(&"separation", 5 if portrait else 10)
	if portrait:
		_title.add_theme_font_size_override(&"font_size", UiStyle.text_size("body") + 2)
	else:
		_title.remove_theme_font_size_override(&"font_size")
	var home: Node = _step_box.get_parent() if portrait else header
	if _actor_button.get_parent() != home:
		_actor_button.get_parent().remove_child(_actor_button)
		home.add_child(_actor_button)
		home.move_child(_actor_button, 1 if portrait else 2)
	if portrait and _actor_button.disabled:
		_actor_button.hide()
