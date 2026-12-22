## Card shown when the player taps a household resident: name, pronouns,
## trait, life stage and age (with a bar through the stage), mood, what
## they are doing, and two tabs - Needs (five need bars, Care actions
## bought with supplies, Follow, Send to...) and Life (relationships and
## family ties, People, Grow the family, Move to their own place).
##
## Display only: [FamilyController] fills it in and reacts to its signals.
## It has a second, slim "send" mode with just a prompt and Cancel, used
## while the player picks a building to send the member to.
## Sits at the bottom of the screen like the building info card (same
## layer; the city never shows both at once).
class_name MemberCard
extends CanvasLayer

## Follow / Stop following was pressed.
signal follow_pressed
## "Send to..." was pressed.
signal send_pressed
## A care action button was pressed ([param action_id] from needs.json).
signal care_pressed(action_id: String)
## Cancel was pressed in send mode.
signal send_cancelled
## The card was closed (Close button or [method close]).
signal closed
## "People" on the Life tab was pressed.
signal people_pressed
## "Grow the family" on the Life tab was pressed.
signal child_pressed
## "Move to their own place" on the Life tab was pressed (second tap confirms).
signal move_out_pressed

## Same layer as the building info card.
const CARD_LAYER: int = 11

## Widest the card gets.
const MAX_WIDTH: float = 1100.0

## Need bars: size, and columns of (name, bar) pairs in landscape / portrait.
const BAR_SIZE: Vector2 = Vector2(130, 26)
const NEED_NAME_MIN_WIDTH: float = 120.0
const LANDSCAPE_NEED_PAIRS: int = 3
const PORTRAIT_NEED_PAIRS: int = 2

## Bars turn this colour when the need is below the seek threshold.
const LOW_NEED_COLOUR: Color = Color(0.86, 0.3, 0.25)

## Colour swatch next to the name.
const SWATCH_SIZE: Vector2 = Vector2(32, 32)

const FOLLOW_TEXT: String = "Follow"
const STOP_FOLLOW_TEXT: String = "Stop following"
const SEND_TEXT: String = "Send to..."
const CLOSE_TEXT: String = "Close"
const CANCEL_TEXT: String = "Cancel"
const CARE_CAPTION: String = "Care:"
const NEEDS_TAB_TEXT: String = "Needs"
const LIFE_TAB_TEXT: String = "Life"
const PEOPLE_TEXT: String = "People"
const CHILD_TEXT: String = "Grow the family"
const MOVE_OUT_TEXT: String = "Move to own place"
const MOVE_OUT_CONFIRM_TEXT: String = "Tap again to move out"
## Thin bar showing how far through their life stage they are.
const AGE_BAR_HEIGHT: float = 10.0

## Gap between the care actions and Follow / Send to.
const ACTION_GROUP_GAP: float = 16.0

var _sheet: BottomSheet
var _panel: PanelContainer
var _details: VBoxContainer
var _send_row: HBoxContainer
var _send_label: Label
var _header: HBoxContainer
## Needs / Life buttons: in the header on wide screens, else a row of their own.
var _tabs: HBoxContainer
## Trait and current activity: side by side on wide screens, else stacked.
var _about: BoxContainer
var _title: Label
var _swatch: Panel
var _mood: Label
var _trait: Label
var _activity: Label
var _need_grid: GridContainer
var _life_label: Label
var _age_bar: ProgressBar
var _needs_box: VBoxContainer
var _life_box: VBoxContainer
var _life_lines: Label
var _needs_tab: Button
var _life_tab: Button
var _child_button: Button
var _move_out_button: Button
var _people_button: Button
var _follow_button: Button
var _send_button: Button
var _care_flow: HFlowContainer
## Need id -> ProgressBar.
var _bars: Dictionary = {}
## Need id -> the bar's fill style (recoloured when low).
var _bar_fills: Dictionary = {}
## Action id -> {"button": Button, "cost": Dictionary, "price": CostRow}.
var _care_buttons: Dictionary = {}


func _ready() -> void:
	layer = CARD_LAYER
	_build()
	get_viewport().size_changed.connect(_fit_to_screen)
	EventBus.resources_changed.connect(func(_resources: Dictionary) -> void: _refresh_affordability())
	hide()


# --- Public API ----------------------------------------------------------------------

## Sets up the need bars (once). [param needs] holds {"id", "name", "colour"} per need.
func set_need_rows(needs: Array[Dictionary]) -> void:
	for child: Node in _need_grid.get_children():
		child.queue_free()
	_bars.clear()
	_bar_fills.clear()
	for need: Dictionary in needs:
		var need_id: String = String(need.get("id", ""))
		var label: Label = Label.new()
		label.text = String(need.get("name", need_id))
		label.custom_minimum_size.x = NEED_NAME_MIN_WIDTH
		label.theme_type_variation = &"Caption"
		_need_grid.add_child(label)
		var bar: ProgressBar = ProgressBar.new()
		bar.custom_minimum_size = BAR_SIZE
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = NeedsLogic.MAX_VALUE
		var fill: StyleBoxFlat = _fill_style(bar, need.get("colour", Color.GRAY))
		_need_grid.add_child(bar)
		_bars[need_id] = bar
		_bar_fills[need_id] = {"style": fill, "colour": need.get("colour", Color.GRAY)}


## Sets up the action row (once, before showing): the care buttons for
## [param actions] (needs.json care actions), then Follow and Send to.
func set_care_actions(actions: Array[Dictionary]) -> void:
	for child: Node in _care_flow.get_children():
		_care_flow.remove_child(child)
		child.queue_free()
	_care_buttons.clear()
	var caption: Label = Label.new()
	caption.text = CARE_CAPTION
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_care_flow.add_child(caption)
	for action: Dictionary in actions:
		var action_id: String = String(action.get("id", ""))
		var cost: Dictionary = action.get("cost", {})
		var pair: HBoxContainer = HBoxContainer.new()
		var button: Button = Button.new()
		button.text = String(action.get("name", action_id))
		button.pressed.connect(care_pressed.emit.bind(action_id))
		pair.add_child(button)
		var price: CostRow = CostRow.new()
		price.set_amounts(cost)
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(price)
		_care_flow.add_child(pair)
		_care_buttons[action_id] = {"button": button, "cost": cost, "price": price}
	_add_member_buttons()
	_refresh_affordability()


## Shows the card for one member (details mode).
func show_member(title: String, trait_text: String, colour: Color) -> void:
	_title.text = title
	_trait.text = trait_text
	(_swatch.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = colour
	_details.visible = true
	_send_row.visible = false
	_fit_to_screen()
	_refresh_affordability()
	show()


## Updates the live parts: mood, activity and bars ([param needs]: id -> value).
## Bars of needs below [param low_threshold] turn red.
func update_status(mood: String, activity: String, needs: Dictionary, low_threshold: float) -> void:
	_mood.text = mood
	_activity.text = activity
	for need_id: Variant in _bars:
		var value: float = float(needs.get(need_id, 0.0))
		(_bars[need_id] as ProgressBar).value = value
		var fill: Dictionary = _bar_fills[need_id]
		(fill["style"] as StyleBoxFlat).bg_color = LOW_NEED_COLOUR if value < low_threshold else fill["colour"]


## Shows the life line ("Adult, 34 - she/her") and the bar through the
## stage ([param progress] 0..1).
func set_life(text: String, progress: float) -> void:
	_life_label.text = text
	_age_bar.value = progress


## Fills the Life tab: [param lines] (relationships and family ties),
## whether "Grow the family" and "Move to own place" are offered, and
## whether "People" is (grown-ups only).
func set_life_details(lines: PackedStringArray, show_child: bool, show_move_out: bool, show_people: bool) -> void:
	_life_lines.text = "\n".join(lines)
	_child_button.visible = show_child
	_move_out_button.visible = show_move_out
	_people_button.visible = show_people
	if not show_move_out:
		_move_out_button.text = MOVE_OUT_TEXT


## True while the Life tab is showing.
func is_life_tab_open() -> bool:
	return _life_box.visible


## Shows the Needs tab ([param life] false) or the Life tab.
func show_tab(life: bool) -> void:
	_show_tab(life)


## Switches the Follow button's label.
func set_following(following: bool) -> void:
	_follow_button.text = STOP_FOLLOW_TEXT if following else FOLLOW_TEXT


## Shows or hides Follow and Send to (the home interior has neither; its
## card keeps the care actions). Call after [method set_care_actions].
func set_city_actions_visible(shown: bool) -> void:
	if _follow_button != null:
		_follow_button.visible = shown
	if _send_button != null:
		_send_button.visible = shown


## Enables or disables the action buttons (e.g. in build mode).
func set_actions_enabled(enabled: bool) -> void:
	if _send_button == null:
		return
	_send_button.disabled = not enabled
	_refresh_affordability(enabled)


## Slim mode: only [param prompt] ("Tap a building for Ada to visit") and Cancel.
func show_send_prompt(prompt: String) -> void:
	_send_label.text = prompt
	_details.visible = false
	_send_row.visible = true
	show()


## True while the slim "pick a building" prompt is showing.
func is_in_send_mode() -> bool:
	return visible and _send_row.visible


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


# --- Layout --------------------------------------------------------------------------

func _build() -> void:
	_sheet = BottomSheet.new()
	add_child(_sheet)
	_panel = PanelContainer.new()
	_sheet.add_panel(_panel, func() -> float: return MAX_WIDTH)
	var column: VBoxContainer = VBoxContainer.new()
	_panel.add_child(column)
	_details = VBoxContainer.new()
	column.add_child(_details)
	_build_header(_details)
	_build_life_line(_details)
	_about = BoxContainer.new()
	_details.add_child(_about)
	_trait = _wrapping_label(_about)
	_trait.theme_type_variation = &"Caption"
	_trait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_activity = _wrapping_label(_about)
	_activity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_tabs(_details)
	_needs_box = VBoxContainer.new()
	_details.add_child(_needs_box)
	_need_grid = GridContainer.new()
	_need_grid.add_theme_constant_override("h_separation", 12)
	_need_grid.add_theme_constant_override("v_separation", 6)
	_needs_box.add_child(_need_grid)
	# One flowing row: care actions, then Follow / Send to. Fits on one line
	# in landscape and wraps in portrait.
	_care_flow = HFlowContainer.new()
	_needs_box.add_child(_care_flow)
	_build_life_box(_details)
	_build_send_row(column)
	_show_tab(false)


func _build_life_line(parent: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	_life_label = Label.new()
	_life_label.theme_type_variation = &"Caption"
	row.add_child(_life_label)
	_age_bar = ProgressBar.new()
	_age_bar.max_value = 1.0
	_age_bar.step = 0.0
	_age_bar.show_percentage = false
	_age_bar.custom_minimum_size = Vector2(140.0, AGE_BAR_HEIGHT)
	_age_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_age_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_age_bar)


func _build_tabs(parent: Control) -> void:
	_tabs = HBoxContainer.new()
	var row: HBoxContainer = _tabs
	parent.add_child(row)
	var group: ButtonGroup = ButtonGroup.new()
	_needs_tab = Button.new()
	_needs_tab.text = NEEDS_TAB_TEXT
	_needs_tab.toggle_mode = true
	_needs_tab.button_group = group
	_needs_tab.pressed.connect(_show_tab.bind(false))
	row.add_child(_needs_tab)
	_life_tab = Button.new()
	_life_tab.text = LIFE_TAB_TEXT
	_life_tab.toggle_mode = true
	_life_tab.button_group = group
	_life_tab.pressed.connect(_show_tab.bind(true))
	row.add_child(_life_tab)


func _build_life_box(parent: Control) -> void:
	_life_box = VBoxContainer.new()
	parent.add_child(_life_box)
	_life_lines = _wrapping_label(_life_box)
	var buttons: HFlowContainer = HFlowContainer.new()
	_life_box.add_child(buttons)
	_people_button = Button.new()
	_people_button.text = PEOPLE_TEXT
	_people_button.theme_type_variation = &"AccentButton"
	_people_button.pressed.connect(people_pressed.emit)
	buttons.add_child(_people_button)
	_child_button = Button.new()
	_child_button.text = CHILD_TEXT
	_child_button.pressed.connect(child_pressed.emit)
	buttons.add_child(_child_button)
	_move_out_button = Button.new()
	_move_out_button.text = MOVE_OUT_TEXT
	_move_out_button.pressed.connect(_on_move_out_pressed)
	buttons.add_child(_move_out_button)


## A big change, so it asks for a second tap.
func _on_move_out_pressed() -> void:
	if _move_out_button.text == MOVE_OUT_CONFIRM_TEXT:
		_move_out_button.text = MOVE_OUT_TEXT
		move_out_pressed.emit()
	else:
		_move_out_button.text = MOVE_OUT_CONFIRM_TEXT


func _show_tab(life: bool) -> void:
	_needs_box.visible = not life
	_life_box.visible = life
	_needs_tab.set_pressed_no_signal(not life)
	_life_tab.set_pressed_no_signal(life)
	_move_out_button.text = MOVE_OUT_TEXT


func _build_header(parent: Control) -> void:
	_header = HBoxContainer.new()
	var header: HBoxContainer = _header
	parent.add_child(header)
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
	# Long names give way to the buttons at the largest interface sizes.
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_title)
	_mood = Label.new()
	_mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_mood)
	var close_button: Button = Button.new()
	close_button.text = CLOSE_TEXT
	close_button.pressed.connect(close)
	header.add_child(close_button)


## Follow and Send to, appended after the care actions in the action row.
func _add_member_buttons() -> void:
	var spacer: Control = Control.new()
	spacer.custom_minimum_size.x = ACTION_GROUP_GAP
	_care_flow.add_child(spacer)
	_follow_button = Button.new()
	_follow_button.text = FOLLOW_TEXT
	_follow_button.pressed.connect(follow_pressed.emit)
	_care_flow.add_child(_follow_button)
	_send_button = Button.new()
	_send_button.text = SEND_TEXT
	_send_button.theme_type_variation = &"AccentButton"
	_send_button.pressed.connect(send_pressed.emit)
	_care_flow.add_child(_send_button)


func _build_send_row(parent: Control) -> void:
	_send_row = HBoxContainer.new()
	parent.add_child(_send_row)
	_send_label = Label.new()
	_send_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_send_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_send_row.add_child(_send_label)
	var cancel: Button = Button.new()
	cancel.text = CANCEL_TEXT
	cancel.pressed.connect(send_cancelled.emit)
	_send_row.add_child(cancel)
	_send_row.visible = false


## Arranges the card for the current screen shape. Wide screens are short,
## so there the tabs share the header row and the two text lines sit side by
## side, leaving more of the map in view.
func _fit_to_screen() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var wide: bool = screen.x > screen.y
	_need_grid.columns = (LANDSCAPE_NEED_PAIRS if wide else PORTRAIT_NEED_PAIRS) * 2
	_about.vertical = not wide
	var tabs_parent: Control = _header if wide else _details
	if _tabs.get_parent() != tabs_parent:
		_tabs.reparent(tabs_parent, false)
		# In the header: just before Close. In the card: just above the tab pages.
		tabs_parent.move_child(_tabs, _header.get_child_count() - 2 if wide else _needs_box.get_index())
	var width: float = minf(_sheet.get_available_width(), MAX_WIDTH)
	var text_width: float = width * (0.4 if wide else 0.8)
	_trait.custom_minimum_size.x = text_width
	_activity.custom_minimum_size.x = text_width
	_life_lines.custom_minimum_size.x = width * 0.8
	_send_label.custom_minimum_size.x = width * 0.6


func _fill_style(bar: ProgressBar, colour: Color) -> StyleBoxFlat:
	var base: StyleBox = bar.get_theme_stylebox("fill")
	var style: StyleBoxFlat = base.duplicate() if base is StyleBoxFlat else StyleBoxFlat.new()
	style.bg_color = colour
	bar.add_theme_stylebox_override("fill", style)
	return style


func _refresh_affordability(enabled: bool = true) -> void:
	if not enabled:
		for entry: Dictionary in _care_buttons.values():
			(entry["button"] as Button).disabled = true
		return
	var actions_allowed: bool = _send_button != null and not _send_button.disabled
	for entry: Dictionary in _care_buttons.values():
		(entry["button"] as Button).disabled = not actions_allowed or not Economy.can_afford(entry["cost"])
		# Red amounts explain why a care button is greyed out.
		(entry["price"] as CostRow).set_amounts(entry["cost"], true)


func _wrapping_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
